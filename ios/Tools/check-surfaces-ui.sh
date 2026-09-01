#!/usr/bin/env bash
#
# Compile the quality, trust and backup screens without Xcode.
#
# Same arrangement as check-skin-ui.sh: SwiftUI exists on macOS, so these
# screens and the design system they are built on type-check here, and
# Tools/UIShim.swift plus Tools/VaultShim.swift supply the iOS-only symbols.
#
# What this proves: every call these screens make into SwiftUI, the design
# system, and the Quality/Stats/Repeatability/Vault APIs still exists and still
# type-checks. What it does not: layout, behaviour, or anything touching the
# camera. `make verify` on a machine with Xcode remains the real gate.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# The Liquid Glass button styles ship in the macOS 26 SDK and not in macOS 15,
# so whether Components.swift needs a shim is a property of the machine. Probe
# rather than assume -- see check-skin-ui.sh for the full reasoning.
cat > "$WORK/probe.swift" <<'PROBE_EOF'
import SwiftUI
struct GlassProbe: View {
    var body: some View { Button("probe") {}.buttonStyle(.glassProminent) }
}
PROBE_EOF

EXTRA=()
if swiftc -typecheck "$WORK/probe.swift" >/dev/null 2>&1; then
  echo "SDK provides the glass button styles — no shim needed."
else
  echo "SDK lacks the glass button styles — shimming."
  cat > "$WORK/GlassStyleShim.swift" <<'SHIM_EOF'
import SwiftUI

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
  EXTRA+=("$WORK/GlassStyleShim.swift")
fi

# UIShim carries a cut-down AccountStore and AccountStoreData for the skin
# screens' benefit. These screens need the real ones, so the stubs are removed
# from the copy used here rather than the real store being excluded.
python3 - "$WORK" <<'PY'
import sys
work = sys.argv[1]
source = open('Tools/UIShim.swift').read()
start = source.rindex('@MainActor', 0, source.index('final class AccountStore'))
end = source.index('@MainActor\nfinal class AppModel')
surface_shim = source[:start] + source[end:]
# The UIKit-backed coordinator is irrelevant to these non-Skin screens and is
# compiled separately by check-skin-ui.sh. Remove only its AppModel property
# from this macOS shim so this gate does not need to fake its behavior.
surface_shim = surface_shim.replace(
    '    let skinAnalysis = SkinAnalysisCoordinator()\n',
    ''
)
open(work + '/UIShim.swift', 'w').write(surface_shim)
PY

SOURCES=(
  Axis/UI/Theme.swift
  Axis/UI/AxisAccessibility.swift
  Axis/UI/Components.swift
  Axis/UI/MeasurementTrustView.swift
  Axis/UI/DepthEnrolmentView.swift
  Axis/UI/CaptureQualityView.swift
  Axis/UI/VaultBackupView.swift
  Axis/UI/AskView.swift
  Axis/UI/BilateralResultView.swift
  Axis/UI/MeasurementDetailView.swift
  Axis/UI/RoadmapView.swift
  Axis/UI/TrendView.swift
  Axis/Judge/VisualJudge.swift
  Axis/Vault/Json.swift
  Axis/Vault/AccountStore.swift
  Axis/Vault/VaultArchive.swift
  Axis/Vault/VaultSnapshot.swift
  Tools/VaultShim.swift
  "$WORK/UIShim.swift"
)
SOURCES+=(Axis/Stats/*.swift Axis/Quality/*.swift Axis/Repeatability/*.swift)
# Named rather than globbed: the one Repeatability file that needs the vault
# sits outside `*.swift`. MeasurementTrustView reads its pairs.
SOURCES+=(Axis/Repeatability/Store/NoiseStore.swift)
SOURCES+=(Axis/Measurand/*.swift Axis/Questions/*.swift Axis/Bilateral/*.swift Axis/Control/*.swift)
SOURCES+=(Axis/Record/*.swift)
# The Depth module, minus the one file that needs ARKit -- UIShim stands in for
# that. Everything that decides anything is compiled here for real.
SOURCES+=($(ls Axis/Depth/*.swift | grep -v ARFaceCaptureSession))
# The sensor handle, in its own shim rather than UIShim: UIShim is also compiled
# by check-skin-ui.sh, which does not build the Depth module, and a stand-in
# there referencing FaceMesh broke that gate instead.
SOURCES+=(Tools/DepthShim.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done

echo "Compiling ${#SOURCES[@]} files (screens + design system + the APIs they read)…"
swiftc -c -wmo -module-name AxisSurfacesUICheck -o "$WORK/ui.o" \
  "${SOURCES[@]}" ${EXTRA[@]+"${EXTRA[@]}"}
echo "OK — the screens compile."
echo "Not covered: layout, behaviour, the camera. make verify."
