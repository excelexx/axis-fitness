import Foundation

/// How often the panel actually split, on this person's photographs.
///
/// A panel costs one request per member. That is a real, recurring, per-check-in
/// price, and the only honest justification for it is that the members
/// sometimes disagree — because a panel whose members always agree is a
/// single model with a bill multiplied by three.
///
/// `LiveEnsembleTrials` measures that rate on synthetic pairs, which bounds
/// nothing: a rendered blob is not skin, and two Gemini models are not a mixed
/// panel. This measures it where it matters — the person's own face, their own
/// lighting, their own bathroom — and reports it back to them so the decision
/// to keep paying is theirs and is informed.
///
/// **Deliberately capable of saying the feature is not worth it.** If the
/// panel agrees on everything a person photographs, this says so plainly and
/// suggests turning it off. A measurement that can only ever justify the thing
/// it measures is not a measurement.
struct PanelOutcome: Codable, Identifiable, Equatable {
    let id: UUID
    let at: Date
    /// Which pair this panel answered, as the verdict cache's key.
    ///
    /// **Not the check-in id**, because there isn't one yet: the check-in
    /// record is created after the judge returns, so at the moment a panel
    /// answers, the thing it answered about has no identity. The cache key is
    /// derived deterministically from the two images plus the question and the
    /// prompt version, so a screen holding the same pair can recompute it and
    /// find this record.
    ///
    /// Optional because records written before this field existed have none,
    /// and a stored record must keep decoding — the rule every other persisted
    /// field here follows.
    ///
    /// Carried so the review screen can show a panel's working. A combined
    /// verdict with the working discarded is a verdict nobody can check, and
    /// "unclear" reads very differently when it means two models flatly
    /// contradicted each other.
    var pairFingerprint: String?
    /// The panel's identifier, so a record made by a two-model panel is never
    /// mixed into a three-model one's rate.
    let panelId: String
    /// How many members returned a verdict. Members that failed are excluded
    /// everywhere: a timeout is not a dissent.
    let responded: Int
    let agreeing: Int
    /// What the panel concluded.
    let direction: Direction
    /// What each member said, so a split can be read rather than merely
    /// counted. Keyed by judge identifier.
    let opinions: [String: Direction]

    var dissented: Int { responded - agreeing }
    var isSplit: Bool { dissented > 0 }

    /// A split with no majority — the panel had to report `unclear`. Distinct
    /// from a split that a majority still carried, and much more interesting:
    /// this is the case where a single model would have returned a confident
    /// answer and the panel refused to.
    var wasUndecided: Bool { direction == .unclear && responded > 1 }

    init(
        id: UUID = UUID(),
        at: Date = Date(),
        pairFingerprint: String? = nil,
        panelId: String,
        responded: Int,
        agreeing: Int,
        direction: Direction,
        opinions: [String: Direction]
    ) {
        self.id = id
        self.at = at
        self.pairFingerprint = pairFingerprint
        self.panelId = panelId
        self.responded = responded
        self.agreeing = agreeing
        self.direction = direction
        self.opinions = opinions
    }

    init(
        _ consensus: EnsembleJudge.Consensus,
        panelId: String,
        pairFingerprint: String? = nil,
        at: Date = Date()
    ) {
        var opinions: [String: Direction] = [:]
        for opinion in consensus.opinions {
            guard let verdict = opinion.verdict else { continue }
            opinions[opinion.judgeId] = verdict.direction
        }
        self.init(
            id: UUID(),
            at: at,
            pairFingerprint: pairFingerprint,
            panelId: panelId,
            responded: consensus.responded,
            agreeing: consensus.agreeing,
            direction: consensus.verdict.direction,
            opinions: opinions
        )
    }
}

/// What the record adds up to.
struct PanelReport: Equatable {
    let total: Int
    let split: Int
    let undecided: Int
    /// Members that disagreed at least once, and how often, keyed by judge id.
    /// Names the *outlier* — the model that keeps dissenting is either the
    /// careful one or the broken one, and either is worth knowing.
    let dissentsByMember: [String: Int]

    /// Below this, the rate is noise and is not reported as a rate.
    ///
    /// Taken from `JudgeAgreementReport` rather than restated: both answer
    /// "how many observations before a percentage stops being theatre", and two
    /// different answers to that in one app would be indefensible. Referencing
    /// it means the two cannot drift.
    static let minimumUsefulSample = JudgeAgreementReport.minimumUsefulSample

    var hasEnoughToJudge: Bool { total >= Self.minimumUsefulSample }

    var splitRate: Double? {
        guard total > 0 else { return nil }
        return Double(split) / Double(total)
    }

    /// The member that dissented most, if any did.
    var mostFrequentDissenter: (judgeId: String, count: Int)? {
        guard
            let leading = dissentsByMember.max(by: { left, right in
                if left.value != right.value { return left.value < right.value }
                // Stable when tied, so the screen does not name a different
                // model on every appearance.
                return left.key > right.key
            }), leading.value > 0
        else { return nil }
        return (leading.key, leading.value)
    }

    /// The recommendation, stated plainly enough to act on.
    ///
    /// Willing to say the panel is not earning its cost. That is the whole
    /// reason to keep this record.
    var verdict: String {
        guard total > 0 else {
            return "No panel comparisons yet. This fills in as you check in."
        }
        guard hasEnoughToJudge else {
            let remaining = Self.minimumUsefulSample - total
            return """
                \(total) comparison\(total == 1 ? "" : "s") so far, \(split) of which \
                split the panel. \(remaining) more before that is a rate rather than \
                a coincidence.
                """
        }

        let percent = Int(((splitRate ?? 0) * 100).rounded())
        if split == 0 {
            return """
                The models have agreed on all \(total) comparisons. On your photos, the \
                extra requests are not buying anything — one model would have given you \
                the same answers. Consider turning the panel off.
                """
        }
        if undecided > 0 {
            return """
                The models split on \(percent)% of \(total) comparisons, and on \
                \(undecided) of those there was no majority at all — comparisons where a \
                single model would have answered confidently and the panel would not.
                """
        }
        return """
            The models split on \(percent)% of \(total) comparisons, though a majority \
            carried every time. The panel is catching disagreement, and so far it has \
            always resolved it.
            """
    }
}

/// The record itself, per account.
///
/// Bounded, like every other judge-side log here, for the same reason: an
/// unbounded history of comparisons would quietly become a second and worse
/// copy of the check-in record.
actor JudgeDisagreementLog {
    static let capacity = 200

    private let accountID: String
    private let defaults: UserDefaults
    private var outcomes: [PanelOutcome]

    init(accountID: String, defaults: UserDefaults = .standard) {
        self.accountID = accountID
        self.defaults = defaults
        if
            let data = defaults.data(forKey: Self.key(accountID)),
            let decoded = try? JSONDecoder().decode([PanelOutcome].self, from: data)
        {
            outcomes = decoded
        } else {
            outcomes = []
        }
    }

    func record(_ outcome: PanelOutcome) {
        // A single member is not a panel, and recording it would drag the split
        // rate towards zero with observations that could not have split.
        guard outcome.responded >= EnsembleJudge.minimumForConsensus else { return }
        outcomes.insert(outcome, at: 0)
        if outcomes.count > Self.capacity {
            outcomes.removeLast(outcomes.count - Self.capacity)
        }
        persist()
    }

    /// Newest first.
    func recent(limit: Int = capacity) -> [PanelOutcome] {
        Array(outcomes.prefix(limit))
    }

    /// What a panel said about one pair, if a panel answered it and the record
    /// has not aged out of the bounded log.
    func outcome(forPair fingerprint: String) -> PanelOutcome? {
        outcomes.first { $0.pairFingerprint == fingerprint }
    }

    func clear() {
        outcomes = []
        defaults.removeObject(forKey: Self.key(accountID))
    }

    /// The report, optionally for one panel only.
    ///
    /// Scoping to a panel matters. Adding a third model changes the instrument,
    /// and a rate computed across both configurations is a rate for neither —
    /// the same trap the prompt version already guards against in the cache.
    func report(panelId: String? = nil) -> PanelReport {
        let scoped = panelId.map { id in outcomes.filter { $0.panelId == id } } ?? outcomes

        var dissents: [String: Int] = [:]
        for outcome in scoped where outcome.isSplit {
            // A member dissented if its own answer differs from the panel's.
            for (judgeId, direction) in outcome.opinions where direction != outcome.direction {
                dissents[judgeId, default: 0] += 1
            }
        }

        return PanelReport(
            total: scoped.count,
            split: scoped.filter(\.isSplit).count,
            undecided: scoped.filter(\.wasUndecided).count,
            dissentsByMember: dissents
        )
    }

    // MARK: - Persistence

    private func persist() {
        guard let data = try? JSONEncoder().encode(outcomes) else { return }
        defaults.set(data, forKey: Self.key(accountID))
    }
}

/// One log per account, so two people on one device do not pool their rates.
///
/// Mirrors `JudgeLedgers` and `JudgeCache.shared(for:)` rather than inventing a
/// third registry shape.
actor JudgeDisagreementLogs {
    static let shared = JudgeDisagreementLogs()
    private var logs: [String: JudgeDisagreementLog] = [:]

    func log(for accountID: String) -> JudgeDisagreementLog {
        if let existing = logs[accountID] { return existing }
        let created = JudgeDisagreementLog(accountID: accountID)
        logs[accountID] = created
        return created
    }

    func forget(_ accountID: String) {
        logs.removeValue(forKey: accountID)
    }
}

extension JudgeDisagreementLog {
    static func shared(for accountID: String) async -> JudgeDisagreementLog {
        await JudgeDisagreementLogs.shared.log(for: accountID)
    }

    static func forget(_ accountID: String) async {
        await JudgeDisagreementLogs.shared.forget(accountID)
    }

    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(accountID))
    }

    static func key(_ accountID: String) -> String {
        "axis.judge.disagreement.\(accountID)"
    }
}
