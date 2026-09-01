#!/usr/bin/env bash
#
# Compile the Quality, Stats, Repeatability and Vault test suites without Xcode.
#
# Companion to check-skin-tests.sh and the same rationale: an uncompilable test
# file is the most common way a suite silently stops covering anything, and
# XCTest ships with Xcode, so the framework is stubbed and everything else is
# built for real.
#
# What this proves: every call these tests make into those APIs still exists and
# still has that shape. What it does not: that the assertions pass. `make test`
# on a machine with Xcode is the real gate; the verify-*.sh harnesses run the
# behaviour checks that can be run here.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

SOURCES=(
  Axis/Judge/VisualJudge.swift
  Axis/Vault/Json.swift
  Axis/Vault/AccountStore.swift
  Axis/Vault/VaultArchive.swift
  Axis/Vault/VaultSnapshot.swift
  Tools/VaultShim.swift
  Tools/XCTestShim.swift
)
SOURCES+=(Axis/Quality/*.swift Axis/Stats/*.swift Axis/Repeatability/*.swift)
SOURCES+=(Axis/Measurand/*.swift Axis/Questions/*.swift Axis/Bilateral/*.swift Axis/Control/*.swift)
SOURCES+=(Axis/Record/*.swift)
SOURCES+=(Axis/Presentation/*.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done

for file in AxisTests/QualityGateTests.swift \
            AxisTests/StatisticsTests.swift \
            AxisTests/RepeatabilityTests.swift \
            AxisTests/VaultArchiveTests.swift \
            AxisTests/MeasurandSchemaTests.swift \
            AxisTests/QuestionCorpusTests.swift \
            AxisTests/BilateralTests.swift \
            AxisTests/PresentationTests.swift \
            AxisTests/NegativeControlTests.swift \
            AxisTests/ChangepointTests.swift \
            AxisTests/MeasurementStoreTests.swift \
            AxisTests/QualityFixtures.swift; do
  [ -f "$file" ] || continue
  out="$WORK/$(basename "$file")"
  sed -e 's/^@testable import Axis$//' -e 's/^import XCTest$//' "$file" > "$out"
  SOURCES+=("$out")
done

echo "Compiling ${#SOURCES[@]} files (sources + the new test suites)…"
swiftc -c -wmo -module-name AxisTestCheck -o "$WORK/tests.o" "${SOURCES[@]}"
echo "OK — the tests compile against the API as the shims describe it."
# Said precisely, because the imprecise version of this line was believed. The
# suites are compiled against Tools/*Shim.swift, not the real Face and Body
# types, so this cannot prove they build in Xcode -- and for a while they did
# not, while this printed OK. `make shims` compares the shims to the real
# declarations; `make test` is still the only thing that builds the real target.
echo "Compiled against the shims, not the real types: make shims, then make test."
