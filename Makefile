# Axis — local verification.
#
# There is no CI. This is the whole gate, so run `make verify` before you push.

SIM  ?= iPhone 17 Pro
DEST  = platform=iOS Simulator,name=$(SIM)
# Keep disposable products outside cloud-backed workspaces. File-provider
# metadata inherited inside those folders makes codesign reject otherwise
# valid simulator app and test bundles.
DD    ?= /private/tmp/axis-derived-data

# Ad-hoc signed with no team. Configs/Signing.local.xcconfig is per-developer
# and gitignored, so a fresh clone has no team and would fail on a signing error
# unrelated to its code -- but disabling signing outright leaves the app with no
# entitlements at all, and the Keychain then refuses every write, which turns
# the JudgeCredentials tests red for a reason that has nothing to do with them.
# Ad-hoc gives a fresh clone both a build and a working Keychain.
XCB = xcodebuild -project ios/Axis.xcodeproj -scheme Axis \
        -destination '$(DEST)' -derivedDataPath $(DD) \
        DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- \
        CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=YES

.PHONY: gen build test verify app clean smoke experiments skin quality stats repeatability vault surfaces tests measurand questions bilateral control presentation record report train-skin landmarks photos corpus depth

# project.pbxproj is generated and gitignored, so a pull that brings in someone
# else's new source file leaves your project stale until this runs. Every other
# target depends on it for that reason.
gen:
	cd ios && xcodegen generate

build: gen
	$(XCB) build

test: gen
	$(XCB) test

# `reachable` is deliberately NOT in this list, and that is a debt, not a
# decision. Six screens had landed presented by nothing. Four are now wired --
# AskView and RoadmapView from the You tab, MeasurementDetailView from the
# measurement-trust screen, TrendView from the detail. Two remain, and both need
# a feature rather than a nav decision:
#
#   EnrolmentView        needs a capture session that collects three scans and
#                        persists the resulting estimates. The estimates are
#                        keyed by skin sign, and MeasurementStore.Record.noise
#                        is keyed by PlanRunner.noiseKey, so there is nowhere
#                        correct to put them yet -- see the test named
#                        testTheHarvestAndRecordNoiseKeySpacesDoNotOverlap.
#   BilateralResultView  needs a plan run, which needs an analysis, a raster and
#                        a region map together. Only SkinAnalysis.analyse ever
#                        holds all three, and it returns none of them.
#
# Run `make reachable` to see the two. This is written down rather than dropped
# quietly because that is exactly how VaultBackupView stayed unreachable.
verify: skin quality depth stats repeatability vault surfaces tests measurand questions bilateral control presentation record build test

# The Skin subsystem, checked without Xcode.
#
# Everything below the image decoder and the Vision call is arithmetic on a byte
# buffer, so it compiles and runs against the macOS SDK that ships with the
# Command Line Tools. That is worth having as its own target: it is fast, it
# catches the errors that actually happen in that code, and it works on a
# machine that cannot build the app at all. It is not a substitute for the two
# targets above it.
skin:
	./ios/Tools/typecheck-skin.sh
	./ios/Tools/check-skin-ui.sh
	./ios/Tools/check-skin-tests.sh
	./ios/Tools/verify-skin.sh

# The capture-quality gate, checked without Xcode.
#
# Same split and same rationale as `skin` above: Axis/Quality/ is arithmetic on
# a byte buffer, so it compiles and runs here. The behaviour checks matter more
# than usual for this module — a quality gate's whole output is a judgement, and
# a wrong judgement looks exactly like a right one. Three design errors were
# found by running these rather than by reasoning about them:
# the focus metric firing on frames too dark to focus-measure, the screen
# detector firing on motion blur, and a photographed display being reported as
# "it's quite dark here".
quality:
	./ios/Tools/typecheck-quality.sh
	./ios/Tools/verify-quality.sh

# The statistics module, checked against an external oracle.
#
# Unlike `skin` and `quality`, whose fixtures are synthetic and therefore
# somewhat circular, these checks compare against SciPy and against an
# independent transcription of the published ICC and Bland-Altman formulas.
# Shrout & Fleiss's own worked example is included, so the oracle is anchored
# too. 141 executed comparisons.
stats:
	./ios/Tools/typecheck-stats.sh
	./ios/Tools/verify-stats.sh

# The repeatability surface: harvesting per-user noise, and the calibration
# that asks whether the quality gate predicts it.
#
# The negative controls are the reason this is its own target. QualityCalibration
# exists to be able to report that a gate buys nothing, and it is driven here
# with data where quality genuinely drives measurement error and with data where
# it does not. It has to tell them apart in both directions, and flag a
# backwards relationship rather than counting it as validation.
repeatability:
	./ios/Tools/verify-repeatability.sh

# The vault: its archive format and its local snapshot ring.
#
# Worth its own gate because the vault is the one place in this app where a
# mistake is unrecoverable -- multi-year history, no server copy. The behaviour
# checks run against a real temporary directory, because the failures worth
# catching are filesystem failures.
vault:
	./ios/Tools/check-vault.sh
	./ios/Tools/verify-vault.sh

# The measurand schema: what is being measured, of what, in what unit, with
# what uncertainty, under what conditions.
#
# STATE.md calls this "uncontested" and says it gates four capability areas.
# The checks that matter are the refusals -- the schema exists to make certain
# wrong records unconstructable, and a type that accepts everything is not a
# schema.
measurand:
	./ios/Tools/typecheck-measurand.sh
	./ios/Tools/verify-measurand.sh

# The question corpus, its compiler, and the refusal list.
#
# The corpus is generated from brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md
# rather than retyped, so the checks assert the transcription as well as the
# behaviour. The ones that matter most are the refusals: 26 of the 172 questions
# must never be answered, because the effect asked about is smaller than the
# measurement noise.
questions:
	./ios/Tools/typecheck-questions.sh
	./ios/Tools/verify-questions.sh

# The contralateral comparison -- the corpus's highest-leverage composition.
#
# A left-right comparison in one frame cancels every drift term the rest of this
# codebase spends its effort on, because the control is in the same photograph
# as the target. The checks cover the one confound a single frame does NOT
# cancel (uneven illumination), and the case where both sides are affected so
# neither is a control -- which produces the same number as both sides being
# fine, and must not be reported as such.
bilateral:
	./ios/Tools/typecheck-bilateral.sh
	./ios/Tools/verify-bilateral.sh

# The in-frame negative control, and the enrolment noise floor.
#
# Compositions 10.2 and 10.3 from the question-space dossier. A region that
# should not change is both a photometric reference -- "the user's own body
# supplies the comparison star" -- and the cheapest possible quality gate, since
# a control that moved means the capture is bad. Control selection has to be
# question-conditioned: the corpus's own example is that the forehead is a
# terrible control for a sebum question.
control:
	./ios/Tools/typecheck-control.sh
	./ios/Tools/verify-control.sh

# How a marginal result is presented, and what a percentile may compare against.
#
# 46% of the question corpus sits at `marginal` -- a number would be false
# precision and a refusal would be over-cautious -- so the third option is to
# show the amplified difference and claim nothing. The corpus's warning is that
# without a negative-control gate this "becomes a hallucination engine", and a
# convincing one, so the gate is driven from every direction in the checks.
presentation:
	./ios/Tools/typecheck-presentation.sh
	./ios/Tools/verify-presentation.sh

# Prints what this build can and cannot answer.
#
# Derived from the question corpus and from which measurement primitives
# actually exist, not maintained by hand -- a hand-written capability list is
# correct on the day it is written and drifts silently after.
report:
	@./ios/Tools/capability-report.sh

# The record layer -- the one module allowed to depend on every other
# measurement module, and which nothing may depend on in turn.
#
# MeasurementStore began in Axis/Measurand/ and did not compile there, which was
# the right answer arriving as a compile error: a schema must not depend on the
# things written against it.
record:
	./ios/Tools/typecheck-record.sh
	./ios/Tools/verify-record.sh

# The Depth module: face geometry from the TrueDepth camera.
#
# Its own target for the same reason `skin` has one, and more so. ARKit does not
# compile outside Xcode and does not run in the simulator at all, so a module
# that reached for ARFaceAnchor directly could only be checked by hand on a
# phone. Everything below the sensor is arithmetic on a point cloud and is
# checked here in about two seconds.
#
# The checks that earn this target are the negative ones. An alignment routine
# that drives every residual to zero looks excellent and measures nothing,
# because the residual IS the measurement -- so there are checks that a scaled
# face does NOT align away, that a mirrored one is not fitted with a reflection,
# and that `DepthValidation` cannot reach `establishedChange` even when handed a
# noise floor. That last one is the whole product contract as an assertion.
depth:
	./ios/Tools/typecheck-depth.sh
	./ios/Tools/verify-depth.sh

# The screens for the three surfaces above.
surfaces:
	./ios/Tools/check-surfaces-ui.sh

# Every screen the app defines is constructed somewhere.
#
# `surfaces` above proves a screen COMPILES. It cannot prove anyone can REACH
# it, and the difference is not academic: VaultBackupView and
# MeasurementTrustView were both built, documented, recorded as shipped, and
# presented by nothing, while the durability gap the first one closes stayed
# open in the app. See Tools/check-reachable-ui.sh.
reachable:
	./ios/Tools/check-reachable-ui.sh

# The stand-in types the gates above compile against, checked against the real
# declarations.
#
# Runs immediately before `tests` because it is what makes `tests` mean
# anything. `check-tests.sh` compiles the XCTest suites against Tools/*Shim.swift
# rather than the real types, so a shim that has drifted lets a test compile
# here that Xcode rejects -- which is exactly what happened: `make tests`
# printed OK while `make test` could not build the target, and since AxisTests
# is one compilation unit that meant none of the 849 tests had run.
shims:
	./ios/Tools/check-shim-drift.sh

# The XCTest suites for the quality, statistics, repeatability and vault
# surfaces, compiled but not run -- XCTest ships with Xcode. An uncompilable
# test file is the most common way a suite silently stops covering anything.
#
# Compiled against the shims, not the real types. `make shims` is what keeps
# that substitution honest; this target on its own cannot.
tests: shims
	./ios/Tools/check-tests.sh

# Regenerates the skin model's weights from its corpus. Deterministic; only
# needed when the corpus, the feature set or the training options change.
train-skin:
	./ios/Tools/train-skin-model.sh

# One live call against the real provider, ~2s.
#
# The unit suite answers from recorded fixtures, so it verifies that an adapter
# reads a response and says nothing about whether the provider will accept the
# request. That gap hid a total outage of the default provider behind 297 green
# tests. Run this before pushing a change to the judge layer.
#
#   AXIS_LIVE_JUDGE_KEY=<key> make smoke
smoke: gen
	TEST_RUNNER_AXIS_LIVE_JUDGE_KEY=$(AXIS_LIVE_JUDGE_KEY) \
	  $(XCB) test -only-testing:AxisTests/LiveJudgeSmokeTest

# The full bake-off. Costs real API calls -- roughly 40 -- and takes minutes.
# Record what it prints under brownfield/benchmarks/results/.
experiments: gen
	TEST_RUNNER_AXIS_LIVE_JUDGE_KEY=$(AXIS_LIVE_JUDGE_KEY) \
	  $(XCB) test \
	    -only-testing:AxisTests/LiveJudgeExperiments \
	    -only-testing:AxisTests/LiveJudgeTrials

# Landmark diagnostics against real photographs.
#
#   make landmarks PHOTOS=~/Pictures/faces
#
# Not part of `verify`: there are no photographs in this repository and there
# should not be. This is the harness that found the pose defects, and it found
# them because it runs against faces rather than against SkinFixture — which
# draws the nose on the midline and both pupils level, so a broken midline
# reference and a doubled roll conversion were both invisible to it.
#
# Vision runs here; it does not run in the iOS Simulator.
landmarks:
	@test -n "$(PHOTOS)" || (echo "usage: make landmarks PHOTOS=<directory>"; exit 2)
	@swiftc -O -parse-as-library -o /tmp/axis-inspect ios/Tools/InspectLandmarks.swift
	@/tmp/axis-inspect "$(PHOTOS)"

# The whole face pipeline against real photographs.
#
#   make photos PHOTOS=~/Pictures/faces
#
# Invariants that must hold for any face, the distribution of every published
# statistic against its threshold, and a check that no feature holds the same
# value on every face -- which is how a saturated `eyeBagShadow` and three
# silent detectors were found. Also not part of `verify`, for the same reason.
photos:
	@test -n "$(PHOTOS)" || (echo "usage: make photos PHOTOS=<directory>"; exit 2)
	@./ios/Tools/verify-photos.sh "$(PHOTOS)"

# The research corpus: are its rows still true, and does the matrix match it?
#
# NOT part of `verify`, and never should be: both of these talk to the network
# (GitHub, Crossref, PubMed, arXiv), so they are slow and they fail when an API
# is down, which is not a reason to block a build. Run them before betting on a
# catalogued row.
#
# `check-matrix-appendix.sh` is the one that catches drift without a network
# round-trip -- CAPABILITY_MATRIX.md claimed to hold the same rows as
# SOURCE_CATALOG.json and had been 453 rows behind since the day it was written.
corpus:
	./brownfield/probes/check-matrix-appendix.sh
	./brownfield/probes/verify-sources-2026-08-31.sh --papers

# Prints the built .app path, for the simulator tooling.
app:
	@echo $(DD)/Build/Products/Debug-iphonesimulator/Axis.app

clean:
	rm -rf $(DD)
