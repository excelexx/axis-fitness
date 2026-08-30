# Axis — local verification.
#
# There is no CI. This is the whole gate, so run `make verify` before you push.

SIM  ?= iPhone 17 Pro
DEST  = platform=iOS Simulator,name=$(SIM)
DD    = ios/DerivedData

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

.PHONY: gen build test verify skin train-skin app clean

# project.pbxproj is generated and gitignored, so a pull that brings in someone
# else's new source file leaves your project stale until this runs. Every other
# target depends on it for that reason.
gen:
	cd ios && xcodegen generate

build: gen
	$(XCB) build

test: gen
	$(XCB) test

verify: skin build test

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

# Regenerates the skin model's weights from its corpus. Deterministic; only
# needed when the corpus, the feature set or the training options change.
train-skin:
	./ios/Tools/train-skin-model.sh

# Prints the built .app path, for the simulator tooling.
app:
	@echo $(DD)/Build/Products/Debug-iphonesimulator/Axis.app

clean:
	rm -rf $(DD)
