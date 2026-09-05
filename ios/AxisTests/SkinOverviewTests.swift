import XCTest
@testable import Axis

final class SkinOverviewTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000_000)
    private func profile(_ values: [SkinSign: Int], roughness: Double = 0.3) -> SkinProfile {
        var features = Array(repeating: 0.3, count: SkinFeature.count)
        features[SkinFeature.roughnessGlobal.offset] = roughness
        return SkinProfile(code: "ORNT", primary: .normal, confidence: 0.8,
                           severities: Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) }),
                           features: features, measuredAt: now)
    }

    func testKeyAxesHaveStableOrderAndPositiveLabels() {
        XCTAssertEqual(SkinOverviewAxis.allCases.map(\.label), ["Oil balance", "Hydration", "Clarity", "Even tone", "Smoothness"])
    }
    func testScoresInvertConcernsWithoutChangingSavedMeasurements() {
        let sample = profile([.oiliness: 25, .dryness: 10, .dehydration: 35, .breakouts: 60, .redness: 40, .unevenTone: 20])
        XCTAssertEqual(SkinOverviewAxis.allCases.map { $0.value(in: sample) }, [75, 65, 40, 60, 70])
        XCTAssertEqual(sample.severities["breakouts"], 60)
    }
    func testVeryDrySkinCannotEarnPerfectOilBalance() {
        XCTAssertEqual(SkinOverviewAxis.oilBalance.value(in: profile([.oiliness: 0, .dryness: 85])), 15)
    }
    func testMissingOrSuppressedComponentIsNotZeroOrAnInventedAverage() {
        XCTAssertNil(SkinOverviewAxis.oilBalance.value(in: profile([.oiliness: 20])))
        var sample = profile([.redness: 20, .unevenTone: 10])
        sample.reportableSignKeys = ["redness"]
        XCTAssertNil(SkinOverviewAxis.evenTone.value(in: sample))
        sample.reportableSignKeys = []
        XCTAssertNil(SkinOverviewAxis.evenTone.value(in: sample))
    }
    func testRealZeroAndHundredRemainValidEndpoints() {
        XCTAssertEqual(SkinOverviewAxis.clarity.value(in: profile([.breakouts: 0])), 100)
        XCTAssertEqual(SkinOverviewAxis.clarity.value(in: profile([.breakouts: 100])), 0)
        XCTAssertEqual(SkinOverviewAxis.clarity.value(in: profile([.breakouts: 130])), 0)
        XCTAssertEqual(SkinOverviewAxis.clarity.value(in: profile([.breakouts: -5])), 100)
    }
    func testSmoothnessRequiresSupportedAndFiniteTexture() {
        for value in [Double.nan, .infinity, -1] {
            XCTAssertNil(SkinOverviewAxis.smoothness.value(in: profile([.dryness: 20, .dehydration: 30], roughness: value)))
        }
        var sample = profile([.dryness: 20, .dehydration: 30])
        sample.features = []
        XCTAssertNil(SkinOverviewAxis.smoothness.value(in: sample))
    }
    func testHistoryUsesSavedScoresAndExcludesMissingOutOfRangeAndFutureScans() {
        var old = profile([.breakouts: 65]); old.measuredAt = now.addingTimeInterval(-8 * 86_400)
        var boundary = profile([.breakouts: 50]); boundary.measuredAt = now.addingTimeInterval(-7 * 86_400)
        var future = profile([.breakouts: 10]); future.measuredAt = now.addingTimeInterval(1)
        var hidden = profile([.breakouts: 20]); hidden.reportableSignKeys = []
        let points = SkinOverviewAxis.clarity.points(in: [future, hidden, old, boundary, profile([.breakouts: 30])], range: .days, now: now)
        XCTAssertEqual(points.map(\.value), [50, 70])
        XCTAssertEqual(points.map(\.date), [boundary.measuredAt, now])
    }
    func testDuplicateDatesKeepDistinctPoints() {
        let points = SkinOverviewAxis.clarity.points(in: [profile([.breakouts: 20]), profile([.breakouts: 30])], range: .weeks, now: now)
        XCTAssertEqual(points.map(\.value), [80, 70])
        XCTAssertNotEqual(points[0].id, points[1].id)
    }
    func testCombinedConfidenceUsesWeakestSourceAndMissingIsUnavailable() {
        func score(_ sign: SkinSign, _ confidence: Double) -> SkinSignScore {
            SkinSignScore(sign: sign, severity: 20, band: .mild, confidence: confidence, detail: "", drivers: [])
        }
        XCTAssertEqual(SkinOverviewAxis.oilBalance.confidence(in: [score(.oiliness, 0.9), score(.dryness, 0.4)]), 0.4)
        XCTAssertNil(SkinOverviewAxis.oilBalance.confidence(in: [score(.oiliness, 0.9)]))
        XCTAssertNil(SkinOverviewAxis.clarity.confidence(in: [score(.breakouts, .nan)]))
    }
}
