#!/usr/bin/env bash
#
# Runs the capture-quality behaviour checks. See Tools/VerifyQuality.swift.
set -euo pipefail

cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/verify-quality
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# @testable import Axis goes for the same reason verify-skin.sh strips it:
# there is no Axis module here, the sources compile alongside the fixtures as
# one module instead.
sed -e 's/^@testable import Axis$//' AxisTests/QualityFixtures.swift > "$WORK/QualityFixtures.swift"

swiftc -O -o "$BIN" \
  Tools/VerifyQuality.swift \
  "$WORK/QualityFixtures.swift" \
  Axis/Skin/SkinRaster.swift \
  Axis/Skin/SkinColor.swift \
  Axis/Quality/*.swift

"$BIN"
