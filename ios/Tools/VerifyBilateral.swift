import CoreGraphics
import Foundation

// Behaviour checks for Axis/Bilateral, without Xcode.
//
// Two tiers, and the second is the one that matters.
//
// The unit tier drives the pose model, the lighting decomposition, the gate and
// the verdict directly with constructed numbers, including against arithmetic
// worked by hand. That is where the maths is pinned.
//
// The end-to-end tier runs the whole engine over `SkinFixture` — the synthetic
// face already used by the skin suite, which is drawn perfectly symmetric. That
// symmetry is the point: the single most important assertion in this file is
// that a symmetric face produces no findings, and that a symmetric face lit
// unevenly or photographed turned produces a refusal rather than a discovery.
//
// A bilateral feature that cannot pass those two is not a measurement tool. It
// is a machine for telling people their face is lopsided, which is what
// `safe = 2` in the corpus is warning about.

@main
struct VerifyBilateral {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : "  — \(extra)"))
            }
        }

        func near(_ label: String, _ actual: Double, _ expected: Double, _ tolerance: Double = 1e-6) {
            checks += 1
            if abs(actual - expected) <= tolerance {
                print(String(format: "  ok    %@  %.6g", label, actual))
            } else {
                failures += 1
                print(String(format: "  FAIL  %@  got %.8g expected %.8g", label, actual, expected))
            }
        }

        // ------------------------------------------------------------------
        print("Perspective: the confound the whole module exists for")

        // 2·(w/D)·sin θ, worked by hand. At the pessimistic width-over-distance
        // a ten degree turn manufactures 8.7% of apparent asymmetry; at a more
        // typical arm's length it is 6.3%. Both are larger than the lay
        // perceptual threshold, which is the fact that forces the gate.
        near("bias at 10° and w/D = 0.25",
             BilateralPose.perspectiveBias(yawDegrees: 10, widthOverDistance: 0.25),
             2 * 0.25 * sin(10 * .pi / 180), 1e-12)
        near("bias at 10° and w/D = 0.18",
             BilateralPose.perspectiveBias(yawDegrees: 10, widthOverDistance: 0.18),
             0.0625, 5e-4)
        near("bias is zero at zero yaw",
             BilateralPose.perspectiveBias(yawDegrees: 0), 0, 1e-12)
        check("bias is unsigned",
              BilateralPose.perspectiveBias(yawDegrees: -10)
                  == BilateralPose.perspectiveBias(yawDegrees: 10))
        check("a 10° turn out-manufactures the lay perceptual threshold",
              BilateralPose.perspectiveBias(yawDegrees: 10)
                  > BilateralNorms.perceptibleInInterocularUnits,
              "bias \(BilateralPose.perspectiveBias(yawDegrees: 10)) vs threshold "
                  + "\(BilateralNorms.perceptibleInInterocularUnits)")

        // ------------------------------------------------------------------
        print("\nPose comes from Vision, not from the landmarks")

        // The two landmark estimators this replaced agreed on none of the nine
        // real faces they were run over, and the nose-based one returned 34,
        // 43 and 60 degrees for photographs Vision called frontal. See
        // BilateralPose for the measurements.
        let frontal = BilateralPose.read(
            visionYaw: 0, midlineOffsets: [0, 0, 0], rollDegrees: 0)
        check("a reported frontal pose is known", frontal.yawIsKnown)
        check("and is zero degrees", frontal.yawDegrees == 0)

        // The pose every later gate check is driven with.
        let agreeing = frontal

        let turnedPose = BilateralPose.read(
            visionYaw: -45, midlineOffsets: [0, 0, 0], rollDegrees: 0)
        check("yaw is unsigned, because a sign would name a side",
              turnedPose.yawDegrees == 45)

        let unknownPose = BilateralPose.read(
            visionYaw: nil, midlineOffsets: [0, 0, 0], rollDegrees: 0)
        check("no estimate is reported as unknown, not as zero",
              !unknownPose.yawIsKnown && unknownPose.yawDegrees == nil)
        check("and offers no bias bound", unknownPose.perspectiveBias == nil)

        // The bound is taken at the far edge of Vision's bucket, not at its
        // centre. A reported zero covers everything up to about 22 degrees, and
        // 22 degrees manufactures more apparent asymmetry than any finding
        // worth reporting -- which is why shape stays withheld.
        check("a frontal bucket still admits a large bias bound",
              (frontal.perspectiveBias ?? 0) > 0.15,
              "bias \(frontal.perspectiveBias ?? -1)")
        check("the bound is charged at the bucket edge",
              (frontal.perspectiveBias ?? 0)
                  == BilateralPose.perspectiveBias(yawDegrees: frontal.bucketHalfWidth))

        near("midline residual is a root-mean-square",
             BilateralPose.midlineResidual(offsets: [0.03, -0.04, 0.05]),
             ((0.03 * 0.03 + 0.04 * 0.04 + 0.05 * 0.05) / 3).squareRoot(), 1e-12)
        near("a perfect midline has no residual",
             BilateralPose.midlineResidual(offsets: [0, 0, 0]), 0, 1e-12)

        // ------------------------------------------------------------------
        print("\nLighting decomposition")

        func sample(_ label: String, _ negative: Double, _ positive: Double,
                    specular: Double = 0, clipped: Double = 0)
            -> BilateralIllumination.PairSample {
            BilateralIllumination.PairSample(
                label: label, negative: negative, positive: positive,
                specularShare: specular, clippedShare: clipped)
        }

        // A pure global tilt: every pair the same, nothing left over.
        let tilted = BilateralIllumination.field(from: [
            sample("a", 100, 110), sample("b", 120, 132),
            sample("c", 90, 99), sample("d", 140, 154), sample("e", 80, 88),
        ])
        near("a uniform tilt is recovered", tilted.tilt, log(1.1), 1e-12)
        check("and leaves no residual anywhere",
              tilted.residuals.values.allSatisfy { abs($0) < 1e-9 })
        check("a 10% tilt still admits colour", tilted.admitsColour)

        // One pair genuinely affected, the rest sharing the lighting. The
        // median must not follow the outlier, or a real finding erases its own
        // evidence by being counted as the lighting.
        let oneAffected = BilateralIllumination.field(from: [
            sample("a", 100, 110), sample("b", 120, 132),
            sample("c", 90, 99), sample("d", 140, 154),
            sample("cheek", 100, 150),
        ])
        near("one affected pair does not move the global tilt",
             oneAffected.tilt, log(1.1), 1e-12)
        check("and survives as that pair's residual",
              (oneAffected.residuals["cheek"] ?? 0) > 0.25,
              "residual \(oneAffected.residuals["cheek"] ?? 0)")
        check("while the unaffected pairs keep none",
              ["a", "b", "c", "d"].allSatisfy { abs(oneAffected.residuals[$0] ?? 1) < 1e-9 })

        // The gate fails closed: the tilt estimate's own measured drift is
        // charged against the threshold, so a frame that could fall either
        // side of it when measured again is refused.
        check("the effective threshold is stricter than the nominal one",
              BilateralIllumination.refuseAboveEffectiveTilt
                  < BilateralIllumination.refuseAboveLogRatio)
        check("by exactly the measured tilt drift",
              abs(BilateralIllumination.refuseAboveLogRatio
                  - BilateralIllumination.refuseAboveEffectiveTilt
                  - BilateralIllumination.tiltUncertainty) < 1e-12)

        let borderline = BilateralIllumination.field(from: (0..<5).map { index in
            // A tilt inside the margin but under the nominal threshold: the
            // case that flipped between orientations on a real photograph.
            sample("p\(index)", 100, 100 * exp(0.20))
        })
        check("a tilt inside the uncertainty band is refused, not admitted",
              !borderline.admitsColour,
              "tilt \(borderline.tilt)")

        let harsh = BilateralIllumination.field(from: [
            sample("a", 100, 200), sample("b", 100, 200),
            sample("c", 100, 200), sample("d", 100, 200), sample("e", 100, 200),
        ])
        check("a two-thirds brightness difference refuses colour", !harsh.admitsColour)

        let blown = BilateralIllumination.field(from: [
            sample("a", 100, 102, specular: 0.4), sample("b", 100, 101),
            sample("c", 100, 100), sample("d", 100, 103), sample("e", 100, 99),
        ])
        check("a highlight refuses colour even when the tilt is tiny",
              !blown.admitsColour)

        // Clipping is refused far below the specular threshold, because it
        // breaks the invariance the whole comparison rests on rather than
        // merely obscuring the surface. One percent against twelve.
        let clippedField = BilateralIllumination.field(from: (0..<5).map {
            sample("p\($0)", 100, 101, clipped: 0.03)
        })
        check("three percent of clipped skin refuses colour",
              !clippedField.admitsColour)
        check("even though the same share of highlight would not",
              BilateralIllumination.field(from: (0..<5).map {
                  sample("p\($0)", 100, 101, specular: 0.03)
              }).admitsColour)
        check("and the clipping threshold is far tighter than the specular one",
              BilateralIllumination.refuseAboveClippedShare
                  < BilateralIllumination.refuseAboveSpecularShare / 5)
        check("clipping is explained in terms of what to do about it",
              BilateralIllumination.summary(clippedField).contains("overexposed"))

        let sparse = BilateralIllumination.field(from: [sample("a", 100, 101)])
        check("fewer than three pairs cannot estimate the lighting",
              !sparse.admitsColour)
        near("and does not pretend to a tilt", sparse.tilt, 0, 1e-12)


        // ------------------------------------------------------------------
        print("\nThe in-frame control")

        // A fraction-basis measurement, so the arithmetic below is in
        // fractions. `regionColour` is compared by subtraction — it is an
        // optical density — and would make these expectations meaningless.
        func controlReading(_ label: String, _ negative: Double, _ positive: Double)
            -> BilateralReading {
            BilateralReading(
                measure: .regionTexture, label: label,
                negative: negative, positive: positive,
                negativeSupport: 500, positiveSupport: 500)
        }

        // Four pairs agreeing, one genuinely different. The centre must follow
        // the four, and the fifth must survive as a residual.
        let control = BilateralControl.from(
            readings: [
                controlReading("a", 100, 102), controlReading("b", 100, 102),
                controlReading("c", 100, 102), controlReading("d", 100, 102),
                controlReading("e", 100, 130),
            ],
            measure: .regionTexture)
        check("a control is available from five pairs", control.available)
        near("its centre follows the agreeing majority",
             control.global, 2 / 101.0, 1e-9)
        check("its spread is small when the majority agree",
              control.spread < 0.01, "spread \(control.spread)")
        check("a spread of nearly nothing still imposes the irreducible floor",
              control.floor >= BilateralControl.irreducibleFloor)
        check("the outlier survives as a residual",
              control.residual(30 / 115.0) > 0.2)

        let tooFew = BilateralControl.from(
            readings: [
                controlReading("a", 100, 102), controlReading("b", 100, 103),
                controlReading("c", 100, 104),
            ],
            measure: .regionTexture)

        // Differences of -1, 0, 0 and +1 have a median of 0 and deviations of
        // 1, 0, 0, 1 — whose median is 0.5 — so the spread is half the scaling
        // constant.
        let spread = BilateralControl.from(
            readings: [
                controlReading("a", 150, 50), controlReading("b", 100, 100),
                controlReading("c", 100, 100), controlReading("d", 50, 150),
            ],
            measure: .regionTexture)
        near("MAD is scaled to a standard deviation", spread.spread, 0.5 * 1.4826, 1e-9)

        // A pair must not contribute to the spread it is judged against. The
        // outlier below inflates the all-pairs spread; excluded, the remaining
        // four agree closely and it faces a much tighter floor.
        // The ordinary pairs vary slightly, so the all-pairs spread is not
        // identically zero and the comparison below means something.
        let selfMasking = BilateralControl.from(
            readings: [
                controlReading("a", 100, 101), controlReading("b", 100, 102),
                controlReading("c", 100, 101), controlReading("d", 100, 102),
                controlReading("outlier", 100, 165),
            ],
            measure: .regionTexture)
        check("a pair is not its own control",
              selfMasking.statistics(excluding: "outlier").spread < selfMasking.spread,
              String(format: "leave-one-out %.4f vs all-pairs %.4f",
                     selfMasking.statistics(excluding: "outlier").spread,
                     selfMasking.spread))
        check("and the outlier faces a tighter floor than the raw spread",
              selfMasking.floor(for: "outlier", support: selfMasking.referenceSupport)
                  <= max(selfMasking.spread, BilateralControl.irreducibleFloor))
        check("four pairs are needed before a control exists",
              BilateralControl.minimumPairs == 4)

        check("three pairs cannot make a control", !tooFew.available)
        check("and its floor blocks everything", tooFew.floor == .infinity)

        let goodControl = BilateralControl.from(
            readings: (0..<5).map { controlReading("p\($0)", 100, 100 + Double($0 % 2)) },
            measure: .regionTexture)

        // ------------------------------------------------------------------
        print("\nThe gate treats measurements differently, which is the point")

        let turned = BilateralPose.read(
            visionYaw: 45, midlineOffsets: [0, 0, 0], rollDegrees: 0)
        let evenLight = tilted

        let widthUnderTurn = BilateralGate.decide(
            measure: .contourWidth, pose: turned, illumination: evenLight,
            control: nil, supportIsBalanced: true)
        check("a turned head refuses a width comparison",
              widthUnderTurn.refusal == .headTurned && !widthUnderTurn.admits)

        // Colour is no longer sensitive to pose, and it is also no longer
        // grounded, so the gate refuses it for the second reason before the
        // first can matter. Both facts are pinned.
        check("pose does not reach a colour comparison",
              !BilateralMeasure.regionColour.sensitiveToPose)
        let colourWithNoControl = BilateralGate.decide(
            measure: .regionColour, pose: agreeing, illumination: evenLight,
            control: nil, supportIsBalanced: true)

        check("uneven light would still refuse a colour comparison",
              BilateralMeasure.regionColour.sensitiveToIllumination
                  && !harsh.admitsColour)

        // Lighting genuinely does not reach a width comparison, and the gate
        // still models that correctly — but width is withheld anyway, for the
        // separate reason that the pose gate it would need could not be
        // validated against real photographs. Both facts are pinned, so
        // repairing the midline reference re-enables shape without anyone
        // having to rediscover which check was blocking it.
        check("lighting is not what reaches a width comparison",
              !BilateralMeasure.contourWidth.sensitiveToIllumination)
        let widthUnderHarshLight = BilateralGate.decide(
            measure: .contourWidth, pose: agreeing, illumination: harsh,
            control: nil, supportIsBalanced: true)
        check("but width is withheld regardless, for want of a usable pose gate",
              !widthUnderHarshLight.admits
                  && widthUnderHarshLight.refusal == .noReference)
        check("and so is any landmark distance",
              !BilateralMeasure.landmarkDistance.hasGroundedNoiseModel)
        // Nothing survives, and each measurement was withdrawn for its own
        // measured reason rather than as a group. See
        // BilateralMeasure.hasGroundedNoiseModel.
        check("nothing is compared today",
              BilateralMeasure.allCases.filter(\.hasGroundedNoiseModel).isEmpty)
        check("optical densities are compared by subtraction, not by ratio",
              BilateralMeasure.regionColour.comparisonBasis == .difference
                  && BilateralMeasure.contourWidth.comparisonBasis == .fraction)
        check("and a log-domain floor is in index points, not fractions",
              BilateralMeasure.regionColour.irreducibleFloor
                  > BilateralMeasure.contourWidth.irreducibleFloor)

        let unbalanced = BilateralGate.decide(
            measure: .landmarkDistance, pose: agreeing, illumination: evenLight,
            control: nil, supportIsBalanced: false)
        check("unequal visibility refuses everything",
              unbalanced.refusal == .unbalancedSupport)

        let incoherent = BilateralGate.decide(
            measure: .regionColour,
            pose: BilateralPose.read(
                visionYaw: 0, midlineOffsets: [0.2, -0.2, 0.15], rollDegrees: 0),
            illumination: evenLight, control: goodControl,
            supportIsBalanced: true)
        check("landmarks that disagree about the midline refuse everything",
              incoherent.refusal == .midlineIncoherent)

        // Area is refused for the same reason texture is — no grounded noise
        // model — and would still not be offered if one arrived, because a nod
        // changes projected area and `BilateralPose` deliberately does not
        // estimate pitch. Two independent reasons, and the test pins both so
        // that supplying one does not silently turn the measurement on.
        let area = BilateralGate.decide(
            measure: .regionArea, pose: agreeing, illumination: evenLight,
            control: goodControl, supportIsBalanced: true)
        check("an area comparison is refused for want of a noise model",
              !area.admits && area.refusal == .noReference)
        check("and would still carry the unmeasured-pitch problem",
              BilateralMeasure.regionArea.sensitiveToUnmeasuredPitch
                  && !BilateralMeasure.regionArea.admitsMagnitude)

        check("a refused decision has a floor nothing can clear",
              widthUnderTurn.floor == .infinity)

        // Texture is measurable and not comparable: the band-pass correlates
        // neighbouring pixels, so the pixel count overstates the independent
        // information by an unmeasured factor and no floor built from it is
        // grounded. Withheld until a real test-retest figure exists.
        let texture = BilateralGate.decide(
            measure: .regionTexture, pose: agreeing, illumination: evenLight,
            control: goodControl, supportIsBalanced: true)
        check("texture is withheld even on a perfect frame",
              !texture.admits && texture.refusal == .noReference)
        check("and colour is refused for the same reason",
              BilateralGate.decide(
                measure: .regionColour, pose: agreeing, illumination: evenLight,
                control: goodControl, supportIsBalanced: true).refusal == .noReference)

        // The failure that produced BilateralControl: without a control of the
        // same statistic, a per-pair measurement has no grounded floor and must
        // not be compared at all.
        check("a per-pair measurement with no control is refused outright",
              colourWithNoControl.refusal == .noReference && !colourWithNoControl.admits)

        // The state the module is actually in: nothing is compared.
        check("no measurement currently has a grounded noise model",
              BilateralMeasure.allCases.allSatisfy { !$0.hasGroundedNoiseModel })
        check("so every measurement is refused, whatever the frame looks like",
              BilateralMeasure.allCases.allSatisfy { measure in
                  !BilateralGate.decide(
                    measure: measure, pose: agreeing, illumination: evenLight,
                    control: goodControl, supportIsBalanced: true).admits
              })

        // ------------------------------------------------------------------
        print("\nVerdicts")

        // Judged directly against a constructed Decision, bypassing the gate,
        // so these exercise the verdict rather than the grounding.
        func reading(_ measure: BilateralMeasure, _ negative: Double, _ positive: Double,
                     support: Int = 400) -> BilateralReading {
            BilateralReading(
                measure: measure, label: "cheek",
                negative: negative, positive: positive,
                negativeSupport: support, positiveSupport: support)
        }

        let grounded = BilateralGate.Decision(
            admits: true, refusal: nil, floor: 0.05, floorIsGrounded: true)

        let small = BilateralComparison.judge(
            reading(.regionTexture, 100, 102), decision: grounded)
        check("a difference inside the floor is indistinguishable, not absent",
              { if case .indistinguishable = small.outcome { return true }; return false }())
        check("and names no side", small.larger == nil)

        let clear = BilateralComparison.judge(
            reading(.regionTexture, 100, 130), decision: grounded)
        check("a difference well over the floor is a finding", clear.outcome.isFinding)
        check("and names the larger side", clear.larger == .positiveU)

        // The outcome that keeps this feature safe to ship.
        let faint = BilateralComparison.judge(
            reading(.landmarkDistance, 1.00, 1.045),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0.01, floorIsGrounded: true),
            perceptualThreshold: 0.06)
        check("real but invisible is its own outcome",
              { if case .belowPerception = faint.outcome { return true }; return false }(),
              "\(faint.outcome)")
        check("and it still reports a direction", faint.larger != nil)

        let ungrounded = BilateralComparison.judge(
            reading(.regionTexture, 100, 130),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0, floorIsGrounded: false))
        check("a floor resting on nothing withholds rather than finds everything",
              { if case let .withheld(reason) = ungrounded.outcome {
                    return reason == .noReference }; return false }())

        let zeroMean = BilateralComparison.judge(
            reading(.regionTexture, 0, 0), decision: grounded)
        check("a pair with no signal withholds rather than dividing by zero",
              !zeroMean.outcome.wasMeasured)

        let refused = BilateralComparison.judge(
            reading(.contourWidth, 1, 2), decision: widthUnderTurn)
        check("a refused gate produces a withheld verdict, not a finding",
              !refused.outcome.wasMeasured && !refused.outcome.isFinding)

        // ------------------------------------------------------------------
        print("\nSentences")

        let marked = BilateralSubject.marked(side: .positiveU, label: "the eye I treat")
        check("a marked side is called what the person called it",
              clear.sentence(subject: marked).lowercased().contains("the eye i treat"),
              clear.sentence(subject: marked))
        check("and the other side is not given a second guess",
              BilateralComparison.judge(
                reading(.regionTexture, 130, 100), decision: grounded)
                .sentence(subject: marked).lowercased().contains("the other side"))
        check("an unlabelled comparison names no side",
              !clear.sentence(subject: .unlabelled).lowercased().contains("left")
                  && !clear.sentence(subject: .unlabelled).lowercased().contains("right"))

        let graded = BilateralComparison.judge(
            reading(.ordinalGrade, 2, 4), decision: grounded)
        check("a grade reports a direction and refuses a size",
              graded.outcome.isFinding
                  && !graded.sentence(subject: .unlabelled).contains("%"))

        let tiny = BilateralComparison.judge(
            reading(.regionTexture, 1000, 1004),
            decision: BilateralGate.Decision(
                admits: true, refusal: nil, floor: 0.001, floorIsGrounded: true))
        check("a sub-one-percent finding does not render as 0%",
              !tiny.sentence(subject: .unlabelled).contains("0%"),
              tiny.sentence(subject: .unlabelled))

        check("every refusal says something a person could act on",
              [BilateralGate.Refusal.headTurned, .poseUnverifiable, .midlineIncoherent,
               .unevenLight, .overexposed, .highlight, .unbalancedSupport,
               .pitchUnknown, .noReference]
                .allSatisfy { $0.summary.count > 40 })
        check("and overexposure is not reported as uneven lighting",
              BilateralGate.Refusal.overexposed.summary
                  != BilateralGate.Refusal.unevenLight.summary)

        // ------------------------------------------------------------------
        print("\nReferences carry their provenance")

        check("every reference names a source",
              BilateralNorms.all.allSatisfy { !$0.source.isEmpty })
        check("a not-measured reference has no number to be mistaken for one",
              BilateralNorms.all.allSatisfy {
                  $0.standing != .notMeasured || $0.value == nil })
        // The test-retest figure is no longer absent: it is a measured lower
        // bound, usable to refuse a finding and not to support one.
        check("the re-measurement bound is measured, not absent",
              BilateralNorms.bilateralTestRetest.standing == .measuredLowerBound
                  && BilateralNorms.bilateralTestRetest.isUsable)
        check("and a fraction-basis floor was set from it",
              BilateralControl.irreducibleFloor
                  == (BilateralNorms.bilateralTestRetest.value ?? -1))
        check("the pigment channel drifts far more than the one that ships",
              (BilateralNorms.bilateralPigmentDrift.value ?? 0)
                  > 4 * (BilateralNorms.bilateralTestRetest.value ?? 1))
        check("the perceptual band brackets the point estimate",
              BilateralNorms.perceptibleBandInInterocularUnits.low
                  < BilateralNorms.perceptibleBandInInterocularUnits.high)
        check("the threshold used is the wider end",
              BilateralNorms.perceptibleInInterocularUnits
                  == BilateralNorms.perceptibleBandInInterocularUnits.high)

        // ------------------------------------------------------------------
        print("\nDisjoint masks")

        // The control's premise is that the other pairs share the frame but
        // not the condition. Overlapping masks break it exactly where it
        // matters, so the bilateral comparison resolves them first.
        if let disjointGeometry = try? SkinLandmarks.geometry(
            in: SkinFixture.face(), points: SkinFixture.points()) {
            let map = SkinRegions.build(from: disjointGeometry)
            let disjoint = BilateralRegions.build(from: map)

            var seen = [Int](repeating: 0, count: map.width * map.height)
            for pair in BilateralRegionPair.all {
                for region in [pair.negative, pair.positive] {
                    let mask = disjoint.mask(region)
                    for index in 0..<mask.count where mask[index] == 1 {
                        seen[index] += 1
                    }
                }
            }
            check("no pixel belongs to two paired regions",
                  seen.allSatisfy { $0 <= 1 },
                  "\(seen.filter { $0 > 1 }.count) pixel(s) claimed twice")
            check("the region map it narrows genuinely overlapped",
                  disjoint.contestedPixels > 0,
                  "nothing was contested, so this resolved nothing")
            check("resolution only removes pixels, never adds them",
                  BilateralRegionPair.all.allSatisfy { pair in
                      disjoint.area(pair.negative) <= map.area(pair.negative)
                          && disjoint.area(pair.positive) <= map.area(pair.positive)
                  })
            check("and enough survives to measure",
                  BilateralRegionPair.all.contains {
                      disjoint.isUsable($0.negative, unit: map.frame.unit)
                          && disjoint.isUsable($0.positive, unit: map.frame.unit)
                  })
            // A symmetric face must resolve symmetrically, or the resolution
            // itself has introduced a handedness bias.
            for pair in BilateralRegionPair.all {
                let negative = Double(disjoint.area(pair.negative))
                let positive = Double(disjoint.area(pair.positive))
                guard min(negative, positive) > 0 else { continue }
                check("\(pair.label): resolves evenly on a symmetric face",
                      abs(negative - positive) / max(negative, positive) < 0.12,
                      String(format: "%.0f vs %.0f", negative, positive))
            }
        } else {
            check("the fixture face could be located for the mask check", false)
        }

        // ------------------------------------------------------------------
        print("\nRegion pairing")

        let paired = Set(BilateralRegionPair.all.flatMap { [$0.negative, $0.positive] })
        let midline = Set(BilateralRegionPair.midline)
        check("every region is either paired or on the midline",
              paired.union(midline) == Set(SkinRegion.allCases),
              "unclassified: \(Set(SkinRegion.allCases).subtracting(paired.union(midline)))")
        check("and none is both", paired.isDisjoint(with: midline))
        check("a pair maps each side to a different region",
              BilateralRegionPair.all.allSatisfy { $0.negative != $0.positive })
        check("the midline belongs to neither side",
              !BilateralSide.negativeU.contains(u: 0)
                  && !BilateralSide.positiveU.contains(u: 0))

        // ------------------------------------------------------------------
        print("\nEnd to end, on a face drawn perfectly symmetric")

        let raster = SkinFixture.face()
        guard let geometry = try? SkinLandmarks.geometry(
            in: raster, points: SkinFixture.points()) else {
            print("  FAIL  the fixture face could not be located")
            print("\n\(checks - failures)/\(checks + 1) checks passed")
            exit(1)
        }
        let regions = SkinRegions.build(from: geometry)
        let symmetric = BilateralEngine.analyse(
            raster: raster, geometry: geometry, regions: regions)

        // The fixture is hand-assembled, so it carries no Vision pose at all —
        // which must read as unknown rather than as frontal.
        check("a hand-assembled face reports no pose rather than a frontal one",
              !symmetric.pose.yawIsKnown)
        check("its lighting admits colour", symmetric.illumination.admitsColour,
              "tilt \(symmetric.illumination.tilt) specular "
                  + "\(symmetric.illumination.specularShare)")
        // Nothing is compared today, and that is the point: the engine reads
        // every pair and withholds every comparison. The distinction that must
        // survive is between "withheld" and "measured and found nothing".
        check("every comparison is withheld rather than silently absent",
              !symmetric.comparisons.isEmpty
                  && symmetric.comparisons.allSatisfy { !$0.outcome.wasMeasured })
        check("and each withholding names a reason",
              symmetric.comparisons.allSatisfy {
                  if case .withheld = $0.outcome { return true }
                  return false
              })
        check("A SYMMETRIC FACE PRODUCES NO FINDINGS",
              symmetric.findings.isEmpty,
              symmetric.findings
                  .map { "\($0.measure.rawValue)/\($0.label)" }
                  .joined(separator: ", "))
        check("and no whole-side claim either",
              symmetric.globals.isEmpty,
              symmetric.globals.map { $0.measure.rawValue }.joined(separator: ", "))
        check("the readings are still taken, so a grounded model would work",
              symmetric.comparisons.contains { $0.measure == .regionColour })

        // One cheek genuinely redder. The finding must appear, and it must
        // appear on the cheek rather than smeared across every pair.
        let reddened = tintCheek(raster)
        if let reddenedGeometry = try? SkinLandmarks.geometry(
            in: reddened, points: SkinFixture.points()) {
            let map = SkinRegions.build(from: reddenedGeometry)
            let result = BilateralEngine.analyse(
                raster: reddened, geometry: reddenedGeometry, regions: map)
            // The reading still moves — the measurement works — and the
            // comparison is still withheld, because the noise model does not.
            // Both halves matter: a module that stopped measuring could not be
            // re-enabled, and one that reported this would be reporting
            // something a six percent exposure change can undo.
            let cheek = result.comparisons.first {
                $0.measure == .regionColour && $0.label == "cheek"
            }
            check("a reddened cheek still moves the reading",
                  abs(cheek?.reading.comparableDifference ?? 0) > 0.5,
                  "difference \(cheek?.reading.comparableDifference ?? .nan)")
            check("and the comparison is withheld rather than reported",
                  result.findings.isEmpty,
                  result.findings.map(\.label).joined(separator: ", "))
        } else {
            check("the reddened fixture could be located", false)
        }

        // The whole left half darkened: a lighting asymmetry, not a finding.
        let shaded = darkenNegativeSide(raster, centreX: SkinFixture.Truth.centreX)
        if let shadedGeometry = try? SkinLandmarks.geometry(
            in: shaded, points: SkinFixture.points()) {
            let map = SkinRegions.build(from: shadedGeometry)
            let result = BilateralEngine.analyse(
                raster: shaded, geometry: shadedGeometry, regions: map)
            check("UNEVEN LIGHT IS NOT REPORTED AS AN ASYMMETRY",
                  !result.findings.contains { $0.measure == .regionColour },
                  result.findings.map { "\($0.measure.rawValue)/\($0.label)" }
                      .joined(separator: ", "))
            check("and the lighting is described rather than ignored",
                  abs(result.illumination.tilt) > BilateralIllumination.negligibleLogRatio,
                  "tilt \(result.illumination.tilt)")
            check("while the frame still yields a colour comparison to withhold",
                  result.comparisons.contains { $0.measure == .regionColour })
            check("and shape is withheld rather than silently absent",
                  result.comparisons.contains {
                      $0.measure == .contourWidth && !$0.outcome.wasMeasured })
        } else {
            check("the shaded fixture could be located", false)
        }

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }

    // MARK: - Fixture perturbations

    /// Redden one cheek and nothing else.
    ///
    /// A localised change, so the lighting decomposition should leave it in the
    /// residual for that pair rather than absorbing it into the global tilt.
    static func tintCheek(_ raster: SkinRaster) -> SkinRaster {
        var pixels = raster.pixels
        let centreX = SkinFixture.Truth.centreX + 62
        let centreY = SkinFixture.Truth.eyeY + 58
        for y in 0..<raster.height {
            for x in 0..<raster.width {
                let dx = (Double(x) - centreX) / 46
                let dy = (Double(y) - centreY) / 40
                let radius = dx * dx + dy * dy
                guard radius <= 1 else { continue }
                let fade = 1 - radius
                let p = (y * raster.width + x) * 4
                pixels[p] = clampByte(Double(pixels[p]) + 34 * fade)
                pixels[p + 1] = clampByte(Double(pixels[p + 1]) - 14 * fade)
                pixels[p + 2] = clampByte(Double(pixels[p + 2]) - 12 * fade)
            }
        }
        return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
    }

    /// Darken everything on one side of the frame, the way a window does.
    static func darkenNegativeSide(_ raster: SkinRaster, centreX: Double) -> SkinRaster {
        var pixels = raster.pixels
        for y in 0..<raster.height {
            for x in 0..<raster.width where Double(x) < centreX {
                let p = (y * raster.width + x) * 4
                for channel in 0..<3 {
                    pixels[p + channel] = clampByte(Double(pixels[p + channel]) * 0.78)
                }
            }
        }
        return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
    }

    static func clampByte(_ value: Double) -> UInt8 {
        UInt8(max(0, min(255, value.rounded())))
    }
}
