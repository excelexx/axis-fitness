import Foundation

/// Named alternatives to the shipping prompt, for measuring how much of a
/// verdict comes from the model and how much comes from the question.
///
/// `docs/JUDGE.md` states that the prompt is the measuring instrument, and
/// `JudgePrompt.version` exists so verdicts written under different prompts are
/// not silently compared. Both are correct and neither is testable: there has
/// never been a way to ask the same model the same pair under two phrasings and
/// see how far the answer moves.
///
/// That number matters more than it sounds. If swapping two sentences of the
/// prompt changes the verdict as often as swapping the model does, then the
/// bake-off in `brownfield/benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` is measuring
/// prompt sensitivity while believing it is measuring model quality — and the
/// default-model decision would rest on the wrong variable.
///
/// **These variants are for measurement only.** They are never used for a real
/// check-in: `JudgeFactory` does not consult them, and every verdict a person
/// sees is produced under `JudgePrompt.text` at `JudgePrompt.version`.
enum JudgePromptVariant: String, CaseIterable, Identifiable, Sendable {
    /// The shipping prompt. Always the control.
    case shipping

    /// Same rules, no explanation of why they exist. Tests whether the model
    /// needs the reasoning or only the instruction.
    case terse

    /// The rules without the explicit confound list. Tests how much of the
    /// confound resistance comes from naming lighting, angle, distance and
    /// expression rather than from the model's own judgement.
    case withoutConfoundList

    /// Without the instruction to prefer `unchanged`. Tests whether the model
    /// invents change when not told that most short intervals show nothing —
    /// the single most load-bearing sentence in the shipping prompt.
    case withoutUnchangedPreference

    /// No goal, no interval, no target framing beyond the bare question. The
    /// floor: what the model does with almost no scaffolding.
    case bare

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .shipping: "Shipping (control)"
        case .terse: "Rules only"
        case .withoutConfoundList: "No confound list"
        case .withoutUnchangedPreference: "No unchanged preference"
        case .bare: "Bare question"
        }
    }

    /// What a difference against the control would mean. Stated so a result is
    /// interpreted rather than merely observed.
    var hypothesis: String {
        switch self {
        case .shipping:
            "The control. Every other variant is read as a difference from this."
        case .terse:
            "If this matches the control, the explanations are for us, not the model."
        case .withoutConfoundList:
            "If false positives rise, the confound list is doing the work — not the model."
        case .withoutUnchangedPreference:
            "If change is reported more often, the model defaults to finding something."
        case .bare:
            "The floor. A large gap here is the value of the whole prompt."
        }
    }

    func text(for request: CompareRequest) -> String {
        switch self {
        case .shipping:
            return JudgePrompt.text(for: request)
        case .terse:
            return Self.terseText(for: request)
        case .withoutConfoundList:
            return Self.text(for: request, omitting: [.confoundList])
        case .withoutUnchangedPreference:
            return Self.text(for: request, omitting: [.unchangedPreference])
        case .bare:
            return Self.bareText(for: request)
        }
    }

    // MARK: - Construction

    private enum Omission {
        case confoundList
        case unchangedPreference
    }

    /// Built by removing lines from the shipping prompt rather than by writing
    /// a new one, so a variant differs from the control in exactly the stated
    /// way. Two independently written prompts would differ in a hundred ways
    /// and the result would be uninterpretable.
    private static func text(
        for request: CompareRequest,
        omitting omissions: Set<Omission>
    ) -> String {
        var lines = JudgePrompt.text(for: request).components(separatedBy: "\n")

        if omissions.contains(.confoundList) {
            lines = drop(
                from: lines,
                startingWith: "- Differences in lighting, angle, distance",
                continuationCount: 1
            )
        }
        if omissions.contains(.unchangedPreference) {
            lines = drop(
                from: lines,
                startingWith: "- Prefer \"unchanged\"",
                continuationCount: 0
            )
        }
        return lines.joined(separator: "\n")
    }

    /// Removes a bullet and its wrapped continuation lines. Continuations are
    /// identified by count rather than by indentation, because the shipping
    /// prompt's wrapping is hand-placed and could change.
    private static func drop(
        from lines: [String],
        startingWith prefix: String,
        continuationCount: Int
    ) -> [String] {
        guard let index = lines.firstIndex(where: { $0.hasPrefix(prefix) }) else {
            return lines
        }
        var result = lines
        let end = min(index + continuationCount, result.count - 1)
        result.removeSubrange(index...end)
        return result
    }

    private static func terseText(for request: CompareRequest) -> String {
        [
            "Compare two photographs of the same part of one person, taken at different times.",
            "Judge only: \(request.target).",
            "First image is earlier, second is newer.",
            "",
            "- Ignore attractiveness, mood, grooming, background.",
            "- Lighting, angle, distance, expression and wetness are not change.",
            "- Prefer \"unchanged\".",
            "- magnitude is \"none\" when direction is \"unchanged\" or \"unclear\".",
            "- At most 3 items each in evidence and confounds, under 12 words each.",
        ].joined(separator: "\n")
    }

    private static func bareText(for request: CompareRequest) -> String {
        [
            "Two photographs of the same part of one person, taken at different times.",
            "Did \(request.target) get better, worse, or stay the same?",
        ].joined(separator: "\n")
    }
}

/// Runs one pair through one model under several prompts.
///
/// The mirror of `JudgeEvaluation`, which holds the prompt fixed and varies the
/// model. Together they separate the two variables that a naive bake-off
/// conflates.
enum JudgePromptEvaluation {

    struct Attempt: Identifiable, Equatable {
        let variant: JudgePromptVariant
        let verdict: Verdict?
        let failure: String?

        var id: String { variant.rawValue }
        var answered: Bool { verdict != nil }
    }

    struct Comparison: Equatable {
        let attempts: [Attempt]

        var control: Attempt? {
            attempts.first { $0.variant == .shipping }
        }

        var answered: [Attempt] { attempts.filter(\.answered) }

        /// Variants whose direction differs from the control's. The measurement
        /// this whole type exists for.
        var divergent: [Attempt] {
            guard let controlDirection = control?.verdict?.direction else { return [] }
            return answered.filter {
                $0.variant != .shipping && $0.verdict?.direction != controlDirection
            }
        }

        /// True when the phrasing did not move the answer at all.
        var stable: Bool {
            answered.count > 1 && divergent.isEmpty
        }

        var headline: String {
            guard control?.verdict != nil else {
                return "The control prompt did not answer, so there is nothing to compare against."
            }
            guard answered.count > 1 else {
                return "Only the control answered."
            }
            if divergent.isEmpty {
                return "All \(answered.count) phrasings gave the same direction."
            }
            return """
                \(divergent.count) of \(answered.count - 1) alternative phrasings changed the \
                direction. The wording is doing part of the work.
                """
        }
    }

    /// Sequential, not concurrent.
    ///
    /// `JudgeEvaluation` runs providers concurrently because they are
    /// independent services. These calls all hit one provider, and firing five
    /// at once is the fastest way to be rate limited by it — which would
    /// produce failures that look like variant differences.
    static func compare(
        _ request: CompareRequest,
        makeJudge: @escaping (@escaping @Sendable (CompareRequest) -> String) -> VisualJudge,
        variants: [JudgePromptVariant] = JudgePromptVariant.allCases
    ) async -> Comparison {
        var attempts: [Attempt] = []

        for variant in variants {
            // A judge per variant, differing only in the question it asks.
            let judge = makeJudge { variant.text(for: $0) }
            do {
                let verdict = try await judge.compare(request)
                attempts.append(Attempt(variant: variant, verdict: verdict, failure: nil))
            } catch {
                attempts.append(
                    Attempt(
                        variant: variant,
                        verdict: nil,
                        failure: error.localizedDescription
                    )
                )
            }
        }

        return Comparison(attempts: attempts)
    }

    /// Builds a variant-carrying judge for the provider a model belongs to.
    ///
    /// Deliberately not routed through `JudgeFactory`: the factory builds the
    /// judge a person's verdicts are produced with, and a prompt override must
    /// never reach it.
    @MainActor
    static func judgeFactory(
        model: JudgeModel,
        accountID: String
    ) -> ((@escaping @Sendable (CompareRequest) -> String) -> VisualJudge)? {
        guard let key = JudgeCredentials.key(for: model.provider, accountID: accountID) else {
            return nil
        }
        return { promptText in
            switch model.provider {
            case .gemini:
                GeminiJudge(apiKey: key, model: model.identifier, promptText: promptText)
            case .openAI:
                OpenAIJudge(apiKey: key, model: model.identifier, promptText: promptText)
            case .anthropic:
                ClaudeJudge(apiKey: key, model: model.identifier, promptText: promptText)
            }
        }
    }
}
