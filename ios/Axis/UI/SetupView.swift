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
        NavigationStack {
            Form {
                Section {
                    Text("Everything Axis records is encrypted on this device with this passphrase. It is never sent anywhere, and it cannot be reset: if you forget it, the record is gone.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Passphrase") {
                    SecureField("At least 10 characters", text: $passphrase)
                        .textContentType(.newPassword)
                    SecureField("Repeat it", text: $confirm)
                        .textContentType(.newPassword)
                    if !passphrase.isEmpty && passphrase.count < 10 {
                        Text("Four unrelated words works well.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !confirm.isEmpty && confirm != passphrase {
                        Text("Does not match yet.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                if let error = model.lastError {
                    Section {
                        Text(error).foregroundStyle(.red)
                    }
                }
                Section {
                    Button {
                        busy = true
                        Task {
                            await model.createVault(passphrase: passphrase)
                            busy = false
                        }
                    } label: {
                        if busy {
                            ProgressView()
                        } else {
                            Text("Create my vault").frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(!canSubmit || busy)
                }
                Section {
                    Text("Photos are stored encrypted on this device. To judge whether something has changed, a check-in photo is sent to Google's Gemini model and not kept there.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Axis")
        }
    }
}
