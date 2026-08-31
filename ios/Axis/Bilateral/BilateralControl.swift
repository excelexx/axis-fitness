import Foundation

/// The other region pairs, used as a negative control for the one being judged.
///
/// ## Why this file exists, and what failed without it
///
/// The first version of this module took its noise floor for colour and texture
/// from `BilateralIllumination` — the spread of *brightness* residuals across
/// region pairs. That is a fine estimate of what the lighting correction leaves
/// behind and a bad estimate of anything else, and the verifier caught it
/// immediately: `SkinFixture` draws a face that is symmetric to the pixel apart
/// from a fine random surface grain, and the engine reported a texture
/// asymmetry on **all five** region pairs.
///
/// Nothing was wrong with the lighting estimate. The problem was that roughness
/// is a variance statistic over a few thousand pixels, so its own sampling noise
/// is far larger than the noise in a regional brightness mean, and borrowing one
/// figure for the other understated the floor by roughly an order of magnitude.
/// A brightness-derived floor cannot police a texture statistic, and the failure
/// mode is the worst available: confident findings on a face with nothing wrong
/// with it.
///
/// ## The fix, which is the same idea generalised
///
/// Judge every measurement against the spread of *that same measurement* across
/// the region pairs that share the frame but not the condition. Five cheek-like
/// pairs measured the same way in the same photograph give a direct reading of
/// how much this statistic wobbles here, on this face, at this resolution —
/// without any assumption about which statistic it is.
///
/// That is `P13`'s negative-control region turned sideways: `ChangeReport` uses
/// a region expected not to change over *time*; this uses regions expected to
/// share the capture but not the finding. It needs no reference value, which
/// matters because `BilateralNorms.bilateralTestRetest` does not exist.
///
/// ## What the median costs, and why it is still right
///
/// The centre of the paired differences is removed before anything is judged.
/// A median rather than a mean, so one genuinely affected pair cannot drag the
/// centre toward itself and erase its own evidence.
///
/// But removing the centre removes real signal too. A person who is genuinely
/// more sun-damaged down one whole side — the driving-side question, `G04` in
/// the corpus — has an effect on every pair at once, and that is exactly what a
/// key light also does. From one frame the two are not separable, and pretending
/// otherwise would be inventing the answer.
///
/// So the global component is not discarded. It is reported, as its own thing,
/// with the ambiguity attached: *one whole side reads higher, and a single
/// photograph cannot tell you whether that is your skin or the room.* That is
/// the honest answer to `G04`, and it is more useful than either silence or a
/// false attribution.
struct BilateralControl: Sendable {

    /// Fewest pairs from which a centre and a spread can be estimated.
    ///
    /// **Four, raised from three by measurement.** The argument for three was
    /// that the median of three values is the middle one, so a single affected
    /// pair cannot be it. That is true and insufficient: promoting a different
    /// value into the middle also moves the median, and when the unaffected
    /// pairs are themselves widely spread it moves a long way.
    ///
    /// Caught by a positive control on a real photograph. Reddening one cheek
    /// on a three-pair face moved the control's centre from −0.47 to −0.90 —
    /// the centre followed the injection — leaving a residual of 0.08 against a
    /// floor of 0.12, so a deliberately injected flush was reported as
    /// indistinguishable. With four pairs the median is the mean of the two
    /// middle values and one affected pair cannot be either of them.
    ///
    /// Seven of the nine faces in the reference sample carry four usable pairs,
    /// so this costs coverage on the frames where a cheek was out of view —
    /// which are the frames where a cheek comparison was worth least anyway.
    static let minimumPairs = 4

    let measure: BilateralMeasure
    /// Every pair's fractional difference, keyed by label, and the support it
    /// rested on.
    ///
    /// Kept rather than reduced immediately, because the centre and spread a
    /// given pair is judged against are computed **without that pair** — see
    /// `statistics(excluding:)`.
    let samples: [(label: String, difference: Double, support: Int)]
    /// The centre of the paired differences — the whole-side component, which
    /// a single frame cannot attribute to the person rather than the capture.
    let global: Double
    /// Robust spread of the differences about that centre, at
    /// `referenceSupport` pixels. The floor for a pair of typical size.
    let spread: Double
    /// How many pairs it rests on.
    let pairs: Int
    /// The median per-pair support the spread was measured at.
    ///
    /// Carried because the pairs are **not** exchangeable and the first version
    /// of this assumed they were. A crow's-feet patch is a fraction of the size
    /// of a cheek, and a statistic computed over fewer pixels is noisier by
    /// construction — so a single spread taken across all five pairs is too
    /// tight for the small ones and too loose for the large ones. It read as
    /// two spurious texture findings on a face drawn perfectly symmetric,
    /// always on the two smallest regions.
    let referenceSupport: Int

    var available: Bool { pairs >= Self.minimumPairs }

    /// What one pair's difference is once the whole-side component is removed.
    func residual(_ fractionalDifference: Double) -> Double {
        fractionalDifference - global
    }

    /// The centre and spread a named pair should be judged against: the same
    /// statistics, computed over every *other* pair.
    ///
    /// ## Why leave-one-out, and what it fixed
    ///
    /// A pair judged against a spread it contributed to is judged against a
    /// spread it inflated, so a large single-region effect partly hides itself.
    /// The effect is not subtle. Injecting a visible flush into one cheek of a
    /// real photograph raised the control's spread from 0.035 to 0.128 — the
    /// injection nearly quadrupled the floor it then had to clear, and scraped
    /// over it by four percent before vanishing under a six percent exposure
    /// change.
    ///
    /// Excluding the pair under judgement is the standard remedy and the
    /// premise of the control already implies it: the other pairs share the
    /// frame *but not the condition*. A pair cannot be its own control.
    ///
    /// Falls back to the all-pairs statistics when there are too few others to
    /// estimate from, which `available` already prevents in practice.
    func statistics(excluding label: String) -> (centre: Double, spread: Double) {
        let others = samples.filter { $0.label != label }.map(\.difference)
        guard others.count >= Self.minimumPairs - 1 else { return (global, spread) }
        let centre = Self.median(others)
        let deviations = others.map { abs($0 - centre) }
        return (centre, Self.median(deviations) * 1.4826)
    }

    /// The floor a named pair of a given size should clear.
    func floor(for label: String, support: Int) -> Double {
        let leaveOneOut = statistics(excluding: label).spread
        let base = Swift.max(leaveOneOut, measure.irreducibleFloor)
        guard support > 0, referenceSupport > 0 else { return base }
        let scale = (Double(referenceSupport) / Double(support)).squareRoot()
        return Swift.max(base * Swift.min(scale, 4.0), measure.irreducibleFloor)
    }

    /// The residual for a named pair, against the centre of the others.
    func residual(_ fractionalDifference: Double, for label: String) -> Double {
        fractionalDifference - statistics(excluding: label).centre
    }

    /// Build a control from every paired reading of one measure.
    ///
    /// Readings whose fractional difference is undefined — a pair whose two
    /// sides average to nothing — are dropped rather than counted as zero. A
    /// zero difference is evidence of symmetry; a missing one is not, and
    /// letting it in would shrink the spread with pairs that were never
    /// measured.
    static func from(readings: [BilateralReading], measure: BilateralMeasure) -> BilateralControl {
        let usable = readings.filter { $0.measure == measure && $0.comparableDifference != nil }
        let differences = usable.compactMap(\.comparableDifference)

        let samples = usable.compactMap { reading -> (label: String, difference: Double, support: Int)? in
            guard let difference = reading.comparableDifference else { return nil }
            return (reading.label, difference,
                    Swift.min(reading.negativeSupport, reading.positiveSupport))
        }

        guard differences.count >= minimumPairs else {
            return BilateralControl(
                measure: measure, samples: samples, global: 0, spread: .infinity,
                pairs: differences.count, referenceSupport: 0)
        }

        let centre = median(differences)
        let deviations = differences.map { abs($0 - centre) }
        // 1.4826 puts a median absolute deviation on the same scale as a
        // standard deviation for normally distributed values, which is what
        // combining it in quadrature with the pose term assumes.
        let spread = median(deviations) * 1.4826

        // The binding support for a pair is its smaller side: a comparison is
        // only as well-sampled as its worse-sampled half.
        let supports = usable.map { Double(Swift.min($0.negativeSupport, $0.positiveSupport)) }

        return BilateralControl(
            measure: measure,
            samples: samples,
            global: centre,
            spread: spread,
            pairs: differences.count,
            referenceSupport: Int(median(supports).rounded()))
    }

    /// The floor a spread of exactly zero should still impose.
    ///
    /// Five pairs can agree to more decimal places than the measurement
    /// deserves — on a synthetic fixture they very nearly do — and a literal
    /// zero floor would make every difference above the last bit a finding.
    /// This is the smallest fractional difference the module will ever call
    /// real, whatever the control says.
    ///
    /// **Measured, and it replaced a guess.** It was 0.01, reasoned from
    /// 8-bit quantisation and never checked. Running the pipeline over real
    /// photographs and their mirrors — an independent re-detection of the same
    /// face under the same light — put the drift of a plain re-measurement well
    /// above it, so the floor sat *below* the noise of measuring the same face
    /// twice, which is precisely the job it existed to do and was not doing.
    ///
    /// Now delegated to `BilateralMeasure.irreducibleFloor`, because the units
    /// differ per measurement: a log-domain index is compared by subtraction
    /// and a geometric quantity by ratio, so one constant cannot serve both.
    /// This remains as the fractional default for anything without a
    /// measurement in hand.
    ///
    /// See `BilateralNorms.bilateralTestRetest`, including why it is a lower
    /// bound and must only ever be used to refuse a finding.
    static let irreducibleFloor = 0.040

    /// The floor this control implies for a pair of typical size.
    var floor: Double { Swift.max(spread, measure.irreducibleFloor) }

    /// The floor for a pair resting on `support` pixels.
    ///
    /// Both statistics this module compares are estimated from a sample of
    /// pixels, and both have a sampling error that falls as the square root of
    /// the sample: the standard error of a mean is `σ/√n`, and of a standard
    /// deviation `σ/√(2n)`. Either way the *relative* error scales as `1/√n`,
    /// so a pair a quarter the size of the reference deserves a floor twice as
    /// wide.
    ///
    /// Clamped at both ends. A pair far larger than the reference does not earn
    /// an arbitrarily small floor — the control's own precision runs out, and
    /// `irreducibleFloor` is where. A pair far smaller is capped at four times
    /// the reference floor rather than allowed to grow without limit, because
    /// past that the honest answer is that the region is too small to compare
    /// at all, which `SkinRegionMap.isUsable` has already decided.
    func floor(forSupport support: Int) -> Double {
        guard support > 0, referenceSupport > 0 else { return floor }
        let scale = (Double(referenceSupport) / Double(support)).squareRoot()
        return Swift.max(floor * Swift.min(scale, 4.0), measure.irreducibleFloor)
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let middle = sorted.count / 2
        return sorted.count % 2 == 1
            ? sorted[middle]
            : (sorted[middle - 1] + sorted[middle]) / 2
    }
}

extension BilateralControl: Equatable {
    /// Compared on the reduced statistics rather than the raw samples: two
    /// controls that agree about the centre, the spread and the support agree
    /// about every judgement they will make.
    static func == (lhs: BilateralControl, rhs: BilateralControl) -> Bool {
        lhs.measure == rhs.measure && lhs.global == rhs.global
            && lhs.spread == rhs.spread && lhs.pairs == rhs.pairs
            && lhs.referenceSupport == rhs.referenceSupport
    }
}

/// A whole-side difference that one photograph cannot attribute.
///
/// Reported alongside the per-pair findings rather than folded into them,
/// because it answers a different question and carries a different certainty.
struct BilateralGlobalFinding: Equatable, Sendable {
    let measure: BilateralMeasure
    /// The signed whole-side component, as a fraction.
    let magnitude: Double
    let larger: BilateralSide
    /// Whether the capture's own evidence points at the lighting.
    ///
    /// When the brightness tilt across the face runs the same way and is large
    /// enough to explain the difference, the room is the likelier author and
    /// saying so is more useful than a symmetrical shrug.
    let lightingIsPlausible: Bool

    func sentence(subject: BilateralSubject) -> String {
        let side = subject.name(for: larger)
        let percent = magnitude.magnitude * 100
        let size = percent < 1 ? "slightly" : "about \(Int(percent.rounded()))%"

        if lightingIsPlausible {
            return "\(side.prefix(1).uppercased() + side.dropFirst()) reads "
                + "\(size) higher across the whole face — but the light was "
                + "also stronger on that side by about as much, so this is "
                + "more likely the room than you. A photo taken with even "
                + "light on both sides would settle it."
        }
        return "\(side.prefix(1).uppercased() + side.dropFirst()) reads \(size) "
            + "higher across the whole face rather than in one place. A single "
            + "photograph cannot separate a whole-side difference in you from a "
            + "whole-side difference in the lighting, so Axis will not claim "
            + "which this is."
    }
}
