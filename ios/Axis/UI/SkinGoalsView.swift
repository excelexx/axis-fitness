import SwiftUI

struct SkinGoalRoute: Hashable { let targetID: String }

struct SkinDashboardNavigation {
    var tab: AxisTab = .today
    var progressPath: [SkinGoalRoute] = []
    mutating func openGoal(_ id: String) {
        progressPath = [SkinGoalRoute(targetID: id)]
        tab = .progress
    }
}

struct SkinGoalCard: View {
    let collection: FacePhotoCollection
    let onOpen: () -> Void

    var body: some View {
        let progress = SkinGoalProgress(target: collection.target, checkIns: collection.checkIns)
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                Text(collection.target.label).font(AxisFont.text(16, .bold)).foregroundStyle(Tokens.ink)
                Label(progress.title, systemImage: progress.symbol)
                    .font(AxisFont.text(12.5, .medium)).foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
                Label("View progress", systemImage: "chevron.right")
                    .font(AxisFont.text(12, .bold)).foregroundStyle(Module.face.accent.deep)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("skin.goal.\(collection.id)")
    }
}

struct SkinGoalDetailView: View {
    let targetID: String
    let onRoutine: (String?) -> Void
    let onScan: () -> Void
    @EnvironmentObject private var library: SkinDashboardStore
    @EnvironmentObject private var model: AppModel
    @State private var editing = false
    @State private var selectedSign: SkinSign?
    @State private var range: SkinTrendRange = .weeks

    private var collection: FacePhotoCollection? { library.goals.first { $0.id == targetID } }

    var body: some View {
        Screen {
            if let collection {
                let summary = SkinGoalProgress(target: collection.target, checkIns: collection.checkIns)
                Overline("Goal progress", tint: Module.face.accent.deep)
                ScreenTitle(collection.target.label)
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(summary.title, systemImage: summary.symbol).font(AxisFont.text(16, .bold))
                        Text(summary.detail).font(AxisFont.text(12.5, .medium)).foregroundStyle(Tokens.textMuted2)
                    }
                }
                HStack(spacing: 14) {
                    Button(action: onScan) { Label("Check in", systemImage: "camera") }
                        .font(AxisFont.text(13, .bold)).buttonStyle(.glass).buttonBorderShape(.capsule)
                    Button("Edit goal") { editing = true }.font(AxisFont.text(13, .bold)).frame(minHeight: 44)
                }
                Text("Scan once to update all active goals. Progress is a trend—not a completion percentage.")
                    .font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
                SkinPhotoComparisonPanel(collections: [collection], vault: model.store)
                readings(for: collection.target)
                VStack(alignment: .leading, spacing: 7) {
                    SectionLabel("Routine consistency")
                    Text("Check-offs track what you did, not whether your skin improved. Your daily checklist is kept separately in Routine.")
                        .font(AxisFont.text(12.5, .medium)).foregroundStyle(Tokens.textMuted2)
                    Button("Open routine") { onRoutine(nil) }.font(AxisFont.text(13, .bold)).frame(minHeight: 44)
                }
                NavigationLink {
                    FaceCheckView(targetId: targetID, onChanged: { Task { await library.reload(in: model.store) } })
                } label: {
                    Label("Comparison details & goal settings", systemImage: "slider.horizontal.3")
                        .font(AxisFont.text(13, .bold)).frame(minHeight: 44)
                }
            } else {
                Text("This goal is no longer available.").font(AxisFont.text(15, .medium))
            }
        }
        .navigationTitle("Goal progress").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar).module(.face)
        .fullScreenCover(isPresented: $editing) {
            if let collection {
                CreateFaceGoalView(target: collection.target) { _ in Task { await library.reload(in: model.store) } }
            }
        }
        .task { await library.reload(in: model.store) }
    }

    @ViewBuilder private func readings(for target: FaceTarget) -> some View {
        let signs = target.category?.trackedSigns ?? []
        if !signs.isEmpty {
            SectionLabel("Related readings")
            let sign = selectedSign.flatMap { signs.contains($0) ? $0 : nil } ?? signs[0]
            if signs.count > 1 {
                Picker("Reading", selection: Binding(get: { sign }, set: { selectedSign = $0 })) {
                    ForEach(signs, id: \.rawValue) { Text($0.label).tag($0) }
                }.pickerStyle(.menu)
            } else {
                Text(sign.label).font(AxisFont.text(15, .bold))
            }
            SkinReadingHistoryChart(title: sign.label,
                points: SkinDashboardHistory.points(for: sign,
                    in: library.history.filter { $0.measuredAt >= target.createdAt }, range: range), range: $range)
            Text("Whole-face readings since you created this goal. They may differ from changes in the specific area you are tracking.")
                .font(AxisFont.text(11.5, .medium)).foregroundStyle(Tokens.textMuted2)
            if let score = library.savedScores.first(where: { $0.sign == sign }) {
                NavigationLink {
                    SkinStatDetailView(score: score, history: library.history, routine: library.reading?.routine,
                                       onViewPlan: { onRoutine($0) })
                } label: { Text("About \(sign.label.lowercased())").font(AxisFont.text(13, .bold)).frame(minHeight: 44) }
            }
        }
    }
}
