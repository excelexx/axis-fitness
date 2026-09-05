import XCTest
import SwiftUI
import UIKit
@testable import Axis

@MainActor
final class SkincarePresentationTests: XCTestCase {
    func testScanIsAModalActionAndKeepsThePreviousTab() async throws {
        let service = AuthStubService()
        let user = AuthenticatedUser.stub()
        service.restorableUser = user
        let model = AppModel(authentication: service)
        await model.boot()
        let vault = try XCTUnwrap(model.store)
        let host = UIHostingController(rootView: MainTabView(user: user).environmentObject(model))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousWindow = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
            window.rootViewController = nil
            window.windowScene = nil
            previousWindow?.makeKeyAndVisible()
        }
        try await Task.sleep(for: .milliseconds(500))
        let tabs = try XCTUnwrap(findTabs(host))
        XCTAssertEqual(tabs.tabBar.items?.map(\.title), ["Today", "Scan", "Progress", "Routine"])
        select(2, in: tabs)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(tabs.selectedIndex, 2)
        select(1, in: tabs)
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertNotNil(presented(host), "Scan should open the camera as a modal")
        XCTAssertEqual(tabs.selectedIndex, 2, "The camera must leave Progress selected underneath")
        let modal = try XCTUnwrap(presented(host))
        await withCheckedContinuation { continuation in
            modal.dismiss(animated: false) { continuation.resume() }
        }
        if let presentation = modal.presentationController {
            presentation.delegate?.presentationControllerDidDismiss?(presentation)
        }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(tabs.selectedIndex, 2)
        try await vault.deleteAllData()
    }

    func testSkincarePhoneLayouts() async throws {
        let user = AuthenticatedUser.stub()
        let service = AuthStubService()
        service.restorableUser = user
        let model = AppModel(authentication: service)
        await model.boot()
        let vault = try XCTUnwrap(model.store)
        let profile = SkinProfile(code: "ORNT", primary: .normal, confidence: 0.8,
                                  severities: ["redness": 30], features: Array(repeating: 0.35, count: SkinFeature.count),
                                  measuredAt: Date())
        try await SkinStore.record(profile, in: vault)
        let library = SkinDashboardStore()
        await library.reload(in: vault)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousWindow = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        defer {
            window.isHidden = true
            window.rootViewController = nil
            window.windowScene = nil
            previousWindow?.makeKeyAndVisible()
        }
        for (name, section, width, height, typeSize) in [
            ("skincare-today", AxisTab.today, 393.0, 852.0, DynamicTypeSize.large),
            ("skincare-progress", AxisTab.progress, 393.0, 852.0, DynamicTypeSize.large),
            ("skincare-routine", AxisTab.routine, 393.0, 852.0, DynamicTypeSize.large),
            ("skincare-large-text", AxisTab.today, 320.0, 700.0, DynamicTypeSize.accessibility3)
        ] {
            let content = SkinDashboardView(section: section, onRoutine: { _ in })
                .environmentObject(model).environmentObject(library)
                .environment(\.dynamicTypeSize, typeSize)
                .environment(\.colorScheme, .light)
            let host = UIHostingController(rootView: content)
            window.frame = CGRect(x: 0, y: 0, width: width, height: height)
            window.rootViewController = host
            window.overrideUserInterfaceStyle = .light
            window.makeKeyAndVisible()
            host.view.frame = window.bounds
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(200))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            let image = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
                host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
            }
            XCTAssertEqual(image.size.width, width, accuracy: 0.5)
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
            try image.pngData()?.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(name + ".png"))
        }
        try await vault.deleteAllData()
    }

    private func select(_ index: Int, in tabs: UITabBarController) {
        guard let controller = tabs.viewControllers?[index] else { return XCTFail("Missing tab") }
        let allowed = tabs.delegate?.tabBarController?(tabs, shouldSelect: controller) ?? true
        guard allowed else { return }
        tabs.selectedIndex = index
        tabs.delegate?.tabBarController?(tabs, didSelect: controller)
    }

    private func findTabs(_ controller: UIViewController) -> UITabBarController? {
        if let tabs = controller as? UITabBarController { return tabs }
        return controller.children.lazy.compactMap { self.findTabs($0) }.first
    }

    private func presented(_ controller: UIViewController) -> UIViewController? {
        if let modal = controller.presentedViewController { return modal }
        return controller.children.lazy.compactMap { self.presented($0) }.first
    }
}
