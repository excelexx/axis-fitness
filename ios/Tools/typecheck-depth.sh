#!/usr/bin/env bash
#
# Compile the Depth module without Xcode.
#
# Axis/Depth is deliberately split so that this is possible. ARKit does not
# compile outside Xcode and does not run in the simulator at all, so a module
# that reached for ARFaceAnchor directly could only ever be checked on a device
# by hand. Everything below the sensor is arithmetic on a point cloud, and
# `simd` ships with the Command Line Tools, so all of it compiles and runs here.
#
# What this does NOT cover, and what `make verify` is still required for:
#   - ARFaceCaptureSession.swift  (ARKit)
#   - the SwiftUI screens
#   - anything that needs a TrueDepth camera, which is every real capture
set -euo pipefail
cd "$(dirname "$0")/.."

SOURCES=()
for file in Axis/Depth/*.swift; do
  case "$file" in
    # ARKit. Compiled by the Xcode build, not here.
    *"ARFaceCaptureSession.swift"|*"ARFaceMeshBridge.swift") continue ;;
  esac
  SOURCES+=("$file")
done

# PersonalNoise and the harvest policy live in Repeatability, and DepthValidation
# has to name them to say what it cannot yet claim. NoiseStore is excluded for
# the same reason every other gate excludes it: it is vault glue, and this check
# does not compile AccountStore.
# Named one by one rather than globbed. DepthValidation cites exactly one type
# from Repeatability -- PersonalNoise.Estimate -- and globbing the directory
# pulls in QualityCalibration, which needs QualityReport, which needs the whole
# Quality and Skin raster chain. A fast gate stops being run.
SOURCES+=(Axis/Repeatability/PersonalNoise.swift Axis/Repeatability/NoiseHarvest.swift)
SOURCES+=(Axis/Repeatability/EnrolmentNoiseFloor.swift)
# The measurand schema, minus Observation.swift -- which needs QualityReport and
# with it the whole Quality and Skin raster chain. DepthEnrolment names a
# Measurand to file its noise floor under; it does not build Observations.
SOURCES+=(Axis/Measurand/Measurand.swift Axis/Measurand/TargetIdentity.swift)
SOURCES+=(Axis/Measurand/MeasurandUnit.swift Axis/Measurand/Stationarity.swift)
SOURCES+=(Axis/Stats/*.swift)

echo "Compiling ${#SOURCES[@]} files (Depth, plus the Repeatability it cites)…"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
# A real compile, not `-typecheck`: definite initialisation is a SIL
# diagnostic, so `-typecheck` passes code that will not build.
swiftc -c -O -wmo -module-name AxisDepthCheck -o "$WORK/depth.o" "${SOURCES[@]}"
echo "OK — $(ls Axis/Depth/*.swift | wc -l | tr -d ' ') files in the module; ARKit and SwiftUI not covered."
