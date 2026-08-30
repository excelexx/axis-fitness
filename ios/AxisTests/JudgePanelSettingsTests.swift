import Foundation
import XCTest

@testable import Axis

/// Panel membership, and the arithmetic that makes it safe to turn on.
///
/// `JudgeSettings` writes to the standard defaults, so each test clears its own
/// keys rather than assuming a clean device. The alternative — an injectable
/// store — would be a larger change to a type whose whole point is that it is
/// two lines per preference.
final class JudgePanelSettingsTests: XCTestCase {

    private let panelKey = "axis.judge.panelMembers"

    private var suite: UserDefaults!
    private var suiteName: String!

    /// A private suite, not the standard one.
    ///
    /// The test host shares `UserDefaults.standard` with the installed app, so
    /// reading it here would make these tests depend on whatever was last
    /// selected by hand in the simulator — which is how seven unrelated tests
    /// failed exactly once, immediately after a panel was configured on the
    /// device, and passed on every run before and after.
    override func setUp() {
        super.setUp()
        suiteName = "judge-settings-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
        JudgeSettings.store = suite
    }

    override func tearDown() {
        JudgeSettings.store = .standard
        suite.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Membership

    func testAnUnsetPanelIsEmptyAndInactive() {
        XCTAssertTrue(JudgeSettings.panelMembers.isEmpty)
        XCTAssertFalse(JudgeSettings.usesPanel)
    }

    func testMembershipRoundTrips() {
        let chosen = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.anthropic.defaultModel,
        ]
        JudgeSettings.panelMembers = chosen

        XCTAssertEqual(JudgeSettings.panelMembers, chosen)
        XCTAssertTrue(JudgeSettings.usesPanel)
    }

    /// A panel of one is the single-model path wearing a different name.
    func testOneMemberIsNotAPanel() {
        JudgeSettings.panelMembers = [JudgeProvider.gemini.defaultModel]

        XCTAssertFalse(JudgeSettings.usesPanel)
        XCTAssertEqual(JudgeSettings.providersInUse, [JudgeSettings.selectedProvider])
    }

    /// The catalogue is a compile-time constant, so a stored choice can outlive
    /// the model it names across an app update. Crashing on launch would be an
    /// absurd price for a stale preference.
    func testAStoredModelThatNoLongerExistsIsDroppedRatherThanFatal() {
        suite.set(
            ["gemini:gemini-3.5-flash-lite", "openai:a-model-that-was-retired"],
            forKey: panelKey
        )

        XCTAssertEqual(JudgeSettings.panelMembers.count, 1)
        XCTAssertEqual(JudgeSettings.panelMembers.first?.provider, .gemini)
        XCTAssertFalse(JudgeSettings.usesPanel, "one survivor is not a panel")
    }

    // MARK: - Providers in use

    /// Two models from one provider is a legitimate panel and a cheaper one:
    /// it needs a single key.
    func testTwoModelsFromOneProviderCountAsOneProvider() {
        JudgeSettings.panelMembers = JudgeProvider.gemini.models
        XCTAssertGreaterThanOrEqual(JudgeProvider.gemini.models.count, 2)

        XCTAssertTrue(JudgeSettings.usesPanel)
        XCTAssertEqual(JudgeSettings.providersInUse, [.gemini])
    }

    func testProvidersInUseIsDeduplicatedAndOrdered() {
        JudgeSettings.panelMembers = [
            JudgeProvider.anthropic.defaultModel,
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.gemini.models[1],
            JudgeProvider.anthropic.models[1],
        ]

        XCTAssertEqual(JudgeSettings.providersInUse, [.anthropic, .gemini])
    }

    // MARK: - The image policy across a panel

    /// A panel sends **one** prepared pair to several providers, so it must
    /// satisfy the tightest of them. Preparing per provider would send each
    /// model slightly different pixels, and the panel's answers would then
    /// differ partly because its inputs did — poisoning the exact signal the
    /// panel exists to read.
    func testThePolicyForAPanelIsTheTightestOfItsMembers() {
        let policy = JudgeImagePipeline.Policy.satisfying([.anthropic, .gemini, .openAI])

        XCTAssertEqual(
            policy.maxDimension,
            JudgeImagePipeline.Policy.gemini.maxDimension,
            "Gemini has the smallest ceiling of the three")
        XCTAssertEqual(policy.maxBytes, JudgeImagePipeline.Policy.gemini.maxBytes)
    }

    func testASingleProviderPolicyIsUnchangedByGoingThroughTheCombiner() {
        for provider in JudgeProvider.allCases {
            XCTAssertEqual(
                JudgeImagePipeline.Policy.satisfying([provider]),
                JudgeImagePipeline.Policy.forProvider(provider),
                "\(provider)")
        }
    }

    func testAnEmptyProviderListStillYieldsAUsablePolicy() {
        let policy = JudgeImagePipeline.Policy.satisfying([])

        XCTAssertGreaterThan(policy.maxDimension, 0)
        XCTAssertNotNil(policy.maxBytes)
    }
}

/// Charging a panel correctly.
///
/// The failure this guards against is quiet and arrives as a bill: someone
/// turns on a feature described as "ask more than one model" and triples their
/// spend without the ceiling noticing.
final class JudgePanelBudgetTests: XCTestCase {

    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        // A private suite so the ledger's persistence does not touch the
        // device's real spending record.
        defaults = UserDefaults(suiteName: "panel-budget-\(UUID().uuidString)")
    }

    private func ledger(limit: Int) -> JudgeBudgetLedger {
        JudgeBudgetLedger(
            accountID: "panel-test",
            budget: JudgeBudget(dailyLimit: limit, cooldownAfterBusy: 0),
            defaults: defaults
        )
    }

    func testAPanelChargesOncePerMember() async {
        let ledger = ledger(limit: 100)

        await ledger.recordCall(calls: 3)
        let snapshot = await ledger.snapshot()

        XCTAssertEqual(snapshot.usedToday, 3)
    }

    func testTheDefaultIsStillASingleCall() async {
        let ledger = ledger(limit: 100)

        await ledger.recordCall()
        let snapshot = await ledger.snapshot()

        XCTAssertEqual(snapshot.usedToday, 1)
    }

    /// Stopping half way through leaves a partial consensus, which is neither
    /// the panel's answer nor a single model's.
    func testAPanelThatWouldOverrunTheCeilingIsRefusedBeforeItStarts() async {
        let ledger = ledger(limit: 10)
        await ledger.recordCall(calls: 8)

        let single = await ledger.check(calls: 1)
        XCTAssertTrue(single.isAllowed, "one more call still fits")

        let panel = await ledger.check(calls: 3)
        XCTAssertFalse(
            panel.isAllowed,
            "a three-model panel with two calls left must not start")
    }

    func testAPanelThatExactlyFillsTheCeilingIsAllowed() async {
        let ledger = ledger(limit: 10)
        await ledger.recordCall(calls: 7)

        let decision = await ledger.check(calls: 3)
        XCTAssertTrue(decision.isAllowed)
    }

    /// A nonsensical count is clamped rather than trusted. A zero would let a
    /// caller spend without charging.
    func testANonPositiveCountIsChargedAsOne() async {
        let ledger = ledger(limit: 100)

        await ledger.recordCall(calls: 0)
        await ledger.recordCall(calls: -5)
        let snapshot = await ledger.snapshot()

        XCTAssertEqual(snapshot.usedToday, 2)
    }
}

/// The store is injectable for one reason, and this is the test that says so.
///
/// Without it, `JudgeSettings.store` reads as an ordinary seam somebody might
/// tidy away, and the flake it prevents only reappears when a person has
/// touched the app by hand — the hardest kind of failure to attribute.
final class JudgeSettingsStoreTests: XCTestCase {

    func testTheStoreDefaultsToTheStandardSuite() {
        XCTAssertEqual(JudgeSettings.store, .standard)
    }

    func testRedirectingTheStoreIsolatesEveryPreference() throws {
        let name = "judge-isolation-\(UUID().uuidString)"
        let suite = try XCTUnwrap(UserDefaults(suiteName: name))
        defer {
            JudgeSettings.store = .standard
            suite.removePersistentDomain(forName: name)
        }

        JudgeSettings.store = suite
        JudgeSettings.panelMembers = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.anthropic.defaultModel,
        ]
        JudgeSettings.selectedModel = JudgeProvider.openAI.defaultModel

        XCTAssertNotNil(suite.stringArray(forKey: "axis.judge.panelMembers"))
        XCTAssertNotNil(suite.string(forKey: "axis.judge.selectedModel"))

        JudgeSettings.store = .standard
        XCTAssertNil(
            UserDefaults.standard.object(forKey: "axis.judge.panelMembers"),
            "a preference written under the test suite must not reach the device's")
    }
}
