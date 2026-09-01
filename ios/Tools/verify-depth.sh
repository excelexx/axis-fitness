#!/usr/bin/env bash
#
# Runs the Depth behaviour checks. See Tools/VerifyDepth.swift.
#
# The checks that matter here are the negative ones: an alignment routine that
# drives every residual to zero looks excellent and measures nothing, because
# the residual IS the measurement.
set -euo pipefail
cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/verify-depth
trap 'rm -rf "$(dirname "$BIN")"' EXIT

SOURCES=()
for file in Axis/Depth/*.swift; do
  case "$file" in
    *"ARFaceCaptureSession.swift"|*"ARFaceMeshBridge.swift") continue ;;
  esac
  SOURCES+=("$file")
done

swiftc -O -o "$BIN" Tools/VerifyDepth.swift "${SOURCES[@]}" Axis/Repeatability/PersonalNoise.swift Axis/Repeatability/NoiseHarvest.swift Axis/Repeatability/EnrolmentNoiseFloor.swift Axis/Measurand/Measurand.swift Axis/Measurand/TargetIdentity.swift Axis/Measurand/MeasurandUnit.swift Axis/Measurand/Stationarity.swift Axis/Stats/*.swift
"$BIN"
