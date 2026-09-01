#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
SOURCES=(Axis/Presentation/*.swift Axis/Control/*.swift Axis/Repeatability/*.swift
         Axis/Bilateral/*.swift Axis/Questions/*.swift Axis/Measurand/*.swift
         Axis/Stats/*.swift Axis/Quality/*.swift Axis/Vault/Json.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
echo "Compiling the Presentation module…"
swiftc -c -O -wmo -module-name AxisPresentationCheck -o "$WORK/p.o" "${SOURCES[@]}"
echo "OK — $(ls Axis/Presentation/*.swift | wc -l | tr -d ' ') files."
