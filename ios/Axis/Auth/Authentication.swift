import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import Security
import UIKit

enum SignInProvider: String, CaseIterable, Equatable, Identifiable {
    case apple
    case google

    var id: String { rawValue }

    /// What Firebase calls this provider in `providerData`.
    var firebaseProviderID: String {
        switch self {
        case .apple: "apple.com"
        case .google: "google.com"
        }
    }

    var displayName: String {
        switch self {
        case .apple: "Apple"
        case .google: "Google"
        }
    }
}

struct AuthenticatedUser: Equatable, Identifiable {
    let id: String
    let displayName: String?
    let email: String?
    let providerIDs: [String]
}

/// Authentication has a deliberate configuration state so a development
/// build without Firebase's plist renders a useful entrance instead of
/// crashing in `FirebaseApp.configure()`.
enum AuthenticationConfiguration: Equatable {
    case checking
    case missing(String)
    case ready(googleSignInReady: Bool, googleIssue: String?)

    var firebaseReady: Bool {
        if case .ready = self { return true }
        return false
    }

    var appleSignInReady: Bool {
        firebaseReady && Self.bundleHasAppleSignInCapability
    }

    var googleSignInReady: Bool {
        if case .ready(let ready, _) = self { return ready }
        return false
    }

    var issue: String? {
        switch self {
        case .checking:
            return nil
        case .missing(let message):
            return message
        case .ready(_, let googleIssue):
            let appleIssue = appleSignInReady ? nil :
                "Continue with Apple is unavailable in this Personal Team build. Use Google, or sign with a paid Apple Developer Program profile."
            return [appleIssue, googleIssue]
                .compactMap { $0 }
                .joined(separator: " ")
                .nilIfEmpty
        }
    }

    private static var bundleHasAppleSignInCapability: Bool {
        guard
            let markerURL = Bundle.main.url(
                forResource: "AxisAppleSignInEnabled",
                withExtension: nil
            ),
            let marker = try? String(contentsOf: markerURL, encoding: .utf8)
        else { return false }

        return marker.trimmingCharacters(in: .whitespacesAndNewlines) == "true"
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

enum AuthenticationError: Error, LocalizedError {
    case configurationMissing(String)
    case presentationUnavailable
    case invalidAppleCredential
    case missingAppleIdentityToken
    case missingAppleAuthorizationCode
    case missingGoogleIdentityToken
    case noCurrentUser
    case reauthenticationUnavailable
    case signInAlreadyInProgress
    case providerAlreadyLinked
    case providerBelongsToAnotherAccount

    var errorDescription: String? {
        switch self {
        case .configurationMissing(let message): return message
        case .presentationUnavailable: return "Axis could not present sign in. Try again."
        case .invalidAppleCredential: return "Apple did not return a usable sign-in credential."
        case .missingAppleIdentityToken: return "Apple did not return an identity token. Try again."
        case .missingAppleAuthorizationCode:
            return "Apple did not return the authorization code needed to delete this account."
        case .missingGoogleIdentityToken: return "Google did not return an identity token. Try again."
        case .noCurrentUser: return "There is no signed-in account to delete."
        case .reauthenticationUnavailable:
            return "This account cannot be reauthenticated with Apple or Google."
        case .signInAlreadyInProgress: return "A sign-in request is already in progress."
        case .providerAlreadyLinked:
            return "That provider is already connected to this account."
        case .providerBelongsToAnotherAccount:
            return """
                That provider is already its own Axis account with its own history. \
                Connecting it here would leave that history unreachable, so Axis will not \
                do it. Sign in with that provider directly to use its history instead.
                """
        }
    }
}

/// The app model only knows this protocol. Firebase, Google Sign-In, and
/// AuthenticationServices remain replaceable implementation details.
@MainActor
protocol AuthenticationService: AnyObject {
    func prepare() -> AuthenticationConfiguration
    func restoreSession() async -> AuthenticatedUser?
    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) throws
    func completeAppleSignIn(_ result: Result<ASAuthorization, Error>) async throws -> AuthenticatedUser
    func signInWithGoogle() async throws -> AuthenticatedUser
    func signOut() throws
    func deleteAccount() async throws
    func handleOpenURL(_ url: URL) -> Bool

    /// Attaches a second provider to the account already signed in.
    ///
    /// Without this, signing in with Apple and later with Google produces two
    /// Firebase uids, and therefore two separate local partitions with no path
    /// between them. Nothing warns about it and nothing can undo it after the
    /// fact, so a person who used the other button once has quietly started a
    /// second, empty history.
    func link(_ provider: SignInProvider) async throws -> AuthenticatedUser
}

@MainActor
final class FirebaseAuthenticationService: NSObject, AuthenticationService {
    private var configuration: AuthenticationConfiguration = .checking
    private var googleClientID: String?
    private var appleNonce: String?
    private var appleDeletionCoordinator: AppleDeletionAuthorizationCoordinator?

    func prepare() -> AuthenticationConfiguration {
        guard case .checking = configuration else { return configuration }

        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") else {
            configuration = .missing(
                "Firebase is not configured in this build. Add GoogleService-Info.plist for com.festyve.AxisFitness to the Axis target."
            )
            return configuration
        }

        guard
            let values = NSDictionary(contentsOfFile: path) as? [String: Any],
            let configuredBundleID = values["BUNDLE_ID"] as? String,
            configuredBundleID == Bundle.main.bundleIdentifier,
            values["GOOGLE_APP_ID"] as? String != nil,
            values["API_KEY"] as? String != nil,
            values["GCM_SENDER_ID"] as? String != nil,
            values["PROJECT_ID"] as? String != nil,
            let options = FirebaseOptions(contentsOfFile: path)
        else {
            configuration = .missing(
                "GoogleService-Info.plist is invalid or belongs to another app. Download one registered for com.festyve.AxisFitness."
            )
            return configuration
        }

        if FirebaseApp.app() == nil {
            FirebaseApp.configure(options: options)
        }

        googleClientID = values["CLIENT_ID"] as? String
        let reversedClientID = values["REVERSED_CLIENT_ID"] as? String
        let schemeReady = reversedClientID.map(Self.bundleRegistersURLScheme) ?? false
        let googleReady = googleClientID != nil && schemeReady
        let googleIssue = googleReady ? nil :
            "Google sign in still needs GOOGLE_REVERSED_CLIENT_ID set to REVERSED_CLIENT_ID from GoogleService-Info.plist."

        configuration = .ready(googleSignInReady: googleReady, googleIssue: googleIssue)
        return configuration
    }

    func restoreSession() async -> AuthenticatedUser? {
        guard configuration.firebaseReady else { return nil }

        // Firebase restores its persisted keychain session while Auth starts.
        // The first state-listener callback is the authoritative restored state.
        let restoredUser: FirebaseAuth.User? = await withCheckedContinuation { continuation in
            var listener: AuthStateDidChangeListenerHandle?
            listener = Auth.auth().addStateDidChangeListener { auth, user in
                if let listener { auth.removeStateDidChangeListener(listener) }
                continuation.resume(returning: user)
            }
        }
        guard let restoredUser else { return nil }

        // Confirm a cached session before opening this uid's local partition.
        // Connectivity failures keep the last valid local session usable;
        // explicit revocation, expiry, disablement, or deletion clears it.
        do {
            _ = try await restoredUser.getIDToken(forcingRefresh: true)
            guard Auth.auth().currentUser?.uid == restoredUser.uid else {
                GIDSignIn.sharedInstance.signOut()
                try? Auth.auth().signOut()
                return nil
            }
            try await restoredUser.reload()
        } catch {
            let nsError = error as NSError
            let invalidSessionCodes: Set<Int> = [
                AuthErrorCode.userDisabled.rawValue,
                AuthErrorCode.userNotFound.rawValue,
                AuthErrorCode.invalidUserToken.rawValue,
                AuthErrorCode.userTokenExpired.rawValue,
            ]
            if nsError.domain == "FIRAuthErrorDomain" && invalidSessionCodes.contains(nsError.code) {
                GIDSignIn.sharedInstance.signOut()
                try? Auth.auth().signOut()
                return nil
            }
            guard nsError.domain == "FIRAuthErrorDomain",
                  nsError.code == AuthErrorCode.networkError.rawValue else {
                GIDSignIn.sharedInstance.signOut()
                try? Auth.auth().signOut()
                return nil
            }
        }
        guard let currentUser = Auth.auth().currentUser,
              currentUser.uid == restoredUser.uid else {
            GIDSignIn.sharedInstance.signOut()
            try? Auth.auth().signOut()
            return nil
        }
        let providerIDs = Set(currentUser.providerData.map(\.providerID))
        guard !providerIDs.isDisjoint(with: ["apple.com", "google.com"]) else {
            // Axis deliberately has no password or anonymous entrance. Do not
            // let a legacy Firebase credential bypass that product boundary.
            GIDSignIn.sharedInstance.signOut()
            try? Auth.auth().signOut()
            return nil
        }
        return Self.mapUser(currentUser)
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) throws {
        guard configuration.appleSignInReady else {
            throw AuthenticationError.configurationMissing(configuration.issue ?? "Firebase is not configured.")
        }
        let nonce = try Self.randomNonce()
        appleNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func completeAppleSignIn(
        _ result: Result<ASAuthorization, Error>
    ) async throws -> AuthenticatedUser {
        guard configuration.appleSignInReady else {
            appleNonce = nil
            throw AuthenticationError.configurationMissing(
                configuration.issue ?? "Apple sign in is not configured."
            )
        }
        let authorization = try result.get()
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            appleNonce = nil
            throw AuthenticationError.invalidAppleCredential
        }
        guard let tokenData = credential.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else {
            appleNonce = nil
            throw AuthenticationError.missingAppleIdentityToken
        }
        guard let rawNonce = appleNonce else {
            throw AuthenticationError.invalidAppleCredential
        }
        appleNonce = nil

        let firebaseCredential = OAuthProvider.appleCredential(
            withIDToken: token,
            rawNonce: rawNonce,
            fullName: credential.fullName
        )
        let authResult = try await Auth.auth().signIn(with: firebaseCredential)
        return Self.mapUser(authResult.user)
    }

    func signInWithGoogle() async throws -> AuthenticatedUser {
        guard configuration.googleSignInReady, let googleClientID else {
            throw AuthenticationError.configurationMissing(configuration.issue ?? "Google sign in is not configured.")
        }
        return try await signInWithGoogle(clientID: googleClientID)
    }

    func link(_ provider: SignInProvider) async throws -> AuthenticatedUser {
        guard let user = Auth.auth().currentUser else {
            throw AuthenticationError.noCurrentUser
        }
        let linked = user.providerData.map(\.providerID)
        guard !linked.contains(provider.firebaseProviderID) else {
            throw AuthenticationError.providerAlreadyLinked
        }

        let credential: AuthCredential
        switch provider {
        case .apple:
            credential = try await appleLinkCredential()
        case .google:
            guard configuration.googleSignInReady, let googleClientID else {
                throw AuthenticationError.configurationMissing(
                    configuration.issue ?? "Google sign in is not configured."
                )
            }
            credential = try await googleCredential(clientID: googleClientID)
        }

        do {
            let result = try await user.link(with: credential)
            return Self.mapUser(result.user)
        } catch let error as NSError where error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
            // The other provider is already its own Axis account with its own
            // history. Linking would strand that history behind a uid nothing
            // can reach, so refuse and say why rather than silently choosing
            // which of the two to lose.
            throw AuthenticationError.providerBelongsToAnotherAccount
        }
    }

    /// A fresh Apple authorization, for linking rather than signing in. Reuses
    /// the deletion coordinator because the requirement is identical: Firebase
    /// needs an authorization it does not already hold.
    private func appleLinkCredential() async throws -> AuthCredential {
        guard let anchor = Self.presentationWindow() else {
            throw AuthenticationError.presentationUnavailable
        }

        let rawNonce = try Self.randomNonce()
        let coordinator = AppleDeletionAuthorizationCoordinator(
            presentationAnchor: anchor,
            hashedNonce: Self.sha256(rawNonce)
        )
        appleDeletionCoordinator = coordinator
        defer { appleDeletionCoordinator = nil }

        let credential = try await coordinator.authorize()
        guard let tokenData = credential.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else {
            throw AuthenticationError.missingAppleIdentityToken
        }
        return OAuthProvider.appleCredential(
            withIDToken: token,
            rawNonce: rawNonce,
            fullName: credential.fullName
        )
    }

    func signOut() throws {
        GIDSignIn.sharedInstance.signOut()
        try Auth.auth().signOut()
    }

    func deleteAccount() async throws {
        guard let user = Auth.auth().currentUser else {
            throw AuthenticationError.noCurrentUser
        }

        let providerIDs = Set(user.providerData.map(\.providerID))
        if providerIDs.contains("apple.com") {
            let authorization = try await freshAppleDeletionAuthorization()
            _ = try await user.reauthenticate(with: authorization.firebaseCredential)
            // Firebase does not retain Apple's authorization code. A fresh
            // Apple authorization is therefore required immediately before
            // revoking the Apple token and deleting the Firebase user.
            try await Auth.auth().revokeToken(
                withAuthorizationCode: authorization.authorizationCode
            )
        } else if providerIDs.contains("google.com") {
            guard configuration.googleSignInReady, let googleClientID else {
                throw AuthenticationError.configurationMissing(
                    configuration.issue ?? "Google sign in is not configured."
                )
            }
            let credential = try await googleCredential(clientID: googleClientID)
            _ = try await user.reauthenticate(with: credential)
        } else {
            throw AuthenticationError.reauthenticationUnavailable
        }

        guard Auth.auth().currentUser?.uid == user.uid else {
            throw AuthenticationError.noCurrentUser
        }
        try await user.delete()
        GIDSignIn.sharedInstance.signOut()
    }

    func handleOpenURL(_ url: URL) -> Bool {
        GIDSignIn.sharedInstance.handle(url)
    }

    private func signInWithGoogle(clientID: String) async throws -> AuthenticatedUser {
        let credential = try await googleCredential(clientID: clientID)
        let authResult = try await Auth.auth().signIn(with: credential)
        return Self.mapUser(authResult.user)
    }

    private func googleCredential(clientID: String) async throws -> AuthCredential {
        guard let presenter = Self.presentingViewController() else {
            throw AuthenticationError.presentationUnavailable
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
        guard let idToken = result.user.idToken?.tokenString else {
            throw AuthenticationError.missingGoogleIdentityToken
        }

        return GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: result.user.accessToken.tokenString
        )
    }

    private func freshAppleDeletionAuthorization() async throws -> AppleDeletionAuthorization {
        guard configuration.appleSignInReady else {
            throw AuthenticationError.configurationMissing(
                configuration.issue ?? "Apple sign in is not configured."
            )
        }
        guard appleDeletionCoordinator == nil else {
            throw AuthenticationError.signInAlreadyInProgress
        }
        guard let window = Self.presentationWindow() else {
            throw AuthenticationError.presentationUnavailable
        }

        let nonce = try Self.randomNonce()
        let coordinator = AppleDeletionAuthorizationCoordinator(
            presentationAnchor: window,
            hashedNonce: Self.sha256(nonce)
        )
        appleDeletionCoordinator = coordinator
        defer { appleDeletionCoordinator = nil }

        let credential = try await coordinator.authorize()
        guard let tokenData = credential.identityToken,
              let identityToken = String(data: tokenData, encoding: .utf8) else {
            throw AuthenticationError.missingAppleIdentityToken
        }
        guard let codeData = credential.authorizationCode,
              let authorizationCode = String(data: codeData, encoding: .utf8) else {
            throw AuthenticationError.missingAppleAuthorizationCode
        }

        return AppleDeletionAuthorization(
            firebaseCredential: OAuthProvider.appleCredential(
                withIDToken: identityToken,
                rawNonce: nonce,
                fullName: credential.fullName
            ),
            authorizationCode: authorizationCode
        )
    }

    private static func mapUser(_ user: FirebaseAuth.User) -> AuthenticatedUser {
        AuthenticatedUser(
            id: user.uid,
            displayName: user.displayName,
            email: user.email,
            providerIDs: user.providerData.map(\.providerID).sorted()
        )
    }

    private static func bundleRegistersURLScheme(_ scheme: String) -> Bool {
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        return types
            .compactMap { $0["CFBundleURLSchemes"] as? [String] }
            .flatMap { $0 }
            .contains(scheme)
    }

    private static func presentingViewController() -> UIViewController? {
        var controller = presentationWindow()?.rootViewController
        while let presented = controller?.presentedViewController { controller = presented }
        return controller
    }

    private static func presentationWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .windows
            .first(where: \.isKeyWindow)
    }

    private static func randomNonce(length: Int = 32) throws -> String {
        precondition(length > 0)
        let characters = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remaining = length

        while remaining > 0 {
            var bytes = [UInt8](repeating: 0, count: 16)
            let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
            guard status == errSecSuccess else {
                throw AuthenticationError.invalidAppleCredential
            }
            for byte in bytes where remaining > 0 && byte < UInt8(characters.count) {
                result.append(characters[Int(byte)])
                remaining -= 1
            }
        }
        return result
    }

    private static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

private struct AppleDeletionAuthorization {
    let firebaseCredential: AuthCredential
    let authorizationCode: String
}

/// Owns the delegate-based AuthenticationServices request for the duration of
/// account deletion and bridges its single result into Swift concurrency.
@MainActor
private final class AppleDeletionAuthorizationCoordinator: NSObject,
    ASAuthorizationControllerDelegate,
    ASAuthorizationControllerPresentationContextProviding
{
    private let presentationAnchor: ASPresentationAnchor
    private let hashedNonce: String
    private var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?
    private var controller: ASAuthorizationController?

    init(presentationAnchor: ASPresentationAnchor, hashedNonce: String) {
        self.presentationAnchor = presentationAnchor
        self.hashedNonce = hashedNonce
    }

    func authorize() async throws -> ASAuthorizationAppleIDCredential {
        guard continuation == nil else {
            throw AuthenticationError.signInAlreadyInProgress
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation

            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = [.fullName, .email]
            request.nonce = hashedNonce

            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            self.controller = controller
            controller.performRequests()
        }
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        presentationAnchor
    }

    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            finish(with: .failure(AuthenticationError.invalidAppleCredential))
            return
        }
        finish(with: .success(credential))
    }

    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        finish(with: .failure(error))
    }

    private func finish(with result: Result<ASAuthorizationAppleIDCredential, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        controller = nil
        continuation.resume(with: result)
    }
}
