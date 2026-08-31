#!/usr/bin/env bash
#
# Runs the question-corpus, compiler and refusal checks. See
# Tools/VerifyQuestions.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-questions
swiftc -O -o "$BIN" \
  Tools/VerifyQuestions.swift \
  Axis/Questions/*.swift Axis/Measurand/*.swift Axis/Stats/*.swift \
  Axis/Quality/*.swift Axis/Vault/Json.swift \
  Axis/Skin/SkinRaster.swift Axis/Skin/SkinColor.swift
"$BIN"
