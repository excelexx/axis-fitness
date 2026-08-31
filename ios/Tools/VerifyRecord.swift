import Foundation

// Behaviour checks for the record layer.
//
// Everything upstream produces values that vanish without this: PlanRunner
// builds Observations and returns them, EnrolmentNoiseFloor computes a noise
// floor and hands it back, ChangepointDetector needs a control series nobody
// was keeping. A measurement that is not stored is not a measurement, it is a
// screen.
//
// The rule that carries the weight is that a series may only be built from one
// segment. STATE.md records how a rule like that becomes invisible -- available
// but not the obvious thing to call -- so it is applied inside the accessor
// rather than offered beside it, and these checks drive it.

@main
struct VerifyRecord {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }
        func section(_ title: String) { print("\n\(title)") }

        let epoch = Date(timeIntervalSince1970: 1_760_000_000)

        struct Noise {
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

        let jawline = Measurand(
            property: .contour, target: TargetIdentity(anatomy: .jawline),
            unit: .ratio, stationarity: .globalShape)

        // MARK: - The store

        section("Store — what is kept, and what may be compared")

        var store = MeasurementStore.Record()

        let usableQuality = QualityReport(
            findings: [], statistics: [:], workingEdge: 448, assessedAt: epoch)
        let unusableQuality = QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .noFace, severity: .disqualifying,
                value: 0, threshold: 1, metric: "synthetic")],
            statistics: [:], workingEdge: 448, assessedAt: epoch)

        func stored(
            _ id: String, _ value: Double, day: Double,
            quality: QualityReport? = nil,
            os: String = "26.1.2"
        ) -> Observation {
            Observation(
                id: id, measurand: jawline,
                quantity: Quantity(value, .ratio, uncertainty: .standard(0.01)),
                provenance: MeasurementProvenance(
                    deviceModel: "iPhone17,2", osVersion: os, appVersion: "1.4.0",
                    weightsHash: "abc",
                    capturedAt: epoch.addingTimeInterval(day * 86_400),
                    localHour: 10),
                quality: quality)!
        }

        check("an observation is recorded",
              MeasurementStore.record([stored("a", 1.50, day: 0)], into: &store) == 1)
        check("a duplicate id is not recorded twice",
              MeasurementStore.record([stored("a", 1.50, day: 0)], into: &store) == 0)

        // A reading from a disqualified frame is not a measurement. Keeping it
        // "for completeness" means every later query has to remember to filter
        // it, and one eventually will not.
        check("an observation from an unusable frame is dropped",
              MeasurementStore.record(
                [stored("bad", 9.99, day: 1, quality: unusableQuality)], into: &store) == 0)
        check("and does not appear in the history",
              !store.observations.contains { $0.id == "bad" })
        check("a usable frame is kept",
              MeasurementStore.record(
                [stored("b", 1.52, day: 10, quality: usableQuality)], into: &store) == 1)

        _ = MeasurementStore.record([stored("c", 1.51, day: 20)], into: &store)
        _ = MeasurementStore.record([stored("d", 1.50, day: 30)], into: &store)
        check("observations are kept in time order",
              zip(store.observations, store.observations.dropFirst())
                .allSatisfy { $0.capturedAt <= $1.capturedAt })

        // The rule that would be easiest to leave in a helper and never call.
        var noise = Noise(seed: 5)
        for index in 0..<12 {
            MeasurementStore.record(
                control: MeasurementStore.ControlReading(
                    at: epoch.addingTimeInterval(Double(index) * 86_400),
                    region: .sclera, value: 0.50 + noise.gaussian() * 0.004,
                    unit: .ratio,
                    provenance: MeasurementProvenance(
                        deviceModel: "iPhone17,2", osVersion: "26.1.2",
                        appVersion: "1.4.0", weightsHash: "abc",
                        capturedAt: epoch, localHour: 10)),
                into: &store)
        }
        for index in 12..<24 {
            MeasurementStore.record(
                control: MeasurementStore.ControlReading(
                    at: epoch.addingTimeInterval(Double(index) * 86_400),
                    region: .sclera, value: 0.62 + noise.gaussian() * 0.004,
                    unit: .ratio,
                    provenance: MeasurementProvenance(
                        deviceModel: "iPhone17,2", osVersion: "26.2.0",
                        appVersion: "1.4.0", weightsHash: "abc",
                        capturedAt: epoch, localHour: 10)),
                into: &store)
        }
        check("the store finds the instrument change",
              MeasurementStore.mostRecentBreak(in: store) != nil)

        // Every stored observation is before the break, so the segmented series
        // would be empty -- and an empty series is worse than an unsegmented
        // one, so the accessor falls back rather than returning nothing.
        check("a series with nothing after the break falls back rather than vanishing",
              MeasurementStore.series(for: jawline, in: store) != nil)

        _ = MeasurementStore.record([stored("e", 1.80, day: 40)], into: &store)
        _ = MeasurementStore.record([stored("f", 1.81, day: 41)], into: &store)
        _ = MeasurementStore.record([stored("g", 1.82, day: 42)], into: &store)
        if let segmented = MeasurementStore.series(for: jawline, in: store) {
            check("the series is cut at the instrument change",
                  segmented.observations.count < store.observations.count,
                  "\(segmented.observations.count) of \(store.observations.count)")
        } else {
            check("the series is cut at the instrument change", false)
        }
        check("the unsegmented history is still reachable, but has to be asked for",
              MeasurementStore.unsegmentedHistory(for: jawline, in: store).count
                == store.observations.count)

        // An enrolment figure is ninety seconds wide and is a lower bound; a
        // harvested one is drawn from captures weeks apart. Letting the weaker
        // replace the stronger because it arrived later is a silent downgrade.
        let key = PlanRunner.noiseKey(for: jawline)
        store.noise[key] = PersonalNoise.Estimate(
            measurand: key, scope: .betweenDay, sem: 0.05,
            smallestDetectableChange: 0.14, pairCount: 20,
            semLowerBound: 0.04, semUpperBound: 0.07)
        check("enrolment does not overwrite a harvested estimate",
              MeasurementStore.seed(
                enrolment: [PersonalNoise.Estimate(
                    measurand: key, scope: .withinSession, sem: 0.01,
                    smallestDetectableChange: 0.03, pairCount: 3,
                    semLowerBound: 0.005, semUpperBound: 0.03)],
                into: &store) == 0)
        check("and the stronger estimate survives",
              store.noise[key]?.scope == .betweenDay)
        check("but it does seed an empty slot",
              MeasurementStore.seed(
                enrolment: [PersonalNoise.Estimate(
                    measurand: "other", scope: .withinSession, sem: 0.01,
                    smallestDetectableChange: 0.03, pairCount: 3,
                    semLowerBound: 0.005, semUpperBound: 0.03)],
                into: &store) == 1)

        check("noise is looked up by the schema key",
              MeasurementStore.noise(for: jawline, in: store)?.scope == .betweenDay)
        check("latest returns one reading per measurand",
              MeasurementStore.latest(in: store).count == 1)
        check("harvest progress reports against the policy target",
              MeasurementStore.harvestProgress(in: store).target
                == NoiseHarvest.Policy.standard.targetPairCount)


        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
