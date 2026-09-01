#!/usr/bin/env bash
#
# Compile the record layer.
#
# Axis/Record/ is the one module allowed to depend on every other measurement
# module, and nothing may depend on it. That is what keeps the dependency arrow
# pointing one way -- MeasurementStore started life in Axis/Measurand/ and did
# not compile there, which was the right answer arriving as a compile error.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
SOURCES=(Axis/Record/*.swift Axis/Presentation/*.swift Axis/Control/*.swift
         Axis/Repeatability/*.swift Axis/Bilateral/*.swift Axis/Questions/*.swift
         Axis/Measurand/*.swift Axis/Stats/*.swift Axis/Quality/*.swift
         Axis/Vault/Json.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
echo "Compiling the Record module…"
swiftc -c -O -wmo -module-name AxisRecordCheck -o "$WORK/record.o" "${SOURCES[@]}"
echo "OK — $(ls Axis/Record/*.swift | wc -l | tr -d ' ') files."
