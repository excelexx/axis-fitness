import Foundation

/// A ceiling on how many comparisons Axis will pay for in a day, and a
/// cooldown after a provider says it is busy.
///
/// Nothing in the app limited calls. A retry loop, a stuck view that re-runs
/// its task, or someone tapping through a long history could spend a person's
/// key without anything on screen indicating it. The failure mode is quiet and
/// arrives as a bill, which is the worst combination.
///
/// The ceiling is deliberately generous — it exists to catch a runaway, not to
/// ration normal use. A person doing four Face check-ins a day will never see
/// it; a loop calling forty times an hour will.
struct JudgeBudget: Equatable, Codable {
    /// Comparisons per calendar day, in the device's timezone.
    var dailyLimit: Int
    /// How long to refuse after a provider reports it is busy, so a `.busy`
    /// does not immediately become three more calls.
    var cooldownAfterBusy: TimeInterval

    static let `default` = JudgeBudget(dailyLimit: 120, cooldownAfterBusy: 30)
    static let unlimited = JudgeBudget(dailyLimit: .max, cooldownAfterBusy: 0)
}

/// What has been spent, and whether another call is allowed right now.
///
/// Counts are per account: two people on one device do not share a ceiling,
/// and a development account does not consume a real one's budget.
actor JudgeBudgetLedger {
    enum Decision: Equatable {
        case allowed
        case dailyLimitReached(limit: Int, resetsAt: Date)
        case coolingDown(until: Date)

        var isAllowed: Bool { self == .allowed }

        /// Phrased the way the rest of the judge layer phrases failures: what
        /// happened, and what it means for the photo just taken.
        var message: String? {
            switch self {
            case .allowed:
                return nil
            case .dailyLimitReached(let limit, let resetsAt):
                let formatter = DateFormatter()
                formatter.timeStyle = .short
                return """
                    Axis has made \(limit) comparisons today, which is the daily limit. \
                    Your photo was saved and will be compared after \
                    \(formatter.string(from: resetsAt)). You can raise the limit under You.
                    """
            case .coolingDown(let until):
                let seconds = max(1, Int(until.timeIntervalSinceNow.rounded(.up)))
                return """
                    The judge asked Axis to wait. Your photo was saved — try again in \
                    \(seconds) second\(seconds == 1 ? "" : "s").
                    """
            }
        }
    }

    struct Usage: Codable, Equatable {
        var day: Date
        var count: Int
        var busyUntil: Date?
        var lifetimeCount: Int
        var lifetimeCacheHits: Int
    }

    private let accountID: String
    private let defaults: UserDefaults
    private var budget: JudgeBudget
    private var usage: Usage

    init(
        accountID: String,
        budget: JudgeBudget = .default,
        defaults: UserDefaults = .standard,
        now: Date = Date()
    ) {
        self.accountID = accountID
        self.defaults = defaults
        self.budget = budget

        let key = Self.usageKey(accountID)
        if
            let data = defaults.data(forKey: key),
            let decoded = try? JSONDecoder().decode(Usage.self, from: data)
        {
            usage = decoded
        } else {
            usage = Usage(
                day: Calendar.current.startOfDay(for: now),
                count: 0,
                busyUntil: nil,
                lifetimeCount: 0,
                lifetimeCacheHits: 0
            )
        }
    }

    // MARK: - Asking

    /// Checked before a call is made. A cache hit never reaches here, which is
    /// the point: a cached answer costs nothing and should not consume budget.
    func check(now: Date = Date()) -> Decision {
        rollOverIfNeeded(now: now)

        if let busyUntil = usage.busyUntil, busyUntil > now {
            return .coolingDown(until: busyUntil)
        }
        if usage.count >= budget.dailyLimit {
            return .dailyLimitReached(
                limit: budget.dailyLimit,
                resetsAt: Calendar.current.startOfDay(for: now).addingTimeInterval(86_400)
            )
        }
        return .allowed
    }

    /// Records one comparison costing `calls` provider requests.
    ///
    /// The count is not always one. A panel asks several models about the same
    /// pair of photographs, and each of those is a separate billable request to
    /// a separate provider. Charging the panel as a single call would let
    /// someone triple their spend by turning on a feature described as
    /// "ask more than one model", which is precisely the quiet, arrives-as-a-bill
    /// failure this ledger exists to prevent.
    func recordCall(now: Date = Date(), calls: Int = 1) {
        rollOverIfNeeded(now: now)
        let charged = max(1, calls)
        usage.count += charged
        usage.lifetimeCount += charged
        persist()
    }

    /// Whether `calls` further requests fit under the ceiling.
    ///
    /// Distinct from `check()`: a panel of three with two calls left in the day
    /// must not start, because stopping half way through leaves a partial
    /// consensus that is neither the panel's answer nor a single model's.
    func check(now: Date = Date(), calls: Int) -> Decision {
        rollOverIfNeeded(now: now)

        if let busyUntil = usage.busyUntil, busyUntil > now {
            return .coolingDown(until: busyUntil)
        }
        if usage.count + max(1, calls) > budget.dailyLimit {
            return .dailyLimitReached(
                limit: budget.dailyLimit,
                resetsAt: Calendar.current.startOfDay(for: now).addingTimeInterval(86_400)
            )
        }
        return .allowed
    }

    func recordCacheHit() {
        usage.lifetimeCacheHits += 1
        persist()
    }

    /// Called when a provider reports `.busy`. Backing off here is what stops a
    /// rate limit from turning into a burst of further rate-limited calls.
    func recordBusy(now: Date = Date()) {
        guard budget.cooldownAfterBusy > 0 else { return }
        usage.busyUntil = now.addingTimeInterval(budget.cooldownAfterBusy)
        persist()
    }

    // MARK: - Reading

    func snapshot(now: Date = Date()) -> Snapshot {
        rollOverIfNeeded(now: now)
        return Snapshot(
            usedToday: usage.count,
            dailyLimit: budget.dailyLimit,
            lifetimeCalls: usage.lifetimeCount,
            lifetimeCacheHits: usage.lifetimeCacheHits,
            coolingDownUntil: usage.busyUntil.flatMap { $0 > now ? $0 : nil }
        )
    }

    struct Snapshot: Equatable {
        var usedToday: Int
        var dailyLimit: Int
        var lifetimeCalls: Int
        var lifetimeCacheHits: Int
        var coolingDownUntil: Date?

        var remainingToday: Int { max(0, dailyLimit - usedToday) }

        /// The share of comparisons answered without paying for them. Shown in
        /// settings because it is the only visible evidence the cache works.
        var cacheHitRate: Double {
            let total = lifetimeCalls + lifetimeCacheHits
            guard total > 0 else { return 0 }
            return Double(lifetimeCacheHits) / Double(total)
        }
    }

    func updateBudget(_ newValue: JudgeBudget) {
        budget = newValue
        persistBudget()
    }

    func currentBudget() -> JudgeBudget { budget }

    func reset() {
        usage = Usage(
            day: Calendar.current.startOfDay(for: Date()),
            count: 0,
            busyUntil: nil,
            lifetimeCount: usage.lifetimeCount,
            lifetimeCacheHits: usage.lifetimeCacheHits
        )
        persist()
    }

    // MARK: - Private

    /// A new calendar day resets the count but not the lifetime totals.
    private func rollOverIfNeeded(now: Date) {
        let today = Calendar.current.startOfDay(for: now)
        guard today != usage.day else { return }
        usage.day = today
        usage.count = 0
        usage.busyUntil = nil
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(usage) else { return }
        defaults.set(data, forKey: Self.usageKey(accountID))
    }

    private func persistBudget() {
        guard let data = try? JSONEncoder().encode(budget) else { return }
        defaults.set(data, forKey: Self.budgetKey(accountID))
    }

    static func usageKey(_ accountID: String) -> String {
        "axis.judge.usage.\(accountID)"
    }

    static func budgetKey(_ accountID: String) -> String {
        "axis.judge.budget.\(accountID)"
    }

    /// Loads a stored ceiling, so a raised limit survives a relaunch.
    static func storedBudget(
        accountID: String,
        defaults: UserDefaults = .standard
    ) -> JudgeBudget {
        guard
            let data = defaults.data(forKey: budgetKey(accountID)),
            let decoded = try? JSONDecoder().decode(JudgeBudget.self, from: data)
        else { return .default }
        return decoded
    }

    /// Cleared alongside the Keychain when an account is deleted.
    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: usageKey(accountID))
        defaults.removeObject(forKey: budgetKey(accountID))
    }
}

/// One ledger per account, reused across check-ins.
///
/// Mirrors `JudgeCache.shared(for:)`: without it every comparison would build a
/// fresh actor, re-read `UserDefaults`, and lose the cooldown that had just
/// been recorded.
enum JudgeLedgers {
    private static let registry = Registry()

    private actor Registry {
        private var ledgers: [String: JudgeBudgetLedger] = [:]
        func ledger(for accountID: String) -> JudgeBudgetLedger {
            if let existing = ledgers[accountID] { return existing }
            let made = JudgeBudgetLedger(
                accountID: accountID,
                budget: JudgeBudgetLedger.storedBudget(accountID: accountID)
            )
            ledgers[accountID] = made
            return made
        }
        func forget(_ accountID: String) { ledgers.removeValue(forKey: accountID) }
    }

    static func shared(for accountID: String) async -> JudgeBudgetLedger {
        await registry.ledger(for: accountID)
    }

    /// Dropped when an account is deleted, so a later sign-in does not inherit
    /// a live actor holding the deleted account's counts.
    static func forget(_ accountID: String) async {
        await registry.forget(accountID)
    }
}
