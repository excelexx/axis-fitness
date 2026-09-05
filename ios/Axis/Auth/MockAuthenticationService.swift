#if AXIS_MOCK_AUTH

import AuthenticationServices
import Foundation

/// A signed-in account for development, with no Firebase project behind it.
///
/// Without `GoogleService-Info.plist` the app stops at the welcome screen with
/// both provider buttons disabled, which means Today, Scan, Progress and Routine are
/// unreachable on any machine that has not been handed real Firebase
/// credentials. That is a poor trade: the four tabs have nothing to do with
/// authentication, and waiting on a console invite to look at them is wasted
/// time.
///
/// The whole file is inside `#if AXIS_MOCK_AUTH`, which `project.yml` sets on
/// the debug configuration only. Fencing the file rather than the call site is
/// deliberate — a condition around only the `AppModel` branch would still
/// compile and link this type into a release build.
///
/// The account identifier is a fixed string rather than a fresh UUID, because
/// `AppModel.activate` opens `AccountStore(accountID: user.id)`. A new
/// identifier per launch would hand every launch an empty scan library and make
/// anything longitudinal — which is the entire product — impossible to look at.
@MainActor
final class MockAuthenticationService: AuthenticationService {
    /// Stable across launches. Every check-in, photo and preference written in
    /// development lands under `Accounts/<sha256(this)>/` and is still there
    /// next time.
    static let accountID = "mock-dev-0001"

    private static let signedInKey = "axis.mockAuth.signedIn"

    private var linkedProviders: Set<String> = ["apple.com"]

    private var user: AuthenticatedUser {
        AuthenticatedUser(
            id: Self.accountID,
            displayName: "Dev Account",
            email: "dev@example.invalid",
            providerIDs: linkedProviders.sorted()
        )
    }

    func prepare() -> AuthenticationConfiguration {
        .ready(googleSignInReady: true, googleIssue: nil)
    }

    func restoreSession() async -> AuthenticatedUser? {
        UserDefaults.standard.bool(forKey: Self.signedInKey) ? user : nil
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) throws {
        request.requestedScopes = [.fullName, .email]
    }

    func completeAppleSignIn(
        _ result: Result<ASAuthorization, Error>
    ) async throws -> AuthenticatedUser {
        signIn()
    }

    func signInWithGoogle() async throws -> AuthenticatedUser {
        signIn()
    }

    func signOut() throws {
        UserDefaults.standard.set(false, forKey: Self.signedInKey)
    }

    /// Local only. There is no remote identity to delete, and the caller still
    /// removes this account's files, so the observable outcome matches the real
    /// service closely enough to exercise the deletion path.
    func deleteAccount() async throws {
        UserDefaults.standard.set(false, forKey: Self.signedInKey)
    }

    func handleOpenURL(_ url: URL) -> Bool { false }

    /// The development account is already both providers, so linking is a
    /// no-op that succeeds -- enough to exercise the settings flow without
    /// pretending there is a second identity to attach.
    func link(_ provider: SignInProvider) async throws -> AuthenticatedUser {
        guard !linkedProviders.contains(provider.firebaseProviderID) else {
            throw AuthenticationError.providerAlreadyLinked
        }
        linkedProviders.insert(provider.firebaseProviderID)
        return user
    }

    private func signIn() -> AuthenticatedUser {
        UserDefaults.standard.set(true, forKey: Self.signedInKey)
        return user
    }
}

/// Chooses between the real service and the mock.
///
/// The mock is used only when Firebase is genuinely unconfigured, so dropping a
/// real `GoogleService-Info.plist` into the target switches the app back to real
/// authentication with no code change and no scheme argument. Keeping the policy
/// here rather than in `AppModel` means later changes to it never touch a shared
/// file.
@MainActor
enum DebugAuthenticationSelector {
    static var firebaseIsConfigured: Bool {
        Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
    }

    static func make() -> AuthenticationService {
        firebaseIsConfigured ? FirebaseAuthenticationService() : MockAuthenticationService()
    }
}

#endif
