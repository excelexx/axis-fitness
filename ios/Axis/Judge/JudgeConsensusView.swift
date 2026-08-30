import SwiftUI

/// The panel's working, shown.
///
/// A combined verdict with the working thrown away is a verdict nobody can
/// check. "Not enough to tell" and "these two models flatly contradicted each
/// other" are the same string in the data model and completely different facts
/// to the person reading them, and only one of them is worth a second look at
/// the photographs.
///
/// Built as a standalone view rather than folded into a check-in screen so the
/// Face surface can adopt it with one line and without inheriting any of the
/// judge layer's vocabulary. Nothing here reaches back into `AppModel`.
struct JudgeConsensusView: View {
    let consensus: EnsembleJudge.Consensus
    /// Collapsed by default. On a check-in this is supporting material, and a
    /// panel of three expanded by default would push the verdict itself off the
    /// first screen.
    @State private var expanded: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(consensus: EnsembleJudge.Consensus, initiallyExpanded: Bool = false) {
        self.consensus = consensus
        _expanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summaryRow
            if expanded {
                Rectangle()
                    .fill(Tokens.ink.opacity(0.06))
                    .frame(height: 1)
                    .padding(.vertical, 12)
                    .accessibilityHidden(true)
                opinions
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .axisGlass(
            .regular,
            in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous),
            fallback: Tokens.surface
        )
        .axisAnimation(.easeInOut(duration: 0.2), value: expanded)
    }

    // MARK: - Summary

    private var summaryRow: some View {
        Button {
            expanded.toggle()
        } label: {
            HStack(alignment: .center, spacing: 12) {
                marker
                VStack(alignment: .leading, spacing: 2) {
                    Text(consensus.summary)
                        .font(AxisFont.text(14, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .multilineTextAlignment(.leading)
                    Text(expanded ? "Hide what each one said" : "See what each one said")
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.textFaint)
                    .rotationEffect(.degrees(expanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(expanded ? "Collapses the per-model answers" : "Shows each model's answer")
    }

    /// A dot rather than an icon.
    ///
    /// Unanimity, a carried majority and a split are three states, and three
    /// SF Symbols would read as three unrelated things. A single mark that
    /// changes fill says they are points on one scale, which they are.
    private var marker: some View {
        Circle()
            .strokeBorder(Tokens.ink.opacity(0.5), lineWidth: 1.5)
            .background(
                Circle().fill(consensus.isUnanimous ? Tokens.ink.opacity(0.5) : .clear)
            )
            .frame(width: 9, height: 9)
            .accessibilityHidden(true)
    }

    // MARK: - Per-model

    private var opinions: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(consensus.opinions, id: \.judgeId) { opinion in
                opinionRow(opinion)
            }
        }
    }

    private func opinionRow(_ opinion: EnsembleJudge.Opinion) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(displayName(for: opinion.judgeId))
                    .font(AxisFont.text(13, .semibold))
                    .foregroundStyle(opinion.succeeded ? Tokens.ink : Tokens.textFaint)
                if let failure = opinion.failure {
                    Text(failure)
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if let verdict = opinion.verdict {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(phrase(for: verdict.direction))
                        .font(AxisFont.text(13, .semibold))
                        // A dissenting answer is not wrong and is not styled as
                        // wrong. It is the reason the panel is hedging, which
                        // makes it the most informative row on the screen.
                        .foregroundStyle(
                            verdict.direction == consensus.verdict.direction
                                ? Tokens.ink : Tokens.textMuted2
                        )
                    Text(VerdictNarrator.band(for: verdict.confidence).label.lowercased())
                        .font(AxisFont.text(11, .regular))
                        .foregroundStyle(Tokens.textFaint)
                }
            } else {
                Text("no answer")
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textFaint)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Judge identifiers are wire-level strings. Nobody should have to read
    /// `gemini:gemini-3.5-flash-lite` to find out which model dissented.
    private func displayName(for judgeId: String) -> String {
        JudgeModel.catalogue.first { $0.judgeIdentifier == judgeId }?.displayName ?? judgeId
    }

    /// The same vocabulary the headline uses. A row saying "improved" beside a
    /// headline saying "moved toward your goal" would read as two findings.
    private func phrase(for direction: Direction) -> String {
        switch direction {
        case .improved: "toward your goal"
        case .worse: "away from your goal"
        case .unchanged: "no change"
        case .unclear: "could not tell"
        }
    }
}
