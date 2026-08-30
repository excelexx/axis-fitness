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

enum Tab: String, CaseIterable, Identifiable {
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
    @State private var tab: Tab = .today
    @State private var bodyUsesDarkSurface = false
    @State private var bodyFirstScanCoachVisible = false
    @AppStorage private var completedFirstFocusCoach: Bool

    init(user: AuthenticatedUser) {
        self.user = user
        _completedFirstFocusCoach = AppStorage(
            wrappedValue: false,
            "axis.today.first-focus-coach.\(AccountStore.accountKey(for: user.id))"
        )
    }

    private var tabBarSurface: TabBarSurface {
        tab == .body && bodyUsesDarkSurface ? .dark : .light
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayDashboardView(
                accountID: user.id,
                openBody: { tab = .body },
                openFace: { tab = .face }
            )
                .tabItem {
                    Label(Tab.today.label, systemImage: Tab.today.glyph)
                }
                .tag(Tab.today)

            BodyRootView(
                accountID: user.id,
                usesDarkSurface: $bodyUsesDarkSurface,
                firstScanCoachVisible: $bodyFirstScanCoachVisible
            )
                .tabItem {
                    Label(Tab.body.label, systemImage: Tab.body.glyph)
                }
                .tag(Tab.body)

            TrackerListView(scope: .all)
                .tabItem {
                    Label(Tab.face.label, systemImage: Tab.face.glyph)
                }
                .tag(Tab.face)

            ProfileView()
                .tabItem {
                    Label(Tab.you.label, systemImage: Tab.you.glyph)
                }
                .tag(Tab.you)
        }
        .tint(tab.tint)
        .background {
            ZStack {
                Tokens.bg
                if tab == .body && bodyFirstScanCoachVisible {
                    Color.black.opacity(0.62)
                }
            }
            .ignoresSafeArea()
        }
        // The system's translucent tab bar samples whatever is behind it. A
        // dark Body route could therefore leave the bar dark after moving to
        // a light tab. Give it the selected screen's surface explicitly so
        // both the fill and the system icon treatment update with the screen.
        .toolbarBackground(tabBarSurface.color, for: .tabBar)
        .toolbarBackground(
            tab == .body && bodyFirstScanCoachVisible ? .hidden : .visible,
            for: .tabBar
        )
        .toolbarColorScheme(tabBarColorScheme, for: .tabBar)
        .onChange(of: tab) { oldTab, newTab in
            guard oldTab == .today, newTab == .body || newTab == .face else { return }
            completedFirstFocusCoach = true
        }
    }

    private var tabBarColorScheme: ColorScheme {
        if tab == .body && bodyFirstScanCoachVisible { return .dark }
        return tabBarSurface.colorScheme
    }
}

private enum TabBarSurface {
    case light
    case dark

    var color: Color {
        switch self {
        case .light: Tokens.bg
        case .dark: Tokens.cameraBg
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .light: .light
        case .dark: .dark
        }
    }
}
