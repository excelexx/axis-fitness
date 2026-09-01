import Foundation
import simd

/// Comparing one capture against an earlier one.
///
/// ## The ordering, and why it is the whole file
///
/// Gate, then align, then measure, then decide what may be said. Every one of
/// those steps can refuse, and a refusal at any of them produces no number at
/// all rather than a number with a caveat attached. `PlanRunner` states the
/// same rule for the 2D path and the reason is identical: a caveat on a number
/// that has already been rendered is a caveat nobody reads.
///
/// ## What this deliberately cannot do yet
///
/// It cannot tell you a change is real.
///
/// The corpus has a within-session repeatability for this sensor — ICC 0.96
/// intra-operator, 0.84 inter-operator (PMID 37180897) — and **no cross-day
/// figure anywhere**. Within-session repeatability answers "if I measure twice
/// right now, how much do I differ", which is a lower bound on the noise
/// between two captures taken a month apart, with a person's face at a
/// different time of day, in a different room, at a different temperature.
/// Treating the lower bound as the noise floor would make every borderline
/// difference significant.
///
/// So the comparison reports a magnitude and refuses to call it a change. The
/// number that would let it do otherwise is `PersonalNoise`, harvested from
/// this person's own repeat captures, and `DepthValidation` is where the two
/// meet. Until that exists, this module is an honest instrument with no
/// calibration, and it says so on every result.
enum FaceMeshComparison {

    /// Why two captures cannot be compared at all.
    enum Incomparability: Equatable, Sendable {
        /// The meshes were built with different topologies. Almost certainly an
        /// OS update changed the face model, which silently redefines every
        /// stored measurement.
        case differentTopology
        /// One or both captures failed the pose gate.
        case pose(FacePoseGate.Refusal, isBaseline: Bool)
        /// The expressions differ.
        case expression(leadingShapes: [String])
        /// Expression could not be checked at all.
        case expressionUnknown(reason: String)
        /// A mesh was structurally unusable.
        case meshDefect(FaceMesh.Defect, isBaseline: Bool)
        /// Alignment could not be established.
        case alignmentFailed(FaceAlignment.Failure)

        /// What to tell the person. Names the fix where there is one.
        var message: String {
            switch self {
            case .differentTopology:
                return "These two scans were taken with different versions of the "
                    + "face model, so they cannot be compared to each other."
            case .pose(let refusal, let isBaseline):
                return (isBaseline
                        ? "The earlier scan was not straight-on enough to compare against. "
                        : "") + refusal.message
            case .expression(let shapes):
                return ExpressionGate.explanation(for: shapes)
            case .expressionUnknown(let reason):
                return reason
            case .meshDefect(_, let isBaseline):
                return isBaseline
                    ? "The earlier scan did not record enough of your face to compare against."
                    : "This scan did not record enough of your face. Try again."
            case .alignmentFailed:
                return "These two scans could not be lined up with each other."
            }
        }
    }

    /// Every reason a pair is incomparable.
    ///
    /// A struct rather than a bare array because `Result`'s failure type must
    /// be an `Error` and an array cannot be one — and because the plural is the
    /// point. A gate that returns the first fault makes a person fix one thing,
    /// retake, and discover the next.
    struct Refusal: Error, Equatable, Sendable {
        let reasons: [Incomparability]

        /// Each message once, in the order found.
        var messages: [String] {
            var seen = Set<String>()
            return reasons.compactMap { seen.insert($0.message).inserted ? $0.message : nil }
        }
    }

    /// A completed comparison. Note what it does not contain: a verdict.
    struct Result: Equatable, Sendable {
        /// Per-vertex distance after rigid alignment, millimetres, in the
        /// current mesh's vertex order.
        let perVertexMillimetres: [Double]
        let rmsMillimetres: Double
        let percentile95Millimetres: Double
        let maximumMillimetres: Double
        /// How far alignment had to rotate. Large means suspect correspondence.
        let alignmentRotationDegrees: Double
        /// Expression difference between the two captures, on
        /// `ExpressionGate`'s unitless scale. Below the gate's limit by
        /// construction — a result only exists when the gate passed — and kept
        /// because "just under the limit" and "identical" are different.
        let expressionDifference: Double?
        let baselineCapturedAt: Date
        let capturedAt: Date

        var elapsed: TimeInterval { capturedAt.timeIntervalSince(baselineCapturedAt) }
    }

    /// How much of an injected displacement whole-mesh alignment absorbs.
    ///
    /// Measured, on a synthetic mesh, by displacing a known fraction of the
    /// vertices by exactly 3.000 mm and reading back the largest residual:
    ///
    /// | surface moved | largest residual | absorbed |
    /// | --- | --- | --- |
    /// | 2.5% | 2.78 mm | 7% |
    /// | 18% | 1.93 mm | 36% |
    /// | 37% | 1.77 mm | 41% |
    /// | 52% | 1.92 mm | 36% |
    /// | 73% | 1.77 mm | 41% |
    /// | 92% | 2.33 mm | 22% |
    ///
    /// This is not a defect in Kabsch; it is what a best rigid fit *is*. When
    /// much of a surface moves one way, the fit splits the difference, because
    /// a translation toward the change genuinely reduces total squared error.
    /// A localised change is recovered nearly whole; a diffuse one is
    /// understated by up to about 40%.
    ///
    /// The consequence for this product is specific and it points one way:
    /// **a whole-face comparison under-reports diffuse change**, which is the
    /// safe direction to be wrong in but not a direction to be wrong in
    /// silently. `alignedOn:` is the way out — fit the transform on a region
    /// that is not expected to change and measure everywhere. That is the
    /// negative-control idea `Axis/Control` already argues for, in three
    /// dimensions.
    static let measuredAbsorptionNote =
        "Whole-mesh alignment absorbs 7–41% of a displacement depending on how much "
        + "of the surface moved; measured on a synthetic mesh at 3.000 mm."

    /// Compare `mesh` against `baseline`.
    ///
    /// - Parameter alignedOn: vertex indices used to *fit* the rigid transform.
    ///   Residuals are always reported for every vertex. Passing a region that
    ///   should not change — a control patch — stops the fit absorbing the
    ///   change being measured, per the table above. Nil fits on everything,
    ///   which is the honest default when no control region is known and is
    ///   why the understatement is documented rather than hidden.
    ///
    /// Returns every reason the pair is incomparable, not the first. Someone
    /// whose scan was both turned and taken while smiling should learn both
    /// facts at once.
    static func compare(
        _ mesh: FaceMesh,
        against baseline: FaceMesh,
        alignedOn: [Int]? = nil
    ) -> Swift.Result<Result, Refusal> {
        var problems: [Incomparability] = []

        for defect in baseline.defects { problems.append(.meshDefect(defect, isBaseline: true)) }
        for defect in mesh.defects { problems.append(.meshDefect(defect, isBaseline: false)) }

        if baseline.topology != mesh.topology { problems.append(.differentTopology) }

        if let pose = FacePose.from(transform: baseline.transform) {
            for refusal in FacePoseGate.refusals(for: pose) {
                problems.append(.pose(refusal, isBaseline: true))
            }
        }
        if let pose = FacePose.from(transform: mesh.transform) {
            for refusal in FacePoseGate.refusals(for: pose) {
                problems.append(.pose(refusal, isBaseline: false))
            }
        }

        var expressionDifference: Double?
        switch ExpressionGate.compare(baseline.blendShapes, mesh.blendShapes) {
        case .comparable(let difference):
            expressionDifference = difference
        case .expressionsDiffer(_, let leading):
            problems.append(.expression(leadingShapes: leading))
        case .unknown(let reason):
            problems.append(.expressionUnknown(reason: reason))
        }

        guard problems.isEmpty else { return .failure(Refusal(reasons: problems)) }

        // Topology equality above guarantees index correspondence, so this is a
        // direct Kabsch rather than the iterated matching `FaceSymmetry` needs.
        var movingForFit = mesh.vertices
        var fixedForFit = baseline.vertices
        if let alignedOn {
            let valid = alignedOn.filter { $0 >= 0 && $0 < mesh.vertices.count }
            guard valid.count >= FaceAlignment.minimumPoints else {
                return .failure(Refusal(reasons: [.alignmentFailed(.tooFewPoints)]))
            }
            movingForFit = valid.map { mesh.vertices[$0] }
            fixedForFit = valid.map { baseline.vertices[$0] }
        }

        switch FaceAlignment.align(moving: movingForFit, to: fixedForFit) {
        case .failure(let why):
            return .failure(Refusal(reasons: [.alignmentFailed(why)]))
        case .success(let fit):
            guard let residuals = FaceAlignment.residualsMillimetres(
                moving: mesh.vertices, fixed: baseline.vertices, transform: fit),
                  !residuals.isEmpty else {
                return .failure(Refusal(reasons: [.alignmentFailed(.mismatchedCounts)]))
            }
            let sorted = residuals.sorted()
            let rms = (residuals.reduce(0) { $0 + $1 * $1 } / Double(residuals.count)).squareRoot()
            let index95 = min(sorted.count - 1, Int((Double(sorted.count) * 0.95).rounded(.down)))
            return .success(Result(
                perVertexMillimetres: residuals,
                rmsMillimetres: rms,
                percentile95Millimetres: sorted[index95],
                maximumMillimetres: sorted[sorted.count - 1],
                alignmentRotationDegrees: fit.rotationDegrees,
                expressionDifference: expressionDifference,
                baselineCapturedAt: baseline.capturedAt,
                capturedAt: mesh.capturedAt))
        }
    }
}
