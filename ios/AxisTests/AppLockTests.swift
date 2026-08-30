import LocalAuthentication
import XCTest

@testable import Axis

/// The second lock, between an unlocked device and the photographs.
///
/// `docs/THREAT_MODEL.md` lists "someone holding an unlocked, signed-in iPhone"
/// as not covered. The failure these tests guard against is not a crash — it is
/// the lock quietly not locking, or locking someone out of their own history.
@MainActor
final class AppLockTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "app-lock-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    /// A controllable stand-in for `LAContext`, so the lock is testable with no
    /// device, no passcode and no enrolled face.
    @MainActor
    private final class StubContext: LAContextProviding {
        var biometryType: LABiometryType = .faceID
        var canEvaluate = true
        var evaluateResult: Result<Bool, Error> = .success(true)
        private(set) var evaluateCount = 0
        var canEvaluateError: NSError?

        func canEvaluatePolicy(_ policy: LAPolicy, error: NSErrorPointer) -> Bool {
            if !canEvaluate { error?.pointee = canEvaluateError }
            return canEvaluate
        }

        func evaluatePolicy(_ policy: LAPolicy, localizedReason: String) async throws -> Bool {
            evaluateCount += 1
            return try evaluateResult.get()
        }
    }

    private func makeLock(
        account: String = "lock-account",
        context: StubContext? = nil
    ) -> (AppLock, StubContext) {
        let context = context ?? StubContext()
        let lock = AppLock(accountID: account, defaults: defaults) { context }
        return (lock, context)
    }

    // MARK: - Default state

    /// A privacy feature that surprises someone is a support problem, and one
    /// that locks them out of their own photographs is worse than the exposure
    /// it prevents.
    func testTheLockIsOffByDefault() {
        let (lock, _) = makeLock()

        XCTAssertFalse(lock.isEnabled)
        XCTAssertEqual(lock.state, .open)
    }

    /// Otherwise the setting would apply only from the next cold start, which
    /// nobody would expect from a switch labelled "lock Axis".
    func testEnablingItAndRelaunchingStartsLocked() {
        let (first, _) = makeLock()
        first.isEnabled = true

        let (relaunched, _) = makeLock()

        XCTAssertTrue(relaunched.isEnabled)
        XCTAssertEqual(relaunched.state, .locked)
    }

    /// Turning it on must not lock someone out of the screen they used to turn
    /// it on.
    func testTurningItOnDoesNotLockImmediately() {
        let (lock, _) = makeLock()

        lock.isEnabled = true

        XCTAssertEqual(lock.state, .open)
    }

    func testTurningItOffOpensTheLock() {
        let (lock, _) = makeLock()
        lock.isEnabled = true
        lock.lockNow()
        XCTAssertEqual(lock.state, .locked)

        lock.isEnabled = false

        XCTAssertEqual(lock.state, .open)
    }

    func testTheSettingIsScopedPerAccount() {
        let (first, _) = makeLock(account: "one")
        first.isEnabled = true

        let (second, _) = makeLock(account: "two")

        XCTAssertFalse(second.isEnabled)
        XCTAssertEqual(second.state, .open)
    }

    // MARK: - The grace window

    /// Zero grace would lock on every glance at a notification, which trains
    /// people to turn the feature off entirely.
    func testAShortBackgroundDoesNotLock() {
        let (lock, _) = makeLock()
        lock.isEnabled = true
        let start = Date()

        lock.applicationWillEnterForeground(
            backgroundedAt: start,
            now: start.addingTimeInterval(10)
        )

        XCTAssertEqual(lock.state, .open)
    }

    func testALongBackgroundLocks() {
        let (lock, _) = makeLock()
        lock.isEnabled = true
        let start = Date()

        lock.applicationWillEnterForeground(
            backgroundedAt: start,
            now: start.addingTimeInterval(AppLock.defaultGrace + 1)
        )

        XCTAssertEqual(lock.state, .locked)
    }

    func testTheGraceWindowBoundaryLocks() {
        let (lock, _) = makeLock()
        lock.isEnabled = true
        let start = Date()

        lock.applicationWillEnterForeground(
            backgroundedAt: start,
            now: start.addingTimeInterval(AppLock.defaultGrace)
        )

        XCTAssertEqual(lock.state, .locked, "at exactly the interval it should lock")
    }

    func testAZeroGraceLocksImmediately() {
        let (lock, _) = makeLock()
        lock.isEnabled = true
        lock.graceInterval = 0
        let start = Date()

        lock.applicationWillEnterForeground(backgroundedAt: start, now: start)

        XCTAssertEqual(lock.state, .locked)
    }

    func testAConfiguredGraceSurvivesARelaunch() {
        let (first, _) = makeLock()
        first.graceInterval = 900

        let (second, _) = makeLock()

        XCTAssertEqual(second.graceInterval, 900)
    }

    /// A disabled lock must never lock, whatever the app does.
    func testADisabledLockNeverLocks() {
        let (lock, _) = makeLock()
        let start = Date()

        lock.applicationWillEnterForeground(
            backgroundedAt: start,
            now: start.addingTimeInterval(10_000)
        )
        lock.lockNow()

        XCTAssertEqual(lock.state, .open)
    }

    /// A cold launch has no background timestamp, and must not be treated as
    /// an infinitely long absence on top of the already-locked initial state.
    func testNoBackgroundTimestampDoesNotChangeState() {
        let (lock, _) = makeLock()
        lock.isEnabled = true

        lock.applicationWillEnterForeground(backgroundedAt: nil)

        XCTAssertEqual(lock.state, .open)
    }

    func testEveryGraceOptionHasALabel() {
        for option in AppLock.graceOptions {
            XCTAssertFalse(AppLock.graceLabel(option).isEmpty)
        }
        XCTAssertEqual(AppLock.graceLabel(0), "Immediately")
        XCTAssertEqual(AppLock.graceLabel(300), "5 minutes")
        XCTAssertEqual(AppLock.graceLabel(60), "1 minute", "singular, not \"1 minutes\"")
        XCTAssertEqual(AppLock.graceLabel(3600), "1 hour")
    }

    // MARK: - Authenticating

    func testASuccessfulAuthenticationOpensTheLock() async {
        let (lock, context) = makeLock()
        lock.isEnabled = true
        lock.lockNow()

        await lock.authenticate()

        XCTAssertEqual(lock.state, .open)
        XCTAssertEqual(context.evaluateCount, 1)
    }

    func testAFailedAuthenticationStaysLocked() async {
        let context = StubContext()
        context.evaluateResult = .success(false)
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true
        lock.lockNow()

        await lock.authenticate()

        XCTAssertEqual(lock.state, .locked)
    }

    /// Cancelling is the person choosing not to unlock right now. Reporting it
    /// as an error would make an ordinary action look broken, and would push
    /// them toward the "continue without unlocking" escape hatch.
    func testCancellingReturnsToLockedRatherThanReportingAnError() async {
        let context = StubContext()
        context.evaluateResult = .failure(
            NSError(domain: LAError.errorDomain, code: LAError.userCancel.rawValue)
        )
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true
        lock.lockNow()

        await lock.authenticate()

        XCTAssertEqual(lock.state, .locked)
    }

    func testARealFailureReportsSomethingActionable() async {
        let context = StubContext()
        context.evaluateResult = .failure(
            NSError(domain: LAError.errorDomain, code: LAError.biometryLockout.rawValue)
        )
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true
        lock.lockNow()

        await lock.authenticate()

        guard case .unavailable(let reason) = lock.state else {
            return XCTFail("expected .unavailable, got \(lock.state)")
        }
        XCTAssertTrue(reason.lowercased().contains("passcode"), "got: \(reason)")
    }

    func testAuthenticatingWhenNotLockedDoesNothing() async {
        let (lock, context) = makeLock()

        await lock.authenticate()

        XCTAssertEqual(context.evaluateCount, 0, "an open lock must not prompt")
    }

    // MARK: - Not trapping anyone

    /// Locking someone out of their own photographs because the device has no
    /// passcode would be a worse outcome than the exposure the lock prevents.
    func testAnUnavailableLockCanBeDismissed() async {
        let context = StubContext()
        context.evaluateResult = .failure(
            NSError(domain: LAError.errorDomain, code: LAError.passcodeNotSet.rawValue)
        )
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true
        lock.lockNow()
        await lock.authenticate()

        lock.escape()

        XCTAssertEqual(lock.state, .open)
    }

    /// The escape must not be reachable from a plain locked state, or it would
    /// be a way past the lock rather than out of a dead end.
    func testTheEscapeIsNotOfferedFromAPlainLockedState() {
        let (lock, _) = makeLock()
        lock.isEnabled = true
        lock.lockNow()

        XCTAssertFalse(lock.shouldOfferEscape)
        lock.escape()

        XCTAssertEqual(lock.state, .locked, "the escape must do nothing before it is offered")
        XCTAssertTrue(lock.isEnabled)
    }

    /// The case the simulator surfaced: `canEvaluatePolicy` returns true, so
    /// the lock is offered and enabled, but authentication can never actually
    /// succeed — no enrolled biometry and no device passcode. Those attempts
    /// come back as cancellations, not errors, so the `.unavailable` route
    /// never fires and the person is shut out of their own photographs with
    /// nothing but a button that re-prompts.
    func testRepeatedFailuresEventuallyOfferTheEscape() async {
        let context = StubContext()
        context.evaluateResult = .failure(
            NSError(domain: LAError.errorDomain, code: LAError.userCancel.rawValue)
        )
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true

        for attempt in 1...AppLock.attemptsBeforeEscape {
            lock.lockNow()
            await lock.authenticate()
            XCTAssertEqual(lock.failedAttempts, attempt)
        }

        XCTAssertTrue(lock.shouldOfferEscape)
    }

    /// Taking it turns the lock **off**, not merely open. Opening it alone
    /// would put the person straight back at the same wall next launch.
    func testTakingTheEscapeDisablesTheLock() async {
        let context = StubContext()
        context.evaluateResult = .success(false)
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true

        for _ in 1...AppLock.attemptsBeforeEscape {
            lock.lockNow()
            await lock.authenticate()
        }
        lock.escape()

        XCTAssertEqual(lock.state, .open)
        XCTAssertFalse(lock.isEnabled, "reopening alone would trap them again next launch")
    }

    func testASuccessfulUnlockResetsTheFailureCount() async {
        let context = StubContext()
        context.evaluateResult = .success(false)
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true

        lock.lockNow()
        await lock.authenticate()
        XCTAssertEqual(lock.failedAttempts, 1)

        context.evaluateResult = .success(true)
        lock.lockNow()
        await lock.authenticate()

        XCTAssertEqual(lock.failedAttempts, 0)
        XCTAssertFalse(lock.shouldOfferEscape)
    }

    /// An unavailable lock still offers it immediately, without waiting for
    /// three attempts that cannot succeed.
    func testAnUnavailableLockOffersTheEscapeAtOnce() async {
        let context = StubContext()
        context.evaluateResult = .failure(
            NSError(domain: LAError.errorDomain, code: LAError.passcodeNotSet.rawValue)
        )
        let (lock, _) = makeLock(context: context)
        lock.isEnabled = true
        lock.lockNow()

        await lock.authenticate()

        XCTAssertTrue(lock.shouldOfferEscape)
        lock.escape()
        XCTAssertEqual(lock.state, .open)
    }

    // MARK: - Capability

    func testCapabilityReportsWhatTheDeviceOffers() {
        let context = StubContext()
        context.biometryType = .touchID
        let (lock, _) = makeLock(context: context)

        let capability = lock.capability()

        XCTAssertTrue(capability.available)
        XCTAssertEqual(capability.label, "Touch ID")
        XCTAssertNil(capability.reason)
    }

    func testCapabilityExplainsWhyItIsUnavailable() {
        let context = StubContext()
        context.canEvaluate = false
        context.canEvaluateError = NSError(
            domain: LAError.errorDomain, code: LAError.passcodeNotSet.rawValue
        )
        let (lock, _) = makeLock(context: context)

        let capability = lock.capability()

        XCTAssertFalse(capability.available)
        XCTAssertNotNil(capability.reason)
    }

    /// A device with no biometry still gets a usable label, because the policy
    /// used falls back to the passcode.
    func testADeviceWithoutBiometryStillHasALabel() {
        let context = StubContext()
        context.biometryType = .none
        let (lock, _) = makeLock(context: context)

        XCTAssertEqual(lock.capability().label, "your passcode")
    }

    // MARK: - Cleanup

    func testDeletingAnAccountClearsItsLockSettings() {
        let (lock, _) = makeLock(account: "doomed")
        lock.isEnabled = true
        lock.graceInterval = 900

        AppLock.removeAll(accountID: "doomed", defaults: defaults)

        XCTAssertNil(defaults.object(forKey: AppLock.enabledKey("doomed")))
        XCTAssertNil(defaults.object(forKey: AppLock.graceKey("doomed")))
    }

    // MARK: - Cancellation classification

    func testEveryCancellationCodeIsRecognised() {
        for code in [LAError.userCancel, .systemCancel, .appCancel] {
            XCTAssertTrue(
                AppLock.isCancellation(NSError(domain: LAError.errorDomain, code: code.rawValue)),
                "\(code.rawValue) should be a cancellation"
            )
        }
    }

    func testARealFailureIsNotTreatedAsACancellation() {
        XCTAssertFalse(
            AppLock.isCancellation(
                NSError(domain: LAError.errorDomain, code: LAError.authenticationFailed.rawValue)
            )
        )
        XCTAssertFalse(AppLock.isCancellation(NSError(domain: "other", code: -1)))
    }
}
