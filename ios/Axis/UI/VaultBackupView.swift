import SwiftUI
import UniformTypeIdentifiers

/// Export and restore, and the state of the local safety net.
///
/// ## What this screen is for
///
/// `brownfield/STATE.md` ranks durability first among current next actions and
/// calls it data loss rather than rigour. `VaultArchive` and `VaultSnapshot`
/// are the mechanism; this is the only place a person can reach them.
///
/// The two are presented as what they are, and deliberately not merged into one
/// reassuring "Backup" section:
///
/// - **The local copies** are automatic and cannot survive the device. They
///   protect against a file that will not load. They are worthless if the phone
///   is lost or the app is deleted.
/// - **The export** survives anything and requires the person to act.
///
/// A screen that showed only the first, under the word "backup", would be the
/// kind of thing someone relies on once.
struct VaultBackupView: View {
    let health: VaultSnapshot.Health
    let readingCount: Int
    let lastExportedAt: Date?
    var onExport: () -> Void
    var onChooseFile: () -> Void
    /// Set once a file has been parsed, so the person sees what would happen
    /// before it happens.
    var pendingRestore: (name: String, report: VaultArchive.RestoreReport)?
    var onConfirmRestore: (() -> Void)?
    var onCancelRestore: (() -> Void)?

    var body: some View {
        Screen {
            ScreenTitle("Your history")

            Paragraph(
                "Everything Axis has measured lives on this phone and nowhere "
                + "else. That is the point — but it means the only copy is here "
                + "unless you make one.")

            exportSection

            if let pendingRestore {
                restorePreview(pendingRestore)
            } else {
                restoreSection
            }

            localCopies
        }
    }

    // MARK: - Export

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Save a copy")

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(readingCount) readings")
                        .font(AxisFont.display(24, .heavy))
                        .tracking(-0.4)

                    if let lastExportedAt {
                        Text("Last saved \(Self.relative(lastExportedAt))")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    } else {
                        // Stated plainly rather than left blank. Someone who
                        // has never exported is the person this screen is most
                        // for, and an empty field reads as "nothing to do".
                        Text("You have never saved a copy.")
                            .font(AxisFont.text(13, .semibold))
                            .foregroundStyle(Tokens.ink)
                    }

                    PrimaryButton(title: "Save a copy", action: onExport)
                }
            }

            // Says what is in the file, because a person is about to put it
            // somewhere. Naming the exclusion is the honest half: it is the
            // one thing they would want to know and cannot check.
            Text(
                "The file is plain, readable JSON: your face targets, check-ins "
                + "and photos, your body goals, your profile and height, and "
                + "every skin reading and correction. It does not contain your "
                + "API key or any password.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Restore

    private var restoreSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Restore from a file")
            QuietButton(title: "Choose a backup file", action: onChooseFile)
            Text(
                "Restoring only adds. It never removes or overwrites anything "
                + "already here, so there is no way to lose history by restoring "
                + "the wrong file.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The dry run.
    ///
    /// Restore is additive and cannot destroy anything, so this is not a safety
    /// prompt — it is an honesty one. Afterwards, "restored 0 items, 412 already
    /// present" and "restored 412 items" are indistinguishable from the
    /// outside, and someone restoring onto the wrong account needs to find out
    /// before rather than after.
    private func restorePreview(
        _ pending: (name: String, report: VaultArchive.RestoreReport)
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Restore")

            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 10) {
                    Overline(pending.name)

                    if pending.report.total == 0 {
                        Text("Everything in this file is already here.")
                            .font(AxisFont.text(15, .semibold))
                        Text(
                            "Restoring it would change nothing. If you expected "
                            + "to get history back, this may be the wrong file "
                            + "or the wrong account.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Would add \(pending.report.total) items")
                            .font(AxisFont.display(22, .heavy))
                            .tracking(-0.3)
                        Text(pending.report.summary)
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let onConfirmRestore, pending.report.total > 0 {
                PrimaryButton(title: "Restore these", action: onConfirmRestore)
            }
            if let onCancelRestore {
                TextButton(title: "Cancel", action: onCancelRestore)
            }
        }
    }

    // MARK: - Local copies

    private var localCopies: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("On this phone")

            Card(radius: Tokens.rCardSm) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(health.isHealthy ? "Working" : "No recent copies")
                            .font(AxisFont.text(14, .semibold))
                        Spacer()
                        Chip(health.isHealthy ? "ok" : "check")
                    }
                    Text(health.summary)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)
                }
            }

            // The limit is stated in the same breath as the reassurance. A
            // person who reads "Working" and stops there has learned the wrong
            // thing.
            Text(
                "Axis keeps a few recent copies on this phone so a damaged file "
                + "does not lose your history. They do not survive deleting the "
                + "app or losing the phone — only the saved file above does.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Helpers

    static func relative(_ date: Date, now: Date = Date()) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

/// Wraps raw JSON `Data` so SwiftUI's `.fileExporter` can hand it to the
/// system share sheet. `VaultArchive` already produced the bytes.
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

// MARK: - Container

/// What actually drives `VaultBackupView`.
///
/// ## Why this exists
///
/// `VaultArchive`, `VaultSnapshot` and the view above were built, tested by 40
/// executed checks, and recorded in `brownfield/STATE.md` as **Built.** They
/// were also unreachable: nothing in the app ever presented `VaultBackupView`,
/// and the one Backup entry in You still went to `BackupSettingsView`, which
/// exports targets, check-ins and photographs and nothing else.
///
/// So for as long as that was true, the data-loss gap the whole durability
/// effort was for **was still open in the shipped app.** A person who tapped
/// Backup, exported, deleted the app and restored still got their face history
/// back and still lost every skin reading they had taken.
///
/// Worth naming precisely, because seven green gates coexisted with it:
/// `check-surfaces-ui.sh` typechecks this file, so the screen was proven to
/// *compile*. Nothing proved it was *reachable*. A gate that reads the source
/// cannot see an unused view, and neither can a test that constructs one.
///
/// ## Why it replaces the old screen rather than sitting beside it
///
/// Two backup screens is how someone uses the wrong one. `VaultArchive.parse`
/// already accepts `kind == "axis-face-backup"` at version 1, which is exactly
/// what `BackupManager` writes, so every file anyone has ever exported still
/// restores here. Nothing is lost by removing the second door.
struct VaultBackupContainer: View {
    @EnvironmentObject private var model: AppModel

    // Nothing kept, until a read says otherwise. The optimistic default
    // here would claim a safety net this screen has not yet checked for.
    @State private var health = VaultSnapshot.Health(snapshotCount: 0, newestAge: nil)
    @State private var readingCount = 0
    @State private var lastExportedAt: Date?

    @State private var exportDocument: BackupDocument?
    @State private var showingExporter = false
    @State private var showingImporter = false

    @State private var pendingArchive: VaultArchive.Archive?
    @State private var pendingRestore: (name: String, report: VaultArchive.RestoreReport)?

    @State private var note: String?

    var body: some View {
        VaultBackupView(
            health: health,
            readingCount: readingCount,
            lastExportedAt: lastExportedAt,
            onExport: { Task { await export() } },
            onChooseFile: { showingImporter = true },
            pendingRestore: pendingRestore,
            onConfirmRestore: { Task { await confirmRestore() } },
            onCancelRestore: cancelRestore
        )
        .overlay(alignment: .bottom) {
            if let note {
                Card {
                    Text(note)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
            }
        }
        .task { await refresh() }
        // `.task` does not re-run when a pushed screen is popped, and both the
        // reading count and the snapshot health can change while this screen is
        // off-stage. See the trap recorded in CLAUDE.md.
        .onAppear { Task { await refresh() } }
        .fileExporter(
            isPresented: $showingExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: VaultArchive.filename()
        ) { result in
            switch result {
            case .success:
                // Recorded only on a save that actually happened. "Last saved"
                // is the one number on this screen someone decides whether to
                // act on, so a value written when the sheet merely opened would
                // be the most consequential wrong number here.
                let now = Date()
                lastExportedAt = now
                Self.recordExport(now, forAccount: model.currentUser?.id)
                note = nil
            case .failure:
                note = "The copy was prepared, but it was not saved."
            }
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
            Task { await preview(result) }
        }
    }

    // MARK: - Loading

    @MainActor
    private func refresh() async {
        guard let vault = model.store else { return }
        health = await vault.snapshotHealth()
        if let data = try? await vault.loadData() {
            // What "readings" means here is measurements, not rows: check-ins
            // and skin readings. Counting targets and preferences alongside
            // them would inflate the number a person uses to decide whether
            // this is worth exporting.
            readingCount = data.checkIns.count + data.skinProfiles.count
        }
        lastExportedAt = Self.lastExport(forAccount: model.currentUser?.id)
    }

    // MARK: - Export

    @MainActor
    private func export() async {
        guard let vault = model.store else { return }
        do {
            let archive = try await VaultArchive.build(from: vault)
            exportDocument = BackupDocument(data: try VaultArchive.encode(archive))
            showingExporter = true
            // Omissions are surfaced before the file is saved, not after. An
            // archive that is quietly smaller than the history it came from is
            // the failure this format was designed to make impossible to miss.
            note = archive.omissions.isEmpty
                ? nil
                : "\(archive.omissions.count) item(s) could not be included: "
                    + archive.omissions.joined(separator: "; ")
        } catch {
            note = "The copy could not be created."
        }
    }

    // MARK: - Restore

    @MainActor
    private func preview(_ result: Result<URL, Error>) async {
        guard let vault = model.store else { return }
        do {
            let url = try result.get()
            let archive = try await Task.detached(priority: .userInitiated) {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                return try VaultArchive.parse(Data(contentsOf: url))
            }.value
            let data = try await vault.loadData()
            pendingArchive = archive
            pendingRestore = (url.lastPathComponent, VaultArchive.preview(archive, against: data))
            note = nil
        } catch {
            pendingArchive = nil
            pendingRestore = nil
            note = (error as? LocalizedError)?.errorDescription
                ?? "That file could not be read."
        }
    }

    @MainActor
    private func confirmRestore() async {
        guard let vault = model.store, let archive = pendingArchive else { return }
        do {
            let report = try await VaultArchive.restore(archive, into: vault)
            note = report.summary
        } catch {
            note = (error as? LocalizedError)?.errorDescription
                ?? "That file could not be restored."
        }
        pendingArchive = nil
        pendingRestore = nil
        await refresh()
    }

    private func cancelRestore() {
        pendingArchive = nil
        pendingRestore = nil
        note = nil
    }

    // MARK: - Last export

    /// Scoped per account, so signing into a second account on the same device
    /// does not tell that person they have a copy they have never made.
    private static func defaultsKey(_ accountID: String?) -> String? {
        guard let accountID, !accountID.isEmpty else { return nil }
        return "Axis.LastVaultExport." + AccountStore.accountKey(for: accountID)
    }

    static func lastExport(forAccount accountID: String?) -> Date? {
        guard let key = defaultsKey(accountID) else { return nil }
        let seconds = UserDefaults.standard.double(forKey: key)
        return seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    static func recordExport(_ date: Date, forAccount accountID: String?) {
        guard let key = defaultsKey(accountID) else { return }
        UserDefaults.standard.set(date.timeIntervalSince1970, forKey: key)
    }
}
