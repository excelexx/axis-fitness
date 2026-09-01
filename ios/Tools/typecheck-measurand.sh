#!/usr/bin/env bash
#
# Compile the measurand schema against the macOS SDK.
#
# Axis/Measurand/ imports Foundation and CryptoKit only, by design: a schema
# that needed a UI framework to compile would be a schema the tests could not
# reach.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
echo "Compiling the Measurand module…"
swiftc -c -O -wmo -module-name AxisMeasurandCheck -o "$WORK/measurand.o" \
  Axis/Measurand/*.swift Axis/Stats/*.swift Axis/Quality/*.swift \
  Axis/Control/*.swift Axis/Repeatability/*.swift Axis/Bilateral/*.swift \
  Axis/Questions/*.swift Axis/Vault/Json.swift \
  $(ls Axis/Skin/*.swift | grep -v "+Image" | grep -v SkinStore | grep -v SkinAnalysisCoordinator)
echo "OK — $(ls Axis/Measurand/*.swift | wc -l | tr -d ' ') files."
