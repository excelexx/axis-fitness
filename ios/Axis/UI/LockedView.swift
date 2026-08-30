import SwiftUI

struct LockedView: View {
    @EnvironmentObject private var model: AppModel
    @State private var passphrase = ""
    @State private var busy = false
    @State private var confirmStartOver = false

    var body: some View {
        Screen {
            Overline("Axis", tint: Module.body.accent.accent)
                .padding(.bottom, 2)

            ScreenTitle("Locked")

            Paragraph("Your record is encrypted on this device. Enter the passphrase to open it.")
                .padding(.bottom, 4)

            FieldCard(label: "Passphrase") {
                SecureField("••••••••••", text: $passphrase)
                    .textContentType(.password)
                    .onSubmit(unlock)
            }

            if let error = model.lastError {
                Notice(text: error)
            }

            PrimaryButton(title: "Unlock", busy: busy, action: unlock)
                .disabled(passphrase.isEmpty || busy)
                .padding(.top, 4)

            // Two taps, and the destructive one says what it destroys. The
            // vault cannot be recovered from a forgotten passphrase, so this
            // is genuinely the only way forward — and genuinely irreversible.
            if confirmStartOver {
                QuietButton(title: "Keep my record") { confirmStartOver = false }
                TextButton(title: "Tap again to erase everything on this device", role: .destructive) {
                    Task { await model.wipe() }
                }
            } else {
                TextButton(title: "Forgotten it? Start over", role: .destructive) {
                    confirmStartOver = true
                }
            }
        }
        .module(.body)
    }

    private func unlock() {
        guard !passphrase.isEmpty else { return }
        busy = true
        Task {
            await model.unlock(passphrase: passphrase)
            busy = false
            if model.phase == .ready { passphrase = "" }
        }
    }
}
