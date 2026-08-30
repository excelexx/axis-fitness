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
    *"+Image.swift"|*"SkinStore.swift") continue ;;
  esac
  SOURCES+=("$file")
done

swiftc -O -o "$BIN" Tools/VerifySkin.swift AxisTests/SkinFixtures.swift "${SOURCES[@]}"
"$BIN"
