#!/usr/bin/env bash
#
# Runs the contralateral-comparison checks. See Tools/VerifyBilateral.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-bilateral
SOURCES=(
  Tools/VerifyBilateral.swift
  Axis/Bilateral/*.swift Axis/Questions/*.swift Axis/Repeatability/*.swift Axis/Measurand/*.swift
  Axis/Stats/*.swift Axis/Quality/*.swift Axis/Vault/Json.swift
)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift") continue ;;
  esac
  SOURCES+=("$file")
done
swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
