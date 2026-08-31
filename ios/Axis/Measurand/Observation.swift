import Foundation

/// One measurement: a measurand, a value, and the conditions it was made under.
///
/// ## Shaped after FHIR `Observation`
///
/// `brownfield/expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §3.4 identifies
/// HL7 FHIR `Observation` + UCUM as the record type this product should have
/// adopted from the start: `effectiveDateTime` (capture time), `valueQuantity`
/// (value + unit + system + code, **UCUM required**), and a body site.
///
/// This is not a FHIR implementation and does not claim to be one — it is a
/// native type with the same *shape*, so that exporting to FHIR later is a
/// mapping rather than a migration, and so that the fields FHIR makes mandatory
/// are mandatory here too. The one that matters is the unit: FHIR will not
/// accept a `valueQuantity` without a UCUM code, which is precisely the
/// discipline the old `'index' | 'ratio'` field lacked.
///
/// ## What it refuses to do
///
/// An `Observation` cannot be constructed with a value whose unit is
/// inadmissible for its property — `Measurand.validate` is checked at
/// construction and the initialiser is failable. That is deliberate friction at
/// the one place it is cheap: a bad record is caught where it is created rather
/// than where it is read, months later, by a trend line.
struct Observation: Codable, Sendable, Equatable, Identifiable {

    let id: String
    let measurand: Measurand
    let quantity: Quantity
    let provenance: MeasurementProvenance

    /// The capture-quality report for the frame this came from, when there was
    /// one.
    ///
    /// Carried on the observation rather than looked up, because a reading and
    /// the conditions it was taken under have to travel together — and because
    /// `QualityCalibration` needs exactly this join and would otherwise have to
    /// reconstruct it from timestamps.
    let quality: QualityReport?

    /// Free-text note from the person, if any. Never parsed.
    let note: String?

    /// Fails when the measurand is internally contradictory, or when the
    /// quantity's unit does not match the measurand's declared one.
    ///
    /// The second check is not redundant with the first: a measurand may
    /// legitimately declare millimetres while the quantity arrives in pixels
    /// from a caller that forgot to convert, and that is the exact bug that
    /// produces a trend line mixing two scales.
    init?(
        id: String,
        measurand: Measurand,
        quantity: Quantity,
        provenance: MeasurementProvenance,
        quality: QualityReport? = nil,
        note: String? = nil
    ) {
        guard measurand.isValid else { return nil }
        guard quantity.unit == measurand.unit else { return nil }
        self.id = id
        self.measurand = measurand
        self.quantity = quantity
        self.provenance = provenance
        self.quality = quality
        self.note = note
    }

    var capturedAt: Date { provenance.capturedAt }

    // MARK: - Comparison

    /// Why two observations cannot be compared.
    enum Incomparability: Equatable, Sendable {
        /// Different measurands entirely.
        case differentMeasurand
        /// The target class does not support comparison across time.
        case notLongitudinallyStable(Stationarity)
        /// The interval is shorter than any real change could occur over.
        case tooSoon(minimum: TimeInterval, actual: TimeInterval)
        /// The instrument changed.
        case instrumentChanged([MeasurementProvenance.Break])
        /// The frames could not support the measurement.
        case qualityBlocked

        var explanation: String {
            switch self {
            case .differentMeasurand:
                return "These are measurements of different things."
            case .notLongitudinallyStable(let stationarity):
                return stationarity.userExplanation
            case .tooSoon(let minimum, _):
                let days = Int(minimum / 86_400)
                return "Changes here take at least about \(days) days to show up."
            case .instrumentChanged(let breaks):
                return breaks.first?.explanation
                    ?? "Something about how these were taken changed."
            case .qualityBlocked:
                return "One of these photos could not support this measurement."
            }
        }

        /// Whether this rules the comparison out entirely, as opposed to
        /// widening its uncertainty.
        var isFatal: Bool {
            switch self {
            case .differentMeasurand, .notLongitudinallyStable, .qualityBlocked:
                return true
            case .tooSoon:
                return false
            case .instrumentChanged(let breaks):
                return breaks.contains { $0.isFatal }
            }
        }
    }

    /// Everything standing between this observation and another.
    ///
    /// Empty means directly comparable. A non-fatal list means comparable with
    /// a caveat, which is the common case and the reason this returns a list
    /// rather than a Bool.
    func incomparabilities(with other: Observation) -> [Incomparability] {
        var found: [Incomparability] = []

        guard measurand.isLongitudinallyComparable(with: other.measurand) else {
            if measurand.target.isSameTarget(as: other.measurand.target),
               measurand.property == other.measurand.property,
               !measurand.stationarity.supportsLongitudinalComparison {
                found.append(.notLongitudinallyStable(measurand.stationarity))
            } else {
                found.append(.differentMeasurand)
            }
            return found
        }

        let elapsed = abs(capturedAt.timeIntervalSince(other.capturedAt))
        if let minimum = measurand.stationarity.minimumMeaningfulInterval, elapsed < minimum {
            found.append(.tooSoon(minimum: minimum, actual: elapsed))
        }

        let breaks = provenance.breaks(
            against: other.provenance,
            timeOfDaySensitive: measurand.stationarity == .ephemeral)
        if !breaks.isEmpty { found.append(.instrumentChanged(breaks)) }

        // A measurand whose supporting frame was disqualified is not a
        // measurement, whatever number came out of it.
        if let mine = quality, mine.isUnusable { found.append(.qualityBlocked) }
        else if let theirs = other.quality, theirs.isUnusable {
            found.append(.qualityBlocked)
        }

        return found
    }

    /// The difference between two observations, with the uncertainty carried
    /// through — or nil when they cannot be compared at all.
    ///
    /// Returns nil rather than a number for a fatal incomparability. A caller
    /// that wants to show *something* has to handle the nil and say why, which
    /// is the behaviour the type is trying to force.
    func difference(from earlier: Observation) -> Quantity? {
        guard !incomparabilities(with: earlier).contains(where: \.isFatal) else { return nil }
        return quantity - earlier.quantity
    }
}

/// A run of observations of one measurand, in time order.
///
/// The thing a trend line is drawn from, and the place the corpus's warning
/// about regression to the mean has to be enforced:
///
/// > **The dominant failure mode is not measurement error, it is regression to
/// > the mean.** Users begin tracking at a symptom peak. Acne vehicle (placebo)
/// > arms alone show up to **51.2%** inflammatory-lesion reduction. Any product
/// > that reports a trend from a baseline of one will tell almost every user
/// > they are improving, and will be right by accident.
///
/// So `Series` refuses to report a trend from a baseline of one. That is the
/// single most consequential rule in this file and it costs the product its
/// most satisfying early screen.
struct Series: Sendable {

    let measurand: Measurand
    /// Sorted oldest first.
    let observations: [Observation]

    init?(measurand: Measurand, observations: [Observation]) {
        let matching = observations
            .filter { $0.measurand.isLongitudinallyComparable(with: measurand) }
            .sorted { $0.capturedAt < $1.capturedAt }
        guard !matching.isEmpty else { return nil }
        self.measurand = measurand
        self.observations = matching
    }

    /// How many observations must exist before a baseline is trustworthy.
    ///
    /// Three. One is the regression-to-the-mean trap above; two cannot
    /// distinguish a trend from noise at all. Three is the smallest number that
    /// can, and it is still weak — which `TrendVerdict.provisional` says out
    /// loud rather than hiding.
    static let minimumBaseline = 3

    enum TrendVerdict: Equatable, Sendable {
        /// Not enough history to say anything.
        case insufficientBaseline(have: Int, need: Int)
        /// A change larger than the measurement noise.
        case changed(by: Quantity, over: TimeInterval)
        /// Measured, and within noise.
        case stable(within: Quantity)
        /// Enough points to compute, too few to trust.
        case provisional(by: Quantity)
        /// The measurand does not support a trend at all.
        case notApplicable(Stationarity)
    }

    /// The trend, refusing where a refusal is the honest answer.
    func trend() -> TrendVerdict {
        guard measurand.stationarity.supportsLongitudinalComparison else {
            return .notApplicable(measurand.stationarity)
        }
        guard observations.count >= Self.minimumBaseline else {
            return .insufficientBaseline(
                have: observations.count, need: Self.minimumBaseline)
        }
        guard let first = observations.first, let last = observations.last else {
            return .insufficientBaseline(have: 0, need: Self.minimumBaseline)
        }

        // The baseline is the **median** of the earliest points, not the mean
        // and not the single first one.
        //
        // The mean was the first attempt and it does not work. A person who
        // starts tracking on their worst day still drags the mean toward that
        // day — with readings of 2.0, 1.5, 1.5 the mean baseline is 1.67, so a
        // subsequent steady 1.5 reads as an improvement of 0.17 that never
        // happened. Diluting an outlier is not the same as rejecting one.
        //
        // The median of the same three is 1.5, and the peak contributes
        // nothing. That is the actual defence against the corpus's
        // regression-to-the-mean finding: users begin tracking at a symptom
        // peak, placebo arms alone show up to 51.2% lesion reduction, and a
        // product with a mean baseline tells almost everyone they improved and
        // is right by accident.
        //
        // Robust statistics for the same reason QualityNoise uses MAD and
        // SkinMorphology uses medians: whenever signal and outlier share a
        // sample, the mean belongs to the outlier.
        let baselineCount = max(1, min(Self.minimumBaseline, observations.count / 2))
        let baseline = observations.prefix(baselineCount).map(\.quantity.value)
        let baselineLevel = StatsDescriptive.median(baseline)

        let change = Quantity(
            last.quantity.value - baselineLevel,
            measurand.unit,
            uncertainty: Quantity.quadrature(
                last.quantity.uncertainty, first.quantity.uncertainty))
        let elapsed = last.capturedAt.timeIntervalSince(first.capturedAt)

        guard let error = change.uncertainty.standardError, error > 0 else {
            return .provisional(by: change)
        }
        let z = StatsDistribution.normalQuantile(0.975)
        if abs(change.value) > z * error {
            return .changed(by: change, over: elapsed)
        }
        return .stable(within: Quantity(z * error, measurand.unit, uncertainty: .unknown))
    }

    var span: TimeInterval {
        guard let first = observations.first, let last = observations.last else { return 0 }
        return last.capturedAt.timeIntervalSince(first.capturedAt)
    }
}
