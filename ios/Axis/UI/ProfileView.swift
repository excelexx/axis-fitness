import SwiftUI
import UniformTypeIdentifiers

/// Wraps raw JSON `Data` so SwiftUI's `.fileExporter` can hand it to the
/// system share sheet without a bespoke `Codable` round trip at this layer —
/// `BackupManager` already produced the bytes.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ProfileView: View {
    @EnvironmentObject private var model: AppModel

    @State private var storedKey = ""
    @State private var keyDraft = ""
    @State private var keyNote: String?

    @State private var exportDocument: BackupDocument?
    @State private var showingExporter = false
    @State private var showingImporter = false
    @State private var backupNote: String?

    @State private var diskUsage: Int64 = 0
    @State private var confirmWipe = false

    var body: some View {
        Form {
            Section("Comparing") {
                if storedKey.isEmpty {
                    Text("Axis compares your photos with Google's Gemini. Bring your own key from aistudio.google.com — it is stored encrypted here and sent only to Google.")
                        .font(.footnote).foregroundStyle(.secondary)
                    SecureField("Paste your key", text: $keyDraft)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    Button("Save key") { Task { await commitKey() } }
                        .disabled(keyDraft.isEmpty)
                } else {
                    HStack {
                        Text("Model key")
                        Spacer()
                        Text(maskKey(storedKey)).foregroundStyle(.secondary)
                    }
                    Button("Remove key", role: .destructive) { Task { await removeKey() } }
                }
                if let keyNote {
                    Text(keyNote).font(.footnote).foregroundStyle(.secondary)
                }
            }

            Section("Backup") {
                Button("Back up everything") { Task { await exportBackup() } }
                Button("Restore from a backup") { showingImporter = true }
                if let backupNote {
                    Text(backupNote).font(.footnote).foregroundStyle(.secondary)
                }
            }

            Section("Storage") {
                Text("\(formatBytes(diskUsage)) stored on this device. Nothing is stored anywhere else.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Section("Security") {
                Button("Lock now") { model.lock() }
                if confirmWipe {
                    Button("Tap again to erase everything", role: .destructive) {
                        Task { await model.wipe() }
                    }
                    Button("Keep my record") { confirmWipe = false }
                } else {
                    Button("Erase this device", role: .destructive) { confirmWipe = true }
                }
            }

            Section {
                Text("Photographs and check-in results are encrypted with your passphrase and stored only on this device. Axis has no account and no server of its own — a check-in photo reaches exactly one external destination, the model that judges it.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("You")
        .task { await reload() }
        .fileExporter(
            isPresented: $showingExporter, document: exportDocument,
            contentType: .json, defaultFilename: BackupManager.filename()
        ) { _ in }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
            Task { await handleImport(result) }
        }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.vault else { return }
        storedKey = (try? await FaceStore.apiKey(in: vault)) ?? ""
        diskUsage = Vault.diskUsage()
    }

    private func commitKey() async {
        guard let vault = model.vault else { return }
        guard looksLikeApiKey(keyDraft) else {
            keyNote = "That does not look like a key. Paste the whole thing, with no spaces."
            return
        }
        try? await FaceStore.saveApiKey(keyDraft, in: vault)
        storedKey = keyDraft.trimmingCharacters(in: .whitespaces)
        keyDraft = ""
        keyNote = "Key saved. It is encrypted on this device with your passphrase."
    }

    private func removeKey() async {
        guard let vault = model.vault else { return }
        try? await FaceStore.saveApiKey("", in: vault)
        storedKey = ""
        keyNote = "Key removed. Check-ins will be saved but not compared."
    }

    private func exportBackup() async {
        guard let vault = model.vault else { return }
        do {
            let backup = try await BackupManager.build(from: vault)
            let data = try Json.encoder.encode(backup)
            exportDocument = BackupDocument(data: data)
            showingExporter = true
            backupNote = "Saved \(backup.checkIns.count) check-ins and \(backup.photos.count) photos. The file is not encrypted — keep it somewhere you trust."
        } catch {
            backupNote = "The backup could not be created."
        }
    }

    private func handleImport(_ result: Result<URL, Error>) async {
        guard let vault = model.vault else { return }
        do {
            let url = try result.get()
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            let backup = try BackupManager.parse(data)
            let outcome = try await BackupManager.restore(backup, into: vault)
            backupNote = outcome.checkIns == 0 && outcome.targets == 0
                ? "Everything in that backup was already here. Nothing changed."
                : "Restored \(outcome.targets) trackers and \(outcome.checkIns) check-ins."
            diskUsage = Vault.diskUsage()
        } catch {
            backupNote = (error as? LocalizedError)?.errorDescription ?? "That backup could not be read."
        }
    }
}

func formatBytes(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    return formatter.string(fromByteCount: bytes)
}
