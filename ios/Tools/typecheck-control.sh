#!/usr/bin/env bash
#
# Compile the negative-control module.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
SOURCES=(Axis/Control/*.swift Axis/Repeatability/*.swift Axis/Bilateral/*.swift
         Axis/Questions/*.swift Axis/Measurand/*.swift Axis/Stats/*.swift
         Axis/Quality/*.swift Axis/Vault/Json.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
echo "Compiling the Control module…"
swiftc -c -O -wmo -module-name AxisControlCheck -o "$WORK/control.o" "${SOURCES[@]}"
echo "OK — $(ls Axis/Control/*.swift | wc -l | tr -d ' ') files."
