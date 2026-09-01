#!/usr/bin/env bash
#
# Runs the measurand-schema behaviour checks. See Tools/VerifyMeasurand.swift.
#
# STATE.md calls this schema "uncontested" and says it gates four capability
# areas, so a lot of code will be written against these types. The checks that
# matter are the refusals: the schema's purpose is to make certain wrong records
# unconstructable, and a type that accepts everything is not a schema.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-measurand
swiftc -O -o "$BIN" \
  Tools/VerifyMeasurand.swift \
  Axis/Measurand/*.swift Axis/Stats/*.swift Axis/Quality/*.swift \
  Axis/Control/*.swift Axis/Repeatability/*.swift Axis/Bilateral/*.swift \
  Axis/Questions/*.swift Axis/Vault/Json.swift \
  $(ls Axis/Skin/*.swift | grep -v "+Image" | grep -v SkinStore | grep -v SkinAnalysisCoordinator)
"$BIN"
