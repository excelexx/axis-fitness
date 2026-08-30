import AuthenticationServices
import Foundation

@testable import Axis

/// A controllable stand-in for the real authentication service.
///
/// `AppModel.init(authentication:)` has accepted an injected service since the
/// Firebase migration landed and nothing has ever used it. Everything about
/// account handling — the phase machine, the store lifecycle, what happens when
/// deletion fails halfway — has therefore only been exercised by hand, against
/// a live Firebase project, which is the reason none of it was tested.
///
/// Named with the `Auth` prefix because `AxisTests` is one compilation unit and
/// a second `StubService` would break the whole target.
@MainActor
final class AuthStubService: AuthenticationService {
    var configuration: AuthenticationConfiguration = .ready(
        googleSignInReady: true,
        googleIssue: nil
    )
    /// What `restoreSession()` returns. Nil means "no valid session", which is
    /// how the real service reports a revoked or deleted account.
    var restorableUser: AuthenticatedUser?
    var signInResult: Result<AuthenticatedUser, Error> = .success(.stub())
    var signOutError: Error?
    var deleteError: Error?
    var linkError: Error?
    /// Providers already attached. Mirrors Firebase's providerData.
    var linkedProviders: Set<String> = ["apple.com"]

    private(set) var prepareCount = 0
    private(set) var restoreCount = 0
    private(set) var signOutCount = 0
    private(set) var deleteCount = 0
    private(set) var linkCount = 0

    func prepare() -> AuthenticationConfiguration {
        prepareCount += 1
        return configuration
    }

    func restoreSession() async -> AuthenticatedUser? {
        restoreCount += 1
        return restorableUser
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) throws {}

    func completeAppleSignIn(
        _ result: Result<ASAuthorization, Error>
    ) async throws -> AuthenticatedUser {
        try signInResult.get()
    }

    func signInWithGoogle() async throws -> AuthenticatedUser {
        try signInResult.get()
    }

    func signOut() throws {
        signOutCount += 1
        if let signOutError { throw signOutError }
    }

    func deleteAccount() async throws {
        deleteCount += 1
        if let deleteError { throw deleteError }
    }

    func handleOpenURL(_ url: URL) -> Bool { false }

    func link(_ provider: SignInProvider) async throws -> AuthenticatedUser {
        linkCount += 1
        if let linkError { throw linkError }
        guard !linkedProviders.contains(provider.firebaseProviderID) else {
            throw AuthenticationError.providerAlreadyLinked
        }
        linkedProviders.insert(provider.firebaseProviderID)
        let current = restorableUser ?? .stub()
        let updated = AuthenticatedUser(
            id: current.id,
            displayName: current.displayName,
            email: current.email,
            providerIDs: linkedProviders.sorted()
        )
        restorableUser = updated
        return updated
    }
}

extension AuthenticatedUser {
    /// A distinct account id per call unless one is given, so a test that opens
    /// a store never collides with another test's directory on disk.
    static func stub(
        id: String = "test-\(UUID().uuidString)",
        displayName: String? = "Test Person",
        email: String? = "test@example.invalid",
        providerIDs: [String] = ["apple.com"]
    ) -> AuthenticatedUser {
        AuthenticatedUser(
            id: id,
            displayName: displayName,
            email: email,
            providerIDs: providerIDs
        )
    }
}

enum AuthFixture {
    /// The error Firebase raises when a sensitive operation needs a fresh
    /// sign-in. AppModel special-cases it, so a test needs the real shape.
    static var requiresRecentLogin: NSError {
        NSError(domain: "FIRAuthErrorDomain", code: 17014)
    }

    static var cancelled: NSError {
        NSError(
            domain: ASAuthorizationError.errorDomain,
            code: ASAuthorizationError.canceled.rawValue
        )
    }

    static var generic: NSError {
        NSError(domain: "test", code: 1)
    }
}
