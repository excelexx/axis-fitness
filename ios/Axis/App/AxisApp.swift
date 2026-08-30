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

    /// Which accent the bar shows when this tab is lit. The two module tabs
    /// carry their own; Today and You inherit Body, as in the CSS.
    var module: Module {
        self == .face ? .face : .body
    }
}

/// The device chrome: the screen, then the tab bar, with the design's centre
/// action button between the two pairs of tabs.
///
/// Hand-built rather than a `TabView`, because the centre button is not a tab —
/// it is the app's primary action sitting in the middle of the bar, and the
/// handoff puts it there deliberately.
struct MainTabView: View {
    @State private var tab: Tab = .today
    @State private var showingCreate = false
    @State private var reloadToken = 0

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch tab {
                case .today: TrackerListView(scope: .due).id("due-\(reloadToken)")
                case .body: BodyEmptyView()
                case .face: TrackerListView(scope: .all).id("all-\(reloadToken)")
                case .you: ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            tabBar
        }
        .background(Tokens.bg)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $showingCreate) {
            CreateTrackerView { reloadToken += 1 }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            tabButton(.today)
            tabButton(.body)

            Button {
                showingCreate = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(tab.module.accent.accent, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Track something new")
            .frame(maxWidth: .infinity)

            tabButton(.face)
            tabButton(.you)
        }
        .padding(.top, 10)
        .padding(.horizontal, 6)
        .background(Tokens.bg)
        .overlay(alignment: .top) {
            Rectangle().fill(Tokens.hairline).frame(height: 1)
        }
    }

    private func tabButton(_ item: Tab) -> some View {
        Button {
            tab = item
        } label: {
            VStack(spacing: 4) {
                Image(systemName: item.glyph).font(.system(size: 19, weight: .medium))
                Text(item.label).font(AxisFont.text(10.5, .bold))
            }
            .foregroundStyle(tab == item ? item.module.accent.accent : Tokens.tabInactive)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == item ? [.isSelected] : [])
    }
}
