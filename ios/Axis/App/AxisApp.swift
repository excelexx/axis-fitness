import SwiftUI

@main
struct AxisApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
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
                        .tint(Module.body.accent.accent)
                }
            case .signedOut:
                WelcomeView()
            case .signedIn(let user):
                MainTabView(user: user)
                    // A failed or cancelled deletion replaces AccountStore so
                    // the old, synchronously invalidated gate stays dead. Body
                    // owns a StateObject backed by that gate, so give the whole
                    // signed-in tree a new identity whenever the store changes.
                    .id(model.store.map { ObjectIdentifier($0) })
            }
        }
        .animation(.default, value: model.phase)
    }
}

enum AxisTab: String, CaseIterable, Identifiable {
    case today, body, face, you
    var id: String { rawValue }

    var label: String {
        switch self {
        case .today: return "Today"
        case .body: return "Body"
        case .face: return "Face"
        case .you: return "You"
        }
    }

    var glyph: String {
        switch self {
        case .today: return "square.grid.2x2"
        case .body: return "figure.stand"
        case .face: return "face.smiling"
        case .you: return "person.crop.circle"
        }
    }

    /// Module destinations carry their own accent. You stays neutral because
    /// it describes the person rather than either Body or Face.
    var tint: Color {
        switch self {
        case .face: Module.face.accent.accent
        case .you: Tokens.ink
        case .today, .body: Module.body.accent.accent
        }
    }
}

/// Four destinations. Actions such as starting a scan live inside their
/// owning module rather than competing with navigation in the tab bar.
struct MainTabView: View {
    let user: AuthenticatedUser
    @State private var tab: AxisTab = .today

    var body: some View {
        TabView(selection: $tab) {
            Tab(AxisTab.today.label, systemImage: AxisTab.today.glyph, value: AxisTab.today) {
                TodayDashboardView { tab = .body }
            }

            Tab(AxisTab.body.label, systemImage: AxisTab.body.glyph, value: AxisTab.body) {
                BodyRootView(accountID: user.id)
            }

            Tab(AxisTab.face.label, systemImage: AxisTab.face.glyph, value: AxisTab.face) {
                TrackerListView(scope: .all)
            }

            Tab(AxisTab.you.label, systemImage: AxisTab.you.glyph, value: AxisTab.you) {
                ProfileView()
            }
        }
        .tint(tab.tint)
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}
