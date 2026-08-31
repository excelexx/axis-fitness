import SwiftUI

/// How much to trust a reading, shown to the person it is about.
///
/// ## Why this screen exists at all
///
/// Every consumer skin app reports a number to two decimal places and none of
/// them says how much that number moves when nothing has changed. That is the
/// gap `brownfield/STATE.md` says the whole product funnels into, and once
/// `PersonalNoise` starts producing an answer there has to be somewhere to
/// show it.
///
/// The screen is deliberately not a settings page. It answers one question —
/// *when this app tells me something changed, should I believe it?* — and it
/// is honest that today, for most people, the answer is "there is not enough
/// information yet".
///
/// ## The rule this screen follows
///
/// It never shows a bare number. Every figure is paired with either an interval
/// or a plain-language statement of what it does not cover, because a lone
/// "±1.4" reads as precision and the whole point is the opposite.
struct MeasurementTrustView: View {
    let estimates: [PersonalNoise.Estimate]
    let pairsCollected: Int
    let calibration: [QualityCalibration.Reading]
    var onLearnMore: (() -> Void)?

    init(
        estimates: [PersonalNoise.Estimate],
        pairsCollected: Int,
        calibration: [QualityCalibration.Reading] = [],
        onLearnMore: (() -> Void)? = nil
    ) {
        self.estimates = estimates
        self.pairsCollected = pairsCollected
        self.calibration = calibration
        self.onLearnMore = onLearnMore
    }

    private var target: Int { NoiseHarvest.Policy.standard.targetPairCount }

    var body: some View {
        Screen {
            ScreenTitle("How steady are your readings?")

            Paragraph(
                "Two photos of the same face, taken a minute apart, never give "
                + "exactly the same numbers. Knowing how much they differ is "
                + "what lets Axis tell you whether a change later on is real.")

            if estimates.isEmpty {
                notEnoughYet
            } else {
                established
            }

            if !calibration.isEmpty {
                calibrationSection
            }
        }
    }

    // MARK: - Before there is an answer

    /// The state almost everyone is in, and it is not an error state.
    ///
    /// Written as progress rather than absence. "Not established" is accurate
    /// and reads as a fault; "3 of 5 pairs" reads as a thing in motion, which
    /// is also accurate and is what is actually true.
    private var notEnoughYet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Overline("Not established yet")
                    Text("\(pairsCollected) of \(PersonalNoise.minimumPairs) repeat pairs")
                        .font(AxisFont.display(24, .heavy))
                        .tracking(-0.4)
                    Text(
                        "Every so often Axis will ask for a second photo straight "
                        + "after the first. Nothing about you changes in twenty "
                        + "seconds, so the difference between the two is the app's "
                        + "own error — and that is the only way to measure it.")
                        .font(AxisFont.text(14, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ProgressBar(
                fraction: min(1, Double(pairsCollected)
                    / Double(max(PersonalNoise.minimumPairs, 1))),
                label: "Repeat pairs collected")

            Notice(text:
                "Until then, Axis will show you what it measured but will not "
                + "tell you that anything improved or got worse. It cannot know "
                + "yet, and guessing would be worse than waiting.")
        }
    }

    // MARK: - Once there is one

    private var established: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("What your readings do")

            ForEach(estimates, id: \.measurand) { estimate in
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(estimate.measurand)
                            .font(AxisFont.text(15, .semibold))

                        // The headline is the *actionable* number: how big a
                        // change has to be before it means anything. The SEM
                        // itself is a statistic; this is a decision rule.
                        Text(String(format: "±%.3g", estimate.smallestDetectableChange))
                            .font(AxisFont.display(26, .heavy))
                            .tracking(-0.4)

                        Text(
                            "Changes smaller than this are not distinguishable "
                            + "from the app measuring you twice.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        // Never the point estimate alone. At 5 pairs the
                        // interval spans roughly a factor of two, and hiding
                        // that would make the headline look far more precise
                        // than it is.
                        Text(String(
                            format: "From %d pairs. The true figure is somewhere "
                                + "between %.3g and %.3g.",
                            estimate.pairCount,
                            estimate.semLowerBound * 2.77,
                            estimate.semUpperBound * 2.77))
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // The caveat is not a footnote. A within-session figure quoted as
            // if it covered weeks would understate the real noise and make
            // every change look significant, which is exactly the error this
            // whole surface exists to prevent.
            if let scope = estimates.first?.scope {
                Card(style: .tint, radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 6) {
                        Overline("What this does not cover")
                        Text(scope.caveat)
                            .font(AxisFont.text(13, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if pairsCollected < target {
                Text("Axis will keep collecting occasionally, up to \(target) pairs. "
                     + "More pairs narrow the range above.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let onLearnMore {
                TextButton(title: "Why does this matter?", action: onLearnMore)
            }
        }
    }

    // MARK: - Calibration

    /// Shown only where a developer would look. It is the app grading its own
    /// quality checks, and `QualityCalibration` is written to be able to report
    /// that a check is worthless — which is a finding worth surfacing rather
    /// than burying in a log.
    private var calibrationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Capture checks")

            let useful = calibration.filter { $0.verdict == .predictive }
            let useless = calibration.filter { $0.verdict == .notPredictive }
            let backwards = calibration.filter { $0.verdict == .inverted }

            if !backwards.isEmpty {
                Card(style: .tint, radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 6) {
                        Overline("Needs attention")
                        Text("\(backwards.count) capture check\(backwards.count == 1 ? "" : "s") "
                             + "behaves the opposite way round from what it claims.")
                            .font(AxisFont.text(13, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            HStack(spacing: 10) {
                StatTile(value: "\(useful.count)", caption: "checks that predict noise")
                StatTile(value: "\(useless.count)", caption: "that predict nothing")
            }

            if !useless.isEmpty {
                Text(
                    "A check that predicts nothing is asking you to retake photos "
                    + "for no measurable benefit. Those are candidates for removal, "
                    + "not for tuning.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Container

/// What actually drives `MeasurementTrustView`.
///
/// ## Why this exists
///
/// The screen above was written, documented, and presented by nothing — the
/// third of three screens from the same batch in that state, alongside
/// `VaultBackupView` and the sub-screens it fronts. `check-reachable-ui.sh`
/// exists because of them.
///
/// ## What it can and cannot show yet, stated plainly
///
/// **Estimates** are real as soon as pairs exist. `NoiseStore` harvests them
/// from duplicate captures the app asks for, so the count climbs with ordinary
/// use, and until it reaches `PersonalNoise.minimumPairs` the screen says there
/// is not enough information — which is true rather than empty.
///
/// **Calibration is passed empty, and will stay empty until capture-quality
/// reports are persisted.** `QualityCalibration.calibrateAll` needs a
/// `QualityReport` per capture; `SkinAnalysisResult.quality` carries them, and
/// nothing writes them to the vault, so there is nothing to look up by date.
/// That is a real gap and it is left visible here rather than papered over with
/// a plausible-looking section: the calibration is the instrument that would
/// tell us whether the quality gate is worth its friction at all, and a screen
/// implying it had run when it had not is exactly the overclaim this codebase
/// is arranged against. `MeasurementTrustView` renders no calibration section
/// when the array is empty, which is the correct behaviour for "not measured".
struct MeasurementTrustContainer: View {
    @EnvironmentObject private var model: AppModel

    @State private var estimates: [PersonalNoise.Estimate] = []
    @State private var pairsCollected = 0

    var body: some View {
        MeasurementTrustView(
            estimates: estimates,
            pairsCollected: pairsCollected,
            calibration: [])
            .task { await refresh() }
            // `.task` does not re-run when a pushed screen is popped, and a
            // scan taken from elsewhere in the app changes both numbers. See
            // the trap recorded in CLAUDE.md.
            .onAppear { Task { await refresh() } }
    }

    @MainActor
    private func refresh() async {
        guard let vault = model.store else { return }
        guard let pairs = try? await NoiseStore.pairs(in: vault) else { return }
        // The count shown is usable pairs, not stored ones. It is the number
        // the estimate is actually built from, and it is what the policy counts
        // towards its target -- three different numbers on one screen would
        // invite the reader to pick the largest.
        pairsCollected = NoiseStore.usablePairCount(pairs)
        estimates = PersonalNoise.estimateAll(from: pairs)
    }
}
