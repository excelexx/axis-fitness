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
        Screen {
            Overline("Axis", tint: Module.body.accent.accent)
            ScreenTitle("You")

            SectionLabel("Comparing")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    if storedKey.isEmpty {
                        Text("Axis compares your photos with Google's Gemini. Bring your own key from aistudio.google.com — it is stored encrypted here and sent only to Google.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                        SecureField("Paste your key", text: $keyDraft)
                            .font(AxisFont.text(15, .medium))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        DarkButton(title: "Save key") { Task { await commitKey() } }
                            .disabled(keyDraft.isEmpty)
                    } else {
                        HStack {
                            Text("Model key").font(AxisFont.text(14, .semibold))
                            Spacer()
                            Text(maskKey(storedKey))
                                .font(AxisFont.text(14, .medium))
                                .foregroundStyle(Tokens.textMuted)
                        }
                        TextButton(title: "Remove key", role: .destructive) { Task { await removeKey() } }
                    }
                    if let keyNote {
                        Text(keyNote)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    }
                }
            }

            SectionLabel("Backup")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    DarkButton(title: "Back up everything") { Task { await exportBackup() } }
                    QuietButton(title: "Restore from a backup") { showingImporter = true }
                    if let backupNote {
                        Text(backupNote)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    }
                }
            }

            SectionLabel("Storage")
            Card {
                Text("\(formatBytes(diskUsage)) stored on this device. Nothing is stored anywhere else.")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }

            SectionLabel("Security")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    QuietButton(title: "Lock now") { model.lock() }
                    if confirmWipe {
                        TextButton(title: "Tap again to erase everything", role: .destructive) {
                            Task { await model.wipe() }
                        }
                        TextButton(title: "Keep my record") { confirmWipe = false }
                    } else {
                        TextButton(title: "Erase this device", role: .destructive) { confirmWipe = true }
                    }
                }
            }

            Text("Photographs and check-in results are encrypted with your passphrase and stored only on this device. Axis has no account and no server of its own — a check-in photo reaches exactly one external destination, the model that judges it.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textFaint)
        }
        .module(.body)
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
