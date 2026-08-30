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

    func testLegacyTargetWithoutCategoryStillDecodes() throws {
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

    func testCategoryRoundTripsAndProvidesStableUIOptions() throws {
        let target = FaceTarget(
            id: "tgt_category",
            label: "under-eye puffiness",
            goal: .decrease,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            cadenceDays: 7,
            category: .underEye
        )

        let decoded = try JSONDecoder().decode(
            FaceTarget.self,
            from: JSONEncoder().encode(target)
        )

        XCTAssertEqual(decoded, target)
        XCTAssertEqual(decoded.category?.displayName, "Under-eye")
        XCTAssertEqual(
            FaceTrackingCategory.allCases.map(\.displayName),
            ["Acne", "Inflammation", "Redness", "Texture", "Under-eye", "Custom"]
        )
    }

    func testCategoryRawValuesRemainStableForPersistence() {
        XCTAssertEqual(
            FaceTrackingCategory.allCases.map(\.rawValue),
            ["acne", "inflammation", "redness", "texture", "underEye", "custom"]
        )
    }

    func testCreateTargetPersistsOptionalCategory() {
        let target = FaceStore.createTarget(
            label: "  redness  ",
            goal: .decrease,
            cadenceDays: 3,
            category: .redness
        )

        XCTAssertEqual(target.label, "redness")
        XCTAssertEqual(target.category, .redness)
    }
}
