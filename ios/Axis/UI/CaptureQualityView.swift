import SwiftUI

/// What the capture-quality gate says, in the two places it has to say it.
///
/// There are two, and conflating them is the most common way a quality gate
/// becomes annoying:
///
/// 1. **At capture time**, when something is wrong and fixable. One sentence,
///    one instruction, no numbers. `RetakePrompt`.
/// 2. **Next to a reading**, when a measurement was not taken because the frame
///    could not support it. Shown where the absence is visible, not at capture.
///    `NarrowedScopeNote`.
///
/// `QualityGate.message(for:)` returns nil for a narrowed accept precisely so
/// that case cannot leak into the first surface. The person did nothing wrong
/// and has nothing to fix; telling them at capture time is friction that buys
/// nothing, and `brownfield/reports/CONSUMER_REFRAME.md` puts friction above
/// almost everything.

// MARK: - At capture time

/// One instruction, shown over the camera.
///
/// Deliberately without a score, a percentage, or a metric name. The person
/// needs to know what to do with their hands, and "sharpness 41/100" tells them
/// nothing they can act on. The underlying numbers are kept in the stored
/// `QualityReport` for calibration, which is where they are useful.
struct RetakePrompt: View {
    let defect: QualityMeasure.Defect
    var onRetake: () -> Void
    var onUseAnyway: (() -> Void)?

    var body: some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 12) {
                Overline(defect.label)

                Text(defect.remedy)
                    .font(AxisFont.text(15, .medium))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)

                PrimaryButton(title: "Try again", action: onRetake)

                // An escape hatch, always. A gate with no way past it turns a
                // false positive into an unusable app, and this module's own
                // thresholds are calibrated against a synthetic fixture rather
                // than photographs — so false positives are not hypothetical.
                if let onUseAnyway {
                    TextButton(title: "Use this photo anyway", action: onUseAnyway)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(defect.label). \(defect.remedy)")
    }
}

// MARK: - Next to a reading

/// Why a measurement is missing from a set of results.
///
/// Shown where the gap is, so the explanation arrives at the moment the
/// question does. Phrased as a fact about the photograph rather than as a
/// failure by the person: "there was a shadow across your cheek" is
/// actionable next time and blames nobody.
struct NarrowedScopeNote: View {
    let blocked: [QualityMeasure.Measurand]
    let cause: QualityMeasure.Defect?

    var body: some View {
        if blocked.isEmpty {
            EmptyView()
        } else {
            Card(style: .plain, radius: Tokens.rCardSm) {
                VStack(alignment: .leading, spacing: 8) {
                    Overline("Not measured this time", muted: true)

                    Text(sentence)
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    if let cause {
                        Text(cause.remedy)
                            .font(AxisFont.text(13, .semibold))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// Names the measurements rather than counting them.
    ///
    /// "3 measurements unavailable" is a smaller sentence and a worse one — the
    /// person cannot tell whether the thing they came to check is among them.
    private var sentence: String {
        let names = blocked
            .sorted { $0.rawValue < $1.rawValue }
            .map(\.label)
        let list: String
        switch names.count {
        case 1:
            list = names[0]
        case 2:
            list = "\(names[0]) and \(names[1])"
        default:
            list = names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
        }
        let verb = names.count == 1 ? "was" : "were"
        guard let cause else {
            return "\(list) \(verb) not read from this photo."
        }
        return "\(list) \(verb) not read from this photo: \(cause.label.lowercased())."
    }
}

// MARK: - The whole report, for diagnostics

/// Everything the gate measured, for a support or developer screen.
///
/// Not shown to people in normal use. It exists because a stored `QualityReport`
/// is the raw material for `QualityCalibration`, and being able to look at one
/// is how anyone would ever notice a metric behaving strangely before the
/// calibration has enough data to prove it.
struct QualityReportDetail: View {
    let report: QualityReport

    var body: some View {
        Screen {
            ScreenTitle("Capture quality")

            if report.isUnassessed {
                Notice(text: "This capture was taken before Axis measured "
                       + "capture quality, so there is nothing to show.")
            } else {
                if report.activeFindings.isEmpty {
                    Card(style: .tint) {
                        Text("Nothing wrong was found with this photo.")
                            .font(AxisFont.text(15, .medium))
                    }
                } else {
                    SectionLabel("Findings")
                    ForEach(report.activeFindings, id: \.defect) { finding in
                        Card(radius: Tokens.rCardSm) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(finding.defect.label)
                                        .font(AxisFont.text(14, .semibold))
                                    Spacer()
                                    Chip(finding.severity == .disqualifying
                                         ? "blocking" : "marginal")
                                }
                                // The number and the boundary, so a finding can
                                // be argued with. A gate that reports only a
                                // severity is unfalsifiable.
                                Text(String(format: "%@ %.4g (threshold %.4g)",
                                            finding.metric, finding.value, finding.threshold))
                                    .font(AxisFont.text(12, .medium))
                                    .foregroundStyle(Tokens.textFaint)
                            }
                        }
                    }
                }

                if !report.blockedMeasurands.isEmpty {
                    NarrowedScopeNote(
                        blocked: Array(report.blockedMeasurands),
                        cause: report.activeFindings.first?.defect)
                }

                SectionLabel("Measured")
                ForEach(report.statistics.keys.sorted(), id: \.self) { key in
                    HStack {
                        Text(key)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted)
                        Spacer()
                        Text(String(format: "%.4g", report.statistics[key] ?? 0))
                            .font(AxisFont.text(12, .semibold))
                            .monospacedDigit()
                    }
                }

                Text("Measured at \(report.workingEdge)px. These numbers are "
                     + "kept so the capture checks can be re-checked later "
                     + "against how much your readings actually move.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
