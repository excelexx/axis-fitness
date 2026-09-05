import XCTest
import SwiftUI
import UIKit
@testable import Axis

@MainActor
final class DashboardOverviewPresentationTests: XCTestCase {
    func testGoalRouteSelectsProgressAndPushesDetail() async throws {
        let service = AuthStubService()
        let user = AuthenticatedUser.stub()
        service.restorableUser = user
        let model = AppModel(authentication: service)
        await model.boot()
        let vault = try XCTUnwrap(model.store)
        let target = FaceStore.createTarget(label: "Track acne", goal: .decrease, category: .acne)
        try await FaceStore.saveTarget(target, in: vault)
        let library = SkinDashboardStore()
        await library.reload(in: vault)
        let routing = NavigationProbe()
        let host = UIHostingController(rootView: NavigationHarness(routing: routing)
            .environmentObject(model).environmentObject(library))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let oldWindow = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true; window.rootViewController = nil; window.windowScene = nil
            oldWindow?.makeKeyAndVisible()
        }
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(routing.state.tab, .today)
        routing.state.openGoal(target.id)
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(routing.state.tab, .progress)
        XCTAssertEqual(routing.state.progressPath, [SkinGoalRoute(targetID: target.id)])
        let controller = try XCTUnwrap(findNavigation(host))
        XCTAssertEqual(controller.viewControllers.count, 2)
        XCTAssertEqual(controller.navigationBar.topItem?.title, "Goal progress")
        routing.state.progressPath = []
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(controller.viewControllers.count, 1)
        try await vault.deleteAllData()
    }

    func testOverviewLayoutsAndSavedScoreConsistency() async throws {
        let service = AuthStubService()
        service.restorableUser = .stub()
        let model = AppModel(authentication: service)
        await model.boot()
        let vault = try XCTUnwrap(model.store)
        let now = Date()
        let target = FaceTarget(id: "overview-goal", label: "Reduce acne around my jawline", goal: .decrease,
                                createdAt: now.addingTimeInterval(-22 * 86_400), cadenceDays: 7, category: .acne)
        try await FaceStore.saveTarget(target, in: vault)
        for (index, daysAgo) in [21, 14, 7, 0].enumerated() {
            var features = Array(repeating: 0.3, count: SkinFeature.count)
            features[SkinFeature.roughnessGlobal.offset] = 0.25
            let profile = SkinProfile(code: "ORNT", primary: .normal, confidence: 0.8,
                severities: ["oiliness": 25, "dryness": 12, "dehydration": 32, "breakouts": 60 - index * 10,
                             "redness": 20, "unevenTone": 15, "pores": 24], features: features,
                measuredAt: now.addingTimeInterval(-Double(daysAgo) * 86_400))
            try await SkinStore.record(profile, in: vault)
        }
        let library = SkinDashboardStore()
        await library.reload(in: vault)
        XCTAssertEqual(library.savedScores.first { $0.sign == .breakouts }?.severity, 30)
        let profile = try XCTUnwrap(library.profile)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousWindow = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        defer {
            window.isHidden = true
            window.rootViewController = nil
            window.windowScene = nil
            previousWindow?.makeKeyAndVisible()
        }
        let layouts: [(String, AnyView, CGFloat, CGFloat, ColorScheme, DynamicTypeSize)] = [
            ("overview-today-light", AnyView(SkinDashboardView(section: .today, onRoutine: { _ in })), 393, 852, .light, .large),
            ("overview-progress-light", AnyView(SkinDashboardView(section: .progress, onRoutine: { _ in })), 393, 852, .light, .large),
            ("overview-progress-dark", AnyView(SkinDashboardView(section: .progress, onRoutine: { _ in })), 393, 852, .dark, .large),
            ("overview-small-phone", AnyView(SkinDashboardView(section: .progress, onRoutine: { _ in })), 320, 700, .light, .large),
            ("overview-large-text", AnyView(SkinDashboardView(section: .progress, onRoutine: { _ in })), 320, 700, .dark, .accessibility3),
            ("overview-all-readings", AnyView(NavigationStack { SkinAllReadingsView(onRoutine: { _ in }) }), 320, 700, .light, .large),
            ("overview-all-readings-dark", AnyView(NavigationStack { SkinAllReadingsView(onRoutine: { _ in }) }), 393, 852, .dark, .large),
            ("overview-reading-detail", AnyView(NavigationStack {
                SkinOverviewDetailView(axis: .clarity, profile: profile, scores: library.savedScores,
                    history: library.history, routine: library.reading?.routine, onRoutine: { _ in })
            }), 393, 852, .light, .large),
            ("overview-goal-detail", AnyView(NavigationStack {
                SkinGoalDetailView(targetID: target.id, onRoutine: { _ in }, onScan: {})
            }), 393, 852, .light, .large),
            ("overview-add-goal", AnyView(CreateFaceGoalView { _ in }), 393, 852, .dark, .large),
        ]
        for (name, content, width, height, scheme, size) in layouts {
            let host = UIHostingController(rootView: content.environmentObject(model).environmentObject(library)
                .environment(\.colorScheme, scheme).environment(\.dynamicTypeSize, size))
            window.frame = CGRect(x: 0, y: 0, width: width, height: height)
            window.rootViewController = host
            window.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
            window.makeKeyAndVisible()
            host.view.frame = window.bounds
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(250))
            let format = UIGraphicsImageRendererFormat(); format.scale = 2
            let image = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
                host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
            }
            let attachment = XCTAttachment(image: image); attachment.name = name; attachment.lifetime = .keepAlways
            add(attachment)
            try image.pngData()?.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(name + ".png"))
            for scroll in descendants(host.view).compactMap({ $0 as? UIScrollView }) {
                XCTAssertLessThanOrEqual(scroll.contentSize.width, scroll.bounds.width + 1, "\(name) must not overflow horizontally")
            }
        }
        try await vault.deleteAllData()
    }

    private func descendants(_ view: UIView) -> [UIView] {
        [view] + view.subviews.flatMap(descendants)
    }

    private func findNavigation(_ controller: UIViewController) -> UINavigationController? {
        (controller as? UINavigationController) ?? controller.children.lazy.compactMap { self.findNavigation($0) }.first
    }
}

@MainActor private final class NavigationProbe: ObservableObject {
    @Published var state = SkinDashboardNavigation()
}

private struct NavigationHarness: View {
    @ObservedObject var routing: NavigationProbe
    var body: some View {
        SkinDashboardView(section: .progress, onRoutine: { _ in },
                          goalPath: $routing.state.progressPath)
    }
}
