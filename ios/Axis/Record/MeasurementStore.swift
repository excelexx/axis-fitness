import Foundation

/// Persisting observations, noise estimates and control history.
///
/// ## What was missing
///
/// Everything upstream of this file produces values that vanish. `PlanRunner`
/// builds `Observation`s and returns them; `EnrolmentNoiseFloor` computes a
/// person's noise floor and hands it back; `ChangepointDetector` needs a
/// control series nobody was keeping. All three are useless without somewhere
/// to put the result, and a measurement that is not stored is not a
/// measurement — it is a screen.
///
/// ## Why it lives in its own module
///
/// It began in `Measurand/` and did not compile there, which was the right
/// answer arriving as a compile error. `Measurand/` is the foundation — a
/// schema every other measurement module is written against — and it must not
/// depend on anything above it. This file needs `NegativeControl`,
/// `ChangepointDetector`, `PersonalNoise` and `PlanRunner`: four higher layers.
/// It is an **integration** type rather than a schema one.
///
/// `Record/` is where things that may depend on everything go. Nothing may
/// depend on `Record/` in turn, which is what keeps the arrow pointing one way.
///
/// ## Why it does not use `AccountStoreData` directly
///
/// `AccountStoreData` is a flat record of arrays and every surface that has
/// touched it added its own field. That works until two surfaces want the same
/// thing, and the observation store is exactly that case: skin, face and body
/// would each keep their own list and none would be comparable with another,
/// which is the situation the measurand schema exists to end.
///
/// So one list, keyed by measurand. `AccountStoreData` gains a single field.
///
/// ## The rules that live here
///
/// **A series may only be built from one segment.** `ChangepointDetector` finds
/// where the instrument changed; `series(for:)` returns only the readings after
/// the most recent break, because comparing across one reports an OS update as
/// a change in the person. This is the rule that would be easiest to leave in a
/// helper and never call, which `brownfield/STATE.md` records as how a rule
/// becomes invisible — so it is applied inside the accessor rather than offered
/// beside it.
///
/// **Nothing is stored that cannot be compared.** An observation whose frame
/// the quality gate disqualified is not recorded at all. Keeping it "for
/// completeness" means every later query has to remember to filter it, and one
/// eventually will not.
enum MeasurementStore {

    /// Everything the measurement surfaces persist.
    ///
    /// One type rather than several fields on `AccountStoreData`, so a new
    /// surface adds a case here rather than a field there.
    struct Record: Codable, Sendable, Equatable {
        var observations: [Observation] = []
        /// Per-measurand noise, keyed as `PlanRunner.noiseKey` builds it.
        var noise: [String: PersonalNoise.Estimate] = [:]
        /// Harvested duplicate-capture pairs, awaiting enough of them.
        var pairs: [PersonalNoise.Pair] = []
        /// The control patch's history, for changepoint detection.
        var controlSeries: [ControlReading] = []
        /// Whether an ask is outstanding, when the last one was made, and
        /// whether the person has opted out.
        ///
        /// Lives with the pairs rather than beside them: `pairs` is only
        /// interpretable given the sampling policy that produced it, and the
        /// two restoring separately would yield an estimate nobody could read.
        var harvest: NoiseHarvestState = .empty

        init() {}
    }

    /// One reading of a negative-control region.
    ///
    /// Stored separately from observations because it is not a measurement of
    /// the person — it is a measurement of the instrument, and mixing the two
    /// is how a control ends up in a trend chart.
    struct ControlReading: Codable, Sendable, Equatable {
        let at: Date
        let region: NegativeControl.Region
        let value: Double
        let unit: MeasurandUnit
        let provenance: MeasurementProvenance
    }

    // MARK: - Writing

    /// Record observations, dropping any the frame could not support.
    ///
    /// Returns how many were kept. A caller that stored three and kept one
    /// should know.
    @discardableResult
    static func record(
        _ observations: [Observation],
        into record: inout Record
    ) -> Int {
        var kept = 0
        var existing = Set(record.observations.map(\.id))
        for observation in observations {
            // A reading from a disqualified frame is not a measurement. Keeping
            // it "for completeness" means every later query has to remember to
            // filter it out, and one eventually will not.
            if let quality = observation.quality, quality.isUnusable { continue }
            guard existing.insert(observation.id).inserted else { continue }
            record.observations.append(observation)
            kept += 1
        }
        record.observations.sort { $0.capturedAt < $1.capturedAt }
        return kept
    }

    static func record(
        control reading: ControlReading,
        into record: inout Record
    ) {
        record.controlSeries.append(reading)
        record.controlSeries.sort { $0.at < $1.at }
    }

    /// Store a harvested pair and refresh any estimate it now supports.
    ///
    /// Recomputing on write rather than on read is deliberate: an estimate read
    /// from storage is the same one every screen sees, and a screen that
    /// recomputed would diverge from one that did not the moment the two used
    /// different filters.
    static func record(
        pair: PersonalNoise.Pair,
        into record: inout Record
    ) {
        record.pairs.append(pair)
        for estimate in PersonalNoise.estimateAll(from: record.pairs) {
            record.noise[estimate.measurand] = estimate
        }
    }

    /// Seed the noise floor from an enrolment set.
    ///
    /// Enrolment estimates do not overwrite harvested ones. A harvested figure
    /// is drawn from captures weeks apart and is closer to the number the
    /// product actually needs; an enrolment figure is ninety seconds wide and
    /// is a lower bound. Letting the weaker one replace the stronger because it
    /// arrived later would be a silent downgrade.
    @discardableResult
    static func seed(
        enrolment estimates: [PersonalNoise.Estimate],
        into record: inout Record
    ) -> Int {
        var seeded = 0
        for estimate in estimates where record.noise[estimate.measurand] == nil {
            record.noise[estimate.measurand] = estimate
            seeded += 1
        }
        return seeded
    }

    // MARK: - Reading

    /// The comparable history for a measurand.
    ///
    /// Only the readings since the most recent instrument change. Comparing
    /// across one reports an OS update as a change in the person, and this is
    /// applied inside the accessor rather than offered beside it — a rule
    /// available but not the obvious thing to call is a rule nobody calls.
    static func series(
        for measurand: Measurand,
        in record: Record
    ) -> Series? {
        let matching = record.observations.filter {
            $0.measurand.isLongitudinallyComparable(with: measurand)
        }
        guard !matching.isEmpty else { return nil }

        guard let cut = mostRecentBreak(in: record) else {
            return Series(measurand: measurand, observations: matching)
        }
        let comparable = matching.filter { $0.capturedAt >= cut }
        return Series(
            measurand: measurand,
            observations: comparable.isEmpty ? matching : comparable)
    }

    /// The whole history, including across instrument changes.
    ///
    /// Named so a caller cannot reach for it by accident. Legitimate for an
    /// export or a diagnostics view; never for a trend.
    static func unsegmentedHistory(
        for measurand: Measurand,
        in record: Record
    ) -> [Observation] {
        record.observations.filter {
            $0.measurand.isLongitudinallyComparable(with: measurand)
        }
    }

    /// When the instrument most recently changed, if it did.
    static func mostRecentBreak(in record: Record) -> Date? {
        let points = record.controlSeries.map {
            ChangepointDetector.Point(at: $0.at, value: $0.value, provenance: $0.provenance)
        }
        return ChangepointDetector.detect(points).last?.at
    }

    static func noise(
        for measurand: Measurand,
        in record: Record
    ) -> PersonalNoise.Estimate? {
        record.noise[PlanRunner.noiseKey(for: measurand)]
    }

    /// Everything measured, most recent first, one per measurand.
    static func latest(in record: Record) -> [Observation] {
        var seen = Set<String>()
        var out: [Observation] = []
        for observation in record.observations.sorted(by: { $0.capturedAt > $1.capturedAt }) {
            let key = PlanRunner.noiseKey(for: observation.measurand)
            guard seen.insert(key).inserted else { continue }
            out.append(observation)
        }
        return out
    }

    /// How far along the person is toward an established noise floor.
    static func harvestProgress(in record: Record) -> (pairs: Int, target: Int) {
        (pairs: record.pairs.filter {
            $0.usable(maximumInterval: NoiseHarvest.Policy.standard.maximumPairInterval)
        }.count,
         target: NoiseHarvest.Policy.standard.targetPairCount)
    }
}
