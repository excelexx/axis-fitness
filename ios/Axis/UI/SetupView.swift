import SwiftUI

/// Everything Axis records is encrypted on this device with this passphrase.
/// It is never sent anywhere, and it cannot be reset: if you forget it, the
/// record is gone. Same promise the web app makes, same consequence.
struct SetupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var passphrase = ""
    @State private var confirm = ""
    @State private var busy = false

    private var canSubmit: Bool {
        passphrase.count >= 10 && passphrase == confirm
    }

    var body: some View {
        Screen {
            Overline("Axis", tint: Module.body.accent.accent)
                .padding(.bottom, 2)

            ScreenTitle("Set a passphrase")

            Paragraph("Everything Axis records — every photograph — is encrypted on this device with this passphrase. It is never sent anywhere, and it cannot be reset: if you forget it, the record is gone.")
                .padding(.bottom, 4)

            FieldCard(
                label: "Passphrase",
                footnote: passphrase.isEmpty || passphrase.count >= 10 ? "Four unrelated words works well" : nil
            ) {
                SecureField("At least 10 characters", text: $passphrase)
                    .textContentType(.newPassword)
            }

            FieldCard(
                label: "Again",
                footnote: confirm.isEmpty || confirm == passphrase ? nil : "Does not match yet"
            ) {
                SecureField("Repeat it", text: $confirm)
                    .textContentType(.newPassword)
            }

            if let error = model.lastError {
                Notice(text: error)
            }

            PrimaryButton(title: "Create my vault", busy: busy) {
                busy = true
                Task {
                    await model.createVault(passphrase: passphrase)
                    busy = false
                }
            }
            .disabled(!canSubmit || busy)
            .padding(.top, 4)

            Text("Photos are stored encrypted on this device. To judge whether something has changed, a check-in photo is sent to Google's Gemini model and not kept there.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textFaint)
                .padding(.top, 2)
        }
        .module(.body)
    }
}
