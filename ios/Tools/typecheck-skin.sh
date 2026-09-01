#!/usr/bin/env bash
#
# Compile the platform-independent half of the Skin subsystem.
#
# `make verify` needs Xcode. This does not: everything below the image decoder
# and the Vision call is pure arithmetic on a byte buffer, so it compiles
# against the macOS SDK that ships with the Command Line Tools. It catches every
# type and syntax error in the bulk of the subsystem on a machine that cannot
# build the app at all.
#
# What it does NOT cover, and what `make verify` is still required for:
#   - SkinRaster+Image.swift  (UIKit)
#   - SkinStore.swift         (UIKit, AccountStore)
#   - FaceSkinDashboard.swift (SwiftUI, Charts, protected Face photos)
#   - the tests, which run against the simulator
set -euo pipefail

cd "$(dirname "$0")/.."

PURE=(
  Axis/Skin/SkinRaster.swift
  Axis/Skin/SkinColor.swift
  Axis/Skin/SkinMorphology.swift
  Axis/Skin/SkinGeometry.swift
  Axis/Skin/SkinRegions.swift
  Axis/Skin/SkinTexture.swift
  Axis/Skin/SkinFeatures.swift
  Axis/Skin/SkinFeatureExtractor.swift
  Axis/Skin/SkinModel.swift
  Axis/Skin/SkinWeights.swift
  Axis/Skin/SkinCorpus.swift
  Axis/Skin/SkinTraining.swift
  Axis/Skin/SkinSigns.swift
  Axis/Skin/SkinPersonalisation.swift
  Axis/Skin/SkinTypeResult.swift
  Axis/Skin/SkinIngredients.swift
  Axis/Skin/SkinRoutine.swift
  Axis/Skin/SkinSafety.swift
  Axis/Skin/SkinAnalysis.swift
  Axis/Skin/SkinQualityBridge.swift
)

# Deduplicated: swiftc rejects the same filename twice, and the list is edited
# by hand as files land.
# Axis/Skin/SkinAnalysis.swift now attaches a QualityReport to every reading,
# so the capture-quality gate is part of this module's compile unit.
PURE+=(Axis/Quality/*.swift)

EXISTING=()
for file in $(printf '%s\n' "${PURE[@]}" | awk '!seen[$0]++'); do
  [ -f "$file" ] && EXISTING+=("$file")
done

echo "Compiling ${#EXISTING[@]} platform-independent Skin files…"
# A real compile, not `-typecheck`. Definite initialisation — using a property
# before every stored one is assigned — is a SIL diagnostic, so `-typecheck`
# reports a clean bill of health on code that will not build.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
swiftc -c -O -wmo -module-name AxisSkinCheck -o "$WORK/skin.o" "${EXISTING[@]}"
echo "OK — note this does not cover UIKit, Vision, SwiftUI or the tests."
