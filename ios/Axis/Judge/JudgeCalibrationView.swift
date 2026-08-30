import SwiftUI

/// How the cost estimate has actually been doing, per provider.
///
/// The usage card carries one sentence about this. That sentence is a median
/// across everything, which is the right summary and the wrong place to find
/// out *which* provider's geometry is wrong — and since the three use entirely
/// different rules, that is usually the useful question.
///
/// This is the only screen in Axis whose subject is Axis's own arithmetic. It
/// exists because the alternative is a number nobody can check, on a card about
/// money, which is the combination this whole area has been avoiding.
struct JudgeCalibrationView: View {
    @State private var perProvider: [JudgeProvider: UsageCalibration] = [:]
    @State private var recent: [UsageObservation] = []

    var body: some View {
        Screen {
            header
            ForEach(JudgeProvider.allCases) { provider in
                if let calibration = perProvider[provider], calibration.observations > 0 {
                    providerCard(provider, calibration)
                }
            }
            if perProvider.values.allSatisfy({ $0.observations == 0 }) {
                emptyState
            } else {
                observationsSection
                clearButton
            }
            footnote
        }
        .navigationTitle("Estimate accuracy")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How good is the estimate")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Axis predicts how many tokens a comparison will use from each provider's \
                published rules about how images are measured. Every response says what it \
                actually used. This is the two, side by side.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        Card {
            Text(
                """
                Nothing measured yet. This fills in from the responses to real comparisons \
                — there is no way to check an estimate without one.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func providerCard(
        _ provider: JudgeProvider,
        _ calibration: UsageCalibration
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(provider.displayName)
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 18) {
                        figure("\(calibration.observations)", "measured")
                        if let median = calibration.medianError {
                            figure(signedPercentage(median), "typical error")
                        }
                        if let worst = calibration.worstError, calibration.hasEnoughToJudge {
                            figure(signedPercentage(worst), "worst")
                        }
                        Spacer(minLength: 0)
                    }
                    Text(calibration.summary)
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .overlay(alignment: .leading) { rule(for: calibration) }
        }
    }

    /// A leading rule rather than a coloured card.
    ///
    /// The state being communicated is "this arithmetic is off", which deserves
    /// a mark and not a full-width block of warning colour — the estimate being
    /// 15% out is a thing worth knowing and not a thing worth alarming anyone
    /// about.
    private func rule(for calibration: UsageCalibration) -> some View {
        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(colour(for: calibration))
            .frame(width: 3)
            .padding(.vertical, 14)
            .padding(.leading, 1)
            .accessibilityHidden(true)
    }

    private func colour(for calibration: UsageCalibration) -> Color {
        switch calibration.isAccurate {
        case .some(true): Tokens.ink.opacity(0.55)
        case .some(false): Tokens.warn
        case nil: Tokens.textFaint.opacity(0.35)
        }
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(AxisFont.display(20))
                .foregroundStyle(Tokens.ink)
                .monospacedDigit()
            Text(label)
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textMuted2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }

    // MARK: - The observations themselves

    private var observationsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Recent")
            Card {
                VStack(spacing: 0) {
                    ForEach(Array(recent.prefix(12).enumerated()), id: \.element.id) {
                        index, observation in
                        if index > 0 {
                            Rectangle()
                                .fill(Tokens.ink.opacity(0.06))
                                .frame(height: 1)
                                .padding(.vertical, 8)
                                .accessibilityHidden(true)
                        }
                        observationRow(observation)
                    }
                }
            }
        }
    }

    private func observationRow(_ observation: UsageObservation) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(observation.provider.displayName)
                    .font(AxisFont.text(13, .semibold))
                    .foregroundStyle(Tokens.ink)
                Text(observation.at.formatted(date: .abbreviated, time: .shortened))
                    .font(AxisFont.text(11, .regular))
                    .foregroundStyle(Tokens.textFaint)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(
                    "\(observation.estimatedInput.formatted()) → "
                        + "\(observation.reported.inputTokens.formatted())"
                )
                .font(AxisFont.text(13, .semibold))
                .foregroundStyle(Tokens.ink)
                .monospacedDigit()
                if let error = observation.relativeError {
                    Text(signedPercentage(error))
                        .font(AxisFont.text(11, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .monospacedDigit()
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            """
            \(observation.provider.displayName), predicted \
            \(observation.estimatedInput.formatted()) tokens, reported \
            \(observation.reported.inputTokens.formatted())
            """
        )
    }

    private var clearButton: some View {
        QuietButton(title: "Clear these measurements") {
            Task {
                await JudgeUsageMonitor.shared.clear()
                await load()
            }
        }
    }

    private var footnote: some View {
        Text(
            """
            These are token counts and provider names. No photograph, prompt or account \
            detail is recorded here, and nothing is sent anywhere — this is Axis checking \
            its own arithmetic against the only source that knows the answer.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Formatting

    /// Signed, because the direction is the whole point: over is safe and under
    /// is not, and an unsigned "12%" hides which one happened.
    private func signedPercentage(_ value: Double) -> String {
        let percent = Int((value * 100).rounded())
        return percent > 0 ? "+\(percent)%" : "\(percent)%"
    }

    private func load() async {
        let monitor = JudgeUsageMonitor.shared
        var built: [JudgeProvider: UsageCalibration] = [:]
        for provider in JudgeProvider.allCases {
            built[provider] = await monitor.calibration(provider: provider)
        }
        perProvider = built
        recent = await monitor.recent(limit: 12)
    }
}
