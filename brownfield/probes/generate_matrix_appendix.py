#!/usr/bin/env python3
"""Emit the CAPABILITY_MATRIX appendix for rows added on a given date.

WHY THIS EXISTS

`CAPABILITY_MATRIX.md` opened by calling `SOURCE_CATALOG.json` a companion file
holding the "same rows". It did not. The matrix was generated once on
2026-08-28 with 399 curated rows across eighteen sections and seven different
column schemas, and every row added to the catalogue afterwards -- 452 of them
by the end of 2026-08-31 -- went into the JSON only. Two documents that are
supposed to agree, one of them maintained by hand, is the drift this workspace
has already been bitten by twice.

The eighteen curated sections are prose with judgement in them and are not
regenerable. This appendix is the part that can be mechanical, so it is: the
block between the BEGIN/END markers in the matrix is written by this script and
must never be edited by hand. `check-matrix-appendix.sh` regenerates it and
diffs, so a row added to the catalogue and not reflected in the matrix is a
failing check rather than a silent divergence.

    python3 generate_matrix_appendix.py [--stamp 2026-08-31]
"""
import argparse
import json
import pathlib
import re

BEGIN = "<!-- BEGIN GENERATED APPENDIX — do not edit by hand; see probes/generate_matrix_appendix.py -->"
END = "<!-- END GENERATED APPENDIX -->"

# Long enough to say what the thing is for, short enough that 450 rows stay
# readable. The full note is in the JSON; this column is a pointer, not a copy.
NOTE_CHARS = 180


def first_sentence(text, limit=NOTE_CHARS):
    if not text:
        return ""
    text = " ".join(text.split())
    cut = text[:limit]
    if len(text) > limit:
        cut = cut.rsplit(" ", 1)[0] + "…"
    return cut.replace("|", "\\|")


def cell(value):
    if value is None or value == "":
        return "—"
    return str(value).replace("|", "\\|")


def render(rows, stamp):
    by_capability = {}
    for row in rows:
        by_capability.setdefault(row["capability"], []).append(row)

    out = [
        BEGIN,
        "",
        f"## 19. Rows added {stamp} (generated)",
        "",
        f"{len(rows)} rows, every one resolved first-hand against a live API on {stamp} — "
        "repositories through the GitHub REST API, literature through PubMed E-utilities, "
        "Crossref or arXiv. Re-check them with `probes/verify-sources-2026-08-31.sh --papers`.",
        "",
        "**These rows carry no performance numbers.** Repository rows say `NOT MEASURED` and "
        "literature rows say the full text was not read. That is the honest state of them, and "
        "it is recorded per row rather than left for a reader to assume otherwise.",
        "",
        "This section is generated from `SOURCE_CATALOG.json`. Edit the JSON, then re-run "
        "`probes/check-matrix-appendix.sh --write`. Hand edits here are overwritten.",
        "",
    ]
    for capability in sorted(by_capability):
        entries = sorted(by_capability[capability], key=lambda r: r["name"].lower())
        out.append(f"### 19.{capability} ({len(entries)} rows)")
        out.append("")
        out.append("| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |")
        out.append("| --- | --- | --- | --- | --- | --- | --- | --- |")
        for r in entries:
            maintained = r.get("maintained") or {}
            if maintained.get("archived"):
                health = "**archived**"
            elif maintained.get("active") is True:
                health = "active"
            elif maintained.get("active") is False:
                health = "stale"
            else:
                health = cell(maintained.get("last_release"))
            url = (r.get("urls") or ["#"])[0]
            out.append(
                f"| [{cell(r['name'])}]({url}) | {cell(r['kind'])} | {cell(r.get('role'))} "
                f"| {cell((r.get('licenses') or {}).get('code'))} | {cell(r.get('license_verdict'))} "
                f"| {health} | **{cell(r.get('verdict'))}** | {first_sentence(r.get('notes'))} |"
            )
        out.append("")
    out.append(END)
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--stamp", default="2026-08-31")
    ap.add_argument("--catalog", default=None)
    args = ap.parse_args()

    here = pathlib.Path(__file__).resolve().parent
    catalog = pathlib.Path(args.catalog) if args.catalog else here.parent / "reports" / "SOURCE_CATALOG.json"
    rows = [
        r for r in json.load(open(catalog))
        if any(c.get("accessed") == args.stamp for c in r.get("claims", []))
    ]
    print(render(rows, args.stamp))


if __name__ == "__main__":
    main()
