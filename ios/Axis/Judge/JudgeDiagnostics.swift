import Foundation

/// A short record of what the judge actually did.
///
/// When a comparison fails, the person sees one sentence and the app keeps
/// nothing. That is fine until someone says "it stopped working", at which
/// point there is no way to tell a rejected key from a rate limit from a
/// provider outage from a photo that was never comparable in the first place —
/// all four of which produce a saved check-in with no verdict.
///
/// Deliberately small and deliberately not analytics. Nothing here leaves the
/// device, nothing identifies a person, and the images are never recorded —
/// only what was asked of which provider, and what came back.
struct JudgeDiagnosticEntry: Codable, Identifiable, Equatable {
    enum Outcome: String, Codable {
        case answered
        case servedFromCache
        case refused
        case busy
        case malformed
        case network
        case blockedByBudget
        case noKey
        /// Refused before a call because the two photographs were not
        /// comparable enough — currently an exposure difference.
        case notComparable

        var label: String {
            switch self {
            case .answered: "Answered"
            case .servedFromCache: "From cache"
            case .refused: "Declined"
            case .busy: "Busy"
            case .malformed: "Bad response"
            case .network: "No connection"
            case .blockedByBudget: "Daily limit"
            case .noKey: "No key"
            case .notComparable: "Not comparable"
            }
        }

        var isFailure: Bool {
            switch self {
            case .answered, .servedFromCache: false
            default: true
            }
        }

        /// What to actually do about it. A failure the person cannot act on is
        /// just an error message with extra steps.
        var remedy: String? {
            switch self {
            case .answered, .servedFromCache:
                nil
            case .refused:
                "The provider declined these images. Trying a different provider sometimes helps."
            case .busy:
                "The provider was rate limiting. Waiting and checking in again usually works."
            case .malformed:
                "The provider returned something unreadable. If it keeps happening, try another model."
            case .network:
                "Axis could not reach the provider. Check the connection and check in again."
            case .blockedByBudget:
                "The daily limit was reached. Raise it above, or wait for tomorrow."
            case .noKey:
                "Add a key for the selected provider above."
            case .notComparable:
                "The two photos differed too much in lighting to compare. Match the light next time."
            }
        }
    }

    let id: UUID
    let at: Date
    let judgeId: String
    let outcome: Outcome
    /// Round-trip time in seconds. Nil when nothing was sent.
    let duration: TimeInterval?
    /// The provider's own message, when it gave one worth keeping.
    let detail: String?

    init(
        id: UUID = UUID(),
        at: Date = Date(),
        judgeId: String,
        outcome: Outcome,
        duration: TimeInterval? = nil,
        detail: String? = nil
    ) {
        self.id = id
        self.at = at
        self.judgeId = judgeId
        self.outcome = outcome
        self.duration = duration
        self.detail = detail
    }

    /// Classifies what came back, so the mapping lives in one place rather than
    /// at each call site.
    static func outcome(for error: JudgeError) -> Outcome {
        switch error {
        case .refused: .refused
        case .busy: .busy
        case .malformed: .malformed
        case .network: .network
        }
    }
}

/// Holds the last few entries, per account.
///
/// Bounded hard: this is a debugging aid, not a history. An unbounded log of
/// every comparison would quietly become a second, worse copy of the check-in
/// record.
actor JudgeDiagnostics {
    static let capacity = 40

    private let accountID: String
    private let defaults: UserDefaults
    private var entries: [JudgeDiagnosticEntry]

    init(accountID: String, defaults: UserDefaults = .standard) {
        self.accountID = accountID
        self.defaults = defaults
        if
            let data = defaults.data(forKey: Self.key(accountID)),
            let decoded = try? JSONDecoder().decode([JudgeDiagnosticEntry].self, from: data)
        {
            entries = decoded
        } else {
            entries = []
        }
    }

    func record(_ entry: JudgeDiagnosticEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity {
            entries.removeLast(entries.count - Self.capacity)
        }
        persist()
    }

    /// Newest first.
    func recent(limit: Int = capacity) -> [JudgeDiagnosticEntry] {
        Array(entries.prefix(limit))
    }

    func clear() {
        entries = []
        defaults.removeObject(forKey: Self.key(accountID))
    }

    /// A one-line answer to "is this working", for the settings screen.
    func summary() -> Summary {
        let recent = entries.prefix(10)
        let failures = recent.filter(\.outcome.isFailure)
        let durations = entries.compactMap(\.duration)

        return Summary(
            total: entries.count,
            recentFailures: failures.count,
            recentSample: recent.count,
            mostCommonFailure: Dictionary(grouping: failures, by: \.outcome)
                .max { $0.value.count < $1.value.count }?.key,
            medianDuration: Self.median(durations)
        )
    }

    struct Summary: Equatable {
        var total: Int
        var recentFailures: Int
        var recentSample: Int
        var mostCommonFailure: JudgeDiagnosticEntry.Outcome?
        var medianDuration: TimeInterval?

        var isHealthy: Bool { recentFailures == 0 }

        /// Median rather than mean: one 30-second timeout would otherwise make
        /// a fast provider look slow forever.
        var durationLabel: String? {
            guard let medianDuration else { return nil }
            return medianDuration < 1
                ? "\(Int(medianDuration * 1000)) ms"
                : String(format: "%.1f s", medianDuration)
        }

        var headline: String {
            guard total > 0 else { return "No comparisons yet" }
            if recentFailures == 0 { return "Working normally" }
            if recentFailures == recentSample { return "Every recent comparison failed" }
            return "\(recentFailures) of the last \(recentSample) failed"
        }
    }

    static func median(_ values: [TimeInterval]) -> TimeInterval? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2)
            ? (sorted[middle - 1] + sorted[middle]) / 2
            : sorted[middle]
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key(accountID))
    }

    static func key(_ accountID: String) -> String {
        "axis.judge.diagnostics.\(accountID)"
    }

    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(accountID))
    }

    // MARK: - Registry

    private static let registry = Registry()

    private actor Registry {
        private var logs: [String: JudgeDiagnostics] = [:]
        func log(for accountID: String) -> JudgeDiagnostics {
            if let existing = logs[accountID] { return existing }
            let made = JudgeDiagnostics(accountID: accountID)
            logs[accountID] = made
            return made
        }
        func forget(_ accountID: String) { logs.removeValue(forKey: accountID) }
    }

    static func shared(for accountID: String) async -> JudgeDiagnostics {
        await registry.log(for: accountID)
    }

    static func forget(_ accountID: String) async {
        await registry.forget(accountID)
    }
}
