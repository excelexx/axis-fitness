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



        // MARK: - Separation

        section("Separation — a control is not a measurement of the person")

        // Control readings are stored apart from observations because a
        // control measures the *instrument*. Mixing the two is how a control
        // patch ends up plotted on someone's trend chart.
        check("control readings do not appear among observations",
              !store.observations.contains { $0.measurand.target.anatomy == .sclera })
        check("the control series is kept in time order",
              zip(store.controlSeries, store.controlSeries.dropFirst())
                .allSatisfy { $0.at <= $1.at })
        check("the control series is not empty after recording",
              !store.controlSeries.isEmpty)

        // MARK: - Round trip

        section("Round trip")

        do {
            let encoded = try JSONEncoder().encode(store)
            let decoded = try JSONDecoder().decode(MeasurementStore.Record.self, from: encoded)
            check("observations survive encoding",
                  decoded.observations.count == store.observations.count)
            check("the control series survives",
                  decoded.controlSeries.count == store.controlSeries.count)
            check("noise estimates survive",
                  decoded.noise.count == store.noise.count)
            // The break must be re-derivable from the decoded record, or a
            // restored vault silently loses its segmentation and starts
            // comparing across an instrument change again.
            check("the instrument change is still found after a round trip",
                  MeasurementStore.mostRecentBreak(in: decoded)
                    == MeasurementStore.mostRecentBreak(in: store))
        } catch {
            check("the record round-trips", false, "\(error)")
        }

        // MARK: - Empty and degenerate

        section("Empty and degenerate cases")

        let empty = MeasurementStore.Record()
        check("an empty store has no series", MeasurementStore.series(for: jawline, in: empty) == nil)
        check("an empty store has no break", MeasurementStore.mostRecentBreak(in: empty) == nil)
        check("an empty store has no latest", MeasurementStore.latest(in: empty).isEmpty)
        check("an empty store has no noise",
              MeasurementStore.noise(for: jawline, in: empty) == nil)
        check("an empty store reports zero pairs",
              MeasurementStore.harvestProgress(in: empty).pairs == 0)
        check("recording nothing keeps nothing",
              MeasurementStore.record([], into: &store) == 0)
        check("seeding nothing seeds nothing",
              MeasurementStore.seed(enrolment: [], into: &store) == 0)

        // A control series with no step must not manufacture one — a false
        // break splits a person's history and orphans their baseline.
        var steadyStore = MeasurementStore.Record()
        var steadyNoise = Noise(seed: 21)
        for index in 0..<24 {
            MeasurementStore.record(
                control: MeasurementStore.ControlReading(
                    at: epoch.addingTimeInterval(Double(index) * 86_400),
                    region: .sclera, value: 0.50 + steadyNoise.gaussian() * 0.004,
                    unit: .ratio,
                    provenance: MeasurementProvenance(
                        deviceModel: "iPhone17,2", osVersion: "26.1.2",
                        appVersion: "1.4.0", weightsHash: "abc",
                        capturedAt: epoch, localHour: 10)),
                into: &steadyStore)
        }
        check("a steady control produces no break",
              MeasurementStore.mostRecentBreak(in: steadyStore) == nil)

        // With no break, the series is the whole history — the segmentation
        // must not quietly drop anything when there is nothing to cut at.
        _ = MeasurementStore.record([stored("s1", 1.50, day: 0)], into: &steadyStore)
        _ = MeasurementStore.record([stored("s2", 1.51, day: 10)], into: &steadyStore)
        _ = MeasurementStore.record([stored("s3", 1.52, day: 20)], into: &steadyStore)
        check("with no break the series is the whole history",
              MeasurementStore.series(for: jawline, in: steadyStore)?
                .observations.count == 3,
              "\(MeasurementStore.series(for: jawline, in: steadyStore)?.observations.count ?? -1)")

        // MARK: - Cross-measurand isolation

        section("Isolation — one measurand's history never absorbs another's")

        var mixed = MeasurementStore.Record()
        let cheek = Measurand(
            property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .ratio, stationarity: .globalShape)
        _ = MeasurementStore.record([stored("j1", 1.50, day: 0)], into: &mixed)
        if let cheekReading = Observation(
            id: "c1", measurand: cheek,
            quantity: Quantity(0.4, .ratio, uncertainty: .standard(0.01)),
            provenance: MeasurementProvenance(
                deviceModel: "iPhone17,2", osVersion: "26.1.2", appVersion: "1.4.0",
                weightsHash: "abc", capturedAt: epoch, localHour: 10)) {
            _ = MeasurementStore.record([cheekReading], into: &mixed)
        }
        check("both measurands are stored", mixed.observations.count == 2)
        check("a jawline series excludes the cheek reading",
              MeasurementStore.unsegmentedHistory(for: jawline, in: mixed).count == 1)
        check("and a cheek series excludes the jawline reading",
              MeasurementStore.unsegmentedHistory(for: cheek, in: mixed).count == 1)
        check("latest returns one per measurand, not one overall",
              MeasurementStore.latest(in: mixed).count == 2)

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
