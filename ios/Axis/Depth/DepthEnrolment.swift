import Foundation

/// Three scans, forty seconds, and the first real noise floor this app has had.
///
/// ## Why this is the highest-value thing depth unlocks
///
/// `brownfield/STATE.md` has said for its whole life that the highest-value
/// work left is to take a real reading, and that the instruments "need only
/// ordinary use over a fortnight". They have not got one. Every measurement in
/// this app still carries `hasGroundedNoiseModel == false`, and every
/// repeatability field in the corpus still reads `NOT MEASURED`.
///
/// The reason is not neglect. It is that the noise floor has to come from
/// repeat captures of an unchanged person, and asking someone to repeat a
/// photograph — under matched lighting, at a matched distance, with a matched
/// expression — is a lot to ask often enough to accumulate pairs. The harvest
/// asks rarely and politely for exactly that reason, and rarely times a small
/// number is a smaller number.
///
/// A depth scan changes the arithmetic. It is two seconds, clothed, in whatever
/// light happens to be there, and it is metric — so three of them in one
/// session is a forty-second interaction rather than an imposition, and the
/// spread between them is the instrument's own error with the person held
/// constant. That is a noise floor measured directly rather than inferred.
///
/// ## What is being estimated, precisely
///
/// Two captures of an unchanged face differ by measurement error alone. If a
/// single capture has standard deviation σ, their difference has standard
/// deviation σ√2 — so σ is the observed difference divided by √2, and the
/// smallest change worth reporting at 95% confidence is 1.96·√2·σ, which is
/// 1.96 times the observed difference. That is Weir's formulation of the
/// standard error of measurement and the minimal detectable change
/// (doi:10.1519/15184.1), applied to a surface rather than a scalar.
///
/// ## What this measurement is NOT
///
/// **It is a within-session floor.** Everything about the person and the room
/// is held constant across forty seconds: the same light, the same distance,
/// the same skin, the same hour. Between two scans a month apart, none of that
/// holds, and the true floor is larger by a factor nobody here has measured.
/// `EnrolmentNoiseFloor.betweenDayInflation` exists to express that factor and
/// is an assumption, not a measurement.
///
/// So this floor licenses one thing — it tells a person how much Axis wobbles
/// when nothing has changed — and it does not license calling a month-old
/// difference a change. `DepthValidation` keeps that gate shut, and a test
/// asserts it stays shut even when handed one of these estimates.
enum DepthEnrolment {

    /// The measurand whose floor this establishes.
    ///
    /// A length, of the whole face, on the midline, in millimetres. The key
    /// `PlanRunner.noiseKey` builds from it is `length.wholeFace.M`, which is
    /// the same key space `MeasurementStore.Record.noise` uses — so the floor
    /// lands where the rest of the app already looks for one, rather than in a
    /// second dictionary keyed by something else.
    ///
    /// `requiresNeutralExpression` and `requiresMetricScale` are both true and
    /// both enforced upstream: `ExpressionGate` refuses a mismatched pair and
    /// `FacePose.from` refuses a transform carrying scale.
    static let surfaceMeasurand = Measurand(
        property: .length,
        target: TargetIdentity(anatomy: .wholeFace, laterality: .midline),
        unit: .millimetre,
        stationarity: .globalShape,
        captureProtocol: Measurand.CaptureProtocol(
            views: ["front"],
            requiresNeutralExpression: true,
            requiresMetricScale: true))

    /// The key this floor is filed under.
    ///
    /// Must equal `PlanRunner.noiseKey(for: surfaceMeasurand)`. It is spelled
    /// out here rather than computed by calling that function, because
    /// `PlanRunner` reaches the whole plan-and-corpus stack and this module is
    /// checked by a gate that compiles in under two seconds — a gate that stops
    /// being fast stops being run.
    ///
    /// That is one string duplicated in two places, which is the shape of
    /// defect this codebase has been bitten by before, so it is not left to
    /// discipline: `DepthEnrolmentTests` asserts the two are equal, in the
    /// Xcode suite where both exist. If `noiseKey`'s format ever changes, that
    /// test fails rather than every stored floor silently orphaning itself.
    static var surfaceNoiseKey: String {
        "\(surfaceMeasurand.property.rawValue)"
            + ".\(surfaceMeasurand.target.anatomy.rawValue)"
            + ".\(surfaceMeasurand.target.laterality.rawValue)"
    }

    /// A recorded limitation, not an omission.
    ///
    /// Symmetry has its own noise and it is measured below, but it is not
    /// persisted as a second `PersonalNoise.Estimate`, because
    /// `PlanRunner.noiseKey` is `property.anatomy.laterality` and both
    /// quantities are a length of the whole face on the midline. They would
    /// collide, and the second one written would silently overwrite the first —
    /// the same class of defect as filing judge records under a name nothing
    /// reads back. Widening the key is a change to a shared function and is not
    /// made here as a side effect of a depth feature.
    static let symmetryFloorNotPersistedNote =
        "Symmetry's own floor is measured and shown but not persisted: it would collide "
        + "with the surface floor under PlanRunner.noiseKey, which cannot distinguish two "
        + "whole-face midline lengths."

    /// Directly measured repeatability of the surface comparison.
    struct SurfaceRepeatability: Equatable, Sendable {
        let pairCount: Int
        /// Mean, over pairs, of the per-vertex RMS difference. Millimetres.
        let meanDifferenceMillimetres: Double
        let worstPairMillimetres: Double
        /// σ of a single capture: the observed difference over √2.
        let singleCaptureSigmaMillimetres: Double
        /// 1.96·√2·σ. A difference smaller than this is not distinguishable
        /// from Axis measuring the same face twice.
        let smallestDetectableChangeMillimetres: Double

        /// Pooled over the whole surface, and that is a real limitation.
        ///
        /// Noise is not uniform across a face mesh: a vertex at the silhouette
        /// is interpolated from a grazing view and a vertex on the cheek is
        /// measured head-on. One number for the whole surface averages a good
        /// region with a bad one, so a change in a quiet region is judged
        /// against noise that mostly came from elsewhere. Per-region floors are
        /// the right answer and need a region map this module does not have.
        static let pooledOverSurfaceCaveat =
            "This is one number for the whole face. Depth noise is larger near the "
            + "edges than on the cheeks, so it averages a well-measured region with a "
            + "poorly-measured one."
    }

    struct Outcome: Equatable, Sendable {
        /// Keyed as `PlanRunner.noiseKey` builds it, ready for
        /// `MeasurementStore.Record.noise`.
        let estimate: PersonalNoise.Estimate
        let surface: SurfaceRepeatability
        /// Spread of the symmetry reading across the session, millimetres.
        ///
        /// Measured, shown, not persisted — see `symmetryFloorNotPersistedNote`.
        let symmetrySpreadMillimetres: Double?
        let captureCount: Int
        let span: TimeInterval
    }

    enum Failure: Error, Equatable, Sendable {
        case tooFewCaptures(have: Int, need: Int)
        /// The session ran too long to call the person unchanged.
        case sessionTooLong(seconds: TimeInterval, limit: TimeInterval)
        /// Two captures came too close together to be independent.
        ///
        /// Consecutive frames of one continuous track share most of their
        /// error, so pairing them measures the tracker's smoothing rather than
        /// the instrument's repeatability — and produces a floor that is far
        /// too small, which is the dangerous direction.
        case capturesTooClose(seconds: TimeInterval, minimum: TimeInterval)
        /// At least one pair could not be compared at all.
        case incomparable([String])

        var message: String {
            switch self {
            case .tooFewCaptures(let have, let need):
                return "Axis needs \(need) scans to work this out and has \(have)."
            case .sessionTooLong:
                return "These scans were spread over too long to be sure nothing about "
                    + "you changed in between. Try again, one after another."
            case .capturesTooClose:
                return "Those were taken too quickly after each other to count as "
                    + "separate measurements. Lower the phone between each one."
            case .incomparable(let reasons):
                return reasons.first ?? "Those scans could not be compared to each other."
            }
        }
    }

    /// The 95% coverage factor on a normal difference.
    ///
    /// 1.96 rather than 2. The rounder number is common and inflates the
    /// smallest detectable change by 2%, which is in the safe direction but is
    /// still a number nobody chose.
    static let coverageFactor95 = 1.959_963_985

    /// Work out the floor from a session's captures.
    ///
    /// - Parameter meshes: in capture order. Three or more.
    static func evaluate(_ meshes: [FaceMesh]) -> Result<Outcome, Failure> {
        let required = EnrolmentNoiseFloor.requiredCaptures
        guard meshes.count >= required else {
            return .failure(.tooFewCaptures(have: meshes.count, need: required))
        }

        let ordered = meshes.sorted { $0.capturedAt < $1.capturedAt }
        let span = ordered[ordered.count - 1].capturedAt
            .timeIntervalSince(ordered[0].capturedAt)
        guard span <= EnrolmentNoiseFloor.maximumSessionSpan else {
            return .failure(.sessionTooLong(
                seconds: span, limit: EnrolmentNoiseFloor.maximumSessionSpan))
        }
        for index in 1..<ordered.count {
            let gap = ordered[index].capturedAt
                .timeIntervalSince(ordered[index - 1].capturedAt)
            guard gap >= EnrolmentNoiseFloor.minimumInterval else {
                return .failure(.capturesTooClose(
                    seconds: gap, minimum: EnrolmentNoiseFloor.minimumInterval))
            }
        }

        // Every consecutive pair, compared through the same gate a real
        // longitudinal comparison goes through. Using a weaker path here would
        // measure a floor for a comparison the app never actually performs.
        var differences: [Double] = []
        var refusals: [String] = []
        for index in 1..<ordered.count {
            switch FaceMeshComparison.compare(ordered[index], against: ordered[index - 1]) {
            case .success(let result):
                differences.append(result.rmsMillimetres)
            case .failure(let refusal):
                refusals.append(contentsOf: refusal.messages)
            }
        }
        guard refusals.isEmpty else { return .failure(.incomparable(refusals)) }
        guard !differences.isEmpty else {
            return .failure(.tooFewCaptures(have: ordered.count, need: required))
        }

        let mean = differences.reduce(0, +) / Double(differences.count)
        let sigma = mean / 2.0.squareRoot()
        let sdc = coverageFactor95 * 2.0.squareRoot() * sigma

        let surface = SurfaceRepeatability(
            pairCount: differences.count,
            meanDifferenceMillimetres: mean,
            worstPairMillimetres: differences.max() ?? mean,
            singleCaptureSigmaMillimetres: sigma,
            smallestDetectableChangeMillimetres: sdc)

        // Symmetry's spread across the session: measured, shown, not persisted.
        var symmetrySpread: Double?
        let symmetries = ordered.compactMap { mesh -> Double? in
            if case .success(let assessment) = FaceSymmetry.assess(mesh) {
                return assessment.rmsMillimetres
            }
            return nil
        }
        if symmetries.count == ordered.count, let low = symmetries.min(),
           let high = symmetries.max() {
            symmetrySpread = high - low
        }

        let estimate = PersonalNoise.Estimate(
            measurand: surfaceNoiseKey,
            scope: .withinSession,
            sem: sigma,
            smallestDetectableChange: sdc,
            pairCount: differences.count,
            // The interval is deliberately wide and deliberately not a
            // chi-squared interval on n pairs: with two or three pairs that
            // interval is nearly meaningless, and printing a narrow one would
            // be the false precision this whole module is arranged against.
            // Half to double is an honest statement of what three captures buy.
            semLowerBound: sigma / 2,
            semUpperBound: sigma * 2)

        return .success(Outcome(
            estimate: estimate,
            surface: surface,
            symmetrySpreadMillimetres: symmetrySpread,
            captureCount: ordered.count,
            span: span))
    }
}
