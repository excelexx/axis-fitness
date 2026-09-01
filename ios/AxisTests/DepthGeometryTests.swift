import XCTest
import simd
@testable import Axis

/// The Depth module's geometry, in the suite that runs in the simulator.
///
/// These overlap `Tools/VerifyDepth.swift` deliberately. That harness is the
/// one that runs on a machine with no Xcode, and it is where these checks were
/// written; this file is what makes them part of `make verify` and what a CI
/// would run if this repository ever had one. Where the two disagree, the
/// harness is the one that was run more often.
///
/// Nothing here needs a device. ARKit is not imported; `ARFaceCaptureSession`
/// is the only file in the module that touches it and the only one not covered.
final class DepthGeometryTests: XCTestCase {

    // MARK: - Fixtures

    /// A deterministic pseudo-face. Not a model of anything — it exists so the
    /// geometry has a stable, non-degenerate shape to rotate and compare.
    private func depthSyntheticFace(vertexCount: Int = 384, seed: UInt64 = 7) -> [SIMD3<Float>] {
        var state = seed
        func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((state >> 33) % 1_000_000) / 1_000_000
        }
        var points: [SIMD3<Float>] = []
        for _ in 0..<vertexCount {
            let u = next() * 2 * Double.pi
            let v = acos(2 * next() - 1)
            let x = 0.075 * sin(v) * cos(u)
            let y = 0.095 * cos(v)
            var z = 0.060 * sin(v) * sin(u)
            if z > 0 { z += 0.018 * exp(-((x * x) / 0.0004 + (y * y) / 0.0009)) }
            points.append(SIMD3<Float>(Float(x), Float(y), Float(z)))
        }
        return points
    }

    private func depthRotation(yaw: Double, pitch: Double, roll: Double) -> simd_float3x3 {
        let cy = Float(cos(yaw)), sy = Float(sin(yaw))
        let cp = Float(cos(pitch)), sp = Float(sin(pitch))
        let cr = Float(cos(roll)), sr = Float(sin(roll))
        let ry = simd_float3x3(
            SIMD3<Float>(cy, 0, -sy), SIMD3<Float>(0, 1, 0), SIMD3<Float>(sy, 0, cy))
        let rx = simd_float3x3(
            SIMD3<Float>(1, 0, 0), SIMD3<Float>(0, cp, sp), SIMD3<Float>(0, -sp, cp))
        let rz = simd_float3x3(
            SIMD3<Float>(cr, sr, 0), SIMD3<Float>(-sr, cr, 0), SIMD3<Float>(0, 0, 1))
        return ry * rx * rz
    }

    private func depthTransform(_ r: simd_float3x3, _ t: SIMD3<Float>) -> simd_float4x4 {
        simd_float4x4(
            SIMD4<Float>(r[0][0], r[0][1], r[0][2], 0),
            SIMD4<Float>(r[1][0], r[1][1], r[1][2], 0),
            SIMD4<Float>(r[2][0], r[2][1], r[2][2], 0),
            SIMD4<Float>(t.x, t.y, t.z, 1))
    }

    private func depthTriangles(_ count: Int) -> [Int32] {
        var indices: [Int32] = []
        for i in 0..<max(0, count - 2) {
            indices.append(Int32(i)); indices.append(Int32(i + 1)); indices.append(Int32(i + 2))
        }
        return indices
    }

    private func depthNeutralShapes() -> [String: Float] {
        Dictionary(uniqueKeysWithValues: ExpressionGate.weights.keys.map { ($0, Float(0)) })
    }

    private func depthMesh(
        _ points: [SIMD3<Float>],
        shapes: [String: Float]? = nil,
        transform: simd_float4x4? = nil,
        day: Double = 0
    ) -> FaceMesh {
        FaceMesh(
            vertices: points,
            triangleIndices: depthTriangles(points.count),
            transform: transform
                ?? depthTransform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35)),
            blendShapes: shapes ?? depthNeutralShapes(),
            capturedAt: Date(timeIntervalSince1970: day * 86_400))
    }

    // MARK: - Alignment

    /// The property the whole module rests on.
    ///
    /// Kabsch must remove the rigid part and *only* the rigid part. A fit that
    /// also absorbed scale would silently erase growth, swelling and loss —
    /// the things this product exists to notice.
    func testAUniformlyScaledFaceDoesNotAlignAway() throws {
        let face = depthSyntheticFace()
        let grown = face.map { $0 * 1.02 }
        guard case .success(let fit) = FaceAlignment.align(moving: grown, to: face) else {
            return XCTFail("a scaled face should still align")
        }
        let residuals = try XCTUnwrap(FaceAlignment.residualsMillimetres(
            moving: grown, fixed: face, transform: fit))
        let rms = (residuals.reduce(0) { $0 + $1 * $1 } / Double(residuals.count)).squareRoot()
        XCTAssertGreaterThan(
            rms, 0.5,
            "a 2% larger face aligned to near-zero residual, which means the fit is "
                + "absorbing scale — the one thing it must never absorb")
    }

    func testARotatedAndTranslatedFaceAlignsToNothing() throws {
        let face = depthSyntheticFace()
        let moved = face.map {
            depthRotation(yaw: 0.21, pitch: -0.13, roll: 0.07) * $0
                + SIMD3<Float>(0.03, -0.02, 0.11)
        }
        guard case .success(let fit) = FaceAlignment.align(moving: moved, to: face) else {
            return XCTFail("a moved face should align")
        }
        let residuals = try XCTUnwrap(FaceAlignment.residualsMillimetres(
            moving: moved, fixed: face, transform: fit))
        let rms = (residuals.reduce(0) { $0 + $1 * $1 } / Double(residuals.count)).squareRoot()
        XCTAssertLessThan(rms, 1e-3)
    }

    /// A mirrored set is best fitted by a reflection, which has a *smaller*
    /// residual than the true rotation and is therefore chosen preferentially.
    /// On a face, whose halves nearly match, this is not a remote hazard.
    func testAMirroredFaceIsNotFittedWithAReflection() {
        let face = depthSyntheticFace()
        let mirrored = face.map { SIMD3<Float>(-$0.x, $0.y, $0.z) }
        guard case .success(let fit) = FaceAlignment.align(moving: mirrored, to: face) else {
            return XCTFail("a mirrored face should still produce a rotation")
        }
        XCTAssertEqual(Double(simd_determinant(fit.rotation)), 1, accuracy: 0.01)
    }

    func testDegenerateInputsAreRefusedRatherThanFitted() {
        let collinear = (0..<8).map { SIMD3<Float>(Float($0) * 0.01, 0, 0) }
        guard case .failure(let why) = FaceAlignment.align(moving: collinear, to: collinear) else {
            return XCTFail("a collinear set has no determined rotation")
        }
        XCTAssertEqual(why, .degenerateConfiguration)

        var withNaN = depthSyntheticFace()
        withNaN[3] = SIMD3<Float>(.nan, 0, 0)
        guard case .failure(let nanFailure) =
            FaceAlignment.align(moving: withNaN, to: depthSyntheticFace())
        else { return XCTFail("a NaN vertex must be refused") }
        XCTAssertEqual(nanFailure, .nonFinite)
    }

    // MARK: - Pose

    /// The two defects the 2D pipeline shipped, asserted against.
    ///
    /// `estimateYaw` used the nose tip as a midline reference and told six of
    /// six frontal faces they were turned; roll was converted from radians
    /// twice and disqualified nine of nine. Reading the transform has neither
    /// failure mode, and this pins that.
    func testPoseRoundTripsThroughTheTransform() throws {
        for (yaw, pitch, roll) in [
            (0.0, 0.0, 0.0), (0.25, 0.0, 0.0), (0.0, 0.18, 0.0), (0.0, 0.0, -0.3),
            (0.12, -0.09, 0.21),
        ] {
            let pose = try XCTUnwrap(FacePose.from(transform: depthTransform(
                depthRotation(yaw: yaw, pitch: pitch, roll: roll),
                SIMD3<Float>(0, 0, 0.35))))
            XCTAssertEqual(pose.yawDegrees, yaw * 180 / .pi, accuracy: 0.01)
            XCTAssertEqual(pose.pitchDegrees, pitch * 180 / .pi, accuracy: 0.01)
            XCTAssertEqual(pose.rollDegrees, roll * 180 / .pi, accuracy: 0.01)
        }
    }

    func testDegreesAreConvertedExactlyOnce() throws {
        let pose = try XCTUnwrap(FacePose.from(transform: depthTransform(
            depthRotation(yaw: .pi / 4, pitch: 0, roll: 0), SIMD3<Float>(0, 0, 0.35))))
        XCTAssertEqual(pose.yawDegrees, 45, accuracy: 0.01,
                       "45° read back as \(pose.yawDegrees); a doubled conversion gives 2578")
    }

    func testATransformCarryingScaleYieldsNoPose() {
        var scaled = depthTransform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35))
        scaled.columns.0 *= 1.5
        XCTAssertNil(FacePose.from(transform: scaled),
                     "a non-rigid transform must not produce three plausible angles")
    }

    func testThePoseGateReportsEveryReasonNotTheFirst() {
        let bad = FacePose(yawDegrees: 20, pitchDegrees: 15, rollDegrees: 0,
                           distanceMillimetres: 120)
        let reasons = FacePoseGate.refusals(for: bad)
        XCTAssertEqual(Set(reasons), [.turned, .tilted, .tooClose],
                       "fixing one fault and retaking to discover the next is the "
                           + "interaction a single-reason gate produces")
    }

    // MARK: - Symmetry

    func testAMirrorSymmetricShellReadsAsNearZeroAsymmetry() throws {
        var symmetric: [SIMD3<Float>] = []
        for point in depthSyntheticFace() {
            symmetric.append(point)
            symmetric.append(SIMD3<Float>(-point.x, point.y, point.z))
        }
        guard case .success(let assessment) = FaceSymmetry.assess(depthMesh(symmetric)) else {
            return XCTFail("a symmetric shell should be assessable")
        }
        XCTAssertLessThan(assessment.rmsMillimetres, 0.05,
                          "this is the method's own noise floor, not a face's property")
    }

    func testAOneSidedChangeIsFoundAsAsymmetry() throws {
        var symmetric: [SIMD3<Float>] = []
        for point in depthSyntheticFace() {
            symmetric.append(point)
            symmetric.append(SIMD3<Float>(-point.x, point.y, point.z))
        }
        var lopsided = symmetric
        for index in lopsided.indices where lopsided[index].x > 0.02 {
            lopsided[index].z += 0.003
        }
        guard case .success(let flat) = FaceSymmetry.assess(depthMesh(symmetric)),
              case .success(let bumped) = FaceSymmetry.assess(depthMesh(lopsided)) else {
            return XCTFail("both shells should be assessable")
        }
        XCTAssertGreaterThan(bumped.rmsMillimetres, flat.rmsMillimetres * 5)
        XCTAssertLessThan(bumped.maximumMillimetres, 30,
                          "a 3mm injection must not read as centimetres")
    }

    // MARK: - Expression

    func testASmileMakesTwoCapturesIncomparable() {
        var smiling = depthNeutralShapes()
        smiling["mouthSmileLeft"] = 0.8
        smiling["mouthSmileRight"] = 0.8
        guard case .expressionsDiffer(_, let leading) =
            ExpressionGate.compare(depthNeutralShapes(), smiling) else {
            return XCTFail("a neutral and a smiling capture are not comparable")
        }
        XCTAssertTrue(ExpressionGate.explanation(for: leading).contains("smiling"),
                      "the person is told which expression differed, not a coefficient")
    }

    /// "We could not check" and "we checked and it is fine" are different
    /// claims, and collapsing them is how a gate stops gating.
    func testMissingExpressionDataIsUnknownRatherThanComparable() {
        guard case .unknown = ExpressionGate.compare([:], [:]) else {
            return XCTFail("no expression data must not read as comparable")
        }
    }

    func testAnAbsentBlendShapeIsNotScoredAsZero() {
        let partial = ExpressionGate.neutrality(of: ["jawOpen": 0.0])
        XCTAssertFalse(partial.unreportedShapes.isEmpty)
        XCTAssertFalse(partial.isTrustworthy,
                       "a score computed over a fraction of the face is a lower bound")
    }

    // MARK: - Comparison and the claim gate

    func testAnUnchangedFaceComparesToEssentiallyNothing() {
        let face = depthSyntheticFace()
        let moved = face.map {
            depthRotation(yaw: 0.04, pitch: 0.02, roll: -0.03) * $0
                + SIMD3<Float>(0.002, -0.001, 0)
        }
        guard case .success(let result) = FaceMeshComparison.compare(
            depthMesh(moved, day: 30), against: depthMesh(face)) else {
            return XCTFail("an unchanged face should compare cleanly")
        }
        XCTAssertLessThan(result.rmsMillimetres, 0.01)
    }

    /// Whole-mesh alignment understates a diffuse change, and fitting on a
    /// region that did not move recovers it. See
    /// `FaceMeshComparison.measuredAbsorptionNote` for the measured table.
    func testAControlRegionRecoversWhatWholeMeshAlignmentAbsorbs() {
        let face = depthSyntheticFace()
        var changed = face
        for index in changed.indices where changed[index].y < -0.03 {
            changed[index].z += 0.003
        }
        let baseline = depthMesh(face)
        guard case .success(let whole) = FaceMeshComparison.compare(
                depthMesh(changed, day: 30), against: baseline),
              case .success(let controlled) = FaceMeshComparison.compare(
                depthMesh(changed, day: 30), against: baseline,
                alignedOn: face.indices.filter { face[$0].y >= -0.03 })
        else { return XCTFail("both comparisons should succeed") }

        XCTAssertGreaterThan(controlled.maximumMillimetres, whole.maximumMillimetres)
        XCTAssertEqual(controlled.maximumMillimetres, 3.0, accuracy: 0.4,
                       "aligning on an unchanged region should recover the injected 3mm")
    }

    func testAChangedFaceModelTopologyRefusesTheComparison() {
        let face = depthSyntheticFace()
        let rewired = FaceMesh(
            vertices: face, triangleIndices: depthTriangles(face.count).reversed(),
            transform: depthTransform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35)),
            blendShapes: depthNeutralShapes(), capturedAt: Date(timeIntervalSince1970: 86_400))
        guard case .failure(let refusal) =
            FaceMeshComparison.compare(rewired, against: depthMesh(face)) else {
            return XCTFail("a different topology must refuse")
        }
        XCTAssertTrue(refusal.reasons.contains(.differentTopology),
                      "an OS update that changes the face model silently redefines "
                          + "every stored measurement")
    }

    /// The product contract, as an assertion.
    ///
    /// The corpus has within-session repeatability for this sensor and no
    /// cross-day figure anywhere. Until this app has harvested its own, no
    /// difference may be presented as an established change — and that must
    /// hold even when a noise floor is handed in, because a within-session
    /// floor does not license a between-day claim.
    func testNoEstablishedChangeMayBeClaimedEvenWithANoiseFloor() {
        let face = depthSyntheticFace()
        var changed = face
        for index in changed.indices where changed[index].y < -0.03 {
            changed[index].z += 0.003
        }
        guard case .success(let comparison) = FaceMeshComparison.compare(
            depthMesh(changed, day: 30), against: depthMesh(face)) else {
            return XCTFail("the comparison should succeed")
        }
        let floor = PersonalNoise.Estimate(
            measurand: "depth.surface", scope: .withinSession, sem: 0.2,
            smallestDetectableChange: 0.55, pairCount: 12,
            semLowerBound: 0.1, semUpperBound: 0.4)

        let assessment = DepthValidation.assess(comparison: comparison, personalNoise: floor)
        XCTAssertNotEqual(
            assessment.claim, .establishedChange,
            "if this ever passes, the validation gate has been opened without the "
                + "evidence to open it")
        XCTAssertFalse(assessment.mayShowDirection)
        XCTAssertTrue(assessment.mayShowMagnitude)
        XCTAssertTrue(
            assessment.limits.contains(.noCrossSessionRepeatabilityPublished))
    }

    func testTheLongitudinalCaptionNeverAssertsAChange() {
        let assessment = DepthValidation.Assessment(
            claim: .differenceObserved,
            limits: [.noPersonalNoiseFloor, .noCrossSessionRepeatabilityPublished],
            evidence: DepthValidation.differenceEvidence)
        let caption = DepthValidation.caption(for: assessment).lowercased()
        XCTAssertTrue(caption.contains("not telling you"))
        XCTAssertFalse(caption.contains("has changed"))
    }

    // MARK: - Mesh wellformedness

    func testANonFiniteVertexIsADefectRatherThanAVeryLargeFace() {
        var vertices = depthSyntheticFace()
        vertices[7] = SIMD3<Float>(0, .infinity, 0)
        XCTAssertTrue(depthMesh(vertices).defects.contains(.nonFiniteVertex))
    }

    func testAnEmptyMeshHasNoBoundsRatherThanAZeroSizeBox() {
        XCTAssertNil(depthMesh([]).bounds,
                     "a zero-size box is a number, and a number here reads as a very small face")
    }
}

/// Enrolment: the noise floor, and the one string it shares with `PlanRunner`.
final class DepthEnrolmentTests: XCTestCase {

    private func enrolmentFace(_ count: Int = 256) -> [SIMD3<Float>] {
        var state: UInt64 = 11
        func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((state >> 33) % 1_000_000) / 1_000_000
        }
        return (0..<count).map { _ in
            let u = next() * 2 * Double.pi
            let v = acos(2 * next() - 1)
            return SIMD3<Float>(
                Float(0.075 * sin(v) * cos(u)),
                Float(0.095 * cos(v)),
                Float(0.060 * sin(v) * sin(u)))
        }
    }

    private func enrolmentSession(
        _ clouds: [[SIMD3<Float>]], gap: Double = 15
    ) -> [FaceMesh] {
        var indices: [Int32] = []
        for i in 0..<max(0, clouds[0].count - 2) {
            indices.append(Int32(i)); indices.append(Int32(i + 1)); indices.append(Int32(i + 2))
        }
        let shapes = Dictionary(
            uniqueKeysWithValues: ExpressionGate.weights.keys.map { ($0, Float(0)) })
        let transform = simd_float4x4(
            SIMD4<Float>(1, 0, 0, 0), SIMD4<Float>(0, 1, 0, 0),
            SIMD4<Float>(0, 0, 1, 0), SIMD4<Float>(0, 0, 0.35, 1))
        return clouds.enumerated().map { index, cloud in
            FaceMesh(vertices: cloud, triangleIndices: indices, transform: transform,
                     blendShapes: shapes,
                     capturedAt: Date(timeIntervalSince1970: Double(index) * gap))
        }
    }

    /// The one string this module duplicates, pinned.
    ///
    /// `DepthEnrolment.surfaceNoiseKey` is spelled out rather than computed by
    /// calling `PlanRunner.noiseKey`, because that function reaches the whole
    /// plan-and-corpus stack and the depth gate compiles in two seconds. Two
    /// places computing one key is the shape of defect this codebase has
    /// already been bitten by, so it is asserted here rather than trusted.
    ///
    /// If `noiseKey`'s format changes, this fails — instead of every stored
    /// floor silently orphaning itself under a name nothing reads back.
    func testTheEnrolmentKeyMatchesPlanRunnersKeyExactly() {
        XCTAssertEqual(
            DepthEnrolment.surfaceNoiseKey,
            PlanRunner.noiseKey(for: DepthEnrolment.surfaceMeasurand),
            "the depth floor would be filed under a key nothing reads back")
    }

    func testAPerfectInstrumentYieldsAnEssentiallyZeroFloor() {
        let face = enrolmentFace()
        guard case .success(let outcome) =
            DepthEnrolment.evaluate(enrolmentSession([face, face, face])) else {
            return XCTFail("three identical captures should enrol")
        }
        XCTAssertLessThan(outcome.surface.singleCaptureSigmaMillimetres, 0.001,
                          "a floor above zero here would be invented noise")
        XCTAssertEqual(outcome.surface.pairCount, 2)
    }

    /// Weir's relationship, asserted rather than assumed: the smallest
    /// detectable change is 1.96 times the observed difference
    /// (doi:10.1519/15184.1).
    func testTheSmallestDetectableChangeFollowsTheObservedDifference() throws {
        let face = enrolmentFace()
        var state: UInt64 = 5
        func jitter() -> Float {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Float(Double((state >> 33) % 2_000) - 1_000) / 1_000 * 0.0003
        }
        let clouds = (0..<3).map { _ in
            face.map { $0 + SIMD3<Float>(jitter(), jitter(), jitter()) }
        }
        guard case .success(let outcome) = DepthEnrolment.evaluate(enrolmentSession(clouds)) else {
            return XCTFail("a jittered session should enrol")
        }
        XCTAssertEqual(
            outcome.surface.smallestDetectableChangeMillimetres,
            1.959_963_985 * outcome.surface.meanDifferenceMillimetres,
            accuracy: 1e-9)
        XCTAssertEqual(
            outcome.surface.singleCaptureSigmaMillimetres,
            outcome.surface.meanDifferenceMillimetres / 2.0.squareRoot(),
            accuracy: 1e-9)
        XCTAssertGreaterThan(outcome.surface.singleCaptureSigmaMillimetres, 0)
    }

    /// Consecutive frames of one track share their error, so pairing them
    /// measures the tracker's smoothing and produces a floor far too small —
    /// the direction that makes every later difference look significant.
    func testCapturesTakenTooQuicklyAreRefused() {
        let face = enrolmentFace()
        guard case .failure(let why) =
            DepthEnrolment.evaluate(enrolmentSession([face, face, face], gap: 2)) else {
            return XCTFail("a rushed session must be refused")
        }
        guard case .capturesTooClose = why else {
            return XCTFail("expected capturesTooClose, got \(why)")
        }
    }

    func testASessionWhereTheExpressionChangedIsRefused() {
        let face = enrolmentFace()
        var session = enrolmentSession([face, face, face])
        var smiled = session[1].blendShapes
        smiled["mouthSmileLeft"] = 0.9
        smiled["mouthSmileRight"] = 0.9
        session[1] = FaceMesh(
            vertices: session[1].vertices, triangleIndices: session[1].triangleIndices,
            transform: session[1].transform, blendShapes: smiled,
            capturedAt: session[1].capturedAt)

        guard case .failure(let why) = DepthEnrolment.evaluate(session) else {
            return XCTFail("a session with a changed expression must be refused")
        }
        guard case .incomparable = why else {
            return XCTFail("expected incomparable, got \(why)")
        }
        XCTAssertTrue(why.message.lowercased().contains("smiling"))
    }

    /// The gate stays shut. An enrolled floor is within-session, and a
    /// within-session floor does not license a between-day claim.
    func testAnEnrolledFloorStillDoesNotLicenseAnEstablishedChange() {
        let face = enrolmentFace()
        guard case .success(let outcome) =
            DepthEnrolment.evaluate(enrolmentSession([face, face, face])) else {
            return XCTFail("the session should enrol")
        }
        XCTAssertEqual(outcome.estimate.scope, .withinSession)
        let assessment = DepthValidation.assess(comparison: nil, personalNoise: outcome.estimate)
        XCTAssertNotEqual(assessment.claim, .establishedChange)
    }
}
