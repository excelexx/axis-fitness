import XCTest
@testable import Axis

final class FaceTargetCompatibilityTests: XCTestCase {
    private struct LegacyFaceTarget: Codable {
        var id: String
        var label: String
        var goal: TargetGoal
        var createdAt: Date
        var cadenceDays: Int?
    }

    func testTargetWrittenBeforeCategoriesStillDecodes() throws {
        let legacy = LegacyFaceTarget(
            id: "tgt_legacy",
            label: "Jawline changes",
            goal: .decrease,
            createdAt: Date(timeIntervalSinceReferenceDate: 12_345),
            cadenceDays: 3
        )

        let data = try JSONEncoder().encode(legacy)
        let decoded = try JSONDecoder().decode(FaceTarget.self, from: data)

        XCTAssertEqual(decoded.id, legacy.id)
        XCTAssertEqual(decoded.label, legacy.label)
        XCTAssertEqual(decoded.goal, legacy.goal)
        XCTAssertEqual(decoded.createdAt, legacy.createdAt)
        XCTAssertEqual(decoded.cadenceDays, legacy.cadenceDays)
        XCTAssertNil(decoded.category)
    }

    func testSelectedCategoryRoundTrips() throws {
        let target = FaceTarget(
            id: "tgt_category",
            label: "Under-eye puffiness",
            goal: .decrease,
            createdAt: Date(timeIntervalSinceReferenceDate: 54_321),
            cadenceDays: 7,
            category: .underEye
        )

        let data = try JSONEncoder().encode(target)
        let decoded = try JSONDecoder().decode(FaceTarget.self, from: data)

        XCTAssertEqual(decoded, target)
        XCTAssertEqual(decoded.category?.displayName, "Under-eye")
    }

    func testCategoryRawValuesRemainStableForPersistence() {
        XCTAssertEqual(
            FaceTrackingCategory.allCases.map(\.rawValue),
            ["acne", "inflammation", "redness", "texture", "underEye", "custom"]
        )
    }
}
