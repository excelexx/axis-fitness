#!/usr/bin/env bash
#
# Runs Axis/Questions, without Xcode. See Tools/VerifyQuestions.swift.
#
# `check-questions.sh` proves the catalogue matches the corpus by reading
# source. It never executes any of it, and the part worth getting wrong is the
# derivation: answerability reducing over the primitives, the roadmap ordering,
# and the decision about which corpus phrasings are questions. That is all
# Foundation-only arithmetic and switches, so it runs here.
set -euo pipefail

cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/verify-questions
swiftc -O -o "$BIN" Tools/VerifyQuestions.swift Axis/Questions/*.swift
"$BIN"
