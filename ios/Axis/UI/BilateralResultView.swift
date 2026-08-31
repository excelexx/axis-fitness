import SwiftUI

/// The left-versus-right result.
///
/// ## What this screen is careful about
///
/// Every bilateral question in the corpus carries `safe: 1` or higher — the
/// appearance-anxiety class the dossier notes is "absent from every capability
/// taxonomy". Telling someone their face is asymmetric is a sentence they will
/// remember, and nearly everyone *is* measurably asymmetric.
///
/// So the ordering of the words is the design:
///
/// - A measurable but ordinary difference leads with **"most people show
///   this"** and gives the number second.
/// - A difference beyond the normal range gives the number, and still does not
///   editorialise about it.
/// - A frame that could not support the comparison gives an instruction, not a
///   score.
///
/// `BilateralComparison.shouldSurface` can withhold a result entirely on a
/// high-safety question, and this screen honours that rather than second-
/// guessing it.
struct BilateralResultView: View {
    let results: [BilateralComparison.Result]
    let property: BilateralExtractor.Comparable
    let safety: QuestionAxes.SafetyClass

    init(
        results: [BilateralComparison.Result],
        property: BilateralExtractor.Comparable,
        safety: QuestionAxes.SafetyClass = .appearanceAnxiety
    ) {
        self.results = results
        self.property = property
        self.safety = safety
    }

    private var surfaced: [BilateralComparison.Result] {
        results.filter { BilateralComparison.shouldSurface($0, safety: safety) }
    }

    private var blocked: [BilateralComparison.Result] {
        results.filter {
            if case .frameUnsuitable = $0.verdict { return true }
            return false
        }
    }

    var body: some View {
        Screen {
            ScreenTitle("Left and right")

            Paragraph(
                "Both sides were measured in the same photo, under the same "
                + "light, on the same camera, in the same second. That makes "
                + "this the most reliable comparison Axis can make — there is "
                + "nothing to drift.")

            if let failure = blocked.first, case .frameUnsuitable(let reason) = failure.verdict {
                // One instruction, not a list of scores. The comparison did not
                // happen and no number should be shown next to a reason it
                // could not.
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 8) {
                        Overline("Try again")
                        Text(reason.explanation)
                            .font(AxisFont.text(15, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else if surfaced.isEmpty {
                Card(style: .tint) {
                    Text("Your two sides matched closely enough that there is "
                         + "nothing worth reporting.")
                        .font(AxisFont.text(15, .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                SectionLabel(property.label)
                ForEach(Array(surfaced.enumerated()), id: \.offset) { _, result in
                    row(result)
                }
            }

            reference
        }
    }

    private func row(_ result: BilateralComparison.Result) -> some View {
        Card(style: cardStyle(result), radius: Tokens.rCardSm) {
            VStack(alignment: .leading, spacing: 8) {
                Text(result.measurand.target.anatomy.label.capitalized)
                    .font(AxisFont.text(14, .semibold))

                Text(BilateralComparison.message(for: result))
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                if let difference = result.difference,
                   case .asymmetric = result.verdict {
                    HStack(spacing: 14) {
                        sideChip(result.left)
                        sideChip(result.right)
                        Spacer()
                        Text(difference.displayString)
                            .font(AxisFont.text(13, .semibold))
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    private func sideChip(_ side: BilateralComparison.Side) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(side.laterality.label.isEmpty ? "middle" : side.laterality.label)
                .font(AxisFont.text(11, .medium))
                .foregroundStyle(Tokens.textFaint)
            Text(side.quantity.displayValue)
                .font(AxisFont.text(13, .semibold))
                .monospacedDigit()
        }
    }

    /// Only a beyond-normal asymmetry gets an accent. An ordinary one is drawn
    /// plainly, because emphasis is itself a claim.
    private func cardStyle(_ result: BilateralComparison.Result) -> CardStyle {
        if case .asymmetric(_, _, let beyondNormal) = result.verdict, beyondNormal {
            return .accent
        }
        return .plain
    }

    /// Where the "most people" claim comes from, shown rather than assumed.
    ///
    /// It is a perceptual threshold, not a population distribution, and no
    /// reference in the app claims otherwise.
    @ViewBuilder
    private var reference: some View {
        if let source = surfaced.compactMap(\.reference).first {
            Card(radius: Tokens.rCardSm) {
                VStack(alignment: .leading, spacing: 6) {
                    Overline("Where 'most people' comes from", muted: true)
                    Text(source.source)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    if !source.isPopulationDerived {
                        Text("This is a perceptual threshold rather than a "
                             + "measured distribution of real people.")
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

/// The three-capture enrolment.
///
/// `EnrolmentNoiseFloor` turns "REPEATABILITY: no published data found" into a
/// number the product computes for itself in about forty seconds. This is the
/// screen that asks, and the whole design problem is that the *repositioning*
/// is the protocol — three photos without putting the phone down measure the
/// camera rather than the person, and would report a flatteringly small error.
struct EnrolmentView: View {
    let capturesTaken: Int
    var onCapture: () -> Void
    var onSkip: () -> Void
    var estimates: [PersonalNoise.Estimate]

    private var required: Int { EnrolmentNoiseFloor.requiredCaptures }
    private var isComplete: Bool { capturesTaken >= required }

    var body: some View {
        Screen {
            ScreenTitle(EnrolmentNoiseFloor.title)

            Text(EnrolmentNoiseFloor.body)
                .font(AxisFont.text(15, .medium))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)

            ProgressBar(
                fraction: min(1, Double(capturesTaken) / Double(required)),
                label: "\(capturesTaken) of \(required)")

            if isComplete {
                Card(style: .accent) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(EnrolmentNoiseFloor.completion(estimates))
                            .font(AxisFont.text(15, .medium))
                            .fixedSize(horizontal: false, vertical: true)

                        ForEach(estimates, id: \.measurand) { estimate in
                            HStack {
                                Text(estimate.measurand)
                                    .font(AxisFont.text(13, .medium))
                                Spacer()
                                Text("± \(String(format: "%.3g", estimate.smallestDetectableChange))")
                                    .font(AxisFont.text(13, .semibold))
                                    .monospacedDigit()
                            }
                        }
                    }
                }

                // The interval at three captures spans about a factor of five.
                // That is the honest cost of a forty-second protocol and is
                // shown rather than hidden.
                if let first = estimates.first {
                    Text(String(
                        format: "From three photos this is a rough figure — "
                            + "somewhere between %.3g and %.3g. It sharpens as "
                            + "you keep using Axis.",
                        first.semLowerBound * 2.77, first.semUpperBound * 2.77))
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                PrimaryButton(
                    title: capturesTaken == 0 ? "Take the first" : "Take the next",
                    action: onCapture)
                TextButton(title: EnrolmentNoiseFloor.skip, action: onSkip)
            }
        }
    }
}
