import Foundation

/// Ask more than one model, and treat disagreement as information.
///
/// **Why this exists, from the measurements rather than from taste.**
/// `brownfield/benchmarks/results/2026-08-30-judge-trials.md` put forty
/// synthetic pairs past the default model. Eight acquisition confounds; one
/// failed. On a brightened pair where nothing about the subject had changed,
/// the model returned a confident `improved` — and it had *named the lighting
/// difference as a confound in its own answer*. Naming a confound is not
/// discounting it.
///
/// `JudgeExposureGuard` catches that particular case, because exposure is
/// measurable before the call. Most failure modes are not. A model that is
/// confidently wrong for a reason nobody anticipated leaves no signal at all in
/// a single verdict: confidence is the model's opinion of itself, and a model
/// that is wrong is generally not aware of it.
///
/// **Disagreement between independent models is a signal that survives that.**
/// It costs nothing to interpret, requires no theory about why a model failed,
/// and is available exactly when it is needed — on the hard cases, which are
/// the ones models disagree about. `JudgeAgreement` measures how often the
/// judge and the person agree; this measures how often the judges agree with
/// each other, and refuses to sound certain when they do not.
///
/// **What it is not.** Three models agreeing does not make an answer right.
/// They share training data, they share failure modes on lighting and pose, and
/// on a genuinely ambiguous pair they can be wrong together. Agreement raises
/// no confidence above what a single model claimed; it only ever lowers it.
/// That asymmetry is deliberate and is enforced by a test.
///
/// **The cost is real and is paid per member.** Three providers is three calls,
/// three keys, three sets of terms accepted, and roughly three times the
/// latency of the slowest — they run concurrently, so the wall clock is the
/// slowest member, not the sum. It is opt-in for that reason, and every member
/// charges the daily budget separately.
struct EnsembleJudge: VisualJudge {

    /// One member and the verdict it produced, or why it did not.
    struct Opinion: Equatable {
        let judgeId: String
        let verdict: Verdict?
        let failure: String?

        var succeeded: Bool { verdict != nil }
    }

    /// What the panel decided, and how it got there.
    ///
    /// Kept separate from `Verdict` so the combined answer stays exactly the
    /// shape the rest of the app already handles, while everything needed to
    /// explain it stays available to a screen that wants to show the working.
    struct Consensus: Equatable {
        let verdict: Verdict
        let opinions: [Opinion]
        /// How many members returned a verdict at all.
        let responded: Int
        /// How many of those agreed with the direction reported.
        let agreeing: Int

        var isUnanimous: Bool { responded > 1 && agreeing == responded }
        var dissented: Int { responded - agreeing }

        /// A sentence naming what happened, for a surface that wants one line.
        ///
        /// Says "of the ones that answered" rather than quoting the panel size,
        /// because a member that failed did not disagree — treating a timeout as
        /// a dissenting vote would let a flaky network manufacture uncertainty.
        var summary: String {
            guard responded > 0 else { return "No model answered." }
            guard responded > 1 else { return "One model answered." }
            if isUnanimous {
                return responded == 2 ? "Both models agreed." : "All \(responded) models agreed."
            }
            return "\(agreeing) of \(responded) models agreed; \(dissented) did not."
        }
    }

    let members: [VisualJudge]

    /// A stable identifier that names the panel, so a cached verdict from a
    /// two-model panel is never served to a three-model one. The members are
    /// sorted, because the order they were configured in is not part of what
    /// the panel is.
    var id: String { Self.identifier(forJudgeIds: members.map(\.id)) }

    /// The identifier a panel of these models *would* have.
    ///
    /// Exists so a screen can ask about a panel's record before building the
    /// panel — which needs keys, and the settings screen has to work while a
    /// key is still missing. Composed from the same pieces as `id` rather than
    /// alongside it, so the two cannot disagree about what names a panel.
    static func panelIdentifier(for models: [JudgeModel]) -> String {
        // `judgeIdentifier`, not `id`. The catalogue key and the wire-level
        // judge id differ for OpenAI, and using the wrong one here files a
        // panel's record under a name nothing reads it back by.
        identifier(forJudgeIds: models.map(\.judgeIdentifier))
    }

    private static func identifier(forJudgeIds ids: [String]) -> String {
        "ensemble(" + ids.sorted().joined(separator: "+") + ")"
    }

    /// Below this many responses, there is nothing to combine and the single
    /// answer is returned as it came.
    static let minimumForConsensus = 2

    init(members: [VisualJudge]) {
        self.members = members
    }

    // MARK: - Judging

    func compare(_ request: CompareRequest) async throws -> Verdict {
        try await consensus(request).verdict
    }

    /// The full result, for callers that want to show the working.
    func consensus(_ request: CompareRequest) async throws -> Consensus {
        guard !members.isEmpty else {
            throw JudgeError.refused("No models are configured for a panel.")
        }
        guard members.count > 1 else {
            let only = members[0]
            let verdict = try await only.compare(request)
            return Consensus(
                verdict: verdict,
                opinions: [Opinion(judgeId: only.id, verdict: verdict, failure: nil)],
                responded: 1,
                agreeing: 1
            )
        }

        let opinions = await gather(request)
        let answered = opinions.compactMap { opinion -> (String, Verdict)? in
            guard let verdict = opinion.verdict else { return nil }
            return (opinion.judgeId, verdict)
        }

        // Every member failed. Surface the first real reason rather than a
        // generic one — "the panel produced nothing" tells a person nothing
        // they can act on, whereas "no OpenAI key set" does.
        guard !answered.isEmpty else {
            let reason =
                opinions.compactMap(\.failure).first
                ?? "None of the models could be reached."
            throw JudgeError.refused(reason)
        }

        // One survivor. Return it unchanged: it is a single model's verdict,
        // and dressing it up as a consensus would overstate what happened.
        guard answered.count >= Self.minimumForConsensus else {
            return Consensus(
                verdict: answered[0].1,
                opinions: opinions,
                responded: 1,
                agreeing: 1
            )
        }

        let combined = Self.combine(answered.map(\.1))
        return Consensus(
            verdict: combined.verdict,
            opinions: opinions,
            responded: answered.count,
            agreeing: combined.agreeing
        )
    }

    /// Runs every member concurrently and collects what came back.
    ///
    /// A member's failure is captured rather than thrown. The panel's whole
    /// value is that it does not depend on any one model, so one provider being
    /// down should cost a vote, not the comparison.
    private func gather(_ request: CompareRequest) async -> [Opinion] {
        await withTaskGroup(of: Opinion.self) { group in
            for member in members {
                group.addTask {
                    do {
                        return Opinion(
                            judgeId: member.id,
                            verdict: try await member.compare(request),
                            failure: nil
                        )
                    } catch {
                        return Opinion(
                            judgeId: member.id,
                            verdict: nil,
                            failure: (error as? LocalizedError)?.errorDescription
                                ?? error.localizedDescription
                        )
                    }
                }
            }

            var collected: [Opinion] = []
            for await opinion in group { collected.append(opinion) }
            // The task group yields in completion order, which is a race.
            // Sorting makes the panel's report deterministic for the same set
            // of answers — otherwise the same three verdicts would render in a
            // different order each time, and a test could not assert on it.
            return collected.sorted { $0.judgeId < $1.judgeId }
        }
    }

    // MARK: - Combining

    struct Combined: Equatable {
        let verdict: Verdict
        let agreeing: Int
    }

    /// Turns several verdicts into one.
    ///
    /// Static and pure, so the rules can be exercised without a network, a key,
    /// or a provider. Every decision below is a rule about what to do when
    /// models disagree, and each one is worth stating.
    static func combine(_ verdicts: [Verdict]) -> Combined {
        precondition(!verdicts.isEmpty, "combine requires at least one verdict")

        var counts: [Direction: Int] = [:]
        for verdict in verdicts { counts[verdict.direction, default: 0] += 1 }

        let leading = counts.max { left, right in
            if left.value != right.value { return left.value < right.value }
            // A tie in count is broken by a fixed order rather than by
            // whichever key the dictionary happened to yield first, so the
            // same panel does not report two different answers on two runs.
            // The order runs from the most cautious claim to the strongest, and
            // `max` takes the last, so `unclear` wins a tie against `unchanged`
            // and both win against a claim of movement.
            return tieBreakRank(left.key) > tieBreakRank(right.key)
        }

        // `max` on a non-empty dictionary cannot be nil, and `verdicts` is
        // non-empty by precondition.
        guard let leading else {
            return Combined(verdict: verdicts[0], agreeing: 1)
        }

        let majority = leading.value
        let hasMajority = majority * 2 > verdicts.count
        let agreeing = majority

        // No direction held a majority. Two models saying opposite things is
        // not an average of the two; it is the absence of an answer, and
        // reporting a direction here would be inventing one.
        guard hasMajority else {
            return Combined(
                verdict: Verdict(
                    direction: .unclear,
                    magnitude: nil,
                    confidence: dividedConfidence(verdicts),
                    evidence: mergedEvidence(verdicts),
                    confounds: mergedConfounds(verdicts)
                ),
                agreeing: agreeing
            )
        }

        let agreed = verdicts.filter { $0.direction == leading.key }

        return Combined(
            verdict: Verdict(
                direction: leading.key,
                magnitude: consensusMagnitude(agreed),
                confidence: agreedConfidence(agreed, outOf: verdicts.count),
                evidence: mergedEvidence(verdicts),
                confounds: mergedConfounds(verdicts)
            ),
            agreeing: agreeing
        )
    }

    /// Order used only to break an exact tie in vote count.
    private static func tieBreakRank(_ direction: Direction) -> Int {
        switch direction {
        case .improved: 0
        case .worse: 1
        case .unchanged: 2
        case .unclear: 3
        }
    }

    /// Confidence when the panel agreed.
    ///
    /// **Never above the lowest confidence among the agreeing models**, and
    /// scaled down by the share that dissented. The asymmetry is the whole
    /// point: agreement is not evidence that the shared answer is right —
    /// models trained on overlapping data fail together on lighting and pose —
    /// so it may never raise a claim above what its most cautious member was
    /// willing to make. Disagreement, on the other hand, is direct evidence
    /// that the question is hard, and it lowers.
    ///
    /// Taking the minimum rather than the mean matters. A panel where one model
    /// says 0.9 and another says 0.3 has one model that is not sure, and the
    /// mean of 0.6 reports a confidence neither of them held.
    static func agreedConfidence(_ agreed: [Verdict], outOf total: Int) -> Double {
        guard let lowest = agreed.map(\.confidence).min() else { return 0 }
        guard total > 0 else { return lowest }
        let share = Double(agreed.count) / Double(total)
        return (lowest * share).clampedToUnitInterval
    }

    /// Confidence when the panel split.
    ///
    /// Bounded well below `VerdictNarrator.statableThreshold`, so a split panel
    /// can never produce a sentence that states a direction. That is not a
    /// tuning choice — it is the point of running a panel at all.
    static func dividedConfidence(_ verdicts: [Verdict]) -> Double {
        let mean = verdicts.map(\.confidence).reduce(0, +) / Double(verdicts.count)
        return min(mean * 0.5, 0.3)
    }

    /// The magnitude the agreeing models settled on.
    ///
    /// The most cautious one they named, not the average. Two models saying
    /// `slight` and one saying `major` is a panel that agrees something moved
    /// and disagrees about how much — and `slight` is the claim all three
    /// support.
    static func consensusMagnitude(_ agreed: [Verdict]) -> Magnitude? {
        let named = agreed.compactMap(\.magnitude)
        guard named.count == agreed.count, !named.isEmpty else {
            // At least one model declined to name a magnitude. That is itself a
            // position — it did not see enough to size the change — and
            // inventing one on its behalf would overstate the panel.
            return nil
        }
        return named.min { magnitudeRank($0) < magnitudeRank($1) }
    }

    private static func magnitudeRank(_ magnitude: Magnitude) -> Int {
        switch magnitude {
        case .slight: 0
        case .noticeable: 1
        case .major: 2
        }
    }

    /// Evidence from every model, deduplicated, in a stable order.
    ///
    /// Deduplicated case- and punctuation-insensitively: two models describing
    /// the same observation in nearly the same words should appear once, and
    /// listing "Redness reduced" beneath "redness reduced." would read as two
    /// findings when it is one.
    static func mergedEvidence(_ verdicts: [Verdict]) -> [String] {
        deduplicated(verdicts.flatMap(\.evidence))
    }

    /// Confounds from every model, unioned rather than intersected.
    ///
    /// A confound one model noticed is a confound whether or not the others
    /// did. Intersecting would mean the panel reports fewer caveats than its
    /// most careful member — the exact opposite of what a panel is for.
    static func mergedConfounds(_ verdicts: [Verdict]) -> [String] {
        deduplicated(verdicts.flatMap(\.confounds))
    }

    private static func deduplicated(_ items: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in items {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased().trimmingCharacters(
                in: CharacterSet(charactersIn: ".!;, "))
            guard seen.insert(key).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }

    // MARK: - Transparency

    /// The panel makes several requests, not one, so there is no single
    /// outgoing request to show. Returning the first member's is a defensible
    /// approximation and a misleading one — the screen would report one call
    /// to one provider while three go out to three.
    ///
    /// `WhatGetsSentView` handles nil by saying nothing leaves the device,
    /// which would be worse. `outboundRequests(for:)` below is what a
    /// panel-aware screen should ask instead.
    func outboundRequest(for request: CompareRequest) throws -> URLRequest? { nil }

    /// Every request the panel would issue.
    func outboundRequests(for request: CompareRequest) -> [(judgeId: String, request: URLRequest)]
    {
        members.compactMap { member in
            guard let built = try? member.outboundRequest(for: request) else { return nil }
            return (member.id, built)
        }
    }
}

extension Double {
    /// Confidence is a probability and the arithmetic above multiplies. One
    /// place to say it cannot leave 0...1.
    var clampedToUnitInterval: Double { Swift.min(1, Swift.max(0, self)) }
}
