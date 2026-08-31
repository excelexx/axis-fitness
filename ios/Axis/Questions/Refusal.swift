import Foundation

/// What to say when the honest answer is that this cannot be measured.
///
/// ## The brief
///
/// `brownfield/STATE.md`, next actions, item 5:
///
/// > Refusal list for the ~15% undetectable set, phrased as redirect not
/// > rejection.
///
/// The 15% is exact: 26 of the corpus's 172 questions have
/// `signalToNoise == .undetectable`, meaning the effect being asked about is
/// smaller than the measurement noise. For those, an answer is not a rough
/// answer or a best effort — it is a report of a measurement that does not
/// exist, and it will read to the person as a real trend.
///
/// ## Why redirect rather than reject
///
/// Two reasons, and only the first is about kindness.
///
/// The second is that **a bare refusal teaches nothing and gets retried.**
/// Someone told "Axis cannot measure that" will rephrase and ask again, and a
/// product that then answers the rephrasing has a refusal that is decorative.
/// A redirect has to name the *reason* — no mechanism, too small to see, wrong
/// instrument, changes hourly — because the reason is what tells the person
/// whether rephrasing would help.
///
/// ## The categories are the reasons, not the topics
///
/// `Reason` is deliberately about measurement physics rather than subject
/// matter. "Am I better looking than last year" and "did I lose muscle on my
/// cut" are refused for completely different reasons and need completely
/// different replacements, and a taxonomy organised by topic would give them
/// the same sentence.
enum Refusal {

    /// Why a question cannot be answered.
    enum Reason: String, Codable, Sendable, CaseIterable, Equatable {
        /// The effect is real but smaller than the noise floor.
        ///
        /// The largest class. "Has my nose gotten smaller" — no mechanism, so
        /// the effect is zero and the noise is not.
        case belowNoiseFloor

        /// The thing asked about does not change on the timescale asked about.
        ///
        /// Adult midface height is static. Asking whether it grew in a year is
        /// a well-formed question with a known answer of no.
        case noMechanism

        /// A camera is the wrong instrument entirely.
        ///
        /// Transepidermal water loss, skin elasticity, inter-recti distance,
        /// fat versus water. Not a limitation of this app.
        case notVisible

        /// The target changes faster than captures can be compared.
        case ephemeralTarget

        /// Ground truth is other people's perception, not a property of the
        /// person.
        ///
        /// "Do I look better than last year, honestly." There is no
        /// measurement, because the question is not about the body.
        case subjectiveGroundTruth

        /// Answering would be a medical claim.
        case medicalClaim

        /// The site cannot be photographed by the person asking.
        case unreachable

        /// Answering is more likely to harm than help.
        ///
        /// The `safety == .highRisk` set. This one is not about whether the
        /// measurement is possible — sometimes it is — and it is the only
        /// reason here where a better instrument would not change the answer.
        case harmfulToAnswer

        var explanation: String {
            switch self {
            case .belowNoiseFloor:
                return "Any real change here is smaller than the difference "
                    + "between two photos of you taken a minute apart."
            case .noMechanism:
                return "This does not actually change over that kind of period."
            case .notVisible:
                return "This cannot be seen in a photograph at all — it needs a "
                    + "different kind of instrument."
            case .ephemeralTarget:
                return "This changes over hours, so two photos taken at "
                    + "different times are not comparable."
            case .subjectiveGroundTruth:
                return "There is no measurement for this — the answer lives in "
                    + "other people's impressions rather than in your body."
            case .medicalClaim:
                return "Answering this would be a medical opinion, which Axis "
                    + "is not able to give."
            case .unreachable:
                return "This part of the body cannot be photographed "
                    + "consistently enough to measure."
            case .harmfulToAnswer:
                return "Axis does not track this one."
            }
        }

        /// Whether saying more would help.
        ///
        /// False for `harmfulToAnswer`: explaining at length why a question
        /// about a child's body or a body-dysmorphia-adjacent measurement is
        /// declined invites negotiation. A short, unapologetic no is kinder
        /// and holds.
        var deservesDetail: Bool { self != .harmfulToAnswer }
    }

    /// A refusal, and what to offer instead.
    struct Response: Sendable, Equatable {
        let reason: Reason
        /// One sentence, shown first.
        let headline: String
        /// The explanation, where one helps.
        let detail: String?
        /// A question Axis *can* answer that is close to what was asked.
        ///
        /// The redirect. Nil where nothing honest is close enough — offering a
        /// bad substitute is worse than offering none, because it implies the
        /// substitute answers the original question.
        let insteadQuestionID: String?
        let insteadPrompt: String?
    }

    /// Build a refusal for a corpus question.
    ///
    /// - Parameter corpus: passed in rather than read from the global, so the
    ///   redirect search is testable against a small fixture set.
    static func response(
        for question: Question,
        corpus: [Question] = QuestionCorpus.all
    ) -> Response? {
        guard let reason = reason(for: question) else { return nil }
        let alternative = redirect(for: question, reason: reason, corpus: corpus)
        return Response(
            reason: reason,
            headline: headline(for: question, reason: reason),
            detail: reason.deservesDetail ? reason.explanation : nil,
            insteadQuestionID: alternative?.id,
            insteadPrompt: alternative.map { prompt(for: $0) })
    }

    /// Why this question is refused, or nil if it is not.
    ///
    /// Ordered: safety first, then legality, then physics. A question that is
    /// both high-risk and unmeasurable is refused on the safety ground, because
    /// that is the one that does not change if the instrument improves.
    static func reason(for question: Question) -> Reason? {
        if question.safety == .highRisk && question.domain == .paediatric {
            return .harmfulToAnswer
        }
        if question.regulatory == .medicalDevice { return .medicalClaim }
        if question.visibility == .notVisible && question.dimensionality != .nonImaging {
            return .notVisible
        }
        if question.metric == .none { return .subjectiveGroundTruth }
        if question.reachability == .impossible { return .unreachable }
        guard question.signalToNoise == .undetectable else { return nil }
        if question.stationarity == .ephemeral { return .ephemeralTarget }
        // The corpus's notes distinguish "no mechanism" from "too small to
        // see", and the difference matters to the person: one means never, the
        // other means not with a phone.
        if let note = question.note?.lowercased(),
           note.contains("no mechanism") || note.contains("is static")
            || note.contains("effect zero") {
            return .noMechanism
        }
        return .belowNoiseFloor
    }

    /// The headline sentence.
    ///
    /// Names the thing asked about rather than saying "this question", so it
    /// does not read as a form rejection.
    static func headline(for question: Question, reason: Reason) -> String {
        switch reason {
        case .harmfulToAnswer:
            return "Axis does not measure this."
        case .medicalClaim:
            return "That is a question for a clinician, not a camera."
        case .subjectiveGroundTruth:
            return "There is no honest measurement for that one."
        case .notVisible:
            return "A photo cannot see that."
        case .unreachable:
            return "That is not somewhere a phone can photograph consistently."
        case .ephemeralTarget:
            return "That changes too fast to track."
        case .noMechanism:
            return "That does not really change."
        case .belowNoiseFloor:
            return "That change would be too small to see."
        }
    }

    /// The closest question Axis can actually answer.
    ///
    /// Searches the same domain first, then anything, for a question that is
    /// detectable, needs no more capture friction, and shares a measurement
    /// primitive with the one asked. Sharing a primitive is what makes it a
    /// *redirect* rather than a change of subject: the person gets an answer
    /// built from the same kind of measurement they were reaching for.
    static func redirect(
        for question: Question,
        reason: Reason,
        corpus: [Question]
    ) -> Question? {
        // Not for safety refusals. Offering an alternative measurement to
        // someone whose question was declined on safety grounds is exactly the
        // negotiation the refusal exists to avoid.
        guard reason != .harmfulToAnswer else { return nil }

        func candidates(_ pool: [Question]) -> [Question] {
            pool.filter { candidate in
                candidate.id != question.id
                    && candidate.signalToNoise == .detectable
                    && candidate.captureCost <= question.captureCost
                    && candidate.regulatory != .medicalDevice
                    && candidate.safety != .highRisk
                    && candidate.reachability != .helper
                    && candidate.primitivesAvailable
            }
        }

        let sameDomain = candidates(corpus.filter { $0.domain == question.domain })
        let sharingPrimitive = sameDomain.filter {
            !Set($0.primitives).isDisjoint(with: Set(question.primitives))
        }
        if let best = sharingPrimitive.min(by: { $0.captureCost < $1.captureCost }) {
            return best
        }
        if let best = sameDomain.min(by: { $0.captureCost < $1.captureCost }) {
            return best
        }
        return candidates(corpus).min(by: { $0.captureCost < $1.captureCost })
    }

    /// How to offer the alternative.
    static func prompt(for question: Question) -> String {
        "Axis can answer this instead: \"\(question.text)\""
    }

    // MARK: - Coverage

    /// Every corpus question that would be refused, with its reason.
    ///
    /// Exposed so the refusal set is inspectable as a whole rather than only
    /// question by question. A refusal policy nobody can see the shape of is a
    /// policy that drifts.
    static func all(in corpus: [Question] = QuestionCorpus.all) -> [(Question, Reason)] {
        corpus.compactMap { question in
            reason(for: question).map { (question, $0) }
        }
    }

    static func distribution(in corpus: [Question] = QuestionCorpus.all) -> [Reason: Int] {
        var counts: [Reason: Int] = [:]
        for (_, reason) in all(in: corpus) { counts[reason, default: 0] += 1 }
        return counts
    }
}
