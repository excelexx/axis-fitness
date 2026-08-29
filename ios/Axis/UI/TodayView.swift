import SwiftUI

private struct TrackerRow: Identifiable {
    var target: FaceTarget
    var headlineText: String
    var cadenceInfo: CadenceInfo
    var id: String { target.id }
}

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @State private var rows: [TrackerRow] = []
    @State private var loaded = false
    @State private var showingCreate = false

    var body: some View {
        NavigationStack {
            Group {
                if loaded && rows.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(rows) { row in
                            NavigationLink {
                                FaceCheckView(targetId: row.target.id, onChanged: reload)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(row.target.label).font(.headline)
                                    Text(row.headlineText).font(.subheadline).foregroundStyle(.secondary)
                                    if row.cadenceInfo.state != .noBaseline {
                                        Text(row.cadenceInfo.label).font(.caption).foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingCreate = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showingCreate) {
                CreateTrackerView { reload() }
            }
            .task { await reload() }
            .refreshable { await reload() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Text("Name something you want to keep an eye on")
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text("“my acne”, “under-eye puffiness”. Your first selfie becomes the baseline, and every later one is compared against it.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Start tracking something") { showingCreate = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

private struct CreateTrackerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var cadenceChoice: CadenceChoice = .everyThreeDays
    var onCreated: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("What do you want to watch?") {
                    TextField("my acne", text: $label)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                Section("How often?") {
                    Picker("Cadence", selection: $cadenceChoice) {
                        ForEach(CadenceChoice.allCases) { choice in
                            Text(choice.rawValue).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)
                    if cadenceChoice == .daily {
                        Text("Skin rarely changes overnight, so expect a lot of \u{201c}no change\u{201d}.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("You can change your mind later.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("New tracker")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start tracking") {
                        create()
                    }.disabled(label.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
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
