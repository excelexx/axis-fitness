import SwiftUI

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
                + "and photos, your body goals, and every skin reading and "
                + "correction. It does not contain your API key or any password.")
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
