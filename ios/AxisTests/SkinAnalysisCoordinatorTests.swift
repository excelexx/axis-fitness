import XCTest
import UIKit
@testable import Axis

@MainActor
final class SkinAnalysisCoordinatorTests: XCTestCase {
    func testJobPublishesRealProgressThenOneTerminalRevision() async throws {
        let store = try AccountStore(accountID: "skin-background-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { _, _, progress in
            await progress(SkinAnalysisProgress(
                fraction: 0.42,
                label: "Measuring your skin"
            ))
            return SkinAnalysis.analyse(frames: [])
        }

        XCTAssertTrue(coordinator.start(
            images: [(pose: "front", image: UIImage())],
            in: store
        ))
        await waitUntilFinished(coordinator)

        XCTAssertEqual(
            coordinator.phase,
            .needsRetake(message: "Skin scan needs another try")
        )
        XCTAssertEqual(coordinator.completionRevision, 1)

        // Hiding a terminal banner is presentation-only and must not look like
        // a second completion to screens observing the revision.
        coordinator.dismissStatus()
        XCTAssertEqual(coordinator.phase, .idle)
        XCTAssertEqual(coordinator.completionRevision, 1)
        try await store.deleteAllData()
    }

    func testSecondJobIsRejectedWhileAnalysisIsRunning() async throws {
        let store = try AccountStore(accountID: "skin-single-flight-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { _, _, _ in
            try await Task.sleep(for: .milliseconds(100))
            return SkinAnalysis.analyse(frames: [])
        }
        let image = [(pose: "front", image: UIImage())]

        XCTAssertTrue(coordinator.start(images: image, in: store))
        XCTAssertFalse(coordinator.start(images: image, in: store))
        await waitUntilFinished(coordinator)
        XCTAssertEqual(coordinator.completionRevision, 1)
        try await store.deleteAllData()
    }

    func testAccountCancellationSuppressesLateCompletion() async throws {
        let store = try AccountStore(accountID: "skin-cancel-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { _, _, _ in
            try await Task.sleep(for: .seconds(5))
            return SkinAnalysis.analyse(frames: [])
        }

        XCTAssertTrue(coordinator.start(
            images: [(pose: "front", image: UIImage())],
            in: store
        ))
        coordinator.cancel()
        try? await Task.sleep(for: .milliseconds(20))

        XCTAssertEqual(coordinator.phase, .idle)
        XCTAssertEqual(coordinator.completionRevision, 0)
        XCTAssertNil(coordinator.lastResult)
        try await store.deleteAllData()
    }

    private func waitUntilFinished(
        _ coordinator: SkinAnalysisCoordinator,
        timeoutIterations: Int = 100
    ) async {
        for _ in 0..<timeoutIterations where coordinator.phase.isRunning {
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(coordinator.phase.isRunning, "Background analysis did not finish")
    }
}
