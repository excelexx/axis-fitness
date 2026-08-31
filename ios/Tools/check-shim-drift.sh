#!/usr/bin/env bash
#
# Compare the stand-in types in Tools/*Shim.swift against the real declarations.
#
# WHY THIS EXISTS
#
# The no-Xcode harnesses compile the real vault and analysis code against
# cut-down stand-ins for the types that drag in UIKit and ARKit. That trade is
# what makes them possible. It also means a stand-in is a second, unversioned
# copy of a type declaration -- and a copy that nothing compares to its original
# drifts.
#
# It had already drifted, twice, in the same direction:
#
#   FaceTarget.name  had been renamed to  label
#   FaceCheckIn      had gained required  seq  and  at
#
# `check-tests.sh` compiles the XCTest suites against these stand-ins, so
# VaultArchiveTests -- written against the old shape -- compiled clean and
# `make tests` printed OK. `make test` could not build the target at all, and
# because AxisTests is one compilation unit, that took down all 849 tests, not
# just the file with the mistake. Seven green gates, and no test in the repo had
# run.
#
# WHAT IT CHECKS, AND WHY THE RULE IS ASYMMETRIC
#
# Only one direction of mismatch is dangerous:
#
#   * A field in the shim that the real type does not have lets a call compile
#     here that the real type rejects. FALSE PASS. Fatal.
#   * A REQUIRED real field missing from the shim lets a call omit it here that
#     the real type demands. FALSE PASS. Fatal.
#   * An optional-or-defaulted real field missing from the shim can only make a
#     call fail here that the real type accepts. False alarm -- loud, safe, and
#     deliberately allowed, because that is what makes a cut-down shim possible
#     at all.
#
# Order is checked too: Swift's memberwise initialiser takes arguments in
# declaration order, so a shim with the right names in the wrong order accepts
# call sites the real type rejects.
#
# A type opts in by carrying `/// Mirrors <path>` immediately above it. A shim
# type with no such marker is not checked and is not meant to be -- see
# BodyExportPackageService, which stands in for an enum of static functions.
set -euo pipefail
cd "$(dirname "$0")/.."
exec python3 Tools/shim_drift.py "$@"
