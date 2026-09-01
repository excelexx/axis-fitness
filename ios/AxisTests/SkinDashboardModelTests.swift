import XCTest

@testable import Axis

final class SkinDashboardModelTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000_000)

    private func profile(
        daysBeforeNow: Int,
        severity: Int?,
        reportableSigns: Set<SkinSign>? = nil
    ) -> SkinProfile {
        var severities: [String: Int] = [:]
        if let severity { severities[SkinSign.redness.rawValue] = severity }
        let reportableSignKeys = reportableSigns.map { allowed in
            SkinSign.allCases.filter { allowed.contains($0) }.map(\.rawValue)
        }
        return SkinProfile(
            code: "OSNT",
            primary: .oily,
            confidence: 0.82,
            severities: severities,
            features: Array(repeating: 0.5, count: SkinFeature.count),
            measuredAt: now.addingTimeInterval(-Double(daysBeforeNow) * 86_400),
            reportableSignKeys: reportableSignKeys
        )
    }

    func testStatsIsTheFirstAndDefaultDashboardPanel() {
        XCTAssertEqual(FaceDashboardPanel.allCases.first, .stats)
    }

    func testRingFractionClampsStoredValuesToDisplayRange() {
        XCTAssertEqual(SkinDashboardHistory.ringFraction(-4), 0)
        XCTAssertEqual(SkinDashboardHistory.ringFraction(42), 0.42, accuracy: 0.0001)
        XCTAssertEqual(SkinDashboardHistory.ringFraction(140), 1)
    }

    func testDaysRangeUsesCurrentDateAndIncludesBoundary() {
        let profiles = [
            profile(daysBeforeNow: 0, severity: 30),
            profile(daysBeforeNow: 8, severity: 10),
            profile(daysBeforeNow: 7, severity: 20),
            profile(daysBeforeNow: -1, severity: 90),
        ]

        let points = SkinDashboardHistory.points(
            for: .redness,
            in: profiles,
            range: .days,
            now: now
        )

        XCTAssertEqual(points.map(\.value), [20, 30])
        XCTAssertEqual(points.map(\.date), points.map(\.date).sorted())
    }

    func testHistoryDoesNotInventAMissingMetric() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [
                profile(daysBeforeNow: 3, severity: nil),
                profile(daysBeforeNow: 0, severity: 51),
            ],
            range: .weeks,
            now: now
        )

        XCTAssertEqual(points, [SkinTrendPoint(date: now, value: 51)])
    }

    func testStoredSeverityIsClampedWithoutChangingItsDate() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [profile(daysBeforeNow: 0, severity: 121)],
            range: .months,
            now: now
        )

        XCTAssertEqual(points, [SkinTrendPoint(date: now, value: 100)])
    }

    func testStaleHistoryDoesNotAppearInDays() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [profile(daysBeforeNow: 30, severity: 45)],
            range: .days,
            now: now
        )

        XCTAssertTrue(points.isEmpty)
    }

    func testWeeksRangeIncludesTwelveWeekBoundaryOnly() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [
                profile(daysBeforeNow: 85, severity: 10),
                profile(daysBeforeNow: 84, severity: 20),
                profile(daysBeforeNow: 0, severity: 30),
            ],
            range: .weeks,
            now: now
        )

        XCTAssertEqual(points.map(\.value), [20, 30])
    }

    func testMonthsRangeIncludesTwelveThirtyOneDayBoundaryOnly() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [
                profile(daysBeforeNow: 373, severity: 10),
                profile(daysBeforeNow: 372, severity: 20),
                profile(daysBeforeNow: 0, severity: 30),
            ],
            range: .months,
            now: now
        )

        XCTAssertEqual(points.map(\.value), [20, 30])
    }

    func testDuplicateDatesHaveDistinctStableIdentities() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [
                profile(daysBeforeNow: 0, severity: 20),
                profile(daysBeforeNow: 0, severity: 30),
            ],
            range: .days,
            now: now
        )

        XCTAssertEqual(points.map(\.value), [20, 30])
        XCTAssertEqual(Set(points.map(\.id)).count, 2)
        XCTAssertEqual(points.map(\.id), SkinDashboardHistory.points(
            for: .redness,
            in: [
                profile(daysBeforeNow: 0, severity: 20),
                profile(daysBeforeNow: 0, severity: 30),
            ],
            range: .days,
            now: now
        ).map(\.id))
    }

    func testHistoryExcludesSuppressedSignButKeepsLegacyProfile() {
        let points = SkinDashboardHistory.points(
            for: .redness,
            in: [
                profile(daysBeforeNow: 1, severity: 20),
                profile(daysBeforeNow: 0, severity: 30, reportableSigns: [.oiliness]),
            ],
            range: .days,
            now: now
        )

        XCTAssertEqual(points.map(\.value), [20])
    }

    func testLegacyProfileWithoutReportabilityMetadataKeepsPreviousBehavior() throws {
        let legacy = profile(daysBeforeNow: 0, severity: 51)
        let encoded = try JSONEncoder().encode(legacy)
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("reportableSignKeys"))

        let decoded = try JSONDecoder().decode(SkinProfile.self, from: encoded)
        XCTAssertNil(decoded.reportableSignKeys)
        XCTAssertTrue(decoded.wasReportable(.redness))

        let rebuilt = SkinAnalysis.rebuild(from: decoded)
        XCTAssertEqual(rebuilt.reportableSigns.map(\.sign), rebuilt.signs.map(\.sign))
    }

    func testReportabilityMetadataSurvivesCodingRoundTrip() throws {
        let original = profile(
            daysBeforeNow: 0,
            severity: 51,
            reportableSigns: [.redness, .oiliness]
        )
        let decoded = try JSONDecoder().decode(
            SkinProfile.self,
            from: JSONEncoder().encode(original)
        )

        XCTAssertEqual(decoded.persistedReportableSigns, [.oiliness, .redness])
        XCTAssertTrue(decoded.wasReportable(.redness))
        XCTAssertFalse(decoded.wasReportable(.pores))
    }

    func testQualitySuppressionSurvivesProfilePersistenceAndRebuild() {
        var live = SkinAnalysis.rebuild(
            from: profile(daysBeforeNow: 0, severity: 51)
        )
        live.quality = [QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .highlightClipped,
                severity: .disqualifying,
                value: 0.2,
                threshold: 0.1,
                metric: "clippedFraction"
            )],
            statistics: [:],
            workingEdge: SkinRaster.workingEdge,
            assessedAt: now
        )]

        XCTAssertTrue(live.signs.contains { $0.sign == .redness })
        XCTAssertFalse(live.reportableSigns.contains { $0.sign == .redness })

        guard let persisted = live.profile else {
            XCTFail("A rebuilt measured result should remain persistable")
            return
        }
        XCTAssertFalse(persisted.wasReportable(.redness))

        let restored = SkinAnalysis.rebuild(from: persisted)
        XCTAssertTrue(restored.signs.contains { $0.sign == .redness })
        XCTAssertFalse(restored.reportableSigns.contains { $0.sign == .redness })
    }
}
