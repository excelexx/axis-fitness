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

    func testCompletionRanksLargestChangesInEitherDirection() {
        var previous = profile(daysBeforeNow: 1, severity: 70)
        previous.severities[SkinSign.dryness.rawValue] = 20
        previous.severities[SkinSign.oiliness.rawValue] = 50
        previous.severities[SkinSign.pores.rawValue] = 40
        var current = profile(daysBeforeNow: 0, severity: 40)
        current.severities[SkinSign.dryness.rawValue] = 70
        current.severities[SkinSign.oiliness.rawValue] = 40
        current.severities[SkinSign.pores.rawValue] = 42
        let summary = SkinScanSummary(current: current, previous: previous)
        XCTAssertEqual(summary.changes.map(\.sign), [.dryness, .redness, .oiliness])
        XCTAssertEqual(summary.changes.map(\.delta), [50, -30, -10])
        XCTAssertEqual(summary.comparableCount, 4)
        XCTAssertFalse(summary.isBaseline)
    }

    func testCompletionDoesNotCompareSuppressedOrMissingReadings() {
        let previous = profile(daysBeforeNow: 1, severity: 70, reportableSigns: [])
        let current = profile(daysBeforeNow: 0, severity: 40)
        let summary = SkinScanSummary(current: current, previous: previous)
        XCTAssertEqual(summary.comparableCount, 0)
        XCTAssertTrue(summary.changes.isEmpty)
        XCTAssertFalse(summary.isBaseline)
        XCTAssertEqual(SkinScanSummary(current: current,
                                      previous: profile(daysBeforeNow: 1, severity: nil)).comparableCount, 0)
    }

    func testCompletionDistinguishesBaselineFromUnchangedScan() {
        let current = profile(daysBeforeNow: 0, severity: 40)
        let baseline = SkinScanSummary(current: current, previous: nil)
        XCTAssertTrue(baseline.isBaseline)
        XCTAssertTrue(baseline.changes.isEmpty)
        let unchanged = SkinScanSummary(current: current,
                                        previous: profile(daysBeforeNow: 1, severity: 40))
        XCTAssertFalse(unchanged.isBaseline)
        XCTAssertEqual(unchanged.comparableCount, 1)
        XCTAssertTrue(unchanged.changes.isEmpty)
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

extension SkinDashboardModelTests {
    func testGroupsCoverEverySignExactlyOnce() {
        let signs = SkinStatGroup.allCases.flatMap(\.signs)
        XCTAssertEqual(signs.count, SkinSign.allCases.count)
        XCTAssertEqual(Set(signs), Set(SkinSign.allCases))
    }

    func testPreviousScanDoesNotSubstituteAnOlderReportableReading() {
        let profiles = [
            profile(daysBeforeNow: 3, severity: 50),
            profile(daysBeforeNow: 1, severity: 40, reportableSigns: []),
            profile(daysBeforeNow: 0, severity: 30)
        ]
        XCTAssertNil(SkinDashboardHistory.previousValue(for: .redness, before: now, in: profiles))
    }

    func testPreviousScanExcludesCurrentAndFutureReadings() {
        let profiles = [
            profile(daysBeforeNow: -1, severity: 99),
            profile(daysBeforeNow: 0, severity: 30),
            profile(daysBeforeNow: 1, severity: 40)
        ]
        XCTAssertEqual(SkinDashboardHistory.previousValue(for: .redness, before: now, in: profiles), 40)
        XCTAssertNil(SkinDashboardHistory.previousValue(for: .redness, before: nil, in: profiles))
    }
}

extension SkinDashboardModelTests {
    private func planFixture() -> SkinRoutine {
        let bha = SkinRoutineStep(ingredient: .salicylicAcid, phase: .treat,
                                  frequency: .twiceWeekly, reason: "For breakouts.")
        let moisturiser = SkinRoutineStep(ingredient: .ceramides, phase: .moisturise,
                                          frequency: .daily, reason: "For dryness.")
        return SkinRoutine(
            morning: [moisturiser], evening: [bha, moisturiser], week: [], ramp: [],
            shopping: [.init(ingredient: .benzoylPeroxide, phase: .targeted, look: "Unused suggestion", why: "")],
            omitted: [.init(ingredient: .adapalene, reason: "Avoid retinoids preference")],
            cautions: [], barrierFirst: false
        )
    }

    func testPlanLinksIncludeOnlyScheduledStepsAndKeepExactPeriodAndIndex() {
        let matches = SkinPlanConnections.steps(for: .breakouts, in: planFixture())
        XCTAssertEqual(matches.map { $0.step.ingredient }, [.salicylicAcid])
        XCTAssertEqual(matches.first?.period, "Evening")
        XCTAssertEqual(matches.first?.index, 1)
        XCTAssertEqual(matches.first?.step.frequency, .twiceWeekly)
        XCTAssertFalse(matches.contains { $0.step.ingredient == .benzoylPeroxide })
        XCTAssertFalse(matches.contains { $0.step.ingredient == .adapalene })
    }

    func testRepeatedMorningAndEveningIngredientHasDistinctPlanDestinations() {
        let matches = SkinPlanConnections.steps(for: .dryness, in: planFixture())
            .filter { $0.step.ingredient == .ceramides }
        XCTAssertEqual(matches.count, 2)
        XCTAssertEqual(Set(matches.map(\.id)).count, 2)
        XCTAssertEqual(matches.map(\.index), [1, 2])
    }

    func testPlanChipsOnlyUseProvidedReportableScores() {
        let step = planFixture().evening[0]
        func score(_ sign: SkinSign) -> SkinSignScore {
            .init(sign: sign, severity: 30, band: .mild, confidence: 0.8, detail: "", drivers: [])
        }
        let chips = SkinPlanConnections.scores(for: step, in: [score(.breakouts), score(.darkCircles)])
        XCTAssertEqual(chips.map(\.sign), [.breakouts])
        XCTAssertFalse(chips.contains { $0.sign == .pores }, "Do not invent a chip for a suppressed reading")
    }

    func testOmissionsStaySeparateAndUnaddressedSignsHaveNoInventedSteps() {
        let routine = planFixture()
        XCTAssertEqual(SkinPlanConnections.omissions(for: .breakouts, in: routine).map(\.ingredient), [.adapalene])
        XCTAssertTrue(SkinPlanConnections.steps(for: .eyeBags, in: routine).isEmpty)
        XCTAssertTrue(SkinPlanConnections.omissions(for: .eyeBags, in: routine).isEmpty)
    }
}
