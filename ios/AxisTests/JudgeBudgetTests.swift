import Foundation
import XCTest

@testable import Axis

/// The spending ceiling and the cooldown.
///
/// These matter because the failure they prevent is silent: nothing on screen
/// indicates a loop is burning a key, and the evidence arrives as a bill.
final class JudgeBudgetTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        // A private suite per test: these persist to UserDefaults, and a shared
        // store would leak counts between cases.
        suiteName = "judge-budget-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeLedger(
        budget: JudgeBudget = .default,
        now: Date = Date()
    ) -> JudgeBudgetLedger {
        JudgeBudgetLedger(
            accountID: "test-account",
            budget: budget,
            defaults: defaults,
            now: now
        )
    }

    // MARK: - The ceiling

    func testCallsAreAllowedUntilTheDailyLimitIsReached() async {
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 3, cooldownAfterBusy: 0))

        for _ in 0..<3 {
            let decision = await ledger.check()
            XCTAssertTrue(decision.isAllowed)
            await ledger.recordCall()
        }

        let blocked = await ledger.check()
        guard case .dailyLimitReached(let limit, _) = blocked else {
            return XCTFail("expected the limit to be reached, got \(blocked)")
        }
        XCTAssertEqual(limit, 3)
    }

    /// Reaching the ceiling must read as "saved, not compared", never as a lost
    /// check-in — the photograph is the thing that cannot be retaken later.
    func testTheLimitMessageSaysThePhotoWasStillSaved() async {
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 1, cooldownAfterBusy: 0))
        await ledger.recordCall()

        let message = await ledger.check().message
        XCTAssertNotNil(message)
        XCTAssertTrue(message!.contains("saved"), "got: \(message!)")
    }

    func testANewDayResetsTheCountButNotTheLifetimeTotal() async {
        let yesterday = Date().addingTimeInterval(-86_400)
        let ledger = makeLedger(
            budget: JudgeBudget(dailyLimit: 2, cooldownAfterBusy: 0),
            now: yesterday
        )
        await ledger.recordCall(now: yesterday)
        await ledger.recordCall(now: yesterday)

        let blockedYesterday = await ledger.check(now: yesterday)
        XCTAssertFalse(blockedYesterday.isAllowed)

        let allowedToday = await ledger.check(now: Date())
        XCTAssertTrue(allowedToday.isAllowed, "a new day should reset the count")

        let snapshot = await ledger.snapshot()
        XCTAssertEqual(snapshot.usedToday, 0)
        XCTAssertEqual(snapshot.lifetimeCalls, 2, "lifetime totals survive the rollover")
    }

    // MARK: - The cooldown

    func testABusyProviderStartsACooldown() async {
        let now = Date()
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 100, cooldownAfterBusy: 30))

        await ledger.recordBusy(now: now)

        let decision = await ledger.check(now: now.addingTimeInterval(5))
        guard case .coolingDown = decision else {
            return XCTFail("expected a cooldown, got \(decision)")
        }
    }

    func testTheCooldownExpires() async {
        let now = Date()
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 100, cooldownAfterBusy: 30))

        await ledger.recordBusy(now: now)

        let after = await ledger.check(now: now.addingTimeInterval(31))
        XCTAssertTrue(after.isAllowed)
    }

    func testAZeroCooldownNeverBlocks() async {
        let now = Date()
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 100, cooldownAfterBusy: 0))

        await ledger.recordBusy(now: now)

        let decision = await ledger.check(now: now)
        XCTAssertTrue(decision.isAllowed)
    }

    // MARK: - Cache hits

    /// The whole point of the cache is that a hit costs nothing. If a hit
    /// consumed budget, caching would make the ceiling arrive sooner.
    func testACacheHitDoesNotConsumeTheDailyBudget() async {
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 2, cooldownAfterBusy: 0))

        for _ in 0..<10 { await ledger.recordCacheHit() }

        let decision = await ledger.check()
        XCTAssertTrue(decision.isAllowed)
        let snapshot = await ledger.snapshot()
        XCTAssertEqual(snapshot.usedToday, 0)
        XCTAssertEqual(snapshot.lifetimeCacheHits, 10)
    }

    func testTheCacheHitRateCountsBothPathsAndIsZeroWhenNothingHasHappened() async {
        let empty = makeLedger()
        let none = await empty.snapshot()
        XCTAssertEqual(none.cacheHitRate, 0, "must not divide by zero")

        let ledger = makeLedger()
        await ledger.recordCall()
        await ledger.recordCall()
        await ledger.recordCall()
        await ledger.recordCacheHit()

        let snapshot = await ledger.snapshot()
        XCTAssertEqual(snapshot.cacheHitRate, 0.25, accuracy: 0.0001)
    }

    // MARK: - Reporting

    func testRemainingTodayNeverGoesNegative() async {
        let ledger = makeLedger(budget: JudgeBudget(dailyLimit: 2, cooldownAfterBusy: 0))
        for _ in 0..<5 { await ledger.recordCall() }

        let snapshot = await ledger.snapshot()
        XCTAssertEqual(snapshot.remainingToday, 0)
    }

    func testUsageSurvivesANewLedgerForTheSameAccount() async {
        let first = makeLedger()
        await first.recordCall()
        await first.recordCall()

        let second = makeLedger()
        let snapshot = await second.snapshot()
        XCTAssertEqual(snapshot.usedToday, 2, "usage is persisted, not held in memory")
    }

    func testARaisedLimitIsPersisted() {
        let raised = JudgeBudget(dailyLimit: 500, cooldownAfterBusy: 10)
        let data = try! JSONEncoder().encode(raised)
        defaults.set(data, forKey: JudgeBudgetLedger.budgetKey("test-account"))

        let stored = JudgeBudgetLedger.storedBudget(accountID: "test-account", defaults: defaults)
        XCTAssertEqual(stored, raised)
    }

    func testAnAbsentStoredBudgetFallsBackToTheDefault() {
        let stored = JudgeBudgetLedger.storedBudget(accountID: "never-set", defaults: defaults)
        XCTAssertEqual(stored, .default)
    }

    /// Deleting an account must not leave its counts behind for whoever signs
    /// in next.
    func testRemoveAllClearsUsageAndBudget() async {
        let ledger = makeLedger()
        await ledger.recordCall()
        await ledger.updateBudget(JudgeBudget(dailyLimit: 7, cooldownAfterBusy: 1))

        JudgeBudgetLedger.removeAll(accountID: "test-account", defaults: defaults)

        XCTAssertNil(defaults.data(forKey: JudgeBudgetLedger.usageKey("test-account")))
        XCTAssertNil(defaults.data(forKey: JudgeBudgetLedger.budgetKey("test-account")))
    }

    func testCountsAreScopedPerAccount() async {
        let first = JudgeBudgetLedger(accountID: "one", defaults: defaults)
        let second = JudgeBudgetLedger(accountID: "two", defaults: defaults)

        await first.recordCall()
        await first.recordCall()

        let firstSnapshot = await first.snapshot()
        let secondSnapshot = await second.snapshot()
        XCTAssertEqual(firstSnapshot.usedToday, 2)
        XCTAssertEqual(secondSnapshot.usedToday, 0)
    }

    func testTheUnlimitedBudgetNeverBlocks() async {
        let ledger = makeLedger(budget: .unlimited)
        for _ in 0..<1_000 { await ledger.recordCall() }

        let decision = await ledger.check()
        XCTAssertTrue(decision.isAllowed)
    }
}
