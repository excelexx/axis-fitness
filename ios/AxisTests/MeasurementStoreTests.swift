import Foundation
import XCTest

@testable import Axis

/// The record layer.
///
/// Everything upstream produces values that vanish without this: `PlanRunner`
/// builds `Observation`s and returns them, `EnrolmentNoiseFloor` computes a
/// noise floor and hands it back, `ChangepointDetector` needs a control series
/// nobody was keeping. A measurement that is not stored is not a measurement,
/// it is a screen.
///
/// The rule that carries the weight is that a series may only be built from one
/// segment. `brownfield/STATE.md` records how a rule like that becomes
/// invisible — "written as a helper, tested, and never wired in… it passes
/// review, it passes CI, and it reads as enforced" — so it is applied inside
/// the accessor rather than offered beside it, and these drive it there.
final class MeasurementStoreTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    private var jawline: Measurand {
        Measurand(property: .contour, target: TargetIdentity(anatomy: .jawline),
                  unit: .ratio, stationarity: .globalShape)
    }

    private struct Noise {
        private var state: UInt32
        init(seed: UInt32) { state = seed }
        mutating func gaussian() -> Double {
            func step(_ value: inout UInt32) -> Double {
                value &+= 0x6D2B79F5
                var z = value
                z = (z ^ (z >> 15)) &* (z | 1)
                z ^= z &+ (z ^ (z >> 7)) &* (z | 61)
                return Double((z ^ (z >> 14)) & 0xFFFFFF) / Double(0x1000000)
            }
            let u1 = max(step(&state), 1e-9)
            let u2 = step(&state)
            return (-2 * log(u1)).squareRoot() * cos(2 * Double.pi * u2)
        }
    }

    private func provenance(os: String = "26.1.2", day: Double = 0)
        -> MeasurementProvenance {
        MeasurementProvenance(
            deviceModel: "iPhone17,2", osVersion: os, appVersion: "1.4.0",
            weightsHash: "abc",
            capturedAt: epoch.addingTimeInterval(day * 86_400), localHour: 10)
    }

    private func observation(
        _ id: String, _ value: Double, day: Double,
        quality: QualityReport? = nil
    ) throws -> Observation {
        try XCTUnwrap(Observation(
            id: id, measurand: jawline,
            quantity: Quantity(value, .ratio, uncertainty: .standard(0.01)),
            provenance: provenance(day: day),
            quality: quality))
    }

    private var usable: QualityReport {
        QualityReport(findings: [], statistics: [:], workingEdge: 448, assessedAt: epoch)
    }

    private var unusable: QualityReport {
        QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .noFace, severity: .disqualifying,
                value: 0, threshold: 1, metric: "synthetic")],
            statistics: [:], workingEdge: 448, assessedAt: epoch)
    }

    // MARK: - Writing

    func testAnObservationIsRecordedOnce() throws {
        var store = MeasurementStore.Record()
        let first = try observation("a", 1.50, day: 0)
        XCTAssertEqual(MeasurementStore.record([first], into: &store), 1)
        XCTAssertEqual(MeasurementStore.record([first], into: &store), 0)
        XCTAssertEqual(store.observations.count, 1)
    }

    /// A reading from a disqualified frame is not a measurement. Keeping it
    /// "for completeness" means every later query has to remember to filter it,
    /// and one eventually will not.
    func testAReadingFromAnUnusableFrameIsNotStored() throws {
        var store = MeasurementStore.Record()
        let bad = try observation("bad", 9.99, day: 0, quality: unusable)
        XCTAssertEqual(MeasurementStore.record([bad], into: &store), 0)
        XCTAssertTrue(store.observations.isEmpty)

        let good = try observation("good", 1.5, day: 1, quality: usable)
        XCTAssertEqual(MeasurementStore.record([good], into: &store), 1)
    }

    func testObservationsAreKeptInTimeOrder() throws {
        var store = MeasurementStore.Record()
        for (id, value, day) in [("c", 1.51, 20.0), ("a", 1.50, 0.0), ("b", 1.52, 10.0)] {
            let point = try observation(id, value, day: day)
            _ = MeasurementStore.record([point], into: &store)
        }
        XCTAssertEqual(store.observations.map(\.id), ["a", "b", "c"])
    }

    // MARK: - Segmentation

    private func storeWithBreak() throws -> MeasurementStore.Record {
        var store = MeasurementStore.Record()
        var noise = Noise(seed: 5)
        for index in 0..<12 {
            MeasurementStore.record(
                control: MeasurementStore.ControlReading(
                    at: epoch.addingTimeInterval(Double(index) * 86_400),
                    region: .sclera, value: 0.50 + noise.gaussian() * 0.004,
                    unit: .ratio, provenance: provenance()),
                into: &store)
        }
        for index in 12..<24 {
            MeasurementStore.record(
                control: MeasurementStore.ControlReading(
                    at: epoch.addingTimeInterval(Double(index) * 86_400),
                    region: .sclera, value: 0.62 + noise.gaussian() * 0.004,
                    unit: .ratio, provenance: provenance(os: "26.2.0")),
                into: &store)
        }
        for index in 0..<6 {
            let point = try observation("before\(index)", 1.50, day: Double(index))
            _ = MeasurementStore.record([point], into: &store)
        }
        for index in 0..<6 {
            let point = try observation("after\(index)", 1.80, day: Double(18 + index))
            _ = MeasurementStore.record([point], into: &store)
        }
        return store
    }

    func testTheStoreFindsTheInstrumentChange() throws {
        let store = try storeWithBreak()
        XCTAssertNotNil(MeasurementStore.mostRecentBreak(in: store))
    }

    /// Comparing across an instrument change reports an OS update as a change
    /// in the person.
    func testASeriesIsCutAtTheInstrumentChange() throws {
        let store = try storeWithBreak()
        let series = try XCTUnwrap(MeasurementStore.series(for: jawline, in: store))
        XCTAssertLessThan(series.observations.count, store.observations.count)
        XCTAssertTrue(series.observations.allSatisfy { $0.id.hasPrefix("after") })
    }

    /// Reachable, but under a name a caller cannot pick up by accident.
    func testTheUnsegmentedHistoryIsStillAvailable() throws {
        let store = try storeWithBreak()
        XCTAssertEqual(
            MeasurementStore.unsegmentedHistory(for: jawline, in: store).count,
            store.observations.count)
    }

    /// An empty series is worse than an unsegmented one, so the accessor falls
    /// back rather than returning nothing.
    func testASeriesWithNothingAfterTheBreakFallsBack() throws {
        var store = try storeWithBreak()
        store.observations.removeAll { $0.id.hasPrefix("after") }
        XCTAssertNotNil(MeasurementStore.series(for: jawline, in: store))
    }

    func testASeriesWithNoObservationsIsNil() {
        XCTAssertNil(MeasurementStore.series(
            for: jawline, in: MeasurementStore.Record()))
    }

    // MARK: - Noise

    /// A harvested figure comes from captures weeks apart; an enrolment figure
    /// is ninety seconds wide and is a lower bound. Letting the weaker replace
    /// the stronger because it arrived later would be a silent downgrade.
    func testEnrolmentDoesNotOverwriteAHarvestedEstimate() {
        var store = MeasurementStore.Record()
        let key = PlanRunner.noiseKey(for: jawline)
        store.noise[key] = PersonalNoise.Estimate(
            measurand: key, scope: .betweenDay, sem: 0.05,
            smallestDetectableChange: 0.14, pairCount: 20,
            semLowerBound: 0.04, semUpperBound: 0.07)

        XCTAssertEqual(
            MeasurementStore.seed(
                enrolment: [PersonalNoise.Estimate(
                    measurand: key, scope: .withinSession, sem: 0.01,
                    smallestDetectableChange: 0.03, pairCount: 3,
                    semLowerBound: 0.005, semUpperBound: 0.03)],
                into: &store),
            0)
        XCTAssertEqual(store.noise[key]?.scope, .betweenDay)
    }

    func testEnrolmentDoesSeedAnEmptySlot() {
        var store = MeasurementStore.Record()
        XCTAssertEqual(
            MeasurementStore.seed(
                enrolment: [PersonalNoise.Estimate(
                    measurand: "fresh", scope: .withinSession, sem: 0.01,
                    smallestDetectableChange: 0.03, pairCount: 3,
                    semLowerBound: 0.005, semUpperBound: 0.03)],
                into: &store),
            1)
    }

    func testNoiseIsLookedUpByTheSchemaKey() {
        var store = MeasurementStore.Record()
        let key = PlanRunner.noiseKey(for: jawline)
        store.noise[key] = PersonalNoise.Estimate(
            measurand: key, scope: .betweenDay, sem: 0.05,
            smallestDetectableChange: 0.14, pairCount: 20,
            semLowerBound: 0.04, semUpperBound: 0.07)
        XCTAssertNotNil(MeasurementStore.noise(for: jawline, in: store))
    }

    /// Recomputing on write rather than on read means an estimate read from
    /// storage is the same one every screen sees.
    func testRecordingAPairRefreshesTheEstimate() {
        var store = MeasurementStore.Record()
        var noise = Noise(seed: 11)
        for index in 0..<30 {
            let truth = 50 + noise.gaussian() * 10
            let at = epoch.addingTimeInterval(Double(index) * 86_400)
            MeasurementStore.record(
                pair: PersonalNoise.Pair(
                    firstAt: at, secondAt: at.addingTimeInterval(60),
                    first: ["redness": truth + noise.gaussian() * 3],
                    second: ["redness": truth + noise.gaussian() * 3],
                    bothCapturesClean: true),
                into: &store)
        }
        XCTAssertNotNil(store.noise["redness"])
        XCTAssertEqual(store.pairs.count, 30)
    }

    // MARK: - Queries

    // MARK: - The two noise key spaces

    /// `record.noise` and the harvest estimates are keyed differently, and a
    /// lookup across them fails silently.
    ///
    /// `PlanRunner.noiseKey` builds `property.anatomy.laterality`.
    /// `PersonalNoise.Estimate.measurand` from a harvested pair is a skin-sign
    /// rawValue — one token, no dots. Looking an observation's noise up in the
    /// harvest estimates therefore returns nil for every measurand, and nil is
    /// indistinguishable on screen from "no noise floor established yet", which
    /// is the ordinary and expected state. So the wrong lookup looks exactly
    /// like the right one.
    ///
    /// This is the same shape as the judge-id prefix trap in CLAUDE.md, and it
    /// was written into MeasurementTrustContainer before this test existed.
    func testTheHarvestAndRecordNoiseKeySpacesDoNotOverlap() {
        let key = PlanRunner.noiseKey(for: jawline)
        XCTAssertEqual(
            key.split(separator: ".").count, 3,
            "noiseKey is property.anatomy.laterality; a change here silently "
                + "orphans every stored noise estimate")

        // Every sign the harvest can key an estimate by.
        for sign in SkinSign.allCases {
            XCTAssertFalse(
                sign.rawValue.contains("."),
                "a dotted sign rawValue would make the two key spaces "
                    + "collide-able, and a wrong lookup would start returning "
                    + "a real estimate for the wrong measurand")
            XCTAssertNotEqual(
                sign.rawValue, key,
                "a sign rawValue must never equal a measurand noise key")
        }
    }

    func testLatestReturnsOneReadingPerMeasurand() throws {
        var store = MeasurementStore.Record()
        for (id, value, day) in [("a", 1.50, 0.0), ("b", 1.60, 10.0)] {
            let point = try observation(id, value, day: day)
            _ = MeasurementStore.record([point], into: &store)
        }
        let latest = MeasurementStore.latest(in: store)
        XCTAssertEqual(latest.count, 1)
        XCTAssertEqual(latest.first?.id, "b")
    }

    func testHarvestProgressReportsAgainstThePolicyTarget() {
        XCTAssertEqual(
            MeasurementStore.harvestProgress(in: MeasurementStore.Record()).target,
            NoiseHarvest.Policy.standard.targetPairCount)
    }

    // MARK: - Persistence

    func testTheRecordRoundTrips() throws {
        var store = MeasurementStore.Record()
        let point = try observation("a", 1.50, day: 0)
        _ = MeasurementStore.record([point], into: &store)
        MeasurementStore.record(
            control: MeasurementStore.ControlReading(
                at: epoch, region: .sclera, value: 0.5, unit: .ratio,
                provenance: provenance()),
            into: &store)

        let decoded = try JSONDecoder().decode(
            MeasurementStore.Record.self,
            from: JSONEncoder().encode(store))
        XCTAssertEqual(decoded.observations.count, 1)
        XCTAssertEqual(decoded.controlSeries.count, 1)
    }

    /// A vault written by an older build has no measurements key, and a missing
    /// key must decode to an empty record rather than failing the whole load.
    func testAVaultWithoutMeasurementsStillDecodes() throws {
        let legacy = Data(#"{"targets":[],"checkIns":[],"apiKey":""}"#.utf8)
        let decoded = try Json.decoder.decode(AccountStoreData.self, from: legacy)
        XCTAssertTrue(decoded.measurements.observations.isEmpty)
    }
}
