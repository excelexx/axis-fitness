#!/usr/bin/env bash
#
# Compile the Skin test suite without Xcode.
#
# An uncompilable test file is the most common way a suite silently stops
# covering anything, and a machine with only the Command Line Tools cannot
# compile one at all — XCTest ships with Xcode. So the framework is stubbed and
# everything else is built for real.
#
# What this proves: every call the tests make into the Skin API still exists and
# still has that shape. What it does not: that the assertions pass. `make test`
# on a machine with Xcode is still the real gate, and Tools/verify-skin.sh runs
# the behaviour checks that can be run here.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

SOURCES=()
for file in Axis/Skin/*.swift; do
  # UIKit and AccountStore are not available against the macOS SDK, and the
  # whole point of the split is that everything else is.
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
# QualityFixtures alongside the Skin tests: SkinPoseTests asserts what the
# framing gate does with a rolled or turned head, because that is where the
# roll double-conversion and the nose-derived yaw both surfaced. The coupling
# is real — SkinAnalysis builds a QualityFraming.Input on every frame.
for file in AxisTests/Skin*.swift AxisTests/QualityFixtures.swift; do
  # App-lifetime task ownership and UIKit image transfer are exercised by the
  # real iOS test target. This macOS arithmetic gate intentionally has neither
  # UIKit nor AccountStore and cannot model that boundary honestly.
  case "$file" in *"SkinAnalysisCoordinatorTests.swift"|*"SkincareNavigationTests.swift"|*"SkincarePresentationTests.swift") continue ;; esac
  out="$WORK/$(basename "$file")"
  # `@testable import Axis` goes: there is no Axis module here, the sources are
  # compiled alongside the tests as one module instead. Tools/XCTestShim.swift
  # stands in for XCTest, but Foundation must remain visible in each processed
  # test file because XCTest normally re-exports `Date`, `Data`, and friends.
  sed -e 's/^@testable import Axis$//' -e 's/^import XCTest$/import Foundation/' "$file" > "$out"
  SOURCES+=("$out")
done
# SkinAnalysis attaches a QualityReport to every reading. NoiseStore is left
# out for the same reason SkinStore is above: it reads the vault, and
# AccountStore is not available against the macOS SDK.
SOURCES+=(Axis/Quality/*.swift Axis/Stats/*.swift)
for file in Axis/Repeatability/*.swift; do
  case "$file" in *"NoiseStore.swift") continue ;; esac
  SOURCES+=("$file")
done
SOURCES+=(Tools/XCTestShim.swift)

echo "Compiling ${#SOURCES[@]} files (Skin sources + tests)…"
swiftc -c -wmo -module-name AxisSkinTestCheck -o "$WORK/tests.o" "${SOURCES[@]}"
echo "OK — the tests compile against the Skin API."
echo "Running them needs Xcode: make test."
