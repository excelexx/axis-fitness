#!/usr/bin/env bash
#
# Validates Axis/Stats against SciPy and against an independent transcription of
# the ICC and Bland-Altman formulas. See Tools/VerifyStats.swift.
#
# Why an oracle rather than hand-picked expectations: every statistic here is
# the kind that is easy to implement plausibly and wrongly. There are ten ICCs
# and they disagree; the Bland-Altman limit standard error has a term that is
# routinely dropped; the incomplete beta converges slowly on the wrong side of
# its symmetry and the error shows up only in the tail, which is the only part
# anyone uses.
#
# SciPy is catalogued ADOPT-reference-REJECT-runtime in
# brownfield/capabilities/skin/SKIN_ECOSYSTEM_2026.md: it can never ship in an
# iOS binary, and it is exactly the right thing to check against. This is that
# catalogue entry being used for what it is for.
set -euo pipefail

cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/verify-stats
swiftc -O -o "$BIN" Tools/VerifyStats.swift Axis/Stats/*.swift
"$BIN"
