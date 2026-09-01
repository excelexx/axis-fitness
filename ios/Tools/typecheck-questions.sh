#!/usr/bin/env bash
#
# Compile the question corpus, compiler and refusal list.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
echo "Compiling the Questions module…"
swiftc -c -O -wmo -module-name AxisQuestionsCheck -o "$WORK/questions.o" \
  Axis/Questions/*.swift Axis/Measurand/*.swift Axis/Stats/*.swift \
  Axis/Quality/*.swift Axis/Vault/Json.swift Axis/Bilateral/*.swift Axis/Repeatability/*.swift \
  $(ls Axis/Skin/*.swift | grep -v "+Image" | grep -v SkinStore | grep -v SkinAnalysisCoordinator)
echo "OK — $(ls Axis/Questions/*.swift | wc -l | tr -d ' ') files, $(grep -c 'Question(' Axis/Questions/QuestionCorpus.swift) corpus rows."
