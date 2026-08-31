import SwiftUI

/// Asking Axis a question, and being told honestly what it can do about it.
///
/// ## The screen the corpus implies
///
/// `QuestionCorpus` classifies 172 questions and finds that 26 must never be
/// answered, 97 pass the MVP filter, and 13 are answerable on this build. A
/// screen that only surfaced the 13 would be a smaller and much less honest
/// product than one that takes any question and says which of the four it is.
///
/// So this screen has four outcomes and treats them as equals:
///
/// 1. **A plan** — here is what will be measured and what you will get.
/// 2. **A refusal** — this cannot be answered, here is why, here is a close
///    question that can.
/// 3. **A clarification** — the corpus flags 54 questions as ambiguous, and
///    guessing between "is my skin better" meaning breakouts, redness or tone
///    would produce a confident answer to a question nobody asked.
/// 4. **Unrecognised** — nothing matched well enough, here are the nearest
///    things.
///
/// The fourth is the one most products get wrong by silently answering the
/// closest match. `QuestionMatcher` has a floor for that reason, and this
/// screen shows suggestions rather than picking one.
struct AskView: View {
    @State private var text: String = ""
    @State private var result: QuestionCompiler.Result?
    @State private var chosenClarification: String?

    var onRun: ((MeasurementPlan) -> Void)?

    init(onRun: ((MeasurementPlan) -> Void)? = nil) {
        self.onRun = onRun
    }

    var body: some View {
        Screen {
            ScreenTitle("What do you want to know?")

            Paragraph(
                "Ask in your own words. Axis will tell you what it would "
                + "measure — or that it cannot answer, which is often the "
                + "honest reply.")

            FieldCard(label: "Your question") {
                TextField("are my calves getting bigger", text: $text)
                    .onSubmit(compile)
            }

            PrimaryButton(title: "Ask", action: compile)
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)

            if let result {
                switch result {
                case .plan(let plan):
                    planSection(plan)
                case .refused(let refusal):
                    refusalSection(refusal)
                case .needsClarification(let question, let options):
                    clarificationSection(question, options)
                case .unrecognised(let suggestions):
                    unrecognisedSection(suggestions)
                }
            } else {
                examples
            }
        }
    }

    private func compile() {
        chosenClarification = nil
        result = QuestionCompiler.compile(text: text)
    }

    // MARK: - A plan

    private func planSection(_ plan: MeasurementPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("What Axis would measure")

            Card(style: .accent) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(plan.measurands, id: \.self) { measurand in
                        Text(measurand.label)
                            .font(AxisFont.text(15, .semibold))
                    }

                    Text("You would get \(plan.output.label).")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)

                    if let horizon = plan.horizon {
                        Text("A change would take about \(Self.humanise(horizon)) to show.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    } else {
                        // The bilateral case, and worth saying out loud: it is
                        // the only kind of answer that needs no history.
                        Text("Answerable from one photo, right now.")
                            .font(AxisFont.text(13, .semibold))
                    }
                }
            }

            captureSection(plan)

            // Caveats are shown, never collapsed into an icon. Each one changes
            // how the number should be read, and a plan that carries them
            // without showing them has laundered its own limitations.
            if !plan.caveats.isEmpty {
                SectionLabel("Worth knowing")
                ForEach(plan.caveats, id: \.self) { caveat in
                    Card(style: caveat.isBlocking ? .tint : .plain, radius: Tokens.rCardSm) {
                        Text(caveat.text)
                            .font(AxisFont.text(13, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if plan.isRunnable, let onRun {
                PrimaryButton(title: "Measure it") { onRun(plan) }
            } else if !plan.isRunnable {
                Notice(text: "Axis cannot measure this one yet. It is on the list.")
            }
        }
    }

    private func captureSection(_ plan: MeasurementPlan) -> some View {
        Card(radius: Tokens.rCardSm) {
            VStack(alignment: .leading, spacing: 6) {
                Overline("What you would do", muted: true)
                Text(Self.describe(plan.captureProtocol))
                    .font(AxisFont.text(13, .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - A refusal

    /// A refusal that offers nothing gets rephrased and asked again, so this
    /// leads with the reason and ends with something Axis can actually do.
    private func refusalSection(_ refusal: Refusal.Response) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(refusal.headline)
                        .font(AxisFont.text(17, .semibold))
                        .fixedSize(horizontal: false, vertical: true)

                    if let detail = refusal.detail {
                        Text(detail)
                            .font(AxisFont.text(14, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let prompt = refusal.insteadPrompt,
               let id = refusal.insteadQuestionID,
               let alternative = QuestionCorpus.question(id: id) {
                SectionLabel("Instead")
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(prompt)
                            .font(AxisFont.text(14, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                        QuietButton(title: "Ask that one") {
                            text = alternative.text
                            compile()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Clarification

    /// The corpus flags 54 questions as needing the compiler to ask rather than
    /// guess. "Is my skin better" is three different measurements, and picking
    /// one would produce a confident answer to a question nobody asked.
    private func clarificationSection(
        _ question: Question,
        _ options: [String]
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Which did you mean?")
            Paragraph(question.text)

            ForEach(options, id: \.self) { option in
                QuietButton(title: option) { chosenClarification = option }
            }

            if let chosenClarification {
                Card(style: .accent, radius: Tokens.rCardSm) {
                    Text("Axis will measure: \(chosenClarification.lowercased()).")
                        .font(AxisFont.text(14, .semibold))
                }
                let plan = QuestionCompiler.plan(for: question)
                planSection(plan)
            }
        }
    }

    // MARK: - Unrecognised

    /// Silently answering the closest match is how a product produces a
    /// confident measurement of the wrong thing.
    private func unrecognisedSection(_ suggestions: [Question]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Card(style: .tint) {
                Text("Axis did not recognise that one.")
                    .font(AxisFont.text(16, .semibold))
            }
            if !suggestions.isEmpty {
                SectionLabel("Did you mean")
                ForEach(suggestions, id: \.id) { suggestion in
                    QuietButton(title: suggestion.text) {
                        text = suggestion.text
                        compile()
                    }
                }
            }
        }
    }

    // MARK: - Examples

    /// Drawn from what this build can actually answer, so the first thing a
    /// person taps works.
    private var examples: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Things Axis can answer today")
            ForEach(Array(QuestionCorpus.answerableToday.prefix(5)), id: \.id) { question in
                QuietButton(title: question.text) {
                    text = question.text
                    compile()
                }
            }
        }
    }

    // MARK: - Formatting

    static func humanise(_ interval: TimeInterval) -> String {
        let days = Int((interval / 86_400).rounded())
        if days >= 365 { return "\(days / 365) year\(days / 365 == 1 ? "" : "s")" }
        if days >= 60 { return "\(days / 30) months" }
        if days >= 14 { return "\(days / 7) weeks" }
        return "\(days) days"
    }

    static func describe(_ captureProtocol: Measurand.CaptureProtocol) -> String {
        var parts: [String] = []
        parts.append(captureProtocol.views.count == 1
            ? "One photo, facing the camera."
            : "\(captureProtocol.views.count) photos: \(captureProtocol.views.joined(separator: ", ")).")
        if captureProtocol.requiresNeutralExpression {
            parts.append("Keep a neutral expression — a smile moves the skin being measured.")
        }
        if captureProtocol.requiresMetricScale {
            parts.append("Include something of a known size in the frame.")
        }
        if let hours = captureProtocol.minimumHoursSinceExercise {
            parts.append("Not within \(Int(hours)) hours of training.")
        }
        if let window = captureProtocol.requiredHourWindow {
            parts.append("Between \(window.lowerBound):00 and \(window.upperBound):00, "
                + "since this changes through the day.")
        }
        return parts.joined(separator: " ")
    }
}
