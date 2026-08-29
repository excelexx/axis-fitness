import SwiftUI

@main
struct AxisApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onAppear { model.boot() }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                ProgressView()
            case .setup:
                SetupView()
            case .locked:
                LockedView()
            case .ready:
                MainTabView()
            }
        }
        .animation(.default, value: isReady)
    }

    private var isReady: Bool {
        if case .ready = model.phase { return true }
        return false
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "calendar") }
            ProfileView()
                .tabItem { Label("You", systemImage: "person.crop.circle") }
        }
    }
}
