#!/usr/bin/env bash
#
# Runs the Skin behaviour checks. See Tools/VerifySkin.swift for what they are
# and why they exist alongside the XCTest suite.
set -euo pipefail

cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/verify-skin
SOURCES=()
for file in Axis/Skin/*.swift; do
  # UIKit and AccountStore are not available against the macOS SDK, and the
  # whole point of the split is that everything else is.
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done

# SkinAnalysis attaches a QualityReport to every reading.
SOURCES+=(Axis/Quality/*.swift)

# `@testable import Axis` goes, for the same reason check-skin-tests.sh strips
# it: there is no Axis module here, the sources are compiled alongside the
# fixtures as one module instead.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
sed -e 's/^@testable import Axis$//' AxisTests/SkinFixtures.swift > "$WORK/SkinFixtures.swift"

swiftc -O -o "$BIN" Tools/VerifySkin.swift "$WORK/SkinFixtures.swift" "${SOURCES[@]}"
"$BIN"
