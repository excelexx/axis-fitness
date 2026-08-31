"""Compare the shipped question catalogue against the corpus that justifies it.

See check-questions.sh for why. Run through that script, which sets the working
directory to the repository root.

Six checks, each one of them a thing that has silently gone wrong in this
repository before or is one rename away from doing so:

  1. The generated catalogue is what the generator produces from the corpus
     today. Byte-for-byte, so a hand edit to a generated file is caught rather
     than surviving until the next regeneration overwrites it.
  2. The MVP predicate the generator applies is the one the corpus defines.
     Transcribed rather than imported, so it can drift; this is why it cannot
     drift far.
  3. The offered set and the refused set do not overlap. Two screens, one
     making the opposite claim to the other, is worse than either alone.
  4. Every domain the corpus uses has a case in `Question.Domain`, including
     the three with no MVP member today.
  5. Every capability the primitives claim names a type that exists.
  6. An absent primitive names no witness, and a present one names one.
"""

import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import generate_questions as generator  # noqa: E402

CORPUS = Path("brownfield/expansion/question_corpus.py")
GENERATED = Path("ios/Axis/Questions/QuestionCatalogue.generated.swift")
PRIMITIVES = Path("ios/Axis/Questions/QuestionPrimitive.swift")
MODEL = Path("ios/Axis/Questions/Question.swift")
SITES = Path("ios/Axis/Questions/QuestionSite.swift")
REFUSALS = Path("ios/Axis/Refusals/RefusalCatalogue.swift")
SOURCE_ROOT = Path("ios/Axis")


def refusal_ids():
    text = REFUSALS.read_text()
    return {m.group(1) for m in
            re.finditer(r'^\s*id:\s*"([A-Z]\d{2})"\s*,', text, re.MULTILINE)}


def generated_ids():
    text = GENERATED.read_text()
    return [m.group(1) for m in
            re.finditer(r'^\s*id:\s*"([A-Z]\d{2})"\s*,', text, re.MULTILINE)]


def declared_domains():
    text = MODEL.read_text()
    block = text.split("enum Domain: String")[1].split("var title:")[0]
    return {m.group(1) for m in re.finditer(r'=\s*"([A-Z]+)"', block)}


def site_table():
    """(availability, witness) per site, parsed from the two switches.

    Same shape as `primitive_table` and for the same reason: a site that claims
    Axis can see it must name a type that can, and an absent one must not.
    """
    text = SITES.read_text()

    availability = parse_switch(
        text, "var availability: QuestionPrimitive.Availability {",
        lambda value: value.lstrip("."))
    witness = parse_switch(
        text, "var witness: String? {",
        lambda value: None if value == "nil" else value.strip('"'))
    return availability, witness


def parse_switch(text, header, convert):
    """Case-to-value map for a `switch self` whose arms each `return`.

    Handles a case list wrapped across lines, which the first version did not:
    it only collected from lines beginning `case .`, so the continuation of

        case .facialFeatureSurface, .hairline, .hair, .teeth, .bodySkin,
             .limbGirth, .extremity, .external, .notAnObservable:

    was dropped and four sites silently went unchecked. A gate that reads
    source has to parse the shape the source is actually written in.
    """
    block = text.split(header)[1].split("\n    }")[0]
    out = {}
    pending = []
    collecting = False
    for line in block.splitlines():
        stripped = line.strip()
        if stripped.startswith("case ."):
            collecting = True
            pending = []
        if collecting:
            head = stripped.split("return")[0]
            pending += re.findall(r'\.(\w+)', head)
            if ":" in stripped:
                collecting = False
        match = re.search(r'return (.+?)$', stripped)
        if match and pending and not collecting:
            value = convert(match.group(1).strip())
            for case in pending:
                out[case] = value
            pending = []
    return out


def primitive_table():
    """(availability, witness) per primitive, parsed from the two switches."""
    text = PRIMITIVES.read_text()

    availability = {}
    block = text.split("var availability: Availability {")[1].split("\n    }")[0]
    for line in block.splitlines():
        match = re.match(r'\s*case (.+?): return \.(\w+)', line)
        if match:
            for case in re.findall(r'\.(p\d+)', match.group(1)):
                availability[case.upper()] = match.group(2)

    witness = {}
    block = text.split("var witness: String? {")[1].split("\n    }")[0]
    for line in block.splitlines():
        match = re.match(r'\s*case \.(p\d+): return (.+)', line)
        if match:
            value = match.group(2).strip()
            witness[match.group(1).upper()] = (
                None if value == "nil" else value.strip('"'))

    return availability, witness


def declaration_exists(symbol):
    """Whether `symbol` is declared as a type anywhere under Axis/.

    The same weak-but-sufficient claim `check-reachable-ui.sh` makes: it cannot
    prove the type does what the primitive says it does, only that the app is
    not citing a capability that has been deleted or renamed.
    """
    # POSIX classes and an explicit boundary: macOS grep -E has neither \s
    # nor \b, and the version of this that used them matched nothing at all
    # while reporting every capability as missing.
    pattern = (r'^[[:space:]]*(public )?(final )?(struct|enum|class|actor|protocol) '
               + re.escape(symbol) + r'([^A-Za-z0-9_]|$)')
    result = subprocess.run(
        ["grep", "-rEl", "--include=*.swift", pattern, str(SOURCE_ROOT)],
        capture_output=True, text=True)
    return result.returncode == 0


def main():
    for path in (CORPUS, GENERATED, PRIMITIVES, MODEL, SITES, REFUSALS):
        if not path.exists():
            print(f"  FAIL  {path} does not exist")
            return 1

    problems = []

    # 1. The generated file is current.
    expected = generator.render()
    actual = GENERATED.read_text()
    if expected != actual:
        expected_ids = set(re.findall(r'^\s*id:\s*"([A-Z]\d{2})"\s*,',
                                      expected, re.MULTILINE))
        actual_ids = set(generated_ids())
        detail = ""
        if expected_ids - actual_ids:
            detail += " missing: " + ", ".join(sorted(expected_ids - actual_ids))
        if actual_ids - expected_ids:
            detail += " no longer passes the filter: " + ", ".join(
                sorted(actual_ids - expected_ids))
        problems.append(
            f"{GENERATED} is not what the corpus generates today.{detail}"
            "\n        Run: python3 ios/Tools/generate_questions.py --write")

    # 2. The predicate the generator applies is the corpus's own.
    if generator.MVP_PREDICATE_SOURCE not in CORPUS.read_text():
        problems.append(
            "the MVP predicate in generate_questions.py is no longer a literal "
            "copy of the one in question_corpus.py; the generated catalogue is "
            "filtered by a rule the research does not state")

    shipped = generated_ids()

    # A generated file cannot repeat an id, but it can once someone edits it.
    duplicates = sorted({i for i in shipped if shipped.count(i) > 1})
    if duplicates:
        problems.append("declared twice in the catalogue: " + ", ".join(duplicates))

    # 3. Offered and refused are disjoint.
    overlap = sorted(set(shipped) & refusal_ids())
    if overlap:
        problems.append(
            "offered by QuestionCatalogue and refused by RefusalCatalogue: "
            + ", ".join(overlap)
            + "\n        One of those two screens is telling the person the "
              "opposite of the other.")

    # 4. Every corpus domain has a case.
    corpus_domains = {row["dom"] for row in generator.rows()}
    missing_domains = sorted(corpus_domains - declared_domains())
    if missing_domains:
        problems.append(
            "corpus domains with no case in Question.Domain: "
            + ", ".join(missing_domains))

    # 5 and 6. The capability claims.
    availability, witness = primitive_table()
    if len(availability) != 14 or len(witness) != 14:
        problems.append(
            f"parsed {len(availability)} availabilities and {len(witness)} "
            "witnesses from QuestionPrimitive.swift; expected 14 of each. The "
            "switches have been reshaped and this gate can no longer read them.")
    for primitive, state in sorted(availability.items()):
        cited = witness.get(primitive)
        if state == "absent":
            if cited is not None:
                problems.append(
                    f"{primitive} is absent but names {cited} as its witness")
            continue
        if cited is None:
            problems.append(
                f"{primitive} claims to be {state} but names no type that "
                "implements it")
        elif not declaration_exists(cited):
            problems.append(
                f"{primitive} claims to be {state} on the strength of "
                f"{cited}, which is not declared anywhere under {SOURCE_ROOT}")

    # 7. Every offered question names a subject, and the table has no strays.
    #
    # The axis that was missing. A primitive is only available for some
    # anatomy: landmark geometry finds faces, so it cannot answer a question
    # about a shoulder however present the primitive is. Checked in both
    # directions, like the refusal list.
    selected = {row["id"] for row in generator.rows() if generator.mvp(row)}
    unsited = sorted(selected - set(generator.SITE))
    if unsited:
        problems.append(
            "passes the MVP filter with no entry in generate_questions.SITE: "
            + ", ".join(unsited))
    strays = sorted(set(generator.SITE) - selected)
    if strays:
        problems.append(
            "named in generate_questions.SITE but no longer passes the filter: "
            + ", ".join(strays))

    # 8. Every site Axis claims to see names a type that can see it.
    site_availability, site_witness = site_table()
    declared = set(re.findall(r'^\s*case (\w+)$', SITES.read_text(), re.MULTILINE))
    used = set(generator.SITE.values())
    unknown = sorted(used - declared)
    if unknown:
        problems.append(
            "generate_questions.SITE uses sites QuestionSite does not declare: "
            + ", ".join(unknown))

    for site, state in sorted(site_availability.items()):
        cited = site_witness.get(site)
        if state == "absent":
            if cited is not None:
                problems.append(f"site {site} is absent but names {cited}")
            continue
        if cited is None:
            problems.append(
                f"site {site} claims to be {state} but names no type that can see it")
        elif not declaration_exists(cited):
            problems.append(
                f"site {site} claims to be {state} on the strength of {cited}, "
                f"which is not declared anywhere under {SOURCE_ROOT}")

    for problem in problems:
        print(f"  FAIL  {problem}")
    if problems:
        print(f"\n{len(problems)} disagreement(s) between the catalogue and the corpus.")
        return 1

    ready = sum(1 for state in availability.values() if state == "present")
    visible = sum(1 for state in site_availability.values() if state == "present")
    print(f"OK — all {len(shipped)} offered questions come from the corpus's MVP "
          f"set, each names a subject, none of them are also refused, and every "
          f"capability claimed by the {ready} present primitives and "
          f"{visible} visible sites names a type that exists.")
    print("Not covered: whether a primitive's implementation does what the "
          "primitive says — only that it is there, and that no question claims "
          "more than the primitives under it.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
