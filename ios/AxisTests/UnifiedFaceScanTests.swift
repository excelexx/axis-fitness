import XCTest
import UIKit
@testable import Axis

@MainActor
final class UnifiedFaceScanTests: XCTestCase {
    func testNormalScanSavesEveryGoalAndPreservesReferencesWithoutAConfiguredJudge() async throws {
        let accountID = "unified-scan-\(UUID().uuidString)"
        let store = try AccountStore(accountID: accountID)
        let goals = [
            FaceStore.createTarget(label: "Acne", goal: .decrease, category: .acne),
            FaceStore.createTarget(label: "Redness", goal: .decrease, category: .redness)
        ]
        for goal in goals { try await FaceStore.saveTarget(goal, in: store) }
        let image = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100)).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        let provenance = CaptureProvenance.current(source: .photoLibrary, cameraPosition: nil)
        _ = try await FaceStore.recordScanGoals(image: image, provenance: provenance,
                                               accountID: accountID, in: store)
        for goal in goals {
            let records = try await FaceStore.listCheckIns(targetId: goal.id, in: store)
            XCTAssertEqual(records.count, 1)
            XCTAssertEqual(records.first?.seq, 0)
            XCTAssertNil(records.first?.referenceId)
            XCTAssertEqual(records.first?.provenance?.source, .photoLibrary)
        }
        _ = try await FaceStore.recordScanGoals(image: image, provenance: provenance,
                                               accountID: accountID, in: store)
        for goal in goals {
            let records = try await FaceStore.listCheckIns(targetId: goal.id, in: store)
            XCTAssertEqual(records.count, 2)
            XCTAssertEqual(records.last?.referenceId, records.first?.id)
            XCTAssertEqual(records.last?.seq, 1)
            XCTAssertNil(records.last?.verdict)
            XCTAssertNotNil(records.last?.error)
        }
        try await store.deleteAllData()
    }

    func testSuccessfulAnalysisPublishesCompletionBeforeGoalEvaluation() async throws {
        let store = try AccountStore(accountID: "unified-completion-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { _, _, _ in
            let empty = SkinAnalysis.analyse(frames: [])
            return SkinAnalysisResult(
                measured: true, blocked: false, reliability: [], frames: [],
                vector: empty.vector, prediction: [:], skinType: nil, signs: [],
                priorities: [], routine: nil, referrals: [], regions: [:], regionsUsed: [],
                headline: "Ready", summary: "Ready", confidence: 1
            )
        }
        var evaluated = false
        XCTAssertTrue(coordinator.start(images: [(pose: "front", image: UIImage())], in: store,
                                        evaluateGoals: {
            XCTAssertFalse(coordinator.phase.isRunning)
            XCTAssertEqual(coordinator.completionRevision, 1)
            XCTAssertTrue(coordinator.showsCompletion)
            evaluated = true
            return "Two goals updated"
        }))
        for _ in 0..<100 where coordinator.goalRevision == 0 {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(evaluated)
        XCTAssertEqual(coordinator.completionRevision, 1)
        XCTAssertEqual(coordinator.phase, .completed(message: "Your skin reading is ready"))
        XCTAssertEqual(coordinator.goalMessage, "Two goals updated")
        try await store.deleteAllData()
    }

    func testRefusedScanDoesNotEvaluateGoals() async throws {
        let store = try AccountStore(accountID: "unified-refused-\(UUID().uuidString)")
        let coordinator = SkinAnalysisCoordinator { _, _, _ in
            SkinAnalysis.analyse(frames: [])
        }
        var evaluated = false
        XCTAssertTrue(coordinator.start(images: [(pose: "front", image: UIImage())], in: store,
                                        evaluateGoals: { evaluated = true; return "Goals updated" }))
        for _ in 0..<100 where coordinator.phase.isRunning {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(coordinator.phase.isRunning)
        XCTAssertFalse(evaluated)
        try await store.deleteAllData()
    }
}
