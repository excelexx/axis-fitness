#!/usr/bin/env bash
#
# Runs the repeatability-surface behaviour checks. See
# Tools/VerifyRepeatability.swift.
#
# The negative controls are the point: QualityCalibration is driven with data
# where quality genuinely predicts measurement error and with data where it does
# not, and has to tell them apart in both directions. An instrument that can only
# agree with you is not an instrument.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-repeatability
swiftc -O -o "$BIN" \
  Tools/VerifyRepeatability.swift \
  Axis/Skin/SkinRaster.swift Axis/Skin/SkinColor.swift \
  Axis/Quality/*.swift Axis/Stats/*.swift \
  $(ls Axis/Repeatability/*.swift | grep -v NoiseStore.swift)
"$BIN"
