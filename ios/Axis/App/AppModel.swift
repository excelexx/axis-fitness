import AuthenticationServices
import Foundation
import SwiftUI

enum AppPhase: Equatable {
    case restoring
    case signedOut
    case signedIn(AuthenticatedUser)
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var phase: AppPhase = .restoring
    @Published private(set) var authenticationConfiguration: AuthenticationConfiguration = .checking
    @Published private(set) var activeSignInProvider: SignInProvider?
    @Published private(set) var accountOperationInProgress = false
    @Published private(set) var accountSessionID = UUID()
    @Published var store: AccountStore?
    @Published var lastError: String?

    private let authentication: AuthenticationService
    private var hasBooted = false
    private var sessionMonitor: SessionMonitor?
    /// Created when an account opens, because the setting is per account.
    @Published private(set) var appLock: AppLock?
    /// When the app last went to the background, for the lock's grace window.
    private var backgroundedAt: Date?

    init(authentication: AuthenticationService? = nil) {
        // Default arguments are evaluated outside the caller's actor context.
        // Construct the main-actor service inside this main-actor initializer.
        #if AXIS_MOCK_AUTH
        self.authentication = authentication ?? DebugAuthenticationSelector.make()
        #else
        self.authentication = authentication ?? FirebaseAuthenticationService()
        #endif
    }

    func boot() async {
        guard !hasBooted else { return }
        hasBooted = true
        phase = .restoring
        AccountStore.retryPendingDeletions()

        authenticationConfiguration = authentication.prepare()
        guard authenticationConfiguration.firebaseReady else {
            phase = .signedOut
            return
        }

        if let user = await authentication.restoreSession() {
            do {
                try activate(user)
            } catch {
                lastError = error.localizedDescription
                try? authentication.signOut()
                phase = .signedOut
            }
        } else {
            phase = .signedOut
        }
    }

    func signIn(with provider: SignInProvider) async {
        guard provider == .google else { return }
        guard activeSignInProvider == nil, !accountOperationInProgress else { return }
        activeSignInProvider = provider
        lastError = nil
        defer { activeSignInProvider = nil }

        var signedInUser: AuthenticatedUser?
        do {
            let user = try await authentication.signInWithGoogle()
            signedInUser = user
            try activate(user)
        } catch {
            if isUserCancellation(error) { return }
            if signedInUser != nil {
                try? authentication.signOut()
                store?.invalidate()
                store = nil
                phase = .signedOut
            }
            lastError = error.localizedDescription
        }
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        lastError = nil
        do {
            try authentication.prepareAppleRequest(request)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func completeAppleSignIn(_ result: Result<ASAuthorization, Error>) async {
        guard activeSignInProvider == nil, !accountOperationInProgress else { return }
        activeSignInProvider = .apple
        defer { activeSignInProvider = nil }

        var signedInUser: AuthenticatedUser?
        do {
            let user = try await authentication.completeAppleSignIn(result)
            signedInUser = user
            try activate(user)
        } catch {
            if isUserCancellation(error) { return }
            if signedInUser != nil {
                try? authentication.signOut()
                store?.invalidate()
                store = nil
                phase = .signedOut
            }
            lastError = error.localizedDescription
        }
    }

    /// The provider says this session is gone. Detach locally without
    /// deleting anything: the account's files stay for the next sign-in, which
    /// is what signing out has always done here.
    private func handleSessionInvalidated() {
        guard case .signedIn = phase, !accountOperationInProgress else { return }
        stopMonitoring()
        store?.invalidate()
        store = nil
        phase = .signedOut
        lastError = "You were signed out because this account is no longer valid on this device."
    }

    private func stopMonitoring() {
        sessionMonitor?.stop()
        sessionMonitor = nil
        appLock = nil
        backgroundedAt = nil
    }

    /// Scene-phase changes, forwarded from the app entry point.
    func scenePhaseChanged(to active: Bool, now: Date = Date()) {
        if active {
            appLock?.applicationWillEnterForeground(backgroundedAt: backgroundedAt, now: now)
            backgroundedAt = nil
        } else if backgroundedAt == nil {
            // Only the first transition away from active counts. `.inactive`
            // then `.background` is two notifications for one departure, and
            // taking the second would shorten every grace window.
            backgroundedAt = now
        }
    }

    /// Attaches a second provider to the account already open.
    ///
    /// The phase is republished with the updated user so the linked set is
    /// visible immediately, and the store is deliberately untouched: the uid
    /// does not change when a provider is linked, so the account directory is
    /// the same one and must not be reopened underneath live views.
    func link(_ provider: SignInProvider) async -> Bool {
        guard !accountOperationInProgress, case .signedIn = phase else { return false }
        accountOperationInProgress = true
        defer { accountOperationInProgress = false }
        lastError = nil

        do {
            let updated = try await authentication.link(provider)
            phase = .signedIn(updated)
            return true
        } catch {
            if isUserCancellation(error) { return false }
            lastError = error.localizedDescription
            return false
        }
    }

    func signOut() {
        guard !accountOperationInProgress else { return }
        accountOperationInProgress = true
        defer { accountOperationInProgress = false }

        let signedInUser = currentUser
        stopMonitoring()
        store?.invalidate()
        do {
            try authentication.signOut()
            store = nil
            lastError = nil
            phase = .signedOut
        } catch {
            if let signedInUser {
                do {
                    try activate(signedInUser)
                } catch {
                    try? authentication.signOut()
                    store = nil
                    phase = .signedOut
                }
            }
            lastError = "Axis could not sign out. Try again."
        }
    }

    func deleteAccount() async -> Bool {
        guard !accountOperationInProgress,
              let accountStore = store,
              let signedInUser = currentUser else { return false }
        accountOperationInProgress = true
        defer { accountOperationInProgress = false }
        lastError = nil

        // Fail every previously captured reference before provider reauth can
        // suspend. A completed Face comparison must not write after deletion
        // starts, even if its view has already disappeared.
        stopMonitoring()
        accountStore.invalidate()

        do {
            try await authentication.deleteAccount()
        } catch {
            do {
                try activate(signedInUser)
            } catch {
                try? authentication.signOut()
                store = nil
                phase = .signedOut
                lastError = "Axis could not reopen this account's local record. Please sign in again."
                return false
            }
            if isUserCancellation(error) { return false }
            let nsError = error as NSError
            if nsError.domain == "FIRAuthErrorDomain" && nsError.code == 17014 {
                lastError = "Axis needs a fresh Apple or Google sign-in before deleting this account. Try again."
            } else {
                lastError = "Axis could not delete this account. \(error.localizedDescription)"
            }
            return false
        }

        // Remote deletion is committed at this point. Always leave the signed-
        // in UI even if protected local files need a later cleanup retry.
        do {
            try await accountStore.deleteAllData()
            // The Keychain outlives the account directory, so a key left here
            // would survive the deletion the person asked for.
            JudgeCredentials.removeAll(accountID: signedInUser.id)
            JudgeBudgetLedger.removeAll(accountID: signedInUser.id)
            await JudgeLedgers.forget(signedInUser.id)
            JudgeDiagnostics.removeAll(accountID: signedInUser.id)
            JudgeLabelStore.removeAll(accountID: signedInUser.id)
            await JudgeLabelStore.forget(signedInUser.id)
            // Judge-side records added since this list was written. Clearing
            // the defaults is not enough on its own — a live actor holds its
            // records in memory and would persist them straight back.
            JudgeRejudgeStore.removeAll(accountID: signedInUser.id)
            await JudgeRejudgeStore.forget(signedInUser.id)
            JudgeDisagreementLog.removeAll(accountID: signedInUser.id)
            await JudgeDisagreementLog.forget(signedInUser.id)
            AppLock.removeAll(accountID: signedInUser.id)
            JudgeRunLog.removeAll(accountID: signedInUser.id)
            await JudgeRunLog.forget(signedInUser.id)
            await JudgeDiagnostics.forget(signedInUser.id)
            store = nil
            phase = .signedOut
            return true
        } catch {
            await accountStore.scheduleDeletionRetry()
            store = nil
            phase = .signedOut
            lastError = "Your account was deleted, but some local files could not be removed. Axis will retry when the app next opens."
            return true
        }
    }

    func handleOpenURL(_ url: URL) {
        _ = authentication.handleOpenURL(url)
    }

    var currentUser: AuthenticatedUser? {
        if case .signedIn(let user) = phase { return user }
        return nil
    }

    private func activate(_ user: AuthenticatedUser) throws {
        // Opening an account never touches the old global vault. A sign-out
        // simply detaches this store; it does not delete the account directory.
        let opened = try AccountStore(accountID: user.id)
        store = opened
        accountSessionID = UUID()
        lastError = nil
        phase = .signedIn(user)

        appLock = AppLock(accountID: user.id)

        // A session revoked from another device otherwise keeps working here
        // until the next cold start.
        let monitor = SessionMonitor(authentication: authentication) { [weak self] in
            self?.handleSessionInvalidated()
        }
        monitor.start()
        sessionMonitor = monitor

        // Earlier builds kept the model key as a plain field of axis.json.
        // Move it into the Keychain the first time this account is opened; a
        // no-op on every launch after that.
        Task {
            await JudgeCredentials.migrateLegacyKeyIfNeeded(
                accountID: user.id,
                in: opened
            )
        }
    }

    private func isUserCancellation(_ error: Error) -> Bool {
        let nsError = error as NSError
        return (nsError.domain == ASAuthorizationError.errorDomain &&
            nsError.code == ASAuthorizationError.canceled.rawValue) ||
            (nsError.domain == "com.google.GIDSignIn" && nsError.code == -5)
    }
}
