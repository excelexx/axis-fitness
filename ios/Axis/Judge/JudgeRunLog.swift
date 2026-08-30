import Foundation

/// Keeps the results of model comparisons, so evidence is not lost when a
/// screen closes.
///
/// The whole argument of `brownfield/benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` is
/// that a measurement nobody preserved decays into folklore — it is exactly what
/// happened to the original default-model bake-off, whose sample and numbers
/// exist nowhere. `JudgeEvaluationView` reproduced that failure in miniature:
/// it ran real comparisons, showed them, and threw them away on dismiss.
///
/// This is small on purpose. It records what was asked, which judges answered,
/// and what they said. It does **not** record the photographs — the protocol
/// says preserve the sample, and the sample belongs outside the app where the
/// person can hold it, not in a growing store inside it.
struct JudgeRun: Codable, Identifiable, Equatable {
    struct Answer: Codable, Equatable, Identifiable {
        let judgeId: String
        let direction: Direction?
        let magnitude: Magnitude?
        let confidence: Double?
        let failure: String?
        let duration: TimeInterval

        var id: String { judgeId }
        var answered: Bool { direction != nil }
    }

    let id: UUID
    let at: Date
    let target: String
    let goal: TargetGoal
    let daysApart: Int?
    /// Recorded because verdicts under different prompts are not on one scale.
    let promptVersion: Int
    let answers: [Answer]
    /// The person's own reading, if they gave one.
    var operatorReading: Direction?

    /// Digest of the two images, so a later run on the same pair is
    /// recognisable without the pair being stored.
    let pairFingerprint: String

    init(
        id: UUID = UUID(),
        at: Date = Date(),
        target: String,
        goal: TargetGoal,
        daysApart: Int?,
        promptVersion: Int = JudgePrompt.version,
        answers: [Answer],
        operatorReading: Direction? = nil,
        pairFingerprint: String
    ) {
        self.id = id
        self.at = at
        self.target = target
        self.goal = goal
        self.daysApart = daysApart
        self.promptVersion = promptVersion
        self.answers = answers
        self.operatorReading = operatorReading
        self.pairFingerprint = pairFingerprint
    }

    var answered: [Answer] { answers.filter(\.answered) }

    var directions: Set<Direction> {
        Set(answered.compactMap(\.direction))
    }

    var unanimous: Bool {
        answered.count > 1 && directions.count == 1
    }

    /// Nil on a tie, for the same reason `JudgeEvaluation` returns nil: a tie is
    /// a real result and choosing a winner from it would manufacture one.
    var majority: Direction? {
        let counts = Dictionary(grouping: answered.compactMap(\.direction), by: { $0 })
            .mapValues(\.count)
        guard let best = counts.max(by: { $0.value < $1.value }) else { return nil }
        guard counts.filter({ $0.value == best.value }).count == 1 else { return nil }
        return best.key
    }

    var summary: String {
        guard !answered.isEmpty else { return "No model answered." }
        if unanimous, let direction = directions.first {
            return "All \(answered.count) said \(direction.shortLabel.lowercased())."
        }
        if let majority {
            return "\(majority.shortLabel) by majority of \(answered.count)."
        }
        return answered.count == 1
            ? "\(answered[0].direction?.shortLabel ?? "—"), one model."
            : "No majority across \(answered.count)."
    }

    static func fingerprint(baseline: Data, current: Data) -> String {
        JudgeCache.key(
            request: CompareRequest(
                baselineJPEG: baseline,
                currentJPEG: current,
                target: "",
                goal: .unspecified,
                daysApart: nil
            ),
            judgeId: "fingerprint"
        )
    }

    /// Builds a run from a live comparison.
    static func from(
        _ comparison: JudgeEvaluation.Comparison,
        target: String,
        goal: TargetGoal,
        daysApart: Int?,
        baseline: Data,
        current: Data
    ) -> JudgeRun {
        JudgeRun(
            target: target,
            goal: goal,
            daysApart: daysApart,
            answers: comparison.attempts.map { attempt in
                Answer(
                    judgeId: attempt.judgeId,
                    direction: attempt.verdict?.direction,
                    magnitude: attempt.verdict?.magnitude,
                    confidence: attempt.verdict?.confidence,
                    failure: attempt.failure,
                    duration: attempt.duration
                )
            },
            pairFingerprint: fingerprint(baseline: baseline, current: current)
        )
    }
}

/// Aggregate view across recorded runs.
///
/// This is the thing the original bake-off could not produce: not a single
/// comparison, but a rate across several.
struct JudgeRunSummary: Equatable {
    let runs: Int
    /// Runs where every answering model agreed.
    let unanimous: Int
    /// Runs where the models disagreed. The number that bounds how much a
    /// single model's answer is worth.
    let split: Int
    /// Per judge: how often it answered at all.
    let answerRates: [String: Double]
    /// Per judge: median round-trip. Median, because one timeout should not
    /// characterise a provider.
    let medianDurations: [String: TimeInterval]

    var agreementRate: Double? {
        let comparable = unanimous + split
        guard comparable > 0 else { return nil }
        return Double(unanimous) / Double(comparable)
    }

    /// Fewer than this and a rate is noise — the same threshold and the same
    /// reasoning as `JudgeAgreementReport`.
    static let minimumUsefulSample = 10

    var isReportable: Bool { (unanimous + split) >= Self.minimumUsefulSample }

    var headline: String {
        guard runs > 0 else { return "No comparisons recorded yet." }
        guard isReportable else {
            return """
                \(runs) recorded. At least \(Self.minimumUsefulSample) multi-model \
                comparisons are needed before an agreement rate means anything.
                """
        }
        let percent = Int(((agreementRate ?? 0) * 100).rounded())
        return "The models agreed on \(unanimous) of \(unanimous + split) — \(percent)%."
    }
}

/// Stores runs for one account.
actor JudgeRunLog {
    /// Bounded, like the diagnostics log. This is evidence, not a second copy
    /// of the check-in history.
    static let capacity = 60

    private let accountID: String
    private let defaults: UserDefaults
    private var runs: [JudgeRun]

    init(accountID: String, defaults: UserDefaults = .standard) {
        self.accountID = accountID
        self.defaults = defaults
        if
            let data = defaults.data(forKey: Self.key(accountID)),
            let decoded = try? JSONDecoder().decode([JudgeRun].self, from: data)
        {
            runs = decoded
        } else {
            runs = []
        }
    }

    func record(_ run: JudgeRun) {
        runs.insert(run, at: 0)
        if runs.count > Self.capacity {
            runs.removeLast(runs.count - Self.capacity)
        }
        persist()
    }

    /// Attaches the person's own reading to a run already recorded.
    func setReading(_ direction: Direction, for id: UUID) {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
        runs[index].operatorReading = direction
        persist()
    }

    func all() -> [JudgeRun] { runs }

    func recent(limit: Int = capacity) -> [JudgeRun] {
        Array(runs.prefix(limit))
    }

    /// Runs on the same pair, so a repeat is recognisable. This is how a
    /// determinism check across sessions becomes possible at all.
    func runs(matching fingerprint: String) -> [JudgeRun] {
        runs.filter { $0.pairFingerprint == fingerprint }
    }

    func clear() {
        runs = []
        defaults.removeObject(forKey: Self.key(accountID))
    }

    func summary() -> JudgeRunSummary {
        // Only runs at the current prompt version. Pooling across versions
        // would report an agreement rate for a measurement nobody made — the
        // same rule the cache and the label store already follow.
        let comparable = runs.filter { $0.promptVersion == JudgePrompt.version }

        var answeredCounts: [String: Int] = [:]
        var totalCounts: [String: Int] = [:]
        var durations: [String: [TimeInterval]] = [:]

        for run in comparable {
            for answer in run.answers {
                totalCounts[answer.judgeId, default: 0] += 1
                if answer.answered {
                    answeredCounts[answer.judgeId, default: 0] += 1
                    durations[answer.judgeId, default: []].append(answer.duration)
                }
            }
        }

        let multiModel = comparable.filter { $0.answered.count > 1 }

        return JudgeRunSummary(
            runs: comparable.count,
            unanimous: multiModel.filter(\.unanimous).count,
            split: multiModel.filter { !$0.unanimous }.count,
            answerRates: totalCounts.reduce(into: [:]) { result, entry in
                result[entry.key] = Double(answeredCounts[entry.key] ?? 0) / Double(entry.value)
            },
            medianDurations: durations.reduce(into: [:]) { result, entry in
                result[entry.key] = JudgeDiagnostics.median(entry.value)
            }
        )
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(runs) else { return }
        defaults.set(data, forKey: Self.key(accountID))
    }

    static func key(_ accountID: String) -> String {
        "axis.judge.runs.\(accountID)"
    }

    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(accountID))
    }

    // MARK: - Registry

    private static let registry = Registry()

    private actor Registry {
        private var logs: [String: JudgeRunLog] = [:]
        func log(for accountID: String) -> JudgeRunLog {
            if let existing = logs[accountID] { return existing }
            let made = JudgeRunLog(accountID: accountID)
            logs[accountID] = made
            return made
        }
        func forget(_ accountID: String) { logs.removeValue(forKey: accountID) }
    }

    static func shared(for accountID: String) async -> JudgeRunLog {
        await registry.log(for: accountID)
    }

    static func forget(_ accountID: String) async {
        await registry.forget(accountID)
    }
}
