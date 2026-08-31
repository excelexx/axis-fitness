import CoreGraphics
import XCTest
@testable import Axis

/// The contralateral-pair capability, against the real types.
///
/// `Tools/verify-bilateral.sh` runs 82 checks over this module without Xcode
/// and runs first. This suite exists for what that harness cannot reach: that
/// the whole thing compiles and runs against the real `Axis` module rather than
/// against sources swiftc happened to bundle together, and the join to
/// `QuestionCatalogue` — which lives on the other side of the app and is the
/// reason this module was built.
///
/// Helpers are prefixed `bilateral` per the one-compilation-unit rule in
/// CLAUDE.md.
final class BilateralTests: XCTestCase {

    // MARK: - Helpers

    private func bilateralSymmetricFace() throws -> (SkinRaster, SkinGeometry, SkinRegionMap) {
        let raster = SkinFixture.face()
        let geometry = try SkinLandmarks.geometry(in: raster, points: SkinFixture.points())
        return (raster, geometry, SkinRegions.build(from: geometry))
    }

    private func bilateralReading(
        _ measure: BilateralMeasure,
        _ negative: Double,
        _ positive: Double,
        support: Int = 400
    ) -> BilateralReading {
        BilateralReading(
            measure: measure, label: "cheek",
            negative: negative, positive: positive,
            negativeSupport: support, positiveSupport: support)
    }

    private func bilateralEvenPose() -> BilateralPose.Reading {
        BilateralPose.read(visionYaw: 0, midlineOffsets: [0, 0, 0], rollDegrees: 0)
    }

    private func bilateralEvenLight() -> BilateralIllumination.Field {
        BilateralIllumination.field(from: (0..<5).map {
            BilateralIllumination.PairSample(
                label: "p\($0)", negative: 100, positive: 100,
                specularShare: 0, clippedShare: 0)
        })
    }

    /// A control over a **fraction-basis** measurement, so the arithmetic in
    /// these tests is in fractions. `regionColour` is an optical density and is
    /// compared by subtraction — see `BilateralMeasure.ComparisonBasis`.
    private func bilateralControl() -> BilateralControl {
        BilateralControl.from(
            readings: (0..<5).map {
                bilateralReading(.regionTexture, 100, 100 + Double($0 % 2))
            },
            measure: .regionTexture)
    }

    // MARK: - The claim the module rests on

    /// The arithmetic that forces every gate in this module.
    ///
    /// A ten-degree head turn manufactures more apparent asymmetry than the
    /// smallest asymmetry a person can see. If this ever stopped being true the
    /// gates would be costing accuracy for nothing, and if the constants drift
    /// the wrong way it stops being true silently.
    func testAModestHeadTurnOutweighsThePerceptualThreshold() {
        let bias = BilateralPose.perspectiveBias(yawDegrees: 10)
        XCTAssertGreaterThan(bias, BilateralNorms.perceptibleInInterocularUnits)
    }

    func testPerspectiveBiasMatchesItsOwnModel() {
        // 2·(w/D)·sin θ, from the near/far magnification ratio.
        let expected = 2 * 0.25 * sin(10 * .pi / 180)
        XCTAssertEqual(
            BilateralPose.perspectiveBias(yawDegrees: 10, widthOverDistance: 0.25),
            expected, accuracy: 1e-12)
        XCTAssertEqual(BilateralPose.perspectiveBias(yawDegrees: 0), 0, accuracy: 1e-12)
    }

    /// Not knowing how the head was angled must never arrive looking like a
    /// head that was not turned.
    func testAnUnknownYawIsReportedAsUnknownRatherThanZero() {
        let blind = BilateralPose.read(
            visionYaw: nil, midlineOffsets: [0, 0, 0], rollDegrees: 0)
        XCTAssertNil(blind.yawDegrees)
        XCTAssertFalse(blind.yawIsKnown)
        XCTAssertNil(blind.perspectiveBias)
    }

    /// Pose comes from Vision now, because both landmark estimators were wrong.
    ///
    /// The nose-based one returned 34, 43 and 60 degrees for photographs Vision
    /// independently classified as frontal, because `SkinGeometry.noseTip` is
    /// not on the midline. See `BilateralPose.read`.
    func testYawIsWhateverVisionReportedAndUnsigned() {
        XCTAssertEqual(
            BilateralPose.read(visionYaw: -45, midlineOffsets: [], rollDegrees: 0)
                .yawDegrees, 45)
        XCTAssertEqual(
            BilateralPose.read(visionYaw: 0, midlineOffsets: [], rollDegrees: 0)
                .yawDegrees, 0)
    }

    /// Vision's yaw is quantised to 0, ±45 and ±90, so a reported zero covers
    /// everything up to about 22 degrees — and 22 degrees manufactures roughly
    /// 19% of apparent asymmetry, more than any finding worth reporting. That
    /// is why shape stays withheld even now the estimator is sound.
    func testEvenAFrontalBucketAdmitsABiasLargerThanAnyFinding() {
        let frontal = BilateralPose.read(
            visionYaw: 0, midlineOffsets: [], rollDegrees: 0)
        let bias = try? XCTUnwrap(frontal.perspectiveBias)
        XCTAssertNotNil(bias)
        XCTAssertGreaterThan(bias ?? 0, BilateralNorms.perceptibleInInterocularUnits)
        XCTAssertGreaterThan(bias ?? 0, 0.15)
    }

    // MARK: - The gate is per measurement

    func testPoseAndLightingReachDifferentMeasurements() {
        let turned = BilateralPose.read(
            visionYaw: 45, midlineOffsets: [0, 0, 0], rollDegrees: 0)
        let harsh = BilateralIllumination.field(from: (0..<5).map {
            BilateralIllumination.PairSample(
                label: "p\($0)", negative: 100, positive: 200,
                specularShare: 0, clippedShare: 0)
        })

        let widthUnderTurn = BilateralGate.decide(
            measure: .contourWidth, pose: turned, illumination: bilateralEvenLight(),
            control: nil, supportIsBalanced: true)
        XCTAssertEqual(widthUnderTurn.refusal, .headTurned)

        // Pose does not reach colour and lighting does — the model is still
        // right — but both are moot while nothing is grounded.
        XCTAssertFalse(BilateralMeasure.regionColour.sensitiveToPose)
        XCTAssertTrue(BilateralMeasure.regionColour.sensitiveToIllumination)
        XCTAssertFalse(harsh.admitsColour)

        // Lighting genuinely does not reach a width comparison — but width is
        // withheld anyway, for the separate reason in
        // `testShapeIsWithheldBecauseThePoseGateCouldNotBeValidated`.
        XCTAssertFalse(BilateralMeasure.contourWidth.sensitiveToIllumination)
    }

    /// Shape comparison is withheld because its pose gate could not be
    /// validated, not because the measurement is unavailable.
    ///
    /// Over the nine faces Vision could locate in a real photo library the two
    /// yaw estimators agreed on none, and the nose-based one returned 34°, 43°
    /// and 60° for plainly front-on photographs — because the `noseTip`
    /// landmark sits 0.18 to 0.34 interocular units off a midline that the
    /// brow, mouth and chin all find to within 0.02.
    ///
    /// Pinned as its own test so that fixing the midline reference is a
    /// one-line change here rather than an archaeology exercise.
    func testShapeIsWithheldBecauseThePoseGateCouldNotBeValidated() {
        for measure in [BilateralMeasure.contourWidth, .landmarkDistance] {
            XCTAssertTrue(measure.sensitiveToPose, measure.rawValue)
            XCTAssertFalse(measure.hasGroundedNoiseModel, measure.rawValue)
            let decision = BilateralGate.decide(
                measure: measure, pose: bilateralEvenPose(),
                illumination: bilateralEvenLight(),
                control: nil, supportIsBalanced: true)
            XCTAssertFalse(decision.admits, measure.rawValue)
            XCTAssertEqual(decision.refusal, .noReference, measure.rawValue)
        }

        // Nothing survives. Each measurement was withdrawn for its own
        // measured reason; see `BilateralMeasure.hasGroundedNoiseModel`.
        XCTAssertTrue(
            BilateralMeasure.allCases.filter(\.hasGroundedNoiseModel).isEmpty)
    }

    /// Texture is measured and deliberately not compared. See
    /// `BilateralMeasure.hasGroundedNoiseModel` for the symmetric-fixture
    /// evidence that put it there.
    func testTextureIsWithheldForWantOfANoiseModel() {
        let decision = BilateralGate.decide(
            measure: .regionTexture, pose: bilateralEvenPose(),
            illumination: bilateralEvenLight(),
            control: bilateralControl(), supportIsBalanced: true)
        XCTAssertFalse(decision.admits)
        XCTAssertEqual(decision.refusal, .noReference)
        XCTAssertFalse(BilateralMeasure.regionTexture.hasGroundedNoiseModel)
    }

    /// Overexposure is refused on its own terms, and far earlier than a
    /// highlight.
    ///
    /// Comparing optical densities by subtraction cancels exposure exactly
    /// until a channel saturates, and then it stops. Measured: +6% exposure
    /// drifted a regional difference by up to 0.59 index points while −6%
    /// drifted 0.07 — an asymmetry with only one cause. The specular gate
    /// thresholds at 12% of a region, which is two orders too loose for this.
    func testClippedSkinIsRefusedSeparatelyAndSooner() {
        let clipped = BilateralIllumination.field(from: (0..<5).map {
            BilateralIllumination.PairSample(
                label: "p\($0)", negative: 100, positive: 101,
                specularShare: 0, clippedShare: 0.03)
        })
        XCTAssertFalse(clipped.admitsColour)
        XCTAssertLessThan(
            BilateralIllumination.refuseAboveClippedShare,
            BilateralIllumination.refuseAboveSpecularShare / 5)

        let decision = BilateralGate.decide(
            measure: .regionColour, pose: bilateralEvenPose(),
            illumination: clipped, control: bilateralControl(),
            supportIsBalanced: true)
        XCTAssertEqual(decision.refusal, .overexposed)
        XCTAssertNotEqual(
            BilateralGate.Refusal.overexposed.summary,
            BilateralGate.Refusal.unevenLight.summary)
    }

    /// Every pixel belongs to one region, so a change in one cannot leak into
    /// the pairs meant to control it.
    ///
    /// `SkinRegions` overlaps deliberately and is left alone — `SkinWeights` is
    /// trained on a simulator of the extractor that measures over those masks.
    /// The disjoint version is scoped to this module.
    func testPairedRegionMasksAreDisjoint() throws {
        let (_, geometry, map) = try bilateralSymmetricFace()
        let disjoint = BilateralRegions.build(from: map)

        var claims = [Int](repeating: 0, count: map.width * map.height)
        for pair in BilateralRegionPair.all {
            for region in [pair.negative, pair.positive] {
                let mask = disjoint.mask(region)
                for index in 0..<mask.count where mask[index] == 1 { claims[index] += 1 }
            }
        }
        XCTAssertTrue(claims.allSatisfy { $0 <= 1 },
                      "\(claims.filter { $0 > 1 }.count) pixel(s) claimed twice")
        XCTAssertGreaterThan(disjoint.contestedPixels, 0,
                             "nothing overlapped, so this resolved nothing")

        // Narrowing only. A disjoint mask can never contain a pixel the region
        // map did not already accept.
        for pair in BilateralRegionPair.all {
            XCTAssertLessThanOrEqual(disjoint.area(pair.negative), map.area(pair.negative))
            XCTAssertLessThanOrEqual(disjoint.area(pair.positive), map.area(pair.positive))
        }
        _ = geometry
    }

    func testARefusedDecisionHasAFloorNothingCanClear() {
        let refused = BilateralGate.Decision.refused(.headTurned)
        XCTAssertEqual(refused.floor, .infinity)
        XCTAssertFalse(refused.floorIsGrounded)
    }

    // MARK: - The control

    func testTheControlFollowsTheAgreeingMajorityNotTheOutlier() {
        let control = BilateralControl.from(
            readings: [
                bilateralReading(.regionTexture, 100, 102),
                bilateralReading(.regionTexture, 100, 102),
                bilateralReading(.regionTexture, 100, 102),
                bilateralReading(.regionTexture, 100, 102),
                bilateralReading(.regionTexture, 100, 130),
            ],
            measure: .regionTexture)
        XCTAssertTrue(control.available)
        XCTAssertEqual(control.global, 2 / 101.0, accuracy: 1e-9)
        XCTAssertGreaterThan(control.residual(30 / 115.0), 0.2)
    }

    func testFewerThanThreePairsCannotMakeAControl() {
        let control = BilateralControl.from(
            readings: [bilateralReading(.regionTexture, 100, 102)],
            measure: .regionColour)
        XCTAssertFalse(control.available)
        XCTAssertEqual(control.floor, .infinity)
    }

    /// A smaller region is noisier, so it gets a wider floor. Assuming the
    /// pairs were interchangeable put two findings on a symmetric face.
    func testTheFloorWidensForASmallerRegion() {
        let control = BilateralControl.from(
            readings: [
                bilateralReading(.regionTexture, 100, 110, support: 1000),
                bilateralReading(.regionTexture, 100, 110, support: 1000),
                bilateralReading(.regionTexture, 100, 110, support: 1000),
                bilateralReading(.regionTexture, 100, 110, support: 1000),
            ],
            measure: .regionTexture)
        XCTAssertGreaterThan(
            control.floor(forSupport: 250), control.floor(forSupport: 1000))
        XCTAssertGreaterThanOrEqual(
            control.floor(forSupport: 100_000), BilateralControl.irreducibleFloor)
    }

    // MARK: - Verdicts

    func testTheFourOutcomesAreDistinguished() {
        let grounded = BilateralGate.Decision(
            admits: true, refusal: nil, floor: 0.05, floorIsGrounded: true)

        let inside = BilateralComparison.judge(
            bilateralReading(.regionTexture, 100, 102), decision: grounded)
        guard case .indistinguishable = inside.outcome else {
            return XCTFail("expected indistinguishable, got \(inside.outcome)")
        }
        XCTAssertNil(inside.larger)

        let clear = BilateralComparison.judge(
            bilateralReading(.regionTexture, 100, 130), decision: grounded)
        XCTAssertTrue(clear.outcome.isFinding)
        XCTAssertEqual(clear.larger, .positiveU)

        let faint = BilateralComparison.judge(
            bilateralReading(.landmarkDistance, 1.00, 1.045),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0.01, floorIsGrounded: true),
            perceptualThreshold: 0.06)
        guard case .belowPerception = faint.outcome else {
            return XCTFail("expected belowPerception, got \(faint.outcome)")
        }
        XCTAssertNotNil(faint.larger)

        let refused = BilateralComparison.judge(
            bilateralReading(.contourWidth, 1, 2),
            decision: .refused(.headTurned))
        XCTAssertFalse(refused.outcome.wasMeasured)
        XCTAssertFalse(refused.outcome.isFinding)
    }

    func testAnUngroundedFloorWithholdsRatherThanFindingEverything() {
        let comparison = BilateralComparison.judge(
            bilateralReading(.regionTexture, 100, 130),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0, floorIsGrounded: false))
        guard case let .withheld(reason) = comparison.outcome else {
            return XCTFail("expected withheld, got \(comparison.outcome)")
        }
        XCTAssertEqual(reason, .noReference)
    }

    // MARK: - Sides are never inferred

    func testAnUnlabelledComparisonNamesNoAnatomicalSide() {
        let comparison = BilateralComparison.judge(
            bilateralReading(.regionTexture, 100, 130),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0.05, floorIsGrounded: true))
        let sentence = comparison.sentence(subject: .unlabelled).lowercased()
        XCTAssertFalse(sentence.contains("left"))
        XCTAssertFalse(sentence.contains("right"))
    }

    func testAMarkedSideKeepsThePersonsOwnWords() {
        let comparison = BilateralComparison.judge(
            bilateralReading(.regionTexture, 100, 130),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0.05, floorIsGrounded: true))
        let subject = BilateralSubject.marked(side: .positiveU, label: "the eye I treat")
        XCTAssertTrue(
            comparison.sentence(subject: subject).lowercased()
                .contains("the eye i treat"))
        XCTAssertFalse(subject.name(for: .negativeU).lowercased().contains("eye"))
    }

    func testEveryRegionIsEitherPairedOrOnTheMidline() {
        let paired = Set(BilateralRegionPair.all.flatMap { [$0.negative, $0.positive] })
        let midline = Set(BilateralRegionPair.midline)
        XCTAssertEqual(paired.union(midline), Set(SkinRegion.allCases))
        XCTAssertTrue(paired.isDisjoint(with: midline))
    }

    // MARK: - References

    /// Pigment is read and never compared, on measured evidence.
    ///
    /// Its re-measurement drift is p90 0.177 against erythema's 0.040 over the
    /// same photographs and the same masks — comparable to the differences it
    /// would report. See `BilateralMeasure.hasGroundedNoiseModel`.
    func testPigmentIsMeasuredButNotCompared() {
        XCTAssertFalse(BilateralMeasure.regionPigment.hasGroundedNoiseModel)
        let decision = BilateralGate.decide(
            measure: .regionPigment, pose: bilateralEvenPose(),
            illumination: bilateralEvenLight(),
            control: bilateralControl(), supportIsBalanced: true)
        XCTAssertFalse(decision.admits)
        XCTAssertEqual(decision.refusal, .noReference)

        XCTAssertGreaterThan(
            BilateralNorms.bilateralPigmentDrift.value ?? 0,
            4 * (BilateralNorms.bilateralTestRetest.value ?? 1))
    }

    /// The floor is the measured re-measurement bound, not a guess.
    ///
    /// It was 0.01, reasoned from 8-bit quantisation. Measured drift over real
    /// photographs and their mirrors is median 0.021 and p90 0.040, so the old
    /// floor sat below the noise of measuring the same face twice.
    func testTheIrreducibleFloorComesFromTheMeasuredBound() {
        XCTAssertEqual(
            BilateralControl.irreducibleFloor,
            BilateralNorms.bilateralTestRetest.value)
        XCTAssertEqual(
            BilateralNorms.bilateralTestRetest.standing, .measuredLowerBound)
        XCTAssertTrue(BilateralNorms.bilateralTestRetest.isUsable)
    }

    func testANotMeasuredReferenceCarriesNoNumber() {
        for reference in BilateralNorms.all {
            XCTAssertFalse(reference.source.isEmpty, reference.name)
            if reference.standing == .notMeasured {
                XCTAssertNil(reference.value, reference.name)
                XCTAssertFalse(reference.isUsable, reference.name)
            }
        }
        // Every standing must be internally consistent, whichever it is.
        for reference in BilateralNorms.all {
            switch reference.standing {
            case .notMeasured:
                XCTAssertNil(reference.value, reference.name)
            case .fromCorpus, .derived, .measuredLowerBound:
                XCTAssertNotNil(reference.value, reference.name)
                XCTAssertTrue(reference.isUsable, reference.name)
            }
        }
    }

    // MARK: - End to end

    /// The assertion the whole module is arranged around.
    func testASymmetricFaceProducesNoFindings() throws {
        let (raster, geometry, regions) = try bilateralSymmetricFace()
        let result = BilateralEngine.analyse(
            raster: raster, geometry: geometry, regions: regions)

        XCTAssertTrue(
            result.findings.isEmpty,
            "findings on a symmetric face: "
                + result.findings.map { "\($0.measure.rawValue)/\($0.label)" }
                    .joined(separator: ", "))
        XCTAssertTrue(result.globals.isEmpty)
        // Every pair is still read, so restoring a noise model re-enables the
        // comparison without rebuilding the engine.
        XCTAssertTrue(result.comparisons.contains { $0.measure == .regionColour })
        XCTAssertTrue(result.comparisons.allSatisfy { !$0.outcome.wasMeasured })
    }

    func testASymmetricFaceIsNotReportedAsTurnedOrUnevenlyLit() throws {
        let (raster, geometry, regions) = try bilateralSymmetricFace()
        let result = BilateralEngine.analyse(
            raster: raster, geometry: geometry, regions: regions)
        // Hand-assembled landmarks carry no Vision pose, which must read as
        // unknown rather than as frontal.
        XCTAssertFalse(result.pose.yawIsKnown)
        XCTAssertTrue(result.illumination.admitsColour)
    }

    // MARK: - The join back to the catalogue

    /// The join back to the catalogue, asserted from this side.
    ///
    /// The module is built and blocks eighteen questions anyway. That is not a
    /// contradiction: `answerability` is derived from what can be *measured*,
    /// and the measurement is withheld. Code existing is not a capability.
    func testTheModuleIsBuiltAndStillBlocksEighteenQuestions() {
        XCTAssertEqual(QuestionPrimitive.p12.availability, .absent)
        XCTAssertNil(QuestionPrimitive.p12.witness)

        let bilateralQuestions = QuestionCatalogue.all.filter {
            $0.primitives.contains(.p12)
        }
        XCTAssertEqual(bilateralQuestions.count, 18)
        XCTAssertTrue(bilateralQuestions.allSatisfy { $0.answerability == .blocked })
    }

    /// Every blocked bilateral question explains itself in measured terms.
    func testEveryBilateralQuestionSaysWhyItIsBlocked() {
        let blocked = QuestionCatalogue.all.filter {
            $0.primitives.contains(.p12)
        }
        for question in blocked {
            XCTAssertTrue(
                question.missingPrimitives.contains(.p12),
                "\(question.id) does not name the contralateral pair")
            XCTAssertNotNil(QuestionPrimitive.p12.absenceReason)
        }
    }
}
