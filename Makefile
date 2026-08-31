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

.PHONY: gen build test verify app clean smoke experiments skin quality stats repeatability vault surfaces reachable refusals shims tests train-skin

# project.pbxproj is generated and gitignored, so a pull that brings in someone
# else's new source file leaves your project stale until this runs. Every other
# target depends on it for that reason.
gen:
	cd ios && xcodegen generate

build: gen
	$(XCB) build

test: gen
	$(XCB) test

verify: skin quality stats repeatability vault surfaces reachable refusals shims tests build test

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

# The shipped refusal list against the research that justifies it.
#
# RefusalCatalogue declines twenty-six questions; question_corpus.py is why.
# Two hand-maintained lists that are supposed to agree do not stay agreeing, and
# the dangerous direction is silent: a question added to the undetectable set
# that the app keeps answering produces exactly the confident noise the list
# exists to prevent. Checked in both directions.
refusals:
	./ios/Tools/check-refusals.sh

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

# Prints the built .app path, for the simulator tooling.
app:
	@echo $(DD)/Build/Products/Debug-iphonesimulator/Axis.app

clean:
	rm -rf $(DD)
