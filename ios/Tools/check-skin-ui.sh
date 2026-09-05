#!/usr/bin/env bash
#
# Compile the Skin capture screen without Xcode.
#
# SwiftUI exists on macOS, so the capture surface and the design system it is
# built on can be type-checked here. Tools/UIShim.swift stands in for the few
# iOS-only symbols involved — see that file. The Face-owned dashboard imports
# Charts plus protected Face photo storage and is covered by the real Axis build
# and its extracted pure model tests instead of a growing duplicate shim.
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
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done

# SkinAnalysis attaches a QualityReport to every reading.
SOURCES+=(Axis/Quality/*.swift Axis/Stats/*.swift Axis/Repeatability/*.swift)
# Named rather than globbed: it is the one Repeatability file that needs the
# vault, so it sits outside `*.swift`. SkinScanView presents its ask.
SOURCES+=(Axis/Repeatability/Store/NoiseStore.swift)

# The design system, the screens, and the store they read through. Only the
# UIKit import is dropped — the shim supplies the two symbols it provided, so
# `SkinStore.analyse` is compiled rather than skipped.
sed -e 's/^import UIKit$//' Axis/Skin/SkinStore.swift > "$WORK/SkinStore.swift"
# The background coordinator also names UIImage but otherwise belongs in this
# SwiftUI surface check. UIShim supplies UIImage, as it already does for the
# capture screen and preprocessed SkinStore.
sed -e 's/^import UIKit$//' Axis/Skin/SkinAnalysisCoordinator.swift \
  > "$WORK/SkinAnalysisCoordinator.swift"

# --- SDK-dependent shims -----------------------------------------------------
#
# The Liquid Glass button styles (`.glass`, `.glassProminent`) ship in the
# macOS 26 SDK but not in the macOS 15 SDK that older Command Line Tools carry.
# Whether they need shimming is therefore a property of the machine, not of the
# code, and hard-coding either answer breaks the check for whoever has the other
# SDK -- which is exactly what happened once already, in both directions.
#
# So: probe, and shim only if the probe fails. Self-healing when a machine's
# tools are updated, and no shim silently shadowing a real API.
PROBE=$WORK/probe.swift
cat > "$PROBE" <<'PROBE_EOF'
import SwiftUI
struct GlassProbe: View {
    var body: some View { Button("probe") {}.buttonStyle(.glassProminent) }
}
PROBE_EOF
if swiftc -typecheck "$PROBE" >/dev/null 2>&1; then
  echo "SDK provides the glass button styles — no shim needed."
else
  echo "SDK lacks the glass button styles ($(xcrun --show-sdk-version 2>/dev/null || echo unknown)) — shimming."
  cat > "$WORK/GlassStyleShim.swift" <<'SHIM_EOF'
import SwiftUI

// Stands in for the Liquid Glass button styles, which exist in the macOS 26 SDK
// and not in macOS 15. Added by check-skin-ui.sh only when the probe shows the
// SDK does not have them, so a machine with current tools compiles the real
// API and this file never exists there.
//
// The styles are shimmed rather than the call sites edited, because the point
// of this check is to compile the *real* Components.swift.
struct ShimmedGlassButtonStyle: ButtonStyle {
    var prominent: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == ShimmedGlassButtonStyle {
    static var glass: ShimmedGlassButtonStyle { .init(prominent: false) }
    static var glassProminent: ShimmedGlassButtonStyle { .init(prominent: true) }
}
SHIM_EOF
  SOURCES+=("$WORK/GlassStyleShim.swift")
fi

SOURCES+=(
  Axis/UI/Theme.swift
  # Components.swift reaches for `axisGlass`, which lives here. Without it the
  # check fails on a missing member rather than on anything about the skin.
  Axis/UI/AxisAccessibility.swift
  Axis/UI/Components.swift
  Axis/Face/FaceCaptureGuidance.swift
  Axis/Face/FaceRememberedSetup.swift
  Axis/UI/FaceCaptureGuideView.swift
  Axis/UI/SkinScanView.swift
  Tools/UIShim.swift
  "$WORK/SkinStore.swift"
  "$WORK/SkinAnalysisCoordinator.swift"
)

echo "Compiling ${#SOURCES[@]} files (Skin sources + design system + capture)…"
swiftc -c -wmo -module-name AxisSkinUICheck -o "$WORK/ui.o" "${SOURCES[@]}"
echo "OK — the capture surface compiles."
echo "Not covered: layout, behaviour, and the camera itself. make verify."
