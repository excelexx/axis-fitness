import SwiftUI

/// The depth scan: what it measured, and what it is not entitled to say.
///
/// ## Why this screen is mostly caveat
///
/// Because the number is good, and that is the risk. Every other reading in
/// this app is visibly approximate — a unitless index, a severity out of ten —
/// and nobody mistakes those for instruments. A figure in millimetres from a
/// depth camera reads as a measurement, and at the moment of capture it is one.
/// What it is not, and what nothing in the research corpus supports, is a
/// figure whose *difference over a month* means anything yet.
///
/// So the screen shows the magnitude and refuses the interpretation, and
/// `DepthValidation` decides which of those is allowed rather than this file.
/// A screen that decided for itself would be one edit away from claiming more.
struct FaceDepthScanView: View {
    @StateObject private var capture = ARFaceCaptureSession()
    @State private var captured: FaceMesh?
    @State private var symmetry: FaceSymmetry.Assessment?

    var body: some View {
        Screen {
            ScreenTitle("Depth scan")

            switch capture.state {
            case .unsupported:
                unsupported
            case .unauthorised:
                Notice(text: "Axis needs camera access to run a depth scan.")
            case .failed(let message):
                Notice(text: message)
            default:
                if let captured {
                    result(captured)
                } else {
                    live
                }
            }
        }
        .task { capture.start() }
        .onDisappear { capture.stop() }
    }

    // MARK: - Unsupported

    /// Named plainly rather than hidden.
    ///
    /// A depth feature that silently degrades to nothing on a device without a
    /// TrueDepth camera leaves someone tapping a button that does nothing and
    /// concluding the app is broken, which is worse than being told.
    private var unsupported: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Overline("Not available on this device")
                    Paragraph(
                        "A depth scan needs the TrueDepth camera on the front of the "
                        + "phone. This device does not have one, so Axis cannot "
                        + "measure your face in millimetres here.")
                }
            }
            Paragraph(
                "Everything else in Axis still works. The photo-based readings do "
                + "not need depth.")
        }
    }

    // MARK: - Before the capture

    private var live: some View {
        VStack(alignment: .leading, spacing: 14) {
            Paragraph(
                "This measures the shape of your face in millimetres, using the "
                + "depth camera. It takes a second and you do not need to undress, "
                + "move to better light, or hold anything.")

            // Guidance before the shutter, not a rejection after it. The 2D
            // path learned this the expensive way: a gate that only speaks
            // after a capture makes someone repeat a scan they thought was
            // fine.
            if capture.liveRefusals.isEmpty {
                Card(style: .accent) {
                    Text(isTracking ? "Hold still" : "Looking for your face…")
                        .font(AxisFont.text(15, .semibold))
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(capture.liveRefusals, id: \.rawValue) { refusal in
                        Card {
                            Text(refusal.message)
                                .font(AxisFont.text(14, .medium))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            PrimaryButton(title: "Capture") {
                guard let mesh = capture.capture() else { return }
                captured = mesh
                if case .success(let assessment) = FaceSymmetry.assess(mesh) {
                    symmetry = assessment
                }
            }
            .disabled(!capture.liveRefusals.isEmpty || !isTracking)

            Notice(text:
                "Nothing leaves your phone. The depth camera's output is measured "
                + "here and stored here.")
        }
    }

    private var isTracking: Bool {
        if case .tracking(let pose) = capture.state { return pose != nil }
        return false
    }

    // MARK: - After the capture

    @ViewBuilder
    private func result(_ mesh: FaceMesh) -> some View {
        let pose = FacePose.from(transform: mesh.transform)
        let assessment = DepthValidation.assess(
            capture: mesh.defects,
            poseRefusals: pose.map(FacePoseGate.refusals(for:)) ?? [])

        VStack(alignment: .leading, spacing: 16) {
            if let symmetry, assessment.mayShowMagnitude {
                Card(style: .accent) {
                    VStack(alignment: .leading, spacing: 6) {
                        Overline("Left against right")
                        Text(String(format: "%.2f mm", symmetry.rmsMillimetres))
                            .font(AxisFont.display(34, .heavy))
                            .tracking(-0.6)
                            .monospacedDigit()
                        Text("typical difference between your two sides")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    }
                }

                // The one measurement in this app that illumination cannot
                // touch, said out loud, because it is the reason the sensor
                // was worth adding.
                Paragraph(
                    "This one is measured from shape, not brightness. It does not "
                    + "change with the lighting in the room, which is the problem "
                    + "every photo-based comparison in Axis has to work around.")

                SectionLabel("What this is, and is not")
                Card {
                    Text(DepthValidation.caption(for: assessment))
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Card {
                    Text(assessment.evidence)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Every face is measurably asymmetric. Without this, a number
                // above zero reads as a finding, and the honest reading is
                // that it is the normal state.
                Notice(text:
                    "Everyone's face is measurably uneven. A number here is not a "
                    + "problem, and Axis is not comparing you to anyone else.")
            } else {
                Notice(text: DepthValidation.caption(for: assessment))
            }

            if let pose {
                SectionLabel("How you were positioned")
                Card {
                    Text(String(
                        format: "turned %.1f° · chin %.1f° · tilt %.1f° · %.0f cm away",
                        pose.yawDegrees, pose.pitchDegrees, pose.rollDegrees,
                        pose.distanceMillimetres / 10))
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .monospacedDigit()
                }
            }

            PrimaryButton(title: "Scan again") {
                captured = nil
                symmetry = nil
                capture.start()
            }
        }
    }
}
