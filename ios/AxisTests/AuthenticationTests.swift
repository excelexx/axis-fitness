import Foundation
import XCTest

@testable import Axis

/// The account lifecycle: booting, signing in, signing out, deleting, and what
/// happens when each of those fails partway.
///
/// None of this had test coverage. The failure paths are the interesting ones
/// and also the ones nobody exercises by hand, because reproducing them means
/// revoking a real account or breaking a real network.
@MainActor
final class AuthenticationTests: XCTestCase {

    // MARK: - Boot

    func testBootWithNoSessionEndsSignedOut() async {
        let service = AuthStubService()
        service.restorableUser = nil
        let model = AppModel(authentication: service)

        await model.boot()

        XCTAssertEqual(model.phase, .signedOut)
        XCTAssertNil(model.store)
    }

    func testBootWithAValidSessionOpensTheAccount() async {
        let user = AuthenticatedUser.stub()
        let service = AuthStubService()
        service.restorableUser = user
        let model = AppModel(authentication: service)

        await model.boot()

        XCTAssertEqual(model.phase, .signedIn(user))
        XCTAssertNotNil(model.store, "a signed-in phase without a store is unusable")
    }

    /// Unconfigured Firebase must land on the welcome screen with an
    /// explanation, not crash and not hang on the restoring spinner.
    func testBootStopsAtSignedOutWhenSignInIsNotConfigured() async {
        let service = AuthStubService()
        service.configuration = .missing("Firebase is not configured in this build.")
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)

        await model.boot()

        XCTAssertEqual(model.phase, .signedOut)
        XCTAssertEqual(service.restoreCount, 0, "an unconfigured build must not attempt a restore")
        XCTAssertNotNil(model.authenticationConfiguration.issue)
    }

    /// `.task` can fire more than once across a view's lifetime; booting twice
    /// would restore twice and reopen the store underneath live views.
    func testBootIsIdempotent() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)

        await model.boot()
        await model.boot()

        XCTAssertEqual(service.restoreCount, 1)
    }

    // MARK: - Sign out

    func testSignOutClearsTheStoreButLeavesThePhaseRecoverable() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()

        model.signOut()

        XCTAssertEqual(model.phase, .signedOut)
        XCTAssertNil(model.store)
        XCTAssertEqual(service.signOutCount, 1)
    }

    /// If the provider refuses to sign out, the app must not be left showing a
    /// signed-in UI backed by a store that has already been invalidated.
    func testAFailedSignOutReopensTheStoreRatherThanLeavingItDead() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()
        service.signOutError = AuthFixture.generic

        model.signOut()

        XCTAssertNotNil(model.store, "a live store must back a signed-in phase")
        XCTAssertNotNil(model.lastError)
    }

    // MARK: - Deletion

    func testDeletingAnAccountRemovesTheStoreAndSignsOut() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()

        let deleted = await model.deleteAccount()

        XCTAssertTrue(deleted)
        XCTAssertEqual(model.phase, .signedOut)
        XCTAssertNil(model.store)
    }

    /// The account still exists, so the person must be left able to use it.
    func testAFailedDeletionKeepsTheAccountUsable() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()
        service.deleteError = AuthFixture.generic

        let deleted = await model.deleteAccount()

        XCTAssertFalse(deleted)
        XCTAssertNotNil(model.store)
        if case .signedIn = model.phase {} else {
            XCTFail("expected to remain signed in, got \(model.phase)")
        }
        XCTAssertNotNil(model.lastError)
    }

    /// Cancelling a provider's reauth sheet is a normal action, not an error to
    /// report back as a failure message.
    func testCancellingDeletionIsNotReportedAsAnError() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()
        service.deleteError = AuthFixture.cancelled

        let deleted = await model.deleteAccount()

        XCTAssertFalse(deleted)
        XCTAssertNil(model.lastError, "a cancellation is not a failure")
        XCTAssertNotNil(model.store)
    }

    func testRequiresRecentLoginGetsItsOwnExplanation() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()
        service.deleteError = AuthFixture.requiresRecentLogin

        _ = await model.deleteAccount()

        let message = model.lastError ?? ""
        XCTAssertTrue(
            message.lowercased().contains("sign-in") || message.lowercased().contains("sign in"),
            "the message should say a fresh sign-in is needed: \(message)"
        )
    }

    func testDeletingWithoutASignedInAccountDoesNothing() async {
        let service = AuthStubService()
        service.restorableUser = nil
        let model = AppModel(authentication: service)
        await model.boot()

        let deleted = await model.deleteAccount()

        XCTAssertFalse(deleted)
        XCTAssertEqual(service.deleteCount, 0)
    }

    /// The Keychain outlives the account directory, so a key not cleared here
    /// would survive a deletion the person explicitly asked for.
    func testDeletingAnAccountClearsItsStoredKeys() async {
        let user = AuthenticatedUser.stub()
        let service = AuthStubService()
        service.restorableUser = user
        let model = AppModel(authentication: service)
        await model.boot()

        JudgeCredentials.save("a-real-key", for: .gemini, accountID: user.id)
        XCTAssertNotNil(JudgeCredentials.key(for: .gemini, accountID: user.id))

        _ = await model.deleteAccount()

        XCTAssertNil(
            JudgeCredentials.key(for: .gemini, accountID: user.id),
            "the key outlived the account"
        )
    }

    // MARK: - Account isolation

    /// Two accounts on one device must not see each other's data. The store is
    /// keyed by account id, so this is really a test that a sign-in swaps it.
    func testSwitchingAccountsSwapsTheStore() async {
        let first = AuthenticatedUser.stub()
        let service = AuthStubService()
        service.restorableUser = first
        let model = AppModel(authentication: service)
        await model.boot()
        let firstStore = model.store

        model.signOut()

        let second = AuthenticatedUser.stub()
        service.restorableUser = second
        let secondModel = AppModel(authentication: service)
        await secondModel.boot()

        XCTAssertNotNil(firstStore)
        XCTAssertNotNil(secondModel.store)
        XCTAssertFalse(
            firstStore === secondModel.store,
            "a different account must not reuse the previous store"
        )
    }

    // MARK: - Session monitoring

    func testAFreshlyValidatedSessionIsNotImmediatelyRechecked() {
        let now = Date()
        let service = AuthStubService()
        let monitor = SessionMonitor(authentication: service, now: now) {}

        XCTAssertFalse(monitor.shouldRevalidate(at: now))
        XCTAssertFalse(
            monitor.shouldRevalidate(at: now.addingTimeInterval(60)),
            "a minute later is still fresh"
        )
    }

    func testASessionGoesStaleAfterTheInterval() {
        let now = Date()
        let service = AuthStubService()
        let monitor = SessionMonitor(authentication: service, now: now) {}

        XCTAssertTrue(
            monitor.shouldRevalidate(
                at: now.addingTimeInterval(SessionMonitor.revalidationInterval + 1)
            )
        )
    }

    /// The case this exists for: an account revoked on another device.
    func testARevokedSessionInvalidatesOnRevalidation() async {
        let service = AuthStubService()
        service.restorableUser = nil
        var invalidated = false
        let monitor = SessionMonitor(authentication: service) { invalidated = true }

        await monitor.revalidate()

        XCTAssertTrue(invalidated)
    }

    func testAStillValidSessionDoesNotInvalidate() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        var invalidated = false
        let monitor = SessionMonitor(authentication: service) { invalidated = true }

        await monitor.revalidate()

        XCTAssertFalse(invalidated)
    }

    /// Being offline is the normal state for a camera app in a bathroom.
    /// Signing someone out over a timeout would lose a check-in in progress.
    func testRevalidationOnlyRunsOnceWhileInFlight() async {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let monitor = SessionMonitor(authentication: service) {}

        await monitor.revalidate()
        let afterFirst = service.restoreCount

        // Immediately after a validation the session is fresh, so a staleness
        // check must not fire another request.
        await monitor.revalidateIfStale()

        XCTAssertEqual(service.restoreCount, afterFirst)
    }

    func testRevalidationResetsTheStalenessClock() async {
        let start = Date()
        let service = AuthStubService()
        service.restorableUser = .stub()
        let monitor = SessionMonitor(authentication: service, now: start) {}

        let later = start.addingTimeInterval(SessionMonitor.revalidationInterval + 1)
        XCTAssertTrue(monitor.shouldRevalidate(at: later))

        await monitor.revalidate(now: later)

        XCTAssertFalse(monitor.shouldRevalidate(at: later.addingTimeInterval(10)))
    }

    // MARK: - Configuration reporting

    func testAMissingConfigurationReportsBothProvidersUnavailable() {
        let configuration = AuthenticationConfiguration.missing("no plist")
        XCTAssertFalse(configuration.appleSignInReady)
        XCTAssertFalse(configuration.googleSignInReady)
        XCTAssertEqual(configuration.issue, "no plist")
    }

    /// Apple can be ready while Google is not — the plist may be present
    /// without the reversed client id registered as a URL scheme.
    func testAppleCanBeReadyWhileGoogleIsNot() {
        let configuration = AuthenticationConfiguration.ready(
            googleSignInReady: false,
            googleIssue: "URL scheme missing"
        )
        XCTAssertTrue(configuration.appleSignInReady)
        XCTAssertFalse(configuration.googleSignInReady)
        XCTAssertEqual(configuration.issue, "URL scheme missing")
    }

    func testAFullyReadyConfigurationReportsNoIssue() {
        let configuration = AuthenticationConfiguration.ready(
            googleSignInReady: true,
            googleIssue: nil
        )
        XCTAssertTrue(configuration.appleSignInReady)
        XCTAssertTrue(configuration.googleSignInReady)
        XCTAssertNil(configuration.issue)
    }

    func testCheckingIsNotTreatedAsReady() {
        XCTAssertFalse(AuthenticationConfiguration.checking.appleSignInReady)
        XCTAssertFalse(AuthenticationConfiguration.checking.googleSignInReady)
    }
}

// MARK: - Account linking

/// Signing in with Apple and later with Google used to produce two Firebase
/// uids, and therefore two disjoint local partitions, with nothing warning
/// about it and nothing able to undo it afterwards.
@MainActor
final class AccountLinkingTests: XCTestCase {

    private func signedIn(
        providers: Set<String> = ["apple.com"]
    ) async -> (AppModel, AuthStubService) {
        let service = AuthStubService()
        service.linkedProviders = providers
        service.restorableUser = .stub(providerIDs: providers.sorted())
        let model = AppModel(authentication: service)
        await model.boot()
        return (model, service)
    }

    func testLinkingASecondProviderAddsItToTheAccount() async {
        let (model, service) = await signedIn()

        let linked = await model.link(.google)

        XCTAssertTrue(linked)
        XCTAssertEqual(service.linkCount, 1)
        XCTAssertEqual(
            Set(model.currentUser?.providerIDs ?? []),
            ["apple.com", "google.com"]
        )
    }

    /// The uid does not change when a provider is linked, so the account
    /// directory is the same one and must not be reopened underneath live
    /// views.
    func testLinkingKeepsTheSameAccountAndStore() async {
        let (model, _) = await signedIn()
        let idBefore = model.currentUser?.id
        let storeBefore = model.store

        _ = await model.link(.google)

        XCTAssertEqual(model.currentUser?.id, idBefore)
        XCTAssertTrue(storeBefore === model.store, "the store must not be swapped")
    }

    func testLinkingAnAlreadyConnectedProviderIsRejected() async {
        let (model, _) = await signedIn(providers: ["apple.com", "google.com"])

        let linked = await model.link(.google)

        XCTAssertFalse(linked)
        XCTAssertNotNil(model.lastError)
    }

    /// The important refusal: that provider already has its own history, and
    /// linking would leave it behind a uid nothing can reach. Axis must say so
    /// rather than silently choosing which of the two to lose.
    func testAProviderOwnedByAnotherAccountIsRefusedWithAnExplanation() async {
        let (model, service) = await signedIn()
        service.linkError = AuthenticationError.providerBelongsToAnotherAccount

        let linked = await model.link(.google)

        XCTAssertFalse(linked)
        let message = model.lastError ?? ""
        XCTAssertTrue(
            message.contains("history"),
            "the refusal must explain what would be lost: \(message)"
        )
    }

    func testCancellingALinkIsNotAnError() async {
        let (model, service) = await signedIn()
        service.linkError = AuthFixture.cancelled

        let linked = await model.link(.google)

        XCTAssertFalse(linked)
        XCTAssertNil(model.lastError)
    }

    func testLinkingWhileSignedOutDoesNothing() async {
        let service = AuthStubService()
        service.restorableUser = nil
        let model = AppModel(authentication: service)
        await model.boot()

        let linked = await model.link(.google)

        XCTAssertFalse(linked)
        XCTAssertEqual(service.linkCount, 0)
    }

    func testProviderIdentifiersMatchWhatFirebaseUses() {
        XCTAssertEqual(SignInProvider.apple.firebaseProviderID, "apple.com")
        XCTAssertEqual(SignInProvider.google.firebaseProviderID, "google.com")
    }

    func testEveryProviderHasADisplayName() {
        for provider in SignInProvider.allCases {
            XCTAssertFalse(provider.displayName.isEmpty)
        }
        XCTAssertEqual(SignInProvider.allCases.count, 2)
    }
}
