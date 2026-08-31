import Foundation

/// Turns a question into an executable measurement plan, or into a refusal.
///
/// ## Why this is a lookup and not a model
///
/// `brownfield/capabilities/compiler/MEASUREMENT_COMPILER.md` surveys the
/// obvious approach — an LLM with constrained decoding emitting a plan object —
/// and reaches a verdict that decides this file's shape. Its §1:
///
/// > the number I hunt for throughout is not "does the model understand the
/// > question" but **"does it emit the same plan, grounded on the same physical
/// > target, on re-ask, on a different day, on a slightly different photo."**
/// > That number is essentially absent from the literature. That absence is the
/// > single most important finding in this dossier.
///
/// A protocol that varies between re-asks produces a metric that changes for
/// reasons unrelated to the body, which is the one failure this product cannot
/// survive. So the compiler is deterministic: a corpus lookup, a lexicon match,
/// and a fixed set of rules. The same words produce the same plan, byte for
/// byte, forever.
///
/// That is a real cost. It cannot understand a question nobody anticipated, and
/// it will map an unfamiliar phrasing to nothing rather than to a guess. The
/// dossier's ADOPT verdict for Anthropic tool use is explicitly scoped to
/// "authoring-time / opt-in cloud tier only" — a model may help *write* corpus
/// entries, and must not be in the loop when one is executed.
///
/// ## The order of operations matters
///
/// Refuse first, then plan. Building a plan and then discarding it wastes
/// nothing but invites a later refactor to show the plan alongside the refusal,
/// and a refusal that displays the measurement it declined to make is not a
/// refusal.
enum QuestionCompiler {

    enum Result: Sendable, Equatable {
        case plan(MeasurementPlan)
        case refused(Refusal.Response)
        /// Nothing in the corpus matches, and guessing is not allowed.
        case unrecognised(suggestions: [Question])
        /// The corpus is ambiguous and the person must choose.
        ///
        /// The `clar` axis: 54 of 172 questions are flagged as needing the
        /// compiler to ask rather than guess. "Is my skin better" is three
        /// different measurements.
        case needsClarification(question: Question, options: [String])
    }

    /// Compile a corpus question directly.
    static func compile(
        _ question: Question,
        corpus: [Question] = QuestionCorpus.all
    ) -> Result {
        if let refusal = Refusal.response(for: question, corpus: corpus) {
            return .refused(refusal)
        }
        if question.needsClarification {
            return .needsClarification(
                question: question,
                options: clarifications(for: question))
        }
        return .plan(plan(for: question))
    }

    /// Compile from free text.
    ///
    /// Matching is `QuestionMatcher`'s job; this exists so callers have one
    /// entry point and so the "unrecognised" path is handled in the same place
    /// as the others.
    static func compile(
        text: String,
        corpus: [Question] = QuestionCorpus.all
    ) -> Result {
        let matches = QuestionMatcher.match(text, in: corpus)
        guard let best = matches.first, best.score >= QuestionMatcher.acceptThreshold else {
            return .unrecognised(suggestions: Array(matches.prefix(3).map(\.question)))
        }
        return compile(best.question, corpus: corpus)
    }

    // MARK: - Planning

    static func plan(for question: Question) -> MeasurementPlan {
        let measurands = self.measurands(for: question)
        return MeasurementPlan(
            questionID: question.id,
            measurands: measurands,
            output: output(for: question),
            captureProtocol: captureProtocol(for: question),
            horizon: horizon(for: question),
            caveats: caveats(for: question))
    }

    /// What to measure.
    ///
    /// Bilateral questions produce two measurands — the target and its mirror —
    /// because the comparison *is* the measurement, and a plan that measured
    /// one side and compared it to history would be answering a different and
    /// much harder question.
    static func measurands(for question: Question) -> [Measurand] {
        let anatomy = QuestionLexicon.anatomy(for: question)
        // `recordedProperty`, not `property`: a scale-free question measures a
        // ratio of lengths rather than a length, and the distinction changes
        // the shape of the record. See QuestionLexicon.recordedProperty.
        let property = QuestionLexicon.recordedProperty(for: question)
        let unit = QuestionLexicon.unit(for: property, question: question)
        let isBilateral = question.primitives.contains(.bilateralComparison)

        let laterality: TargetIdentity.Laterality =
            (isBilateral && anatomy.isPaired) ? .left : .midline

        let base = Measurand(
            property: property,
            target: TargetIdentity(anatomy: anatomy, laterality: laterality),
            unit: unit,
            stationarity: question.stationarity,
            captureProtocol: captureProtocol(for: question))

        if isBilateral, let mirrored = base.contralateral {
            return [base, mirrored]
        }
        return [base]
    }

    static func output(for question: Question) -> MeasurementPlan.Output {
        if question.primitives.contains(.bilateralComparison),
           QuestionLexicon.anatomy(for: question).isPaired {
            return .bilateralDifference
        }
        switch question.metric {
        case .ordinalOnly:
            // A five-point photonumeric scale, which is what the literature
            // actually validates for these.
            return .bucket(labels: ["none", "slight", "mild", "moderate", "marked"])
        case .none:
            return .bucket(labels: [])
        case .established, .constructed:
            // Direction rather than a raw number wherever a change over time is
            // the question, per STATE.md item 4 and the consumer reframe:
            // directional correctness beats exact accuracy.
            return question.horizon.contains("cross-sectional")
                ? .quantity
                : .direction(higherIsBetter: QuestionLexicon.higherIsBetter(question))
        }
    }

    static func captureProtocol(for question: Question) -> Measurand.CaptureProtocol {
        Measurand.CaptureProtocol(
            views: QuestionLexicon.views(for: question),
            requiresNeutralExpression: QuestionLexicon.needsNeutralExpression(question),
            requiresMetricScale: question.scale == .metricScale,
            minimumHoursSinceExercise: QuestionLexicon.exerciseGate(question),
            requiredHourWindow: question.stationarity == .ephemeral ? 6...10 : nil)
    }

    /// The horizon in seconds, parsed from the corpus's own phrasing.
    ///
    /// Returns nil for "single session" and "cross-sectional" — those questions
    /// are answered from one capture and have no horizon, which is a different
    /// thing from a short one.
    static func horizon(for question: Question) -> TimeInterval? {
        let text = question.horizon.lowercased()
        if text.contains("single session") || text.contains("cross-sectional") { return nil }
        if text.contains("any") { return nil }

        let scanner = text.split(whereSeparator: { !$0.isNumber && $0 != "." })
        guard let number = scanner.first.flatMap({ Double($0) }) else { return nil }

        if text.contains("yr") || text.contains("year") { return number * 365 * 86_400 }
        if text.contains("mo") { return number * 30 * 86_400 }
        if text.contains("wk") || text.contains("week") { return number * 7 * 86_400 }
        if text.contains("d") { return number * 86_400 }
        return nil
    }

    static func caveats(for question: Question) -> [MeasurementPlan.Caveat] {
        var found: [MeasurementPlan.Caveat] = []
        if question.signalToNoise == .marginal { found.append(.marginalSignal) }
        if question.metric == .ordinalOnly { found.append(.ordinalOnly) }
        if question.metric == .constructed { found.append(.unvalidatedMetric) }
        if question.regulatory == .boundary { found.append(.regulatoryBoundary) }
        if question.safety == .appearanceAnxiety { found.append(.sensitiveSubject) }
        if question.reachability == .mirror || question.reachability == .helper {
            found.append(.needsAssistance)
        }
        if question.stationarity == .ephemeral { found.append(.diurnal) }
        if QuestionLexicon.exerciseGate(question) != nil { found.append(.exerciseConfounded) }
        // Last, so it sorts to the end of a list and reads as the conclusion.
        if !question.primitivesAvailable { found.append(.primitiveNotImplemented) }
        return found
    }

    /// What to ask when the corpus flags the question as ambiguous.
    static func clarifications(for question: Question) -> [String] {
        QuestionLexicon.clarificationOptions(for: question)
    }
}
