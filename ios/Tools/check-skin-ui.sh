#!/usr/bin/env bash
#
# Compile the Skin screens without Xcode.
#
# SwiftUI exists on macOS, so the readout and the design system it is built on
# can be type-checked here. Tools/UIShim.swift stands in for the few iOS-only
# symbols involved — see that file.
#
# What this proves: every call the screens make into SwiftUI, the design system
# and the Skin API still exists and still type-checks. What it does not: layout,
# behaviour, or anything touching the camera. `make verify` on a machine with
# Xcode remains the real gate. The camera itself is stubbed, so what is checked
# in SkinScanView is everything except the four calls into CameraController.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

SOURCES=()
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift") continue ;;
  esac
  SOURCES+=("$file")
done

# The design system, the screens, and the store they read through. Only the
# UIKit import is dropped — the shim supplies the two symbols it provided, so
# `SkinStore.analyse` is compiled rather than skipped.
sed -e 's/^import UIKit$//' Axis/Skin/SkinStore.swift > "$WORK/SkinStore.swift"

SOURCES+=(
  Axis/UI/Theme.swift
  # Components.swift reaches for `axisGlass`, which lives here. Without it the
  # check fails on a missing member rather than on anything about the skin.
  Axis/UI/AxisAccessibility.swift
  Axis/UI/Components.swift
  Axis/UI/SkinView.swift
  Axis/UI/SkinScanView.swift
  Tools/UIShim.swift
  "$WORK/SkinStore.swift"
)

echo "Compiling ${#SOURCES[@]} files (Skin sources + design system + readout)…"
swiftc -c -wmo -module-name AxisSkinUICheck -o "$WORK/ui.o" "${SOURCES[@]}"
echo "OK — the readout compiles."
echo "Not covered: layout, behaviour, and the camera itself. make verify."
