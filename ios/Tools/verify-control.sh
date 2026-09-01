#!/usr/bin/env bash
#
# Runs the negative-control and enrolment-noise-floor checks.
# See Tools/VerifyControl.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-control
SOURCES=(
  Tools/VerifyControl.swift
  Axis/Control/*.swift Axis/Repeatability/*.swift Axis/Bilateral/*.swift
  Axis/Questions/*.swift Axis/Measurand/*.swift Axis/Stats/*.swift
  Axis/Quality/*.swift Axis/Vault/Json.swift
)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
