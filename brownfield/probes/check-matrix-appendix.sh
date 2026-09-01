#!/usr/bin/env bash
#
# Assert CAPABILITY_MATRIX.md's generated appendix matches SOURCE_CATALOG.json.
#
# WHY THIS EXISTS
#
# CAPABILITY_MATRIX.md described SOURCE_CATALOG.json as a companion holding the
# "same rows". It did not, and had not since 2026-08-28: the matrix was written
# once and 452 rows were added to the JSON afterwards without it. Two lists that
# are supposed to agree, one maintained by hand, do not stay agreeing -- this
# workspace has been bitten by that twice already, and the dangerous direction is
# always the silent one.
#
# The matrix's eighteen curated sections contain judgement and cannot be
# regenerated. The appendix can be, so it is generated, and this checks it.
#
#   ./check-matrix-appendix.sh          # fail if the appendix has drifted
#   ./check-matrix-appendix.sh --write  # regenerate it in place
#
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MATRIX="$HERE/../reports/CAPABILITY_MATRIX.md"
STAMP="${STAMP:-2026-08-31}"
WRITE=0
[ "${1:-}" = "--write" ] && WRITE=1

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

python3 "$HERE/generate_matrix_appendix.py" --stamp "$STAMP" > "$WORK/appendix.md"

python3 - "$MATRIX" "$WORK/appendix.md" "$WRITE" <<'PY'
import sys, pathlib

matrix_path, appendix_path, write = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3] == "1"
BEGIN = "<!-- BEGIN GENERATED APPENDIX"
END = "<!-- END GENERATED APPENDIX -->"

matrix = matrix_path.read_text()
wanted = appendix_path.read_text().rstrip("\n")

start = matrix.find(BEGIN)
if start == -1:
    if not write:
        print("FAIL  CAPABILITY_MATRIX.md has no generated appendix at all.")
        print("      Run ./check-matrix-appendix.sh --write")
        sys.exit(1)
    matrix_path.write_text(matrix.rstrip("\n") + "\n\n" + wanted + "\n")
    print("OK — appendix written for the first time.")
    sys.exit(0)

end = matrix.find(END, start)
if end == -1:
    print("FAIL  the appendix has a BEGIN marker and no END marker.")
    sys.exit(1)
end += len(END)
current = matrix[start:end]

if current == wanted:
    print(f"OK — the generated appendix matches SOURCE_CATALOG.json ({wanted.count(chr(10) + '| [')} rows).")
    sys.exit(0)

if write:
    matrix_path.write_text(matrix[:start] + wanted + matrix[end:])
    print("OK — appendix regenerated.")
    sys.exit(0)

print("FAIL  the generated appendix no longer matches SOURCE_CATALOG.json.")
print("      A row was added to the catalogue, or the appendix was edited by hand.")
print("      Run ./check-matrix-appendix.sh --write")
sys.exit(1)
PY
