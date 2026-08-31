"""Compare RefusalCatalogue against the `snr = "U"` rows of the question corpus.

See check-refusals.sh for why. Run through that script, which sets the working
directory to the repository root.
"""

import contextlib
import io
import re
import sys
from pathlib import Path

CORPUS = Path("brownfield/expansion/question_corpus.py")
CATALOGUE = Path("ios/Axis/Refusals/RefusalCatalogue.swift")


def corpus_rows():
    """The rows the research classifies as undetectable, keyed by id."""
    namespace = {}
    # The corpus prints a markdown table when executed; the rows are the point.
    with contextlib.redirect_stdout(io.StringIO()):
        exec(compile(CORPUS.read_text(), str(CORPUS), "exec"), namespace)
    return {row["id"]: row for row in namespace["Q"] if row["snr"] == "U"}


def catalogue_entries():
    """(id, flags) per entry, where flags are the booleans it sets to true.

    Parsed rather than reflected because this has to run without Xcode. Each
    entry starts at its `id:` line and ends at the next one, so a flag is
    attributed to the entry it appears inside.
    """
    text = CATALOGUE.read_text()
    starts = [(m.start(), m.group(1))
              for m in re.finditer(r'^\s*id:\s*"([A-Z]\d{2})"\s*,', text, re.MULTILINE)]
    entries = []
    for index, (offset, identifier) in enumerate(starts):
        end = starts[index + 1][0] if index + 1 < len(starts) else len(text)
        body = text[offset:end]
        entries.append((identifier, {
            "appearanceRisk": "appearanceRisk: true" in body,
            "medical": "medical: true" in body,
        }))
    return entries


def catalogue_ids():
    return [identifier for identifier, _ in catalogue_entries()]


def main():
    for path in (CORPUS, CATALOGUE):
        if not path.exists():
            print(f"  FAIL  {path} does not exist")
            return 1

    rows = corpus_rows()
    undetectable = {i: row["text"] for i, row in rows.items()}
    entries = catalogue_entries()
    shipped = [i for i, _ in entries]

    problems = []

    duplicates = sorted({i for i in shipped if shipped.count(i) > 1})
    if duplicates:
        problems.append("declared twice in the catalogue: " + ", ".join(duplicates))

    shipped_set = set(shipped)

    # The dangerous direction: undetectable in the research, not refused by the
    # app, so the app answers it and the answer is noise.
    unrefused = sorted(set(undetectable) - shipped_set)
    if unrefused:
        problems.append(
            "classified undetectable but NOT refused: "
            + ", ".join(f"{i} ({undetectable[i][:44]})" for i in unrefused))

    # The other direction: refused by the app, no longer undetectable in the
    # research, so the app declines something it could now answer.
    stale = sorted(shipped_set - set(undetectable))
    if stale:
        problems.append(
            "refused by the app but no longer `snr = \"U\"` in the corpus: "
            + ", ".join(stale))

    # The two annotations must be facts from the corpus, not opinions typed into
    # the catalogue. `appearanceRisk` constrains what a redirect is allowed to
    # offer and `medical` puts a badge on the screen, so an entry that drifts
    # from `safe = 2` / `reg = 2` changes the product's behaviour silently.
    for identifier, flags in entries:
        row = rows.get(identifier)
        if row is None:
            continue
        expected_risk = row["safe"] == 2
        if flags["appearanceRisk"] != expected_risk:
            problems.append(
                f"{identifier}: appearanceRisk is {str(flags['appearanceRisk']).lower()}, "
                f"corpus says safe={row['safe']}")
        expected_medical = row["reg"] == 2
        if flags["medical"] != expected_medical:
            problems.append(
                f"{identifier}: medical is {str(flags['medical']).lower()}, "
                f"corpus says reg={row['reg']}")

    for problem in problems:
        print(f"  FAIL  {problem}")
    if problems:
        print(f"\n{len(problems)} disagreement(s) between the catalogue and the corpus.")
        return 1

    print(f"OK — all {len(shipped)} refusals match the corpus's undetectable set.")
    print("Not covered: whether the wording of a refusal is right — only which "
          "questions are on the list, and their risk and medical flags.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
