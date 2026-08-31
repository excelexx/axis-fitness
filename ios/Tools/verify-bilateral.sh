#!/usr/bin/env bash
#
# Runs Axis/Bilateral, without Xcode. See Tools/VerifyBilateral.swift.
#
# The end-to-end tier reuses AxisTests/SkinFixtures.swift, the synthetic face
# the skin suite already tests against, because it is drawn perfectly
# symmetric -- which makes it the negative control this module needs more than
# any positive one. A bilateral comparison that finds an asymmetry in a face
# that has none is not a measurement, and the failure would look exactly like a
# feature working.
#
# Compiled the same way check-skin-tests.sh compiles that file: the `@testable
# import Axis` line is stripped and the sources are built alongside it as one
# module.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

sed -e 's/^@testable import Axis$//' AxisTests/SkinFixtures.swift > "$WORK/SkinFixtures.swift"

SOURCES=(Tools/VerifyBilateral.swift "$WORK/SkinFixtures.swift")
SOURCES+=(Axis/Bilateral/*.swift Axis/Quality/*.swift Axis/Stats/*.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift") continue ;;
  esac
  SOURCES+=("$file")
done

BIN="$WORK/verify-bilateral"
swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
