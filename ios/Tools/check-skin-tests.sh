#!/usr/bin/env bash
#
# Compile the Skin test suite without Xcode, when that is possible.
#
# XCTest ships with Xcode rather than with the Command Line Tools, so on a
# machine with only the tools this cannot run at all and says so instead of
# failing misleadingly. `make test` is the real gate either way.
#
# Where XCTest is present, `@testable import Axis` is stripped — there is no
# Axis module here, the sources are compiled alongside the tests as one module.
# Everything else about the files is what Xcode will build.
set -euo pipefail

cd "$(dirname "$0")/.."

if ! xcrun --sdk macosx --find xctest >/dev/null 2>&1; then
  echo "XCTest is not available (Command Line Tools only, no Xcode)."
  echo "Skipping. Run Tools/verify-skin.sh for executed behaviour checks,"
  echo "and 'make test' on a machine with Xcode for the suite itself."
  exit 0
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

SOURCES=()
for file in Axis/Skin/*.swift; do
  [[ "$file" == *"+Image.swift" ]] && continue
  SOURCES+=("$file")
done
for file in AxisTests/Skin*.swift; do
  out="$WORK/$(basename "$file")"
  sed 's/^@testable import Axis$//' "$file" > "$out"
  SOURCES+=("$out")
done

echo "Compiling ${#SOURCES[@]} files (Skin sources + tests)…"
swiftc -c -wmo -module-name AxisSkinTestCheck -o "$WORK/tests.o" "${SOURCES[@]}"
echo "OK — the tests compile. Running them needs Xcode: make test."
