#!/usr/bin/env bash
#
# Runs the Skin behaviour checks. See Tools/VerifySkin.swift for what they are
# and why they exist alongside the XCTest suite.
set -euo pipefail

cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/verify-skin
SOURCES=()
for file in Axis/Skin/*.swift; do
  [[ "$file" == *"+Image.swift" ]] && continue
  SOURCES+=("$file")
done

swiftc -O -o "$BIN" Tools/VerifySkin.swift AxisTests/SkinFixtures.swift "${SOURCES[@]}"
"$BIN"
