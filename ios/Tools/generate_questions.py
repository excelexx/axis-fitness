"""Emit QuestionCatalogue.generated.swift from the question corpus.

WHY THIS IS GENERATED AND THE REFUSAL LIST IS NOT

`RefusalCatalogue` is twenty-six entries of hand-written copy: a reason and a
redirect per question, where the wording is the product. Hand-maintaining it and
gating the ids against the corpus is the right trade at that size.

Eighty-four is past where that trade holds. `brownfield/STATE.md` says so
directly -- "the same trick used for the refusals -- generate from
`question_corpus.py`, gate the result against it -- is available and is the
obvious next move" -- and the reason is that eighty-four hand-transcribed rows
of eleven corpus fields each is roughly nine hundred opportunities to mistype a
classification that nothing downstream would question.

So the structural fields are transcribed mechanically and verified by
regeneration: `Tools/question_drift.py` runs this generator and fails if the
output differs from the file in the tree by one byte. The prose that a person
must write -- what each primitive means, what each evidence class permits -- is
attached to the primitive and the enum case, where there are fourteen and two of
them rather than eighty-four.

Run through `make questions`, which regenerates and diffs. To accept a corpus
change: `python3 ios/Tools/generate_questions.py --write`.
"""

import argparse
import contextlib
import io
import sys
from pathlib import Path

CORPUS = Path("brownfield/expansion/question_corpus.py")
OUTPUT = Path("ios/Axis/Questions/QuestionCatalogue.generated.swift")

# The MVP predicate, transcribed from the corpus itself. Kept as a literal copy
# rather than imported because the corpus defines it inside its output section,
# below the rows, and executing that section writes files and prints a report.
# `question_drift.py` asserts this transcription still matches the corpus text.
MVP_PREDICATE_SOURCE = (
    'mvp = lambda d: (d["snr"] in ("D","M") and d["scale"] in ("SF","SN") and d["dim"]=="2D"\n'
    '                 and d["cap"]<=2 and d["reach"] in ("S","M") and d["metric"] in ("E","O","C")\n'
    '                 and d["reg"]<2)'
)


def mvp(row):
    return (row["snr"] in ("D", "M")
            and row["scale"] in ("SF", "SN")
            and row["dim"] == "2D"
            and row["cap"] <= 2
            and row["reach"] in ("S", "M")
            and row["metric"] in ("E", "O", "C")
            and row["reg"] < 2)



# Which part of a person each question is about.
#
# WHY THIS IS A TABLE AND NOT A DERIVATION
#
# The corpus's `target` column is free text written for a human reader --
# "scleral vessel redness", "trichion position", "whole physique". Matching
# keywords against it would be a guess dressed as a derivation, and the cost of
# guessing wrong is precisely the overclaim `QuestionSite` exists to stop: the
# catalogue previously reported "can I lift my arm higher than last week" as
# answerable today, on the strength of a landmark primitive whose witness finds
# faces.
#
# So one token per question, assigned by reading the target, and gated in both
# directions -- `question_drift.py` fails if a row that passes the MVP filter
# has no entry here, or if an entry names a row that no longer passes.
SITE = {
    # Facial geometry: among the landmarks Vision actually reports.
    "A02": "facialLandmark",   # mandibular contour -- Vision's jaw contour
    "A09": "facialLandmark",   # intercanthal axis angle
    "A13": "facialLandmark",   # vermilion height -- the outer lip polygon
    "W03": "facialLandmark",   # facial width ratio
    "Y01": "facialLandmark",   # bilateral landmarks
    "Y06": "facialLandmark",   # palpebral fissure -- the eye outline
    "O04": "facialLandmark",   # facial width / eyelid fullness
    "X02": "facialLandmark",   # nasal tip rotation angle
    "X07": "facialLandmark",   # eyelid crease height
    "T02": "facialLandmark",   # facial shape ratios
    "T07": "facialLandmark",   # gonial width
    "E04": "facialLandmark",   # smile arc -- the outer lip polygon

    # Facial skin: inside the named regions.
    "S01": "facialSkin", "S02": "facialSkin", "S04": "facialSkin",
    "S06": "facialSkin", "S08": "facialSkin", "S10": "facialSkin",
    "S11": "facialSkin", "S17": "facialSkin", "G04": "facialSkin",
    "N04": "facialSkin", "L02": "facialSkin", "S14": "facialSkin",

    # Skin, site unstated by the corpus. Works if it is on the face.
    "S12": "unspecifiedSkin",  # eczema plaque
    "S15": "unspecifiedSkin",  # tattoo ink density
    "X11": "unspecifiedSkin",  # bruise area / colour
    "I06": "unspecifiedSkin",  # ecchymosis
    "M02": "unspecifiedSkin",  # desquamation

    # Outlines outside the facial landmark set.
    "A08": "bodySilhouette",   # submental -- below where the contour ends
    "F01": "bodySilhouette", "F02": "bodySilhouette", "F10": "bodySilhouette",
    "F12": "bodySilhouette", "F14": "bodySilhouette", "W02": "bodySilhouette",
    "W04": "bodySilhouette", "W05": "bodySilhouette", "W06": "bodySilhouette",
    "G05": "bodySilhouette",   # cervicomental angle
    "Y02": "bodySilhouette", "Y03": "bodySilhouette",
    "X05": "bodySilhouette", "X06": "bodySilhouette",
    "I03": "bodySilhouette",   # shoulder ROM
    "T01": "bodySilhouette", "T06": "bodySilhouette",
    "R07": "bodySilhouette", "Z06": "bodySilhouette",

    # A patch the person points at.
    "Z01": "pointedROI", "Z04": "pointedROI", "Z05": "pointedROI",

    # Surfaces cut out of the skin mask as occluders.
    "Y05": "facialFeatureSurface",  # nostril opening
    "N03": "facialFeatureSurface",  # sclera
    "D03": "facialFeatureSurface",  # lip vermilion surface

    # The hairline, which Vision does not report.
    "H01": "hairline", "H04": "hairline", "T03": "hairline", "M01": "hairline",

    # Hair itself.
    "H06": "hair", "H07": "hair", "H08": "hair", "H09": "hair", "T04": "hair",

    "E01": "teeth", "E02": "teeth", "E05": "teeth",

    # Skin somewhere other than the face.
    "S18": "bodySkin",   # striae erythema
    "R03": "bodySkin", "R04": "bodySkin",
    "L05": "bodySkin",   # localised erythema under a watch strap

    "F03": "limbGirth", "F13": "limbGirth", "O07": "limbGirth",
    "I01": "limbGirth", "I04": "limbGirth", "M07": "limbGirth",

    "O06": "extremity", "I05": "extremity", "R06": "extremity",

    "M08": "external",   # shed hairs on a shower floor

    "F07": "notAnObservable",  # lean mass
    "M05": "notAnObservable",  # causal attribution
    "M09": "notAnObservable",  # apparent age
}

DOMAIN = {
    "AES": "aesthetics", "FIT": "fitness", "WGT": "weight", "SKN": "skin",
    "HAIR": "hair", "AGE": "ageing", "SYM": "symmetry", "OED": "swelling",
    "PSX": "postSurgical", "INJ": "injury", "POS": "posture", "CHR": "chronic",
    "GAC": "genderAffirming", "PRG": "pregnancy", "PED": "paediatric",
    "SLP": "sleep", "HYD": "hydration", "ALG": "allergy", "DEN": "dental",
    "ARB": "pointed",
}
EVIDENCE = {"D": "detectable", "M": "marginal"}
METRIC = {"E": "validated", "O": "ordinal", "C": "constructed"}
SCALE = {"SF": "free", "SN": "selfNormalised"}
REACH = {"S": "selfCapture", "M": "mirror"}
REGULATORY = {0: "wellness", 1: "boundary"}


def rows():
    """Every corpus row, in corpus order.

    The corpus writes a markdown table and prints a report when executed. Only
    the rows are wanted here, so the output section is cut off before the file
    is compiled: running it would write into a scratch path belonging to
    whichever session last edited it.
    """
    text = CORPUS.read_text()
    marker = "# ---------------------------------------------------------------------- output"
    if marker not in text:
        raise SystemExit(f"FAIL  {CORPUS}: output marker moved; generator needs updating")
    head = text.split(marker)[0]
    namespace = {}
    with contextlib.redirect_stdout(io.StringIO()):
        exec(compile(head, str(CORPUS), "exec"), namespace)
    return namespace["Q"]


def swift_string(value):
    """A Swift string literal. Only the two characters that can break one."""
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def entry(row):
    if row["id"] not in SITE:
        raise SystemExit(
            f"FAIL  {row['id']} passes the MVP filter and has no entry in SITE. "
            f"Its target is {row['target']!r} — decide what part of a person "
            "that is before it can be offered.")
    primitives = ", ".join("." + p.lower() for p in row["prim"])
    return "\n".join([
        "        Question(",
        f'            id: "{row["id"]}",',
        f"            domain: .{DOMAIN[row['dom']]},",
        f"            question: {swift_string(row['text'])},",
        f"            target: {swift_string(row['target'])},",
        f"            evidence: .{EVIDENCE[row['snr']]},",
        f"            metricBasis: .{METRIC[row['metric']]},",
        f"            scaleBasis: .{SCALE[row['scale']]},",
        f"            reach: .{REACH[row['reach']]},",
        f"            regulatory: .{REGULATORY[row['reg']]},",
        f'            horizon: "{row["hor"]}",',
        f"            captureFriction: {row['cap']},",
        f"            appearanceRisk: {'true' if row['safe'] == 1 else 'false'},",
        f"            highRisk: {'true' if row['safe'] == 2 else 'false'},",
        f"            needsClarification: {'true' if row['clar'] == 1 else 'false'},",
        f"            primitives: [{primitives}],",
        f"            site: .{SITE[row['id']]},",
        f"            note: {swift_string(row['note'])}),",
    ])


HEADER = '''import Foundation

// Generated by ios/Tools/generate_questions.py from
// brownfield/expansion/question_corpus.py. Do not edit by hand: `make questions`
// regenerates this file and fails if the tree's copy differs by one byte.
//
// These are the {count} rows of the corpus that pass its own MVP predicate:
//
// {predicate}
//
// Read out: the effect is at least marginal against measurement error at the
// horizon asked about; the metric is scale-free or normalisable against
// something inside the body; one or two casual 2D frames suffice; the person
// can take them alone or with a mirror; some defensible metric exists; and
// answering it is not a medical-device claim.
//
// Every field below is transcribed, not decided. Nothing here says whether Axis
// can answer a question -- that is computed in `Question.answerability` from
// the primitives, and cannot be overridden from this file. See
// QuestionPrimitive.swift for why the two are kept apart.

extension QuestionCatalogue {{

    /// The {count} MVP-filter questions, in corpus order.
    static let generated: [Question] = [

'''


def render():
    selected = [row for row in rows() if mvp(row)]
    predicate = "\n// ".join(MVP_PREDICATE_SOURCE.splitlines())
    body = "\n\n".join(entry(row) for row in selected)
    return HEADER.format(count=len(selected), predicate=predicate) + body + "\n    ]\n}\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true",
                        help="write the file rather than printing it")
    args = parser.parse_args()

    if not CORPUS.exists():
        print(f"  FAIL  {CORPUS} does not exist")
        return 1

    rendered = render()
    if args.write:
        OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        OUTPUT.write_text(rendered)
        print(f"wrote {OUTPUT} ({len(rendered.splitlines())} lines)")
    else:
        sys.stdout.write(rendered)
    return 0


if __name__ == "__main__":
    sys.exit(main())
