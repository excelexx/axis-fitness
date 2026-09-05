import SwiftUI

@main
struct AxisApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .readsAccessibilitySettings()
                .environmentObject(model)
                .task { await model.boot() }
                .onOpenURL { model.handleOpenURL($0) }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            switch model.phase {
            case .restoring:
                ZStack {
                    Tokens.bg.ignoresSafeArea()
                    ProgressView("Restoring your session…")
                        .font(AxisFont.text(14, .medium))
                        .tint(Module.face.accent.accent)
                }
            case .signedOut:
                WelcomeView()
            case .signedIn(let user):
                MainTabView(user: user)
                    // Recreate all account-owned screen state when the protected
                    // store changes, including after a cancelled deletion.
                    .id(model.accountSessionID)
            }
        }
        .axisAnimation(.default, value: model.phase)
    }
}

enum AxisTab: String, CaseIterable, Identifiable {
    case today, scan, progress, routine
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var glyph: String {
        switch self {
        case .today: "square.grid.2x2"
        case .scan: "camera.fill"
        case .progress: "chart.xyaxis.line"
        case .routine: "checklist"
        }
    }
}

struct MainTabView: View {
    let user: AuthenticatedUser
    @EnvironmentObject private var model: AppModel
    @StateObject private var library = SkinDashboardStore()
    @State private var navigation = SkinDashboardNavigation()
    @State private var showingScan = false
    @State private var showingBusy = false
    @State private var showingHarvestAsk = false
    @State private var harvestError: String?
    @State private var focusedStep: String?

    var body: some View {
        TabView(selection: $navigation.tab) {
            Tab("Today", systemImage: AxisTab.today.glyph, value: AxisTab.today) {
                dashboard(.today)
            }
            Tab("Scan", systemImage: AxisTab.scan.glyph, value: AxisTab.scan) {
                Color.clear
            }
            Tab("Progress", systemImage: AxisTab.progress.glyph, value: AxisTab.progress) {
                dashboard(.progress)
            }
            Tab("Routine", systemImage: AxisTab.routine.glyph, value: AxisTab.routine) {
                dashboard(.routine)
            }
        }
        .onChange(of: navigation.tab) { previous, selected in
            guard selected == .scan else { return }
            // Commit the native selection before resetting it. Ignoring Scan
            // in a Binding setter leaves UIKit on its empty placeholder tab.
            navigation.tab = previous
            openScan()
        }
        .environmentObject(library)
        .tint(Module.face.accent.accent)
        .background(Tokens.bg.ignoresSafeArea())
        .toolbarBackground(Tokens.bg, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .safeAreaInset(edge: .top, alignment: .trailing, spacing: 0) {
            SkinAnalysisActivityRing(coordinator: model.skinAnalysis)
        }
        .overlay {
            SkinAnalysisCompletionOverlay(coordinator: model.skinAnalysis, onOpenSkin: {
                if model.skinAnalysis.lastResult?.measured == true { navigation.tab = .progress }
                else { openScan() }
            })
        }
        .fullScreenCover(isPresented: $showingScan) { SkinScanView() }
        .alert("Your scan is still processing", isPresented: $showingBusy) {
            Button("OK", role: .cancel) {}
        } message: { Text("You can keep using the app. Your results will appear when the scan is saved.") }
        .confirmationDialog(NoiseHarvest.askTitle, isPresented: $showingHarvestAsk, titleVisibility: .visible) {
            Button("Take a second photo", action: openScan)
            Button(NoiseHarvest.askDecline) { declineHarvest(forever: false) }
            Button(NoiseHarvest.askDeclineForever) { declineHarvest(forever: true) }
            Button("Cancel", role: .cancel) {}
        } message: { Text(NoiseHarvest.askBody) }
        .alert("Couldn’t save that choice", isPresented: Binding(
            get: { harvestError != nil }, set: { if !$0 { harvestError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(harvestError ?? "Please try again.") }
        .task { await library.reload(in: model.store) }
        .onReceive(model.skinAnalysis.$completionRevision.dropFirst()) { _ in
            Task { await library.reload(in: model.store) }
        }
        .onReceive(model.skinAnalysis.$goalRevision.dropFirst()) { _ in
            Task { await library.reload(in: model.store) }
        }
        .onReceive(model.skinAnalysis.$showsCompletion.dropFirst()) { shown in
            guard !shown else { return }
            Task { @MainActor in
                await Task.yield()
                guard !showingScan, !model.skinAnalysis.phase.isRunning,
                      model.skinAnalysis.lastResult?.harvestAsk == true else { return }
                model.skinAnalysis.clearHarvestAsk()
                showingHarvestAsk = true
            }
        }
    }

    private func dashboard(_ section: AxisTab) -> some View {
        SkinDashboardView(section: section, onRoutine: { step in
            focusedStep = step
            navigation.tab = .routine
        }, focusedStep: focusedStep, onGoal: { id in
            navigation.openGoal(id)
        }, onScan: openScan, goalPath: section == .progress ? $navigation.progressPath : nil)
    }

    private func openScan() {
        guard !model.skinAnalysis.phase.isRunning else { showingBusy = true; return }
        showingScan = true
    }

    private func declineHarvest(forever: Bool) {
        guard let vault = model.store else { return }
        Task {
            do {
                if forever { try await NoiseStore.optOut(in: vault) }
                else { try await NoiseStore.declineAsk(in: vault) }
            } catch { harvestError = error.localizedDescription }
        }
    }
}
