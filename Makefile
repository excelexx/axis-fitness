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

.PHONY: gen build test verify app clean

# project.pbxproj is generated and gitignored, so a pull that brings in someone
# else's new source file leaves your project stale until this runs. Every other
# target depends on it for that reason.
gen:
	cd ios && xcodegen generate

build: gen
	$(XCB) build

test: gen
	$(XCB) test

verify: build test

# Prints the built .app path, for the simulator tooling.
app:
	@echo $(DD)/Build/Products/Debug-iphonesimulator/Axis.app

clean:
	rm -rf $(DD)
