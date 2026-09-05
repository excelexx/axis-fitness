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

    func testTwoScansSaveDistinctReadingsAndCompareTheImmediatelyPreviousScan() async throws {
        let store = try AccountStore(accountID: "skin-repeat-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { images, vault, _ in
            var features = Array(repeating: 0.35, count: SkinFeature.count)
            features[0] = images[0].pose == "first" ? 0.2 : 0.6
            // Distinct whole-second dates survive the vault's ISO-8601
            // encoding and remove a subsecond, wall-clock-dependent failure.
            let capturedAt = Date(timeIntervalSince1970: images[0].pose == "first" ? 1_700_000_000 : 1_700_000_001)
            let profile = SkinProfile(code: "ORNT", primary: .oily, confidence: 0.8,
                                      severities: [:], features: features, measuredAt: capturedAt)
            let result = SkinAnalysis.rebuild(from: profile)
            try await SkinStore.record(XCTUnwrap(result.profile), in: vault)
            return result
        }
        XCTAssertTrue(coordinator.start(images: [("first", UIImage())], in: store))
        await waitUntilFinished(coordinator)
        XCTAssertTrue(coordinator.showsCompletion)
        XCTAssertTrue(coordinator.summary?.isBaseline == true)
        coordinator.dismissStatus()
        XCTAssertTrue(coordinator.start(images: [("second", UIImage())], in: store))
        await waitUntilFinished(coordinator)
        let history = try await SkinStore.history(in: store)
        XCTAssertEqual(history.count, 2)
        XCTAssertEqual(coordinator.completionRevision, 2)
        XCTAssertTrue(coordinator.showsCompletion)
        XCTAssertFalse(try XCTUnwrap(coordinator.summary).isBaseline)
        XCTAssertEqual(coordinator.summary?.measuredAt, history.last?.measuredAt)
        XCTAssertEqual(coordinator.lastResult?.profile?.measuredAt, history.last?.measuredAt)
        try await store.deleteAllData()
    }

    func testSlowGoalsDoNotHoldUpRepeatScanAndRemainInCaptureOrder() async throws {
        let store = try AccountStore(accountID: "skin-slow-goals-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { _, _, _ in
            SkinAnalysis.rebuild(from: SkinProfile(
                code: "ORNT", primary: .oily, confidence: 0.8, severities: [:],
                features: Array(repeating: 0.35, count: SkinFeature.count), measuredAt: Date()))
        }
        var order: [Int] = []
        XCTAssertTrue(coordinator.start(images: [("front", UIImage())], in: store, evaluateGoals: {
            try await Task.sleep(for: .milliseconds(200))
            order.append(1)
            return "First goals"
        }))
        await waitUntilFinished(coordinator)
        XCTAssertTrue(coordinator.start(images: [("front", UIImage())], in: store, evaluateGoals: {
            order.append(2)
            return "Second goals"
        }))
        await waitUntilFinished(coordinator)
        XCTAssertEqual(coordinator.completionRevision, 2)
        for _ in 0..<100 where coordinator.goalRevision < 2 {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(order, [1, 2])
        XCTAssertEqual(coordinator.goalMessage, "Second goals")
        XCTAssertEqual(coordinator.completionRevision, 2)
        try await store.deleteAllData()
    }

    func testProgressMovesBetweenCheckpointsWithoutRewinding() async throws {
        let store = try AccountStore(accountID: "skin-progress-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator(maximumDuration: 2) { _, _, progress in
            await progress(.init(fraction: 0.9, label: "Saving"))
            try await Task.sleep(for: .milliseconds(200))
            await progress(.init(fraction: 0.1, label: "Late checkpoint"))
            try await Task.sleep(for: .milliseconds(500))
            return SkinAnalysis.analyse(frames: [])
        }
        XCTAssertTrue(coordinator.start(images: [("front", UIImage())], in: store))
        try await Task.sleep(for: .milliseconds(160))
        let first = coordinator.displayedFraction
        try await Task.sleep(for: .milliseconds(200))
        let second = coordinator.displayedFraction
        try await Task.sleep(for: .milliseconds(200))
        let third = coordinator.displayedFraction
        XCTAssertGreaterThan(first, 0)
        XCTAssertGreaterThan(second, first)
        XCTAssertGreaterThan(third, second)
        XCTAssertEqual(second - first, third - second, accuracy: 0.06)
        await waitUntilFinished(coordinator)
        try await store.deleteAllData()
    }

    func testTimeoutClearsRunningStateAndSuppressesLateResult() async throws {
        let store = try AccountStore(accountID: "skin-timeout-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator(maximumDuration: 0.15) { _, _, progress in
            // Deliberately ignore cancellation like a slow external callback.
            try? await Task.sleep(for: .seconds(5))
            await progress(.init(fraction: 0.8, label: "Late result"))
            return SkinAnalysis.analyse(frames: [])
        }
        XCTAssertTrue(coordinator.start(images: [("front", UIImage())], in: store))
        await waitUntilFinished(coordinator)
        try await Task.sleep(for: .milliseconds(30))
        guard case .failed = coordinator.phase else { return XCTFail("Expected a retryable timeout") }
        XCTAssertNil(coordinator.lastResult)
        XCTAssertEqual(coordinator.completionRevision, 1)
        XCTAssertTrue(coordinator.start(images: [("front", UIImage())], in: store))
        coordinator.cancel()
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
