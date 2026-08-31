import Foundation

/// A fully specified thing-to-be-measured.
///
/// ## What "fully specified" means
///
/// The metrology persona's audit of the old `types.ts`, recorded in
/// `brownfield/expansion/MISSING_CATEGORIES_AND_SATURATION.md`, found that it
/// "cannot represent a target-anchored measurand at all". A record held a
/// number and a name. It could not say *what physical property of what
/// specific thing* the number was a measure of, which meant two records with
/// the same name were assumed comparable and nothing checked.
///
/// A measurand here is the tuple that makes a number interpretable:
///
///   (property, target, unit, stationarity, protocol)
///
/// Drop any one and the number stops meaning something. Drop the unit and it is
/// an "index"; drop the target and left and right merge; drop the stationarity
/// and the app will try to follow an individual hive across three weeks.
///
/// ## The validation is the point
///
/// `validate()` rejects combinations that are internally contradictory —
/// notably an individual tracking identifier on a target class that has no
/// individual identity. Those are not hypothetical: they are what happens when
/// someone adds a feature by copying the nearest existing record type.
struct Measurand: Codable, Sendable, Equatable, Hashable {

    /// The physical property being measured.
    ///
    /// Distinct from the anatomy: "area" of a lesion and "area" of a patch of
    /// erythema are the same property of different targets, and the pair is
    /// what identifies the measurand.
    enum Property: String, Codable, Sendable, CaseIterable, Equatable {
        /// Distance between two points.
        case length
        /// Distance around, at a landmark-defined height. Primitive P9.
        case girth
        /// Enclosed area. P6.
        case area
        /// Angle between three points or two axes. P3.
        case angle
        /// Ratio of two commensurable lengths — scale-free morphometry. P3.
        case ratio
        /// Position on a colour axis. P4.
        case colour
        /// Spatial-frequency content — roughness, relief. P7.
        case texture
        /// Count of discrete features inside a region. P5.
        case count
        /// Count per unit area. P8.
        case density
        /// Position on a validated ordinal clinical scale. P11.
        case grade
        /// Shape descriptor of a contour. P2.
        case contour
        /// Enclosed volume, or a volume difference. P10.
        case volume

        /// Units this property may be expressed in.
        ///
        /// A closed list, so a colour cannot be recorded in millimetres. That
        /// sounds unnecessary until a refactor renames a field.
        var admissibleUnits: Set<MeasurandUnit> {
            switch self {
            case .length, .girth:  return [.millimetre, .centimetre, .pixel]
            case .area:            return [.squareMillimetre, .squareCentimetre, .pixel]
            case .angle:           return [.degree, .radian]
            case .ratio:           return [.ratio, .percent]
            case .colour:          return [.ratio, .arbitrary]
            case .texture:         return [.ratio, .arbitrary]
            case .count:           return [.count]
            case .density:         return [.perSquareMillimetre]
            case .grade:           return [.ordinal]
            case .contour:         return [.ratio, .arbitrary]
            case .volume:          return [.millilitre]
            }
        }

        /// The measurement primitive this property is produced by, from
        /// `QUESTION_SPACE_STRESS_TEST.md` §2.1.
        var primitive: MeasurementPrimitive {
            switch self {
            case .length, .angle, .ratio: return .landmarkMorphometry
            case .girth:                  return .girthAtLandmark
            case .area:                   return .areaPlanimetry
            case .colour:                 return .regionalColour
            case .texture:                return .textureStatistics
            case .count:                  return .blobDetection
            case .density:                return .densityPerArea
            case .grade:                  return .ordinalGrading
            case .contour:                return .silhouetteExtraction
            case .volume:                 return .volumeDifferencing
            }
        }

        var label: String {
            switch self {
            case .length:  return "length"
            case .girth:   return "girth"
            case .area:    return "area"
            case .angle:   return "angle"
            case .ratio:   return "ratio"
            case .colour:  return "colour"
            case .texture: return "texture"
            case .count:   return "count"
            case .density: return "density"
            case .grade:   return "grade"
            case .contour: return "shape"
            case .volume:  return "volume"
            }
        }
    }

    /// How the measurement must be made for two of them to be comparable.
    ///
    /// The corpus's framing, from `MEASUREMENT_COMPILER.md` §1:
    ///
    /// > the compiler's output is not an answer, it is a **protocol**. A
    /// > protocol that is 100% right once and 60% right on the re-ask is worse
    /// > than useless, because the metric it produces will change for reasons
    /// > unrelated to the body.
    struct CaptureProtocol: Codable, Sendable, Equatable, Hashable {
        /// Views required, e.g. `["front"]` or `["front", "left-three-quarter"]`.
        let views: [String]
        /// Whether a neutral facial expression is required.
        ///
        /// Nasolabial folds are expression-dependent, so a smiling capture and
        /// a neutral one differ by more than a year of ageing.
        let requiresNeutralExpression: Bool
        /// Whether the measurement needs true metric scale — the `MS` class,
        /// only 4 of 172 corpus questions. Everything else is scale-free or
        /// self-normalisable, which is why the metric-scale problem was
        /// deprioritised.
        let requiresMetricScale: Bool
        /// Hours since exercise, below which the reading is confounded.
        ///
        /// Acute exercise raises measured muscle thickness by around 10%, so a
        /// post-workout arm measurement is a measurement of the workout.
        let minimumHoursSinceExercise: Double?
        /// Local hours within which the capture must fall, for EPH targets.
        let requiredHourWindow: ClosedRange<Int>?

        init(
            views: [String] = ["front"],
            requiresNeutralExpression: Bool = false,
            requiresMetricScale: Bool = false,
            minimumHoursSinceExercise: Double? = nil,
            requiredHourWindow: ClosedRange<Int>? = nil
        ) {
            self.views = views
            self.requiresNeutralExpression = requiresNeutralExpression
            self.requiresMetricScale = requiresMetricScale
            self.minimumHoursSinceExercise = minimumHoursSinceExercise
            self.requiredHourWindow = requiredHourWindow
        }

        /// Capture friction, 1 (one casual selfie) to 5 (studio).
        ///
        /// Derived rather than stored, so it cannot drift out of step with the
        /// requirements that produce it.
        var friction: Int {
            var cost = 1
            cost += max(0, views.count - 1)
            if requiresNeutralExpression { cost += 1 }
            if requiresMetricScale { cost += 1 }
            if minimumHoursSinceExercise != nil { cost += 1 }
            if requiredHourWindow != nil { cost += 1 }
            return min(5, cost)
        }

        static let singleFrontalSelfie = CaptureProtocol()
    }

    let property: Property
    let target: TargetIdentity
    let unit: MeasurandUnit
    let stationarity: Stationarity
    let captureProtocol: CaptureProtocol

    init(
        property: Property,
        target: TargetIdentity,
        unit: MeasurandUnit,
        stationarity: Stationarity,
        captureProtocol: CaptureProtocol = .singleFrontalSelfie
    ) {
        self.property = property
        self.target = target
        self.unit = unit
        self.stationarity = stationarity
        self.captureProtocol = captureProtocol
    }

    // MARK: - Validation

    enum Invalidity: String, Sendable, Equatable, CustomStringConvertible {
        case unitNotAdmissibleForProperty
        case trackingIDOnNonIdentifiableTarget
        case lateralityOnUnpairedAnatomy
        case metricScaleWithPixelUnit

        var description: String {
            switch self {
            case .unitNotAdmissibleForProperty:
                return "the unit cannot express this property"
            case .trackingIDOnNonIdentifiableTarget:
                return "this target class has no individual identity, so a "
                    + "tracking identifier claims something that does not exist"
            case .lateralityOnUnpairedAnatomy:
                return "this anatomy has no left and right"
            case .metricScaleWithPixelUnit:
                return "a measurement in pixels cannot satisfy a metric-scale "
                    + "requirement"
            }
        }
    }

    /// Everything internally contradictory about this measurand.
    ///
    /// Returns all problems rather than the first, because a record built by
    /// copying another usually has several and fixing them one compile at a
    /// time is miserable.
    func validate() -> [Invalidity] {
        var problems: [Invalidity] = []

        if !property.admissibleUnits.contains(unit) {
            problems.append(.unitNotAdmissibleForProperty)
        }
        if target.trackingID != nil && !stationarity.supportsIndividualIdentity {
            problems.append(.trackingIDOnNonIdentifiableTarget)
        }
        // Note what is deliberately NOT required: a PER target does not have to
        // carry a tracking identifier.
        //
        // The first version of this file demanded one, on the reasoning that a
        // persistent target is an individual feature. That is wrong, and
        // VerifyQuestions found it on three corpus rows: "has my nose gotten
        // smaller", "is my canthal tilt positive", "has my midface gotten
        // longer" are all PER — the anatomy persists — and none of them is a
        // discrete feature needing an identifier. PER means the *target* is
        // stable, not that there is a lesion to follow.
        //
        // Nothing is lost by allowing both. `TargetIdentity.isSameTarget`
        // already refuses to merge a tracked feature with its untracked site,
        // which is the invariant the rejected rule was reaching for.
        if target.laterality != .midline && !target.anatomy.isPaired {
            problems.append(.lateralityOnUnpairedAnatomy)
        }
        if captureProtocol.requiresMetricScale && unit == .pixel {
            problems.append(.metricScaleWithPixelUnit)
        }
        return problems
    }

    var isValid: Bool { validate().isEmpty }

    /// Whether two measurands may be compared over time.
    ///
    /// Requires the same property, the same physical target, the same unit,
    /// and a stationarity class that permits it. All four, and the last one is
    /// the one nobody remembers.
    func isLongitudinallyComparable(with other: Measurand) -> Bool {
        property == other.property
            && unit == other.unit
            && target.isSameTarget(as: other.target)
            && stationarity.supportsLongitudinalComparison
            && other.stationarity.supportsLongitudinalComparison
    }

    /// The measurand for the other side of the body.
    ///
    /// The flagship contralateral comparison, expressed in one line — and
    /// unrepresentable before this type existed, which is what
    /// `STATE.md` meant by "the flagship feature is unrepresentable without it".
    var contralateral: Measurand? {
        guard let mirrored = target.contralateral else { return nil }
        return Measurand(
            property: property,
            target: mirrored,
            unit: unit,
            stationarity: stationarity,
            captureProtocol: captureProtocol)
    }

    var label: String {
        "\(target.label) \(property.label)"
    }
}

/// The fourteen measurement primitives, from
/// `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §2.1.
///
/// Reproduced as an enum so a question's primitive requirements can be checked
/// against what this app can actually do — `isImplemented` is the honest half,
/// and most of these are false.
enum MeasurementPrimitive: String, Codable, Sendable, CaseIterable, Equatable {
    /// P1 — find the same physical patch again.
    case roiRelocalisation = "P1"
    /// P2 — silhouette extraction and shape descriptors.
    case silhouetteExtraction = "P2"
    /// P3 — landmark set to angles and ratios.
    case landmarkMorphometry = "P3"
    /// P4 — regional colour statistics under illumination normalisation.
    case regionalColour = "P4"
    /// P5 — blob detection and counting inside a registered ROI.
    case blobDetection = "P5"
    /// P6 — area planimetry inside a registered ROI.
    case areaPlanimetry = "P6"
    /// P7 — texture and spatial-frequency statistics.
    case textureStatistics = "P7"
    /// P8 — density per unit area.
    case densityPerArea = "P8"
    /// P9 — girth at a landmark-defined height.
    case girthAtLandmark = "P9"
    /// P10 — volume or 3D surface differencing.
    case volumeDifferencing = "P10"
    /// P11 — ordinal photonumeric grading.
    case ordinalGrading = "P11"
    /// P12 — contemporaneous bilateral comparison.
    case bilateralComparison = "P12"
    /// P13 — temporal change detection with a negative-control region.
    case changeDetection = "P13"
    /// P14 — non-imaging modality.
    case nonImaging = "P14"

    /// Whether this app can actually do it today.
    ///
    /// The honest audit. Five of fourteen, and the two the corpus ranks highest
    /// — P12 bilateral comparison and P13 change detection with a control —
    /// are the ones being built now.
    var isImplemented: Bool {
        switch self {
        case .regionalColour, .textureStatistics, .blobDetection,
             .ordinalGrading, .bilateralComparison:
            return true
        case .roiRelocalisation, .silhouetteExtraction, .landmarkMorphometry,
             .areaPlanimetry, .densityPerArea, .girthAtLandmark,
             .volumeDifferencing, .changeDetection, .nonImaging:
            return false
        }
    }

    var label: String {
        switch self {
        case .roiRelocalisation:    return "finding the same patch again"
        case .silhouetteExtraction: return "outline shape"
        case .landmarkMorphometry:  return "angles and proportions"
        case .regionalColour:       return "colour in a region"
        case .blobDetection:        return "counting spots"
        case .areaPlanimetry:       return "measuring an area"
        case .textureStatistics:    return "surface texture"
        case .densityPerArea:       return "how many per area"
        case .girthAtLandmark:      return "girth"
        case .volumeDifferencing:   return "volume change"
        case .ordinalGrading:       return "grading on a clinical scale"
        case .bilateralComparison:  return "left versus right"
        case .changeDetection:      return "change over time"
        case .nonImaging:           return "something other than a photo"
        }
    }
}
