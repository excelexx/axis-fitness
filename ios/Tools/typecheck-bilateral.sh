#!/usr/bin/env bash
#
# Compile the contralateral-comparison module.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
SOURCES=(Axis/Bilateral/*.swift Axis/Questions/*.swift Axis/Repeatability/*.swift Axis/Measurand/*.swift
         Axis/Stats/*.swift Axis/Quality/*.swift Axis/Vault/Json.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
echo "Compiling the Bilateral module…"
swiftc -c -O -wmo -module-name AxisBilateralCheck -o "$WORK/bilateral.o" "${SOURCES[@]}"
echo "OK — $(ls Axis/Bilateral/*.swift | wc -l | tr -d ' ') files."
