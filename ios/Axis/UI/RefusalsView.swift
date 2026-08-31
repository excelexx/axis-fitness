import SwiftUI

/// What Axis will not tell you, and why.
///
/// ## Why a product ships this
///
/// Twenty-six of the 172 questions in
/// `brownfield/expansion/question_corpus.py` cannot be answered from a
/// photograph — the effect is below the measurement error at the horizon people
/// care about, or there is no optical observable at all.
/// `brownfield/reports/CONSUMER_REFRAME.md` §2.1 says what answering them
/// anyway produces:
///
/// > Answering these produces confident noise that users will read as progress.
///
/// Every competitor answers them. That is the differentiator, so it gets a
/// screen rather than a disclaimer: someone who reads this once knows what the
/// numbers elsewhere in the app are worth, and someone who came here after
/// looking for a missing feature finds an explanation instead of a gap.
///
/// ## Why it is grouped by ground and not alphabetically
///
/// "No camera can measure this" and "the change is real but smaller than our
/// error" are different facts and lead somewhere different. Flattening them
/// into one list of polite noes would make the honest cases read as hedging.
/// The order runs from the most surprising ground to the least, because the
/// first group is the one that makes the rest read as knowledge.
struct RefusalsView: View {
    let refusals: [Refusal]

    init(refusals: [Refusal] = RefusalCatalogue.all) {
        self.refusals = refusals
    }

    var body: some View {
        Screen {
            ScreenTitle("What Axis won't tell you")

            Paragraph(
                "Some questions about your own face and body cannot be answered "
                + "from a photograph. Not by this app and not by any other. "
                + "These are those questions, and what to do instead.")

            Paragraph(
                "Every one of them has an app that will answer it confidently. "
                + "That answer is noise, and noise read as progress is worse "
                + "than no answer.")

            // The pair, named. This screen alone reads as a product
            // apologising for itself; the count on the other side is what
            // makes it read as a boundary instead. Both numbers come from the
            // same corpus, which is the only reason either can be trusted.
            Paragraph(
                "There are eighty-four it will attempt, on the "
                + "\"What Axis can try to answer\" screen. Both lists come "
                + "from the same set of 172 real questions, sorted by whether "
                + "a photograph can carry the answer.")

            ForEach(RefusalCatalogue.groundOrder, id: \.rawValue) { ground in
                let group = refusals.filter { $0.ground == ground }
                if !group.isEmpty {
                    section(ground, group)
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ ground: Refusal.Ground, _ group: [Refusal]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(ground.summary)

            ForEach(group) { refusal in
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(refusal.question)
                            .font(AxisFont.text(15, .bold))
                            .fixedSize(horizontal: false, vertical: true)

                        Text(refusal.because)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        // The redirect is visually distinct from the reason.
                        // Someone who reads only one line should read this one:
                        // it is the half that leaves them with something to do,
                        // and a refusal that reads as a dead end sends them to
                        // an app that will answer it badly.
                        Text(refusal.redirect)
                            .font(AxisFont.text(12.5, .semibold))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)

                        if refusal.medical {
                            Chip("ask a clinician")
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        "\(refusal.question). \(refusal.because) \(refusal.redirect)")
                }
            }
        }
    }
}
