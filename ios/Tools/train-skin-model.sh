#!/usr/bin/env bash
#
# Regenerates Axis/Skin/SkinWeights.swift.
#
# The model and its corpus are plain Swift with no platform dependency, so this
# compiles and runs them directly against the macOS SDK — no Xcode, no
# simulator, no app target. Deterministic: same flags, same weights.
set -euo pipefail

cd "$(dirname "$0")/.."

OUT=Axis/Skin/SkinWeights.swift
BIN=$(mktemp -d)/train-skin

echo "Building the trainer…" >&2
swiftc -O -o "$BIN" \
  Tools/TrainSkinModel.swift \
  Axis/Skin/SkinFeatures.swift \
  Axis/Skin/SkinModel.swift \
  Axis/Skin/SkinCorpus.swift \
  Axis/Skin/SkinTraining.swift \
  Axis/Skin/SkinColor.swift \
  Axis/Skin/SkinRaster.swift \
  Axis/Skin/SkinMorphology.swift

"$BIN" "$@" > "$OUT.tmp"
mv "$OUT.tmp" "$OUT"
echo "Wrote $OUT" >&2
