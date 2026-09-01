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
  Axis/Quality/*.swift Axis/Vault/Json.swift Axis/Bilateral/*.swift Axis/Repeatability/*.swift \
  $(ls Axis/Skin/*.swift | grep -v "+Image" | grep -v SkinStore | grep -v SkinAnalysisCoordinator)
"$BIN"
