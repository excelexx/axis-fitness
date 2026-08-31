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
/// ## The list is derived, not written
///
/// This screen once read from a hand-maintained catalogue that restated the
/// corpus, and a shell script compared the two so they could not drift. Both
/// are gone: `Refusal.all` computes the set from `QuestionCorpus` through the
/// same `reason(for:)` the compiler uses to refuse a typed question, so the
/// screen and the refusal cannot disagree — there is only one of them now.
///
/// ## Why it is grouped by reason and not alphabetically
///
/// "No camera can measure this" and "the change is real but smaller than our
/// error" are different facts and lead somewhere different. Flattening them
/// into one list of polite noes would make the honest cases read as hedging.
/// `Refusal.Reason` is declared from the most surprising ground to the least,
/// and that order is used here, because the first group is the one that makes
/// the rest read as knowledge.
struct RefusalsView: View {
    private let refusals: [(question: Question, response: Refusal.Response)]

    init(corpus: [Question] = QuestionCorpus.all) {
        refusals = Refusal.all(in: corpus).compactMap { question, _ in
            Refusal.response(for: question, corpus: corpus).map { (question, $0) }
        }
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

            ForEach(Refusal.Reason.allCases, id: \.rawValue) { reason in
                let group = refusals.filter { $0.response.reason == reason }
                if !group.isEmpty {
                    section(reason, group)
                }
            }
        }
    }

    @ViewBuilder
    private func section(
        _ reason: Refusal.Reason,
        _ group: [(question: Question, response: Refusal.Response)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // The explanation heads the group rather than repeating inside every
            // card: it is a property of the reason, so per-card it would be the
            // same sentence four times over and would bury the redirect, which
            // is the line that differs and the one worth reading.
            SectionLabel(reason.explanation)

            ForEach(group, id: \.question.id) { entry in
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(entry.question.text)
                            .font(AxisFont.text(15, .bold))
                            .fixedSize(horizontal: false, vertical: true)

                        // Visually distinct from the question. Someone who reads
                        // only one line should read this one: it is the half that
                        // leaves them with something to do, and a refusal that
                        // reads as a dead end sends them to an app that will
                        // answer it badly. Absent where nothing honest is close
                        // enough -- a bad substitute implies it answers the
                        // question that was actually asked.
                        if let instead = entry.response.insteadPrompt {
                            Text(instead)
                                .font(AxisFont.text(12.5, .semibold))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if reason == .medicalClaim {
                            Chip("ask a clinician")
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        [entry.question.text, reason.explanation,
                         entry.response.insteadPrompt]
                            .compactMap { $0 }.joined(separator: ". "))
                }
            }
        }
    }
}
