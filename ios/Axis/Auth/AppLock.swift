import Foundation
import LocalAuthentication

/// A second lock, between an unlocked device and the photographs.
///
/// `docs/THREAT_MODEL.md` lists "someone holding an unlocked, signed-in iPhone"
/// as **not covered**, in those words. That is the realistic adversary for this
/// product: not an attacker with the device in a lab, but a partner, a flatmate,
/// or anyone handed the phone for a moment. Everything else in the security
/// model — file protection, keychain accessibility, per-account partitioning —
/// stops at the lock screen, and a lock screen someone has already passed
/// protects nothing.
///
/// The old passphrase gate did cover this, and it went with the web app. This
/// is the replacement, and it is deliberately not the same thing: a passphrase
/// is a second secret to remember and lose, and losing it meant losing a
/// history that cannot be recreated. Biometrics with a device-passcode fallback
/// have no such failure mode — the person can always get in with something they
/// already have.
///
/// **Off by default.** A privacy feature that surprises someone is a support
/// problem, and one that locks a person out of their own photographs is worse
/// than the exposure it prevents.
@MainActor
final class AppLock: ObservableObject {

    enum State: Equatable {
        /// Not enabled, or enabled and already satisfied this session.
        case open
        /// Enabled and waiting for authentication.
        case locked
        /// Authentication is in progress.
        case authenticating
        /// Authentication failed in a way retrying will not fix.
        case unavailable(String)
    }

    @Published private(set) var state: State = .open

    /// Consecutive attempts that did not open the lock.
    ///
    /// `canEvaluatePolicy` can return true on a device where authentication can
    /// never actually succeed — a simulator with no enrolled biometry and no
    /// passcode is the reproducible case, and a device whose passcode was
    /// removed after the lock was enabled is the real one. The `.unavailable`
    /// escape hatch needs an *error* to trigger, and those situations produce a
    /// cancellation instead, so without this the person is shut out of their own
    /// photographs with nothing but a button that re-prompts.
    @Published private(set) var failedAttempts = 0

    /// After this many, offer the way out.
    static let attemptsBeforeEscape = 3

    var shouldOfferEscape: Bool {
        if case .unavailable = state { return true }
        return failedAttempts >= Self.attemptsBeforeEscape
    }

    /// Whether the person has turned it on. Stored per account, so one person's
    /// choice does not lock another's account on the same device.
    private let accountID: String
    private let defaults: UserDefaults
    private let context: () -> LAContextProviding

    init(
        accountID: String,
        defaults: UserDefaults = .standard,
        context: @escaping () -> LAContextProviding = { LAContext() }
    ) {
        self.accountID = accountID
        self.defaults = defaults
        self.context = context
        // Enabled means locked at launch. Anything else would make the setting
        // apply only to the next cold start, which nobody would expect.
        state = isEnabled ? .locked : .open
    }

    /// Published manually: the value lives in `UserDefaults` rather than in a
    /// stored property, so `@Published` cannot see it and a view bound to it
    /// would never redraw.
    var isEnabled: Bool {
        get { defaults.bool(forKey: Self.enabledKey(accountID)) }
        set {
            objectWillChange.send()
            defaults.set(newValue, forKey: Self.enabledKey(accountID))
            // Turning it on must not lock the person out of the screen they
            // just used to turn it on.
            state = .open
            failedAttempts = 0
        }
    }

    /// How long the app may stay in the background before locking again.
    ///
    /// Zero would lock on every glance at a notification, which trains people
    /// to turn the feature off. This is the same reasoning as the session
    /// revalidation interval: often enough to matter, rare enough not to be
    /// noise.
    var graceInterval: TimeInterval {
        get {
            // `object(forKey:)` rather than `double(forKey:)`, because
            // `double` returns 0 for an unset key and 0 is a valid setting.
            // Treating them as the same made "Immediately" silently behave as
            // the default, which is the opposite of what it says.
            guard let stored = defaults.object(forKey: Self.graceKey(accountID)) as? Double
            else { return Self.defaultGrace }
            return max(0, stored)
        }
        set {
            objectWillChange.send()
            defaults.set(newValue, forKey: Self.graceKey(accountID))
        }
    }

    static let defaultGrace: TimeInterval = 60

    /// The available options, in the order a settings screen should offer them.
    static let graceOptions: [TimeInterval] = [0, 60, 300, 900]

    static func graceLabel(_ interval: TimeInterval) -> String {
        func plural(_ count: Int, _ unit: String) -> String {
            "\(count) \(unit)\(count == 1 ? "" : "s")"
        }
        switch interval {
        case 0: return "Immediately"
        case ..<60: return plural(Int(interval), "second")
        case ..<3600: return plural(Int(interval / 60), "minute")
        default: return plural(Int(interval / 3600), "hour")
        }
    }

    // MARK: - What the device can do

    struct Capability: Equatable {
        let biometry: LABiometryType
        let available: Bool
        /// Why it is unavailable, when it is.
        let reason: String?

        var label: String {
            switch biometry {
            case .faceID: "Face ID"
            case .touchID: "Touch ID"
            case .opticID: "Optic ID"
            default: "your passcode"
            }
        }
    }

    func capability() -> Capability {
        let ctx = context()
        var error: NSError?
        // `deviceOwnerAuthentication`, not `...WithBiometrics`: the passcode
        // fallback is what makes this safe to enable. Biometrics alone would
        // lock out anyone whose face is not recognised, on their own history.
        let available = ctx.canEvaluatePolicy(
            .deviceOwnerAuthentication,
            error: &error
        )
        return Capability(
            biometry: ctx.biometryType,
            available: available,
            reason: available ? nil : Self.describe(error)
        )
    }

    // MARK: - Locking

    /// Called when the app returns to the foreground.
    func applicationWillEnterForeground(backgroundedAt: Date?, now: Date = Date()) {
        guard isEnabled, state == .open else { return }
        guard let backgroundedAt else { return }
        if now.timeIntervalSince(backgroundedAt) >= graceInterval {
            state = .locked
        }
    }

    /// Locks immediately, regardless of the grace interval. For a settings
    /// control, and for any future "lock now" action.
    func lockNow() {
        guard isEnabled else { return }
        state = .locked
    }

    func authenticate() async {
        guard state == .locked else { return }
        state = .authenticating

        let ctx = context()
        do {
            let ok = try await ctx.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Unlock Axis to see your check-ins."
            )
            state = ok ? .open : .locked
            failedAttempts = ok ? 0 : failedAttempts + 1
        } catch {
            let nsError = error as NSError
            // A cancellation is the person choosing not to unlock right now,
            // not a failure. Returning to `.locked` lets them try again;
            // reporting an error would make an ordinary action look broken.
            if Self.isCancellation(nsError) {
                state = .locked
                // Counted. A cancellation is an ordinary choice, but a run of
                // them on a device that cannot authenticate is indistinguishable
                // from being stuck, and the way out has to appear either way.
                failedAttempts += 1
            } else {
                state = .unavailable(Self.describe(nsError) ?? "Axis could not verify it is you.")
            }
        }
    }

    /// The way out.
    ///
    /// Reachable either when authentication reported itself unavailable, or
    /// after `attemptsBeforeEscape` consecutive attempts that did not open it.
    /// Being shut out of your own photographs because the device cannot satisfy
    /// a lock you enabled is a worse outcome than the exposure the lock
    /// prevents, and it is not recoverable from inside the app.
    ///
    /// Turns the lock off rather than merely opening it, so the next launch does
    /// not put the person straight back where they were.
    func escape() {
        guard shouldOfferEscape else { return }
        isEnabled = false
        failedAttempts = 0
        state = .open
    }

    // MARK: - Private

    static func isCancellation(_ error: NSError) -> Bool {
        guard error.domain == LAError.errorDomain else { return false }
        return [
            LAError.userCancel.rawValue,
            LAError.systemCancel.rawValue,
            LAError.appCancel.rawValue,
        ].contains(error.code)
    }

    static func describe(_ error: NSError?) -> String? {
        guard let error, error.domain == LAError.errorDomain else {
            return error?.localizedDescription
        }
        switch error.code {
        case LAError.passcodeNotSet.rawValue:
            return "This device has no passcode, so Axis cannot lock itself."
        case LAError.biometryNotAvailable.rawValue:
            return "This device does not offer biometric unlock."
        case LAError.biometryNotEnrolled.rawValue:
            return "No face or fingerprint is enrolled on this device."
        case LAError.biometryLockout.rawValue:
            return "Too many attempts. Unlock the device with its passcode first."
        default:
            return error.localizedDescription
        }
    }

    static func enabledKey(_ accountID: String) -> String {
        "axis.applock.enabled.\(accountID)"
    }

    static func graceKey(_ accountID: String) -> String {
        "axis.applock.grace.\(accountID)"
    }

    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: enabledKey(accountID))
        defaults.removeObject(forKey: graceKey(accountID))
    }
}

/// The part of `LAContext` this uses, so the lock can be tested without a
/// device, a passcode, or an enrolled face.
@MainActor
protocol LAContextProviding {
    var biometryType: LABiometryType { get }
    func canEvaluatePolicy(_ policy: LAPolicy, error: NSErrorPointer) -> Bool
    func evaluatePolicy(_ policy: LAPolicy, localizedReason: String) async throws -> Bool
}

/// `LAContext` already has both members with these signatures, so this
/// conformance needs no body.
///
/// It previously had one, which redeclared `canEvaluatePolicy(_:error:)` and
/// therefore called itself — an infinite recursion the compiler accepted
/// silently. Do not add a body here.
extension LAContext: LAContextProviding {}
