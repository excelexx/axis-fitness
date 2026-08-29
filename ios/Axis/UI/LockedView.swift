import SwiftUI

struct LockedView: View {
    @EnvironmentObject private var model: AppModel
    @State private var passphrase = ""
    @State private var busy = false
    @State private var confirmStartOver = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Your record is encrypted on this device. Enter the passphrase to open it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Passphrase") {
                    SecureField("••••••••••", text: $passphrase)
                        .textContentType(.password)
                        .onSubmit(unlock)
                }
                if let error = model.lastError {
                    Section { Text(error).foregroundStyle(.red) }
                }
                Section {
                    Button {
                        unlock()
                    } label: {
                        if busy { ProgressView() } else { Text("Unlock").frame(maxWidth: .infinity) }
                    }
                    .disabled(passphrase.isEmpty || busy)
                }
                Section {
                    if confirmStartOver {
                        Button("Keep my record") { confirmStartOver = false }
                        Button("Tap again to erase this device", role: .destructive) {
                            Task { await model.wipe() }
                        }
                    } else {
                        Button("Forgotten it? Start over", role: .destructive) {
                            confirmStartOver = true
                        }
                    }
                }
            }
            .navigationTitle("Locked")
        }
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
