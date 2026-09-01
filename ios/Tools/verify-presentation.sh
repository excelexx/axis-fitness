#!/usr/bin/env bash
#
# Runs the difference-magnification and reference-distribution checks.
# See Tools/VerifyPresentation.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-presentation
SOURCES=(
  Tools/VerifyPresentation.swift
  Axis/Presentation/*.swift Axis/Control/*.swift Axis/Repeatability/*.swift
  Axis/Bilateral/*.swift Axis/Questions/*.swift Axis/Measurand/*.swift
  Axis/Stats/*.swift Axis/Quality/*.swift Axis/Vault/Json.swift
)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
