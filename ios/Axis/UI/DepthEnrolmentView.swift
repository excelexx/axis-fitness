import SwiftUI

/// Three scans, forty seconds, and Axis finally knows how much it wobbles.
///
/// ## Why the interaction is shaped like this
///
/// The measurement needs three captures that are genuinely separate. Two frames
/// of one continuous track share most of their error, so pairing them measures
/// the tracker's smoothing rather than the instrument's repeatability — and it
/// produces a floor that is far too small, which is the direction that makes
/// every later difference look significant.
///
/// So the screen asks the person to lower the phone between each one, and
/// `DepthEnrolment` refuses a session where they did not. The ten seconds is
/// not a cooling-off period for the sensor; it is what makes the three
/// measurements independent.
struct DepthEnrolmentView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var capture = ARFaceCaptureSession()

    @State private var captured: [FaceMesh] = []
    @State private var outcome: DepthEnrolment.Outcome?
    @State private var failure: DepthEnrolment.Failure?
    @State private var saveError: String?

    private var required: Int { EnrolmentNoiseFloor.requiredCaptures }

    var body: some View {
        Screen {
            ScreenTitle(EnrolmentNoiseFloor.title)

            if !ARFaceCaptureSession.isSupported {
                Notice(text:
                    "This needs the TrueDepth camera on the front of the phone, and "
                    + "this device does not have one.")
            } else if let outcome {
                established(outcome)
            } else {
                collecting
            }
        }
        .task { capture.start() }
        .onDisappear { capture.stop() }
    }

    // MARK: - Collecting

    private var collecting: some View {
        VStack(alignment: .leading, spacing: 14) {
            Paragraph(EnrolmentNoiseFloor.body)

            ProgressBar(
                fraction: Double(captured.count) / Double(max(required, 1)),
                label: "\(captured.count) of \(required) scans")

            if let failure {
                Notice(text: failure.message)
            }

            if let saveError {
                Notice(text: saveError)
            }

            // Guidance before the shutter. A gate that only speaks afterwards
            // makes someone repeat a scan they thought was fine.
            if capture.liveRefusals.isEmpty {
                Card(style: .accent) {
                    Text(captured.isEmpty
                         ? "Hold still"
                         : "Lower the phone, then bring it back up")
                        .font(AxisFont.text(15, .semibold))
                }
            } else {
                ForEach(capture.liveRefusals, id: \.rawValue) { refusal in
                    Card {
                        Text(refusal.message)
                            .font(AxisFont.text(14, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            PrimaryButton(title: captured.count == required - 1 ? "Last one" : "Capture") {
                take()
            }
            .disabled(!capture.liveRefusals.isEmpty)

            TextButton(title: EnrolmentNoiseFloor.skip) {
                capture.stop()
            }
        }
    }

    private func take() {
        guard let mesh = capture.capture() else { return }
        captured.append(mesh)
        failure = nil
        guard captured.count >= required else { return }

        switch DepthEnrolment.evaluate(captured) {
        case .success(let result):
            outcome = result
            Task { await persist(result) }
        case .failure(let why):
            failure = why
            // The session is discarded rather than partially kept. A floor
            // built from a session that broke its own rules is worse than no
            // floor, because everything downstream would trust it.
            captured = []
        }
    }

    /// Write the floor where the rest of the app already looks for one.
    ///
    /// `MeasurementStore.Record.noise`, keyed as `PlanRunner.noiseKey` builds
    /// it. Not a second dictionary keyed by something else — that is the trap
    /// this codebase has already been bitten by, where a record is filed under
    /// a name nothing reads back.
    @MainActor
    private func persist(_ result: DepthEnrolment.Outcome) async {
        guard let vault = model.store else {
            saveError = "Axis could not save this. Sign in and try again."
            return
        }
        do {
            try await vault.updateData { data in
                data.measurements.noise[result.estimate.measurand] = result.estimate
            }
        } catch {
            saveError = "Axis measured this but could not save it. Try again."
        }
    }

    // MARK: - Established

    @ViewBuilder
    private func established(_ outcome: DepthEnrolment.Outcome) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Card(style: .accent) {
                VStack(alignment: .leading, spacing: 6) {
                    Overline("Your measurement noise")
                    Text(String(format: "±%.2f mm",
                                outcome.surface.smallestDetectableChangeMillimetres))
                        .font(AxisFont.display(32, .heavy))
                        .tracking(-0.6)
                        .monospacedDigit()
                    Text(
                        "Changes smaller than this are not distinguishable from Axis "
                        + "measuring you twice.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            SectionLabel("What this is")
            Card {
                Text(
                    "Axis scanned you \(outcome.captureCount) times in "
                    + "\(Int(outcome.span.rounded())) seconds. Nothing about you changed "
                    + "in that time, so everything the scans disagreed about is Axis's "
                    + "own error — and that is the only way to measure it.")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The limitation that matters most, stated where the number is,
            // not in a footnote on another screen.
            SectionLabel("What it is not")
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        "This is how much Axis wobbles within one sitting. Between two "
                        + "scans weeks apart — different light, different room, "
                        + "different time of day — the real figure is larger, and "
                        + "nobody has measured by how much.")
                        .font(AxisFont.text(13, .medium))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(DepthEnrolment.SurfaceRepeatability.pooledOverSurfaceCaveat)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let spread = outcome.symmetrySpreadMillimetres {
                SectionLabel("Left against right")
                Card {
                    Text(String(
                        format: "Your symmetry reading moved by %.2f mm across the three "
                            + "scans without you changing. Read any symmetry number with "
                            + "at least that much slack.", spread))
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let saveError {
                Notice(text: saveError)
            }
        }
    }
}
