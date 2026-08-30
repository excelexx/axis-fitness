import LocalAuthentication
import SwiftUI

/// The screen shown while the app is locked.
///
/// Deliberately says nothing about the person or their history. A lock screen
/// that names the account, shows a photograph, or reports how many check-ins
/// are inside has already leaked most of what the lock exists to protect —
/// somebody holding the phone can read it without unlocking anything.
struct AppLockView: View {
    @ObservedObject var lock: AppLock

    private var capability: AppLock.Capability { lock.capability() }

    var body: some View {
        ZStack {
            Tokens.bg.ignoresSafeArea()

            VStack(spacing: 20) {
                Spacer()

                Image(systemName: symbol)
                    .font(.system(size: 34, weight: .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .accessibilityHidden(true)

                Text("Axis is locked")
                    .font(AxisFont.display(26))
                    .foregroundStyle(Tokens.ink)
                    .accessibilityAddTraits(.isHeader)

                if case .unavailable(let reason) = lock.state {
                    VStack(spacing: 12) {
                        Text(reason)
                            .font(AxisFont.text(14, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        // Never trap someone outside their own history because
                        // the device has no passcode set. That would be a worse
                        // outcome than the exposure the lock prevents.
                        TextButton(title: "Continue without unlocking") {
                            lock.openBecauseUnavailable()
                        }
                    }
                    .padding(.horizontal, Tokens.screenPad)
                } else {
                    Text("Unlock with \(capability.label) to continue.")
                        .font(AxisFont.text(14, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.center)

                    PrimaryButton(
                        title: lock.state == .authenticating ? "Unlocking…" : "Unlock",
                        busy: lock.state == .authenticating
                    ) {
                        Task { await lock.authenticate() }
                    }
                    .disabled(lock.state == .authenticating)
                    .padding(.horizontal, Tokens.screenPad)
                }

                Spacer()
                Spacer()
            }
            .frame(maxWidth: Tokens.actionMaxWidth)
        }
        // Prompt immediately rather than making someone tap first. The button
        // remains for a retry after a cancellation.
        .task {
            if lock.state == .locked { await lock.authenticate() }
        }
    }

    private var symbol: String {
        switch capability.biometry {
        case .faceID: "faceid"
        case .touchID: "touchid"
        default: "lock.fill"
        }
    }
}

/// Covers the app in the multitasking switcher.
///
/// iOS screenshots an app when it backgrounds, and that screenshot appears in
/// the switcher. Without this, someone can see the last screen — quite possibly
/// a photograph — without unlocking anything, which would defeat the lock for
/// the exact adversary it exists to stop.
///
/// Applied whenever the lock is enabled, independently of whether the app is
/// currently locked, because the screenshot is taken at the moment of
/// backgrounding.
struct PrivacyScreenModifier: ViewModifier {
    @ObservedObject var lock: AppLock
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        ZStack {
            content
            if lock.isEnabled && scenePhase != .active {
                Tokens.bg
                    .ignoresSafeArea()
                    .overlay(
                        Image(systemName: "lock.fill")
                            .font(.system(size: 28, weight: .regular))
                            .foregroundStyle(Tokens.textFaint)
                    )
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    func privacyScreen(_ lock: AppLock) -> some View {
        modifier(PrivacyScreenModifier(lock: lock))
    }
}
