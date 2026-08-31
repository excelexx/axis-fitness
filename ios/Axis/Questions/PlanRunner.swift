import Foundation

/// Executing a measurement plan against a captured frame.
///
/// ## Where this sits
///
/// `QuestionCompiler` turns a question into a protocol. This runs it, and it is
/// the seam where every other module in this build meets:
///
///   question → plan → capture → quality gate → measurement → observation
///
/// It is deliberately thin. Everything hard is already somewhere else —
/// `QualityAssessor` decides whether the frame supports the measurement,
/// `BilateralExtractor` does the left-right work, `NegativeControl` picks the
/// reference, `Observation` refuses a record whose parts disagree. What this
/// file contributes is the *ordering*, and the ordering is where a pipeline
/// like this usually goes wrong: measure first and check later, and the check
/// becomes a caveat on a number that has already been shown.
///
/// So: gate, then measure, then record. A frame that cannot support the plan
/// produces no observation at all rather than an observation with a warning.
enum PlanRunner {

    /// What running a plan produced.
    enum Outcome: Sendable {
        /// Measured. One observation per measurand.
        case measured([Observation])
        /// A left-right comparison, which is not an observation of one thing.
        case compared([BilateralComparison.Result])
        /// The frame could not support the plan.
        case rejected(reason: String, defect: QualityMeasure.Defect?)
        /// The plan needs a primitive this build does not have.
        case notImplemented(missing: [MeasurementPrimitive])
        /// Nothing was found to measure.
        case noFace

        var isSuccess: Bool {
            switch self {
            case .measured, .compared: return true
            default: return false
            }
        }
    }

    /// Everything the runner needs that it cannot compute itself.
    struct Environment: Sendable {
        let provenance: MeasurementProvenance
        let orientation: BilateralExtractor.Orientation
        /// Per-measurand uncertainty from `PersonalNoise`, keyed by the same
        /// strings the harvest uses.
        ///
        /// Empty is the honest default and the common case: with no established
        /// noise floor every quantity carries `.unknown`, and everything
        /// downstream refuses to claim a change rather than assuming one.
        let noise: [String: PersonalNoise.Estimate]
        /// Whether the person has said both sides are affected — which no
        /// measurement can establish, because symmetric disease and symmetric
        /// health produce the same number.
        let affectedBoth: Bool

        init(
            provenance: MeasurementProvenance,
            orientation: BilateralExtractor.Orientation,
            noise: [String: PersonalNoise.Estimate] = [:],
            affectedBoth: Bool = false
        ) {
            self.provenance = provenance
            self.orientation = orientation
            self.noise = noise
            self.affectedBoth = affectedBoth
        }

        func uncertainty(for key: String) -> Quantity.Uncertainty {
            guard let estimate = noise[key], estimate.sem > 0 else { return .unknown }
            return .standard(estimate.sem)
        }
    }

    /// Run a plan against one analysed frame.
    ///
    /// - Parameter analysis: the output of `SkinAnalysis.analyse`, which
    ///   already carries the per-frame `QualityReport` and the per-region
    ///   readings. Reusing it rather than re-measuring is not only cheaper —
    ///   it guarantees the numbers a plan reports are the same numbers the
    ///   rest of the app is looking at.
    static func run(
        _ plan: MeasurementPlan,
        analysis: SkinAnalysisResult,
        regionMap: SkinRegionMap?,
        raster: SkinRaster?,
        environment: Environment,
        idPrefix: String = "obs"
    ) -> Outcome {
        // 1. Can this build do it at all?
        let missing = plan.measurands
            .map(\.property.primitive)
            .filter { !$0.isImplemented }
        if !missing.isEmpty {
            return .notImplemented(missing: Array(Set(missing)))
        }

        // 2. Was there a face?
        guard let quality = analysis.quality.first else { return .noFace }
        guard analysis.measured || !analysis.quality.isEmpty else { return .noFace }

        // 3. Does the frame support it? Before measuring, not after — a check
        //    that runs afterwards becomes a caveat on a number already shown.
        let decision = QualityGate.decide(quality, policy: .standard)
        if case .retake(let defect) = decision {
            return .rejected(reason: defect.remedy, defect: defect)
        }

        // 4. Bilateral plans are a different shape of answer.
        if plan.output == .bilateralDifference {
            guard let regionMap, let raster else {
                return .rejected(
                    reason: "This comparison needs the original photo.", defect: nil)
            }
            return runBilateral(
                plan, analysis: analysis, regionMap: regionMap,
                raster: raster, quality: quality, environment: environment)
        }

        // 5. Ordinary measurands.
        var observations: [Observation] = []
        for (index, measurand) in plan.measurands.enumerated() {
            // A measurand the frame could not support produces nothing, not a
            // zero. SkinQualityBridge already knows which signs the frame
            // blocked; this is the same question one level down.
            guard !quality.blockedMeasurands.contains(
                where: { measurandBlocked(measurand, by: $0) }) else { continue }

            guard let value = value(for: measurand, in: analysis) else { continue }
            let key = noiseKey(for: measurand)
            let quantity = Quantity(
                value, measurand.unit,
                uncertainty: environment.uncertainty(for: key))

            guard let observation = Observation(
                id: "\(idPrefix)-\(plan.questionID)-\(index)",
                measurand: measurand,
                quantity: quantity,
                provenance: environment.provenance,
                quality: quality) else { continue }
            observations.append(observation)
        }

        guard !observations.isEmpty else {
            return .rejected(
                reason: "This photo could not support that measurement.",
                defect: quality.activeFindings.first?.defect)
        }
        return .measured(observations)
    }

    // MARK: - Bilateral

    private static func runBilateral(
        _ plan: MeasurementPlan,
        analysis: SkinAnalysisResult,
        regionMap: SkinRegionMap,
        raster: SkinRaster,
        quality: QualityReport,
        environment: Environment
    ) -> Outcome {
        guard let measurand = plan.measurands.first,
              let comparable = comparable(for: measurand) else {
            return .rejected(
                reason: "That comparison is not supported yet.", defect: nil)
        }

        let results = BilateralExtractor.compareAll(
            comparable,
            readings: analysis.regions,
            regionMap: regionMap,
            raster: raster,
            quality: quality,
            orientation: environment.orientation,
            uncertainty: environment.uncertainty(for: comparable.rawValue),
            affectedBoth: environment.affectedBoth)

        guard !results.isEmpty else {
            return .rejected(
                reason: "Neither side was measured clearly enough to compare.",
                defect: nil)
        }
        return .compared(results)
    }

    // MARK: - Mapping

    /// Which comparable property a measurand corresponds to.
    ///
    /// Returns nil rather than a default: a measurand with no corresponding
    /// per-region reading would otherwise compare zero against zero and report
    /// perfect symmetry.
    static func comparable(for measurand: Measurand) -> BilateralExtractor.Comparable? {
        switch measurand.property {
        case .colour:  return .melanin
        case .texture: return .roughness
        case .density: return .poreDensity
        default:       return nil
        }
    }

    /// The value for a measurand, from the analysis the pipeline already
    /// produced.
    ///
    /// Nil where the pipeline does not produce it, which is most of them: the
    /// corpus asks for girths, contours and counts that no primitive in this
    /// build computes, and `notImplemented` catches those earlier. This is the
    /// second line of defence for the ones that slip past.
    static func value(for measurand: Measurand, in analysis: SkinAnalysisResult) -> Double? {
        guard let reading = analysis.regions[region(for: measurand.target)] else { return nil }
        switch measurand.property {
        case .colour:  return reading.melanin
        case .texture: return reading.roughness
        case .density: return reading.poreDensity
        case .grade:
            // An ordinal grade comes from the sign scores rather than a region
            // reading, and only where the sign was reportable.
            guard let sign = sign(for: measurand.target),
                  let score = analysis.reportableSigns.first(where: { $0.sign == sign })
            else { return nil }
            // Severity is 0...100; the photonumeric scale is 0...4.
            return (Double(score.severity) / 100 * 4).rounded()
        default:
            return nil
        }
    }

    /// The region a target maps to.
    static func region(for target: TargetIdentity) -> SkinRegion {
        switch (target.anatomy, target.laterality) {
        case (.cheek, .right):          return .cheekRight
        case (.cheek, _):               return .cheekLeft
        case (.infraorbital, .right):   return .periorbitalRight
        case (.infraorbital, _):        return .periorbitalLeft
        case (.crowsFeet, .right):      return .crowsFeetRight
        case (.crowsFeet, _):           return .crowsFeetLeft
        case (.nasolabial, .right):     return .nasolabialRight
        case (.nasolabial, _):          return .nasolabialLeft
        case (.jawline, .right):        return .jawRight
        case (.jawline, _):             return .jawLeft
        case (.forehead, _):            return .forehead
        case (.glabella, _):            return .glabella
        case (.nose, _):                return .nose
        case (.perioral, _), (.lip, _): return .perioral
        case (.chin, _):                return .chin
        default:                        return .forehead
        }
    }

    static func sign(for target: TargetIdentity) -> SkinSign? {
        switch target.anatomy {
        case .infraorbital:  return .darkCircles
        case .crowsFeet:     return .crowsFeet
        case .nasolabial:    return .smileLines
        case .forehead:      return .foreheadLines
        default:             return nil
        }
    }

    /// The key `PersonalNoise` files this measurand's noise under.
    ///
    /// Property and target rather than a display label, so a rename of the
    /// user-facing text cannot silently orphan a person's accumulated noise
    /// estimate.
    static func noiseKey(for measurand: Measurand) -> String {
        "\(measurand.property.rawValue).\(measurand.target.anatomy.rawValue)"
            + ".\(measurand.target.laterality.rawValue)"
    }

    /// Whether a blocked quality measurand rules out this measurand.
    static func measurandBlocked(
        _ measurand: Measurand,
        by blocked: QualityMeasure.Measurand
    ) -> Bool {
        switch (measurand.property, blocked) {
        case (.colour, .pigmentation), (.colour, .erythema):    return true
        case (.texture, .texture), (.texture, .lines):          return true
        case (.density, .pores):                                return true
        case (.count, .spots):                                  return true
        case (.grade, .lines), (.grade, .darkCircles):          return true
        default:                                                return false
        }
    }
}
