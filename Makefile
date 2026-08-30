# Axis — local verification.
#
# There is no CI. This is the whole gate, so run `make verify` before you push.

SIM  ?= iPhone 17 Pro
DEST  = platform=iOS Simulator,name=$(SIM)
DD    = ios/DerivedData

# CODE_SIGNING_ALLOWED=NO because Configs/Signing.local.xcconfig is per-developer
# and gitignored. Without it, a fresh clone fails to build for the simulator on a
# signing error that has nothing to do with the code.
XCB = xcodebuild -project ios/Axis.xcodeproj -scheme Axis \
        -destination '$(DEST)' -derivedDataPath $(DD) \
        CODE_SIGNING_ALLOWED=NO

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
