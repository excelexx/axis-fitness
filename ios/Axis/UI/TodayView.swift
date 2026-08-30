import SwiftUI

private struct TrackerRow: Identifiable {
    var target: FaceTarget
    var headlineText: String
    var cadenceInfo: CadenceInfo
    var id: String { target.id }
}

/// Which slice of the trackers a list is showing.
///
/// Today answers "what should I do now"; the module tab answers "what am I
/// watching". Same rows, different question, so the same list serves both
/// rather than two screens drifting apart.
enum TrackerScope {
    case due, all

    var title: String { self == .due ? "Today" : "Face" }
    var module: Module { self == .due ? .body : .face }
}

struct TrackerListView: View {
    let scope: TrackerScope

    @EnvironmentObject private var model: AppModel
    @State private var rows: [TrackerRow] = []
    @State private var loaded = false
    @State private var showingCreate = false

    private var visible: [TrackerRow] {
        scope == .all ? rows : rows.filter { $0.cadenceInfo.state != .waiting }
    }

    var body: some View {
        NavigationStack {
            Screen {
                Overline("Axis", tint: scope.module.accent.accent)
                ScreenTitle(scope.title)

                if loaded && rows.isEmpty {
                    emptyState
                } else if loaded && visible.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Nothing due")
                                .font(AxisFont.display(18, .heavy))
                            Text("Everything you are watching has been checked in recently. Coming back too soon mostly produces \u{201c}no change\u{201d}.")
                                .font(AxisFont.text(13, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                } else {
                    ForEach(visible) { row in
                        NavigationLink {
                            FaceCheckView(targetId: row.target.id, onChanged: reload)
                        } label: {
                            trackerCard(row)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if loaded && !rows.isEmpty {
                    QuietButton(title: "Track something else") { showingCreate = true }
                        .padding(.top, 2)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingCreate) {
                CreateTrackerView { reload() }
            }
            .task { await reload() }
            .refreshable { await reload() }
        }
        .module(scope.module)
    }

    private func trackerCard(_ row: TrackerRow) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.target.label)
                        .font(AxisFont.display(20, .heavy))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if row.cadenceInfo.state != .waiting {
                        Chip(row.cadenceInfo.state == .noBaseline ? "Start" : "Due")
                    }
                }
                Text(row.headlineText)
                    .font(AxisFont.text(13.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if row.cadenceInfo.state == .waiting {
                    Text(row.cadenceInfo.label)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textFaint)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Name something you want to keep an eye on")
                        .font(AxisFont.display(20, .heavy))
                    Text("\u{201c}my acne\u{201d}, \u{201c}under-eye puffiness\u{201d}. Your first photo becomes the reference, and every later one is compared against it.")
                        .font(AxisFont.text(13.5, .medium))
                }
            }
            PrimaryButton(title: "Start tracking something") { showingCreate = true }
        }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.vault else { return }
        do {
            let targets = try await FaceStore.listTargets(in: vault)
            var built: [TrackerRow] = []
            for target in targets {
                let checkIns = try await FaceStore.listCheckIns(targetId: target.id, in: vault)
                built.append(TrackerRow(
                    target: target,
                    headlineText: headline(for: checkIns, label: target.label),
                    cadenceInfo: cadence(for: target, checkIns: checkIns, now: Date())
                ))
            }
            rows = built.sorted { byUrgency($0.cadenceInfo, $1.cadenceInfo) }
            loaded = true
        } catch {
            loaded = true
        }
    }

    private func reload() {
        Task { await reload() }
    }
}

/// The Body tab, which has nothing behind it yet.
///
/// Shown rather than hidden because the design has four tabs and the module is
/// a real, planned surface — and because saying "not built yet" is the honest
/// version of a tab that would otherwise silently do nothing.
struct BodyEmptyView: View {
    var body: some View {
        NavigationStack {
            Screen {
                Overline("Axis", tint: Module.body.accent.accent)
                ScreenTitle("Body")
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Not measuring yet")
                            .font(AxisFont.display(20, .heavy))
                        Text("Body tracking answers a different question to the face module — starting with whether your left and right sides differ, which one photograph can settle on its own.")
                            .font(AxisFont.text(13.5, .medium))
                    }
                }
                Paragraph("Nothing here records anything yet, so there is nothing to lose by leaving it alone.")
            }
            .navigationBarHidden(true)
        }
        .module(.body)
    }
}

struct CreateTrackerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var cadenceChoice: CadenceChoice = .everyThreeDays
    var onCreated: () -> Void

    var body: some View {
        NavigationStack {
            Screen {
                ScreenTitle("Track something new")

                FieldCard(label: "What do you want to watch?") {
                    TextField("my acne", text: $label)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                SectionLabel("How often")
                Segmented(
                    options: CadenceChoice.allCases,
                    label: { $0.rawValue },
                    selection: $cadenceChoice
                )
                Text(cadenceChoice == .daily
                     ? "Skin rarely changes overnight, so expect a lot of \u{201c}no change\u{201d}."
                     : "You can change your mind later.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)

                PrimaryButton(title: "Start tracking", action: create)
                    .disabled(label.trimmingCharacters(in: .whitespaces).isEmpty)
                    .padding(.top, 4)

                TextButton(title: "Cancel") { dismiss() }
            }
            .navigationBarHidden(true)
        }
        .module(.face)
    }

    private func create() {
        guard let vault = model.vault else { return }
        let target = FaceStore.createTarget(label: label, goal: .decrease, cadenceDays: daysForChoice(cadenceChoice))
        Task {
            try? await FaceStore.saveTarget(target, in: vault)
            onCreated()
            dismiss()
        }
    }
}
