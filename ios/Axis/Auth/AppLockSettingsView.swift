import SwiftUI

/// Turning the second lock on, and choosing how patient it is.
struct AppLockSettingsView: View {
    @EnvironmentObject private var model: AppModel

    /// Mirrored into `@State` rather than bound straight through to `AppLock`.
    ///
    /// A `Binding` computed over the object's `UserDefaults`-backed property
    /// did not drive the control at all, while the structurally identical
    /// `@State` + `.onChange` pair in `ComparisonSettingsView` does. Matching
    /// the shape that demonstrably works in this codebase is worth more than
    /// the tidier one that does not.
    @State private var enabled = false
    @State private var grace: TimeInterval = AppLock.defaultGrace
    /// Read once. `LAContext` is not free, and what the device offers does not
    /// change while this screen is open.
    @State private var capability: AppLock.Capability?

    var body: some View {
        Screen {
            header

            if let capability, capability.available {
                toggleCard(capability)
                if enabled {
                    graceCard
                }
            } else if let capability {
                Notice(
                    text: capability.reason
                        ?? "This device cannot lock Axis separately from itself."
                )
            }

            explanation
        }
        .navigationTitle("Lock Axis")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard let lock = model.appLock, capability == nil else { return }
            capability = lock.capability()
            enabled = lock.isEnabled
            grace = lock.graceInterval
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Lock Axis")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Ask for Face ID, Touch ID or your passcode before Axis will show \
                your check-ins — even when the phone is already unlocked.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func toggleCard(_ capability: AppLock.Capability) -> some View {
        Card {
            Toggle(isOn: $enabled) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Require \(capability.label)")
                        .font(AxisFont.text(15, .semibold))
                        .foregroundStyle(Tokens.ink)
                    Text("Also hides Axis in the app switcher.")
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
            .onChange(of: enabled) { _, newValue in
                model.appLock?.isEnabled = newValue
            }
        }
    }

    private var graceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Lock after")
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(AppLock.graceOptions.enumerated()), id: \.element) { index, option in
                        if index > 0 {
                            Rectangle()
                                .fill(Tokens.hairline)
                                .frame(height: 1)
                                .accessibilityHidden(true)
                        }
                        Button {
                            grace = option
                            model.appLock?.graceInterval = option
                        } label: {
                            HStack {
                                Text(AppLock.graceLabel(option))
                                    .font(AxisFont.text(15, .regular))
                                    .foregroundStyle(Tokens.ink)
                                Spacer(minLength: 8)
                                if grace == option {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Tokens.ink)
                                        .accessibilityHidden(true)
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(
                            grace == option ? [.isButton, .isSelected] : .isButton
                        )
                    }
                }
            }
            Text(
                """
                How long Axis may sit in the background before asking again. \
                Locking instantly means every glance at a notification costs an unlock.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(
                """
                This protects against someone who already has your unlocked phone — \
                which is the realistic case, not an attacker in a lab.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)

            // Said plainly rather than implied. A lock that someone believes
            // encrypts their photographs is worse than no lock, because they
            // will trust it further than it goes.
            Text(
                """
                It does not encrypt anything. Your check-ins are already protected at \
                rest by the device; this stops them being read by someone holding an \
                unlocked phone, and nothing more.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
