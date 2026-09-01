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
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done
# SkinFixture builds a real geometry from hand-supplied landmarks, which is the
# only way to exercise the region map without Vision.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
sed -e 's/^@testable import Axis$//' AxisTests/SkinFixtures.swift > "$WORK/SkinFixtures.swift"
SOURCES+=("$WORK/SkinFixtures.swift")

swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
