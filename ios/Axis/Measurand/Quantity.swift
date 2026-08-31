import Foundation

/// A magnitude, its unit, and its uncertainty — never a bare `Double`.
///
/// ## The rule
///
/// `brownfield/STATE.md`, uncontested next action 1:
///
/// > Carry uncertainty with every value.
///
/// Not "expose an uncertainty API". *Carry it*, on the value, so that a number
/// without one cannot be constructed and cannot travel. Every screen in this
/// app that shows a measurement is downstream of this type, and if the
/// uncertainty is an optional sidecar then the first screen written in a hurry
/// will drop it and every screen after that will copy the first.
///
/// So `Quantity` has no initialiser that omits uncertainty. Where it genuinely
/// is not known, that is `Uncertainty.unknown` — a case, stated, that
/// downstream code must handle — rather than a zero, which reads as *perfectly
/// measured*.
///
/// ## Why arithmetic is deliberately restricted
///
/// Adding two quantities in different dimensions is meaningless. Averaging two
/// ordinals is meaningless. Subtracting two pixel measurements from different
/// captures is meaningless. All three are one keystroke away if the type is a
/// `Double`, and all three produce a plausible number rather than an error.
///
/// The operators here return optionals for exactly those cases. That is
/// friction, and it is the point: a nil at the call site is the compiler
/// asking what you meant.
struct Quantity: Codable, Sendable, Equatable {

    /// How well the value is known.
    enum Uncertainty: Codable, Sendable, Equatable {
        /// Standard uncertainty — one standard error, in the value's own unit.
        ///
        /// The GUM's `u`. Preferred, because it composes: uncertainties in a
        /// sum add in quadrature, which `combined` implements.
        case standard(Double)

        /// A symmetric interval, in the value's own unit.
        ///
        /// For measurements whose error is not usefully Gaussian — a
        /// smallest-detectable-change bound, or a published limit of agreement.
        case interval(halfWidth: Double, confidence: Double)

        /// Genuinely not known.
        ///
        /// Distinct from zero, which claims a perfect measurement. This is the
        /// honest state for most of what this app computes today, and it is a
        /// case rather than a `nil` so that a `switch` over it has to say what
        /// happens.
        case unknown

        /// One standard error, where that can be derived.
        ///
        /// An interval is converted assuming normality, which is an assumption
        /// and is documented as one: dividing a 95% half-width by 1.96 is only
        /// right if the interval came from a normal distribution, and for a
        /// small-sample limit of agreement it is approximate.
        var standardError: Double? {
            switch self {
            case .standard(let value):
                return value
            case .interval(let halfWidth, let confidence):
                let z = StatsDistribution.normalQuantile(1 - (1 - confidence) / 2)
                guard z > 0 else { return nil }
                return halfWidth / z
            case .unknown:
                return nil
            }
        }

        var isKnown: Bool {
            if case .unknown = self { return false }
            return true
        }
    }

    let value: Double
    let unit: MeasurandUnit
    let uncertainty: Uncertainty

    init(_ value: Double, _ unit: MeasurandUnit, uncertainty: Uncertainty) {
        self.value = value
        self.unit = unit
        self.uncertainty = uncertainty
    }

    /// A value whose uncertainty nobody has established.
    ///
    /// Named rather than defaulted so that it is visible at the call site.
    /// `Quantity(4.2, .millimetre)` would read as a measurement; this reads as
    /// what it is.
    static func unmeasuredUncertainty(_ value: Double, _ unit: MeasurandUnit) -> Quantity {
        Quantity(value, unit, uncertainty: .unknown)
    }

    // MARK: - Presentation

    /// How many decimal places are justified by the uncertainty.
    ///
    /// A value of 42.3178 with a standard error of 0.5 should be shown as 42.3.
    /// Printing the rest is a claim to precision that is not there, and it is
    /// the single most common way a measurement app looks more rigorous than it
    /// is. Falls back to 1 place when the uncertainty is unknown, rather than
    /// to the full float.
    var justifiedDecimals: Int {
        guard let error = uncertainty.standardError, error > 0 else { return 1 }
        // One significant figure of the uncertainty sets the last shown digit.
        let magnitude = floor(log10(error))
        return max(0, min(4, Int(-magnitude)))
    }

    /// The value alone, rounded to the precision the uncertainty justifies.
    var displayValue: String {
        String(format: "%.\(justifiedDecimals)f", value)
    }

    /// Value and unit.
    var displayString: String {
        let symbol = unit.symbol
        return symbol.isEmpty ? displayValue : "\(displayValue)\(symbol.hasPrefix("per") ? " " : "")\(symbol)"
    }

    /// Value, unit and uncertainty, for anywhere the error matters.
    var fullString: String {
        switch uncertainty {
        case .standard(let error):
            return "\(displayString) ± \(String(format: "%.\(justifiedDecimals)f", error))"
        case .interval(let halfWidth, let confidence):
            return "\(displayString) ± \(String(format: "%.\(justifiedDecimals)f", halfWidth))"
                + " (\(Int(confidence * 100))%)"
        case .unknown:
            return "\(displayString) (error not established)"
        }
    }

    // MARK: - Conversion

    func converted(to other: MeasurandUnit) -> Quantity? {
        guard let converted = unit.convert(value, to: other) else { return nil }
        let scale = other.toCanonical.flatMap { into in
            unit.toCanonical.map { from in from / into }
        } ?? 1
        let scaledUncertainty: Uncertainty
        switch uncertainty {
        case .standard(let error):
            scaledUncertainty = .standard(error * scale)
        case .interval(let halfWidth, let confidence):
            scaledUncertainty = .interval(halfWidth: halfWidth * scale, confidence: confidence)
        case .unknown:
            scaledUncertainty = .unknown
        }
        return Quantity(converted, other, uncertainty: scaledUncertainty)
    }

    // MARK: - Arithmetic

    /// Sum, when the units are commensurable. Uncertainties add in quadrature.
    ///
    /// Nil when the dimensions differ, when either unit has no conversion, or
    /// when the unit does not support arithmetic at all.
    static func + (lhs: Quantity, rhs: Quantity) -> Quantity? {
        combine(lhs, rhs) { $0 + $1 }
    }

    static func - (lhs: Quantity, rhs: Quantity) -> Quantity? {
        combine(lhs, rhs) { $0 - $1 }
    }

    private static func combine(
        _ lhs: Quantity,
        _ rhs: Quantity,
        _ operation: (Double, Double) -> Double
    ) -> Quantity? {
        guard lhs.unit.supportsArithmetic, rhs.unit.supportsArithmetic else { return nil }
        guard let right = rhs.converted(to: lhs.unit) else { return nil }
        return Quantity(
            operation(lhs.value, right.value),
            lhs.unit,
            uncertainty: quadrature(lhs.uncertainty, right.uncertainty))
    }

    /// Independent errors add in quadrature. If either is unknown the result is
    /// unknown — an error you cannot bound does not become boundable by being
    /// added to one you can.
    static func quadrature(_ a: Uncertainty, _ b: Uncertainty) -> Uncertainty {
        guard let left = a.standardError, let right = b.standardError else { return .unknown }
        return .standard((left * left + right * right).squareRoot())
    }

    /// Scale by a dimensionless factor.
    static func * (lhs: Quantity, factor: Double) -> Quantity? {
        guard lhs.unit.supportsArithmetic else { return nil }
        let scaled: Uncertainty
        switch lhs.uncertainty {
        case .standard(let error):
            scaled = .standard(abs(error * factor))
        case .interval(let halfWidth, let confidence):
            scaled = .interval(halfWidth: abs(halfWidth * factor), confidence: confidence)
        case .unknown:
            scaled = .unknown
        }
        return Quantity(lhs.value * factor, lhs.unit, uncertainty: scaled)
    }

    /// Ratio of two commensurable quantities, which is dimensionless.
    ///
    /// The relative uncertainties add in quadrature, which is the standard
    /// first-order propagation and is exact enough while both are small
    /// relative to their values.
    static func / (lhs: Quantity, rhs: Quantity) -> Quantity? {
        guard lhs.unit.supportsArithmetic, rhs.unit.supportsArithmetic else { return nil }
        guard let right = rhs.converted(to: lhs.unit), right.value != 0 else { return nil }
        let ratio = lhs.value / right.value

        guard let leftError = lhs.uncertainty.standardError,
              let rightError = right.uncertainty.standardError,
              lhs.value != 0 else {
            return Quantity(ratio, .ratio, uncertainty: .unknown)
        }
        let relative = ((leftError / lhs.value) * (leftError / lhs.value)
            + (rightError / right.value) * (rightError / right.value)).squareRoot()
        return Quantity(ratio, .ratio, uncertainty: .standard(abs(ratio) * relative))
    }

    // MARK: - Comparison

    /// Whether two quantities differ by more than their combined uncertainty.
    ///
    /// The question every screen is really asking. Returns nil rather than a
    /// Bool when either uncertainty is unknown, because "we cannot tell" is a
    /// third answer and collapsing it into `false` would report every
    /// unmeasured difference as "no change".
    func differsFrom(_ other: Quantity, confidence: Double = 0.95) -> Bool? {
        guard unit.supportsArithmetic, let converted = other.converted(to: unit) else { return nil }
        guard let difference = self - converted,
              let error = difference.uncertainty.standardError, error > 0 else { return nil }
        let z = StatsDistribution.normalQuantile(1 - (1 - confidence) / 2)
        return abs(difference.value) > z * error
    }
}
