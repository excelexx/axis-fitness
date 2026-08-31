import Foundation

/// Units, in UCUM.
///
/// ## Why this file exists
///
/// `brownfield/STATE.md`, uncontested next action 1:
///
/// > Replace the `'index'|'ratio'` non-units with UCUM.
///
/// And `expansion/MISSING_CATEGORIES_AND_SATURATION.md` on why that is not
/// bookkeeping: UCUM "would force that admission" — the admission being that a
/// quantity called an "index" has no defined measurand at all. A field typed
/// `'index' | 'ratio'` accepts anything, so it never fails, so nobody ever has
/// to say what was measured. That is how a product accumulates numbers nobody
/// can interpret.
///
/// The rule this file enforces is narrow and load-bearing: **a value cannot
/// exist without a unit**, and two values cannot be compared unless their units
/// are commensurable.
///
/// ## Scope
///
/// This is not a full UCUM implementation — UCUM is a grammar with prefixes,
/// exponents and arbitrary products, and implementing it would be weeks of work
/// for an app that measures about a dozen kinds of thing. What is here is the
/// closed set this product actually uses, each carrying its real UCUM code so
/// an exported `Observation` is valid FHIR and so the set can be widened later
/// without a migration.
///
/// Where this product measures something with no defensible unit, the answer is
/// `.arbitrary` or `.ordinal` — and both are deliberately awkward to compare,
/// because they should be.
enum MeasurandUnit: String, Codable, Sendable, CaseIterable, Equatable {

    // MARK: - Length

    /// UCUM `mm`.
    case millimetre = "mm"
    /// UCUM `cm`.
    case centimetre = "cm"
    /// UCUM `[pixel]` — not a real UCUM code, and that is the point.
    ///
    /// Pixels are not a physical unit: the same pixel count is a different
    /// length at a different distance, on a different lens, at a different
    /// resolution. A quantity in pixels is meaningful only within one capture,
    /// and `MeasurandUnit.isPhysical` returns false for it so a longitudinal comparison
    /// cannot silently be built on one.
    case pixel = "[pixel]"

    // MARK: - Area and volume

    /// UCUM `mm2`.
    case squareMillimetre = "mm2"
    /// UCUM `cm2`.
    case squareCentimetre = "cm2"
    /// UCUM `mL`.
    case millilitre = "mL"

    // MARK: - Angle

    /// UCUM `deg`.
    case degree = "deg"
    /// UCUM `rad`.
    case radian = "rad"

    // MARK: - Mass

    /// UCUM `kg`.
    case kilogram = "kg"

    // MARK: - Dimensionless

    /// UCUM `1` — a true ratio of two commensurable quantities.
    ///
    /// Distinct from `.arbitrary`: a ratio has a defined numerator and
    /// denominator and can be reasoned about. `shoulderWidth / waistWidth` is a
    /// ratio. A "skin health score" is not.
    case ratio = "1"

    /// UCUM `%`.
    case percent = "%"

    /// UCUM `/mm2` — count per unit area, for density measures.
    case perSquareMillimetre = "/mm2"

    /// UCUM `{count}` — a pure count of discrete things.
    case count = "{count}"

    // MARK: - The honest escape hatches

    /// A position on a named ordinal scale.
    ///
    /// The `metric: O` class in `QUESTION_SPACE_STRESS_TEST.md`: about twenty
    /// of the 172 corpus questions have no defensible continuous metric and
    /// only a validated photonumeric scale. An ordinal is not a number you may
    /// average, subtract or take a percentage of, and `MeasurandUnit.supportsArithmetic`
    /// returns false so the type system says so.
    case ordinal = "{ordinal}"

    /// A number with no defined measurand.
    ///
    /// Present so that legacy values can be *represented*, not so that new ones
    /// can be created. Everything the product computes today that used to be
    /// called an "index" lands here until someone defines what it measures,
    /// which is the admission UCUM was adopted to force.
    case arbitrary = "{arbitrary}"

    // MARK: - Properties

    /// What kind of thing this unit measures. Two quantities may only be
    /// compared or combined when their dimensions match.
    var dimension: Dimension {
        switch self {
        case .millimetre, .centimetre, .pixel:      return .length
        case .squareMillimetre, .squareCentimetre:  return .area
        case .millilitre:                           return .volume
        case .degree, .radian:                      return .angle
        case .kilogram:                             return .mass
        case .ratio, .percent:                      return .dimensionless
        case .perSquareMillimetre:                  return .density
        case .count:                                return .count
        case .ordinal:                              return .ordinal
        case .arbitrary:                            return .arbitrary
        }
    }

    enum Dimension: String, Codable, Sendable, Equatable {
        case length, area, volume, angle, mass, dimensionless, density, count
        /// A position on a scale. Not a magnitude.
        case ordinal
        /// Unknown. Comparable with nothing, including itself.
        case arbitrary
    }

    /// Whether this unit denotes a real physical quantity.
    ///
    /// False for pixels, ordinals and arbitrary values. A longitudinal claim
    /// built on a non-physical unit is only valid within a single capture
    /// session, and `Quantity` refuses to make one.
    var isPhysical: Bool {
        switch self {
        case .pixel, .ordinal, .arbitrary: return false
        default: return true
        }
    }

    /// Whether values in this unit may be added, subtracted or averaged.
    ///
    /// False for ordinals — the interval between grade 2 and grade 3 on a
    /// photonumeric scale is not the interval between 3 and 4, so their mean is
    /// not a grade. Also false for arbitrary, which has no defined operations
    /// at all.
    var supportsArithmetic: Bool {
        switch self {
        case .ordinal, .arbitrary: return false
        default: return true
        }
    }

    /// How this unit reads in a sentence.
    var symbol: String {
        switch self {
        case .millimetre:           return "mm"
        case .centimetre:           return "cm"
        case .pixel:                return "px"
        case .squareMillimetre:     return "mm²"
        case .squareCentimetre:     return "cm²"
        case .millilitre:           return "mL"
        case .degree:               return "°"
        case .radian:               return "rad"
        case .kilogram:             return "kg"
        case .ratio:                return ""
        case .percent:              return "%"
        case .perSquareMillimetre:  return "per mm²"
        case .count:                return ""
        case .ordinal:              return "grade"
        case .arbitrary:            return ""
        }
    }

    /// The UCUM code, for a FHIR `Observation.valueQuantity`.
    var ucum: String { rawValue }

    /// The UCUM code system URI, required alongside the code in FHIR.
    static let ucumSystem = "http://unitsofmeasure.org"

    // MARK: - Conversion

    /// The factor to multiply by to reach this dimension's canonical unit.
    ///
    /// Canonical is mm, mm², mL, degrees, kg. Nil where conversion is not
    /// defined — pixels have no fixed length, ordinals have no magnitude.
    var toCanonical: Double? {
        switch self {
        case .millimetre:           return 1
        case .centimetre:           return 10
        case .pixel:                return nil
        case .squareMillimetre:     return 1
        case .squareCentimetre:     return 100
        case .millilitre:           return 1
        case .degree:               return 1
        case .radian:               return 180 / Double.pi
        case .kilogram:             return 1
        case .ratio:                return 1
        case .percent:              return 0.01
        case .perSquareMillimetre:  return 1
        case .count:                return 1
        case .ordinal:              return nil
        case .arbitrary:            return nil
        }
    }

    /// Whether a value in this unit can be converted into `other`.
    ///
    /// Requires the same dimension *and* a defined canonical factor for both.
    /// Two quantities both in pixels have the same dimension and still cannot be
    /// converted, because there is no fixed relationship — which is the correct
    /// answer and the reason this is not just a dimension check.
    func isConvertible(to other: MeasurandUnit) -> Bool {
        dimension == other.dimension && toCanonical != nil && other.toCanonical != nil
    }

    /// Convert a magnitude from this unit to another, or nil.
    func convert(_ value: Double, to other: MeasurandUnit) -> Double? {
        guard isConvertible(to: other),
              let from = toCanonical, let into = other.toCanonical, into != 0 else {
            return nil
        }
        return value * from / into
    }

    /// The canonical unit for a dimension, where one exists.
    static func canonical(for dimension: Dimension) -> MeasurandUnit? {
        switch dimension {
        case .length:           return .millimetre
        case .area:             return .squareMillimetre
        case .volume:           return .millilitre
        case .angle:            return .degree
        case .mass:             return .kilogram
        case .dimensionless:    return .ratio
        case .density:          return .perSquareMillimetre
        case .count:            return .count
        case .ordinal, .arbitrary: return nil
        }
    }
}
