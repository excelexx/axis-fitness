import SwiftUI

@main
struct AxisApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .task { await model.boot() }
                .onOpenURL { model.handleOpenURL($0) }
                .onChange(of: scenePhase) { _, phase in
                    model.scenePhaseChanged(to: phase == .active)
                }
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
                signedIn(user)
            }
        }
        .animation(.default, value: model.phase)
    }

    /// The lock sits between the signed-in phase and the tabs, so a locked app
    /// never renders a photograph behind the lock screen.
    @ViewBuilder
    private func signedIn(_ user: AuthenticatedUser) -> some View {
        if let lock = model.appLock {
            ZStack {
                MainTabView(user: user)
                    // A failed or cancelled deletion replaces AccountStore so
                    // the old, synchronously invalidated gate stays dead. Body
                    // owns a StateObject backed by that gate, so give the whole
                    // signed-in tree a new identity whenever the store changes.
                    .id(model.accountSessionID)
                if lock.state != .open {
                    AppLockView(lock: lock)
                        .transition(.opacity)
                }
            }
            .privacyScreen(lock)
            .animation(.default, value: lock.state)
        } else {
            MainTabView(user: user)
                .id(model.accountSessionID)
        }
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

    /// Module destinations carry their own accent. Today and You stay neutral
    /// because they summarize the person across both modules.
    var tint: Color {
        switch self {
        case .today, .you: Tokens.ink
        case .body: Module.body.accent.accent
        case .face: Module.face.accent.accent
        }
    }
}

/// Four destinations. Actions such as starting a scan live inside their
/// owning module rather than competing with navigation in the tab bar.
struct MainTabView: View {
    let user: AuthenticatedUser
    @StateObject private var bodyLibrary: BodyLibrary
    @State private var tab: AxisTab = .today
    @State private var bodyUsesDarkSurface = false
    @State private var todayRefreshRequest = 0
    @State private var bodyDashboardRequest = 0
    @State private var faceDashboardRequest = 0

    init(user: AuthenticatedUser) {
        self.user = user
        _bodyLibrary = StateObject(wrappedValue: BodyLibrary(accountID: user.id))
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayDashboardView(
                bodyLibrary: bodyLibrary,
                refreshRequest: todayRefreshRequest,
                navigate: navigate
            )
                .tabBarSurface(.light)
                .tabItem {
                    Label(AxisTab.today.label, systemImage: AxisTab.today.glyph)
                }
                .tag(AxisTab.today)

            BodyRootView(
                accountID: user.id,
                library: bodyLibrary,
                dashboardRequest: bodyDashboardRequest,
                usesDarkSurface: $bodyUsesDarkSurface
            )
                .tabBarSurface(bodyUsesDarkSurface ? .dark : .light)
                .tabItem {
                    Label(AxisTab.body.label, systemImage: AxisTab.body.glyph)
                }
                .tag(AxisTab.body)

            TrackerListView(scope: .all)
                .id(faceDashboardRequest)
                .tabBarSurface(.light)
                .tabItem {
                    Label(AxisTab.face.label, systemImage: AxisTab.face.glyph)
                }
                .tag(AxisTab.face)

            ProfileView()
                .tabBarSurface(.light)
                .tabItem {
                    Label(AxisTab.you.label, systemImage: AxisTab.you.glyph)
                }
                .tag(AxisTab.you)
        }
        .tint(tab.tint)
        .background(Tokens.bg)
        .onChange(of: tab) { _, newTab in
            guard newTab == .today else { return }
            todayRefreshRequest &+= 1
        }
    }

    private func navigate(_ destination: TodayDestination) {
        switch destination {
        case .bodyDashboard:
            bodyDashboardRequest &+= 1
            tab = .body
        case .faceDashboard:
            faceDashboardRequest &+= 1
            tab = .face
        }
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

private extension View {
    /// Tab-bar styling is an active-destination preference in SwiftUI. Keep it
    /// on each tab rather than the TabView container so a dark Body route
    /// cannot leave its appearance cached when a light destination is chosen.
    @ViewBuilder
    func tabBarSurface(_ surface: TabBarSurface) -> some View {
        if #available(iOS 26.0, *) {
            toolbarColorScheme(surface.colorScheme, for: .tabBar)
        } else {
            toolbarBackground(surface.color, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .toolbarColorScheme(surface.colorScheme, for: .tabBar)
        }
    }
}
