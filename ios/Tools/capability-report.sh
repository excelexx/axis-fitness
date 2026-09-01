#!/usr/bin/env bash
#
# Prints the capability report. See Tools/CapabilityReportMain.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/report
SOURCES=(
  Tools/CapabilityReportMain.swift
  Axis/Questions/*.swift Axis/Measurand/*.swift Axis/Stats/*.swift
  Axis/Quality/*.swift Axis/Vault/Json.swift Axis/Bilateral/*.swift
  Axis/Repeatability/*.swift
)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
