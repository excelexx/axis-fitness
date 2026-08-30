import Foundation

/// A verdict, in words a person reads.
///
/// The rules for turning a `Verdict` into copy are judge rules, not view rules:
/// what confidence is high enough to state plainly, when a confound has to be
/// mentioned, and the fact that a magnitude is meaningless on an unchanged
/// answer. They lived inline in a view, which meant the next surface to show a
/// verdict would have restated them slightly differently — and two screens
/// disagreeing about what 0.4 confidence means is worse than either wording.
///
/// Everything here is a plain value. Nothing imports SwiftUI, so this is
/// testable as text.
struct VerdictNarration: Equatable {
    /// The single sentence to lead with.
    var headline: String
    /// One line of qualification, when there is something worth qualifying.
    var detail: String?
    /// "High confidence", "Low confidence" — never a bare number.
    var confidenceLabel: String
    /// A short band name for anything that wants to style by certainty.
    var confidenceBand: VerdictNarrator.ConfidenceBand
    var evidence: [String]
    var confounds: [String]
    /// True when the answer should be presented as informational rather than as
    /// a finding — an unclear verdict, or one too uncertain to state plainly.
    var isInconclusive: Bool
    /// One line about who answered, when more than one model did.
    ///
    /// Separate from `detail` rather than folded into it, because it qualifies
    /// something different: `detail` is about the photographs, this is about
    /// the instrument. A surface that has room for one line should show
    /// `detail`; a surface with room for two should show both.
    var provenance: String?
}

enum VerdictNarrator {
    enum ConfidenceBand: String, Equatable {
        case low, moderate, high

        var label: String {
            switch self {
            case .low: "Low confidence"
            case .moderate: "Moderate confidence"
            case .high: "High confidence"
            }
        }
    }

    /// Below this, the app does not state a direction as though it were a
    /// finding. The threshold is deliberately high: a wrong "it improved" is
    /// worse than a hedged "not clear enough to call", because the whole
    /// product is someone deciding whether something is working.
    static let statableThreshold = 0.5

    static func band(for confidence: Double) -> ConfidenceBand {
        switch confidence {
        case ..<0.45: .low
        case ..<0.75: .moderate
        default: .high
        }
    }

    static func narrate(
        _ verdict: Verdict,
        target: String,
        consensus: EnsembleJudge.Consensus? = nil
    ) -> VerdictNarration {
        let band = band(for: verdict.confidence)
        let tooUncertain = verdict.confidence < statableThreshold
        let inconclusive = verdict.direction == .unclear || tooUncertain

        return VerdictNarration(
            headline: headline(
                verdict, target: target, tooUncertain: tooUncertain, consensus: consensus),
            detail: detail(verdict, tooUncertain: tooUncertain, consensus: consensus),
            confidenceLabel: band.label,
            confidenceBand: band,
            evidence: verdict.evidence,
            confounds: verdict.confounds,
            isInconclusive: inconclusive,
            provenance: provenance(consensus)
        )
    }

    // MARK: - Who answered

    /// Says how many models answered, and whether they agreed.
    ///
    /// Only when it is more than one. A person using a single model should not
    /// have to read "1 model answered" on every check-in to learn nothing.
    static func provenance(_ consensus: EnsembleJudge.Consensus?) -> String? {
        guard let consensus, consensus.responded > 1 else { return nil }
        return consensus.summary
    }

    // MARK: - Headline

    private static func headline(
        _ verdict: Verdict,
        target: String,
        tooUncertain: Bool,
        consensus: EnsembleJudge.Consensus?
    ) -> String {
        let subject = target.trimmingCharacters(in: .whitespacesAndNewlines)

        switch verdict.direction {
        case .unclear:
            // A panel that split says something more specific than "not enough
            // to tell". "Not enough to tell" reads as a property of the
            // photographs — too dark, too different, nothing to go on. A split
            // panel means the photographs were legible and the models read them
            // differently, which is a distinct fact and a more useful one.
            if let consensus, consensus.responded > 1, consensus.dissented > 0 {
                return "The models disagreed"
            }
            return "Not enough to tell"
        case .unchanged:
            return tooUncertain
                ? "Probably no change in \(subject)"
                : "No change in \(subject)"
        case .improved, .worse:
            // A direction stated below the threshold is stated as a lean, not
            // as a result.
            guard !tooUncertain else {
                return verdict.direction == .improved
                    ? "Possibly moving toward your goal"
                    : "Possibly moving away from your goal"
            }
            let movement = verdict.direction == .improved ? "toward" : "away from"
            guard let magnitude = verdict.magnitude else {
                return "\(subject.capitalizedFirst) moved \(movement) your goal"
            }
            return "\(magnitude.phrase.capitalizedFirst) move \(movement) your goal"
        }
    }

    // MARK: - Detail

    private static func detail(
        _ verdict: Verdict,
        tooUncertain: Bool,
        consensus: EnsembleJudge.Consensus?
    ) -> String? {
        switch verdict.direction {
        case .unclear:
            if let consensus, consensus.responded > 1, consensus.dissented > 0 {
                return """
                    They looked at the same two photos and reached different answers, so \
                    Axis is not calling a direction. That is the disagreement doing its \
                    job, not a failure.
                    """
            }
            return verdict.confounds.isEmpty
                ? "The two photos are not comparable enough to call a direction."
                : "The two photos differ in ways that are not change in the thing being tracked."
        case .unchanged:
            return "Most short intervals show nothing. That is a normal result, not a failed check-in."
        case .improved, .worse:
            if tooUncertain {
                return "Stated as a lean rather than a result — the evidence is not strong enough to call."
            }
            if !verdict.confounds.isEmpty {
                return "Read this alongside the differences in how the two photos were taken."
            }
            return nil
        }
    }

    // MARK: - Supporting copy

    /// How the confounds should be introduced, if at all. Separate from
    /// `detail` because a surface may show one and not the other.
    static func confoundsHeading(_ verdict: Verdict) -> String? {
        guard !verdict.confounds.isEmpty else { return nil }
        return verdict.confounds.count == 1
            ? "One thing that was not change"
            : "\(verdict.confounds.count) things that were not change"
    }

    static func evidenceHeading(_ verdict: Verdict) -> String? {
        guard !verdict.evidence.isEmpty else { return nil }
        return "What the judge saw"
    }

    /// A single-line summary for a list row, where there is no space for the
    /// full narration.
    static func summaryLine(_ verdict: Verdict, target: String) -> String {
        let narration = narrate(verdict, target: target)
        return "\(narration.headline) · \(narration.confidenceLabel.lowercased())"
    }

    /// Copy for a check-in that was saved without a verdict. These are the
    /// states a person actually hits most often, and leaving them to each
    /// call site is how "no key" ends up phrased three different ways.
    static func unjudgedExplanation(_ reason: String?) -> String {
        guard let reason, !reason.isEmpty else {
            return "Saved without a comparison."
        }
        return reason
    }
}

private extension Magnitude {
    var phrase: String {
        switch self {
        case .slight: "slight"
        case .noticeable: "noticeable"
        case .major: "large"
        }
    }
}

private extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
