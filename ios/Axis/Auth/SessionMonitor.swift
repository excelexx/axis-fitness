import Foundation
import UIKit

/// Notices when a session stops being valid while the app is open.
///
/// `restoreSession()` validates once, at launch, and removes its listener
/// immediately. Everything after that is trusted until the next cold start —
/// so an account revoked, disabled or deleted from another device keeps
/// working here, writing check-ins into a partition whose owner has revoked
/// access. On a phone that stays in memory for days, "next cold start" can be
/// a long time.
///
/// This revalidates when the app comes back to the foreground, at most once
/// every few minutes. Foreground is the right trigger: it is when a person is
/// about to act, it costs nothing while the app is backgrounded, and it does
/// not need a timer running against the battery.
///
/// A network failure is deliberately not a sign-out. Being offline is the
/// normal state for a camera app in a bathroom, and signing someone out
/// because a request timed out would lose them a check-in they were mid-way
/// through.
@MainActor
final class SessionMonitor {
    /// How stale a validation may be before the next foreground rechecks it.
    /// Five minutes matches what the retired web build used, which was chosen
    /// to be frequent enough to matter and rare enough not to be a request per
    /// app switch.
    static let revalidationInterval: TimeInterval = 300

    private let authentication: AuthenticationService
    private let onInvalidated: () -> Void
    private var lastValidated: Date
    private var observer: NSObjectProtocol?
    private var inFlight = false

    init(
        authentication: AuthenticationService,
        now: Date = Date(),
        onInvalidated: @escaping () -> Void
    ) {
        self.authentication = authentication
        self.onInvalidated = onInvalidated
        // A session that has just been restored counts as validated.
        self.lastValidated = now
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func start(notificationCenter: NotificationCenter = .default) {
        guard observer == nil else { return }
        observer = notificationCenter.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // The notification arrives on the main queue, and this type is
            // main-actor isolated, so the hop is a formality the compiler
            // still requires.
            Task { @MainActor in await self?.revalidateIfStale() }
        }
    }

    func stop(notificationCenter: NotificationCenter = .default) {
        guard let observer else { return }
        notificationCenter.removeObserver(observer)
        self.observer = nil
    }

    /// Exposed for the caller and for tests; `start()` drives it from the
    /// foreground notification.
    func revalidateIfStale(now: Date = Date()) async {
        guard shouldRevalidate(at: now) else { return }
        await revalidate(now: now)
    }

    func shouldRevalidate(at now: Date) -> Bool {
        guard !inFlight else { return false }
        return now.timeIntervalSince(lastValidated) >= Self.revalidationInterval
    }

    /// Ignores the staleness window. Used when something has already suggested
    /// the session may be gone.
    func revalidate(now: Date = Date()) async {
        guard !inFlight else { return }
        inFlight = true
        defer { inFlight = false }

        // restoreSession keeps a cached session alive through a network-only
        // failure and returns nil only when the provider actually says the
        // session is gone. That distinction is the whole reason this is safe
        // to run unattended.
        let user = await authentication.restoreSession()
        lastValidated = now

        if user == nil {
            onInvalidated()
        }
    }
}
