import XCTest
import UIKit

@testable import Axis

final class FaceAutoCaptureGateTests: XCTestCase {
    private func legacyThreeSampleGate() -> FaceAutoCaptureGate {
        FaceAutoCaptureGate(
            requiredGoodSamples: 3,
            requiredStableDuration: 1.0,
            maximumSampleGap: 1.25
        )
    }

    private func landmarkOverlay(
        confidence: Double = 0.9,
        sourceAspectRatio: Double = 0.75,
        missingAnchor: FaceLandmarkAnchor? = nil,
        offset: CGPoint = .zero
    ) -> FaceLandmarkOverlay? {
        var anchors: [FaceLandmarkAnchor: CGPoint] = [
            .leftEye: CGPoint(x: 0.40, y: 0.62),
            .rightEye: CGPoint(x: 0.60, y: 0.62),
            .nose: CGPoint(x: 0.50, y: 0.49),
            .mouth: CGPoint(x: 0.50, y: 0.37),
        ]
        if let missingAnchor {
            anchors.removeValue(forKey: missingAnchor)
        }
        anchors = anchors.mapValues {
            CGPoint(x: $0.x + offset.x, y: $0.y + offset.y)
        }
        return FaceLandmarkOverlay(
            anchors: anchors,
            // The default fixture already occupies the canonical 3:4 guide so
            // tests that ask for an exact match remain exact after targets are
            // normalized away from their source photograph's crop.
            boundingBox: CGRect(x: 0.265, y: 0.20, width: 0.47, height: 0.60),
            sourceAspectRatio: sourceAspectRatio,
            observationConfidence: confidence
        )
    }

    private func faceLocalLandmarkOverlay(
        sourceAspectRatio: Double,
        boundingBox: CGRect
    ) -> FaceLandmarkOverlay? {
        let localAnchors: [FaceLandmarkAnchor: CGPoint] = [
            .leftEye: CGPoint(x: 0.28, y: 0.69),
            .rightEye: CGPoint(x: 0.72, y: 0.69),
            .nose: CGPoint(x: 0.50, y: 0.46),
            .mouth: CGPoint(x: 0.50, y: 0.25),
        ]
        return FaceLandmarkOverlay(
            anchors: localAnchors.mapValues {
                FaceLandmarkOverlay.imagePoint(
                    fromFaceLocalPoint: $0,
                    boundingBox: boundingBox
                )
            },
            boundingBox: boundingBox,
            sourceAspectRatio: sourceAspectRatio,
            observationConfidence: 0.9
        )
    }

    func testLiveLandmarkOverlayFiltersUncertainOrIncompleteDetections() {
        XCTAssertNil(landmarkOverlay(
            confidence: FaceLandmarkOverlay.minimumObservationConfidence - 0.01
        ))
        XCTAssertNil(landmarkOverlay(missingAnchor: .mouth))
        XCTAssertNotNil(landmarkOverlay(
            confidence: FaceLandmarkOverlay.minimumObservationConfidence
        ))

        let side = landmarkOverlay(missingAnchor: .rightEye)
        XCTAssertNotNil(side, "A side view may legitimately hide its far eye")
        XCTAssertFalse(side?.hasAllAnchors ?? true)
        XCTAssertNil(side.flatMap(FaceDotTarget.baseline(from:)))
        XCTAssertNotNil(side.flatMap(FaceDotTarget.sideBaseline(from:)))
    }

    func testDotAlignmentRequiresAllFourSemanticDotsToMatchTheirRings() throws {
        let reference = try XCTUnwrap(landmarkOverlay())
        let target = FaceDotTarget(reference)
        let exact = try XCTUnwrap(FaceDotAlignmentAssessment.assess(
            live: reference,
            target: target
        ))
        XCTAssertTrue(exact.matches)
        XCTAssertEqual(exact.rmsError, 0, accuracy: 0.0001)

        let shifted = try XCTUnwrap(landmarkOverlay(offset: CGPoint(x: 0.08, y: 0)))
        let mismatch = try XCTUnwrap(FaceDotAlignmentAssessment.assess(
            live: shifted,
            target: target
        ))
        XCTAssertFalse(mismatch.matches)
        // Vision remains unmirrored until preview projection, so a positive
        // source-space x offset appears left in the selfie preview. Guidance
        // must describe the user's visible correction, which is to move right.
        XCTAssertEqual(mismatch.adjustment, .moveRight)
    }

    func testRelaxedDotToleranceAcceptsHandJitterButRejectsVisibleDrift() throws {
        let reference = try XCTUnwrap(landmarkOverlay())
        let target = FaceDotTarget(reference)

        let handJitter = try XCTUnwrap(landmarkOverlay(
            offset: CGPoint(x: 0.02, y: 0)
        ))
        XCTAssertTrue(try XCTUnwrap(
            FaceDotAlignmentAssessment.assess(live: handJitter, target: target)
        ).matches)

        let visibleDrift = try XCTUnwrap(landmarkOverlay(
            offset: CGPoint(x: 0.03, y: 0)
        ))
        XCTAssertFalse(try XCTUnwrap(
            FaceDotAlignmentAssessment.assess(live: visibleDrift, target: target)
        ).matches)
    }

    func testSideDotAlignmentCanUseOneVisibleEyeWithoutWeakeningFront() throws {
        let full = try XCTUnwrap(landmarkOverlay())
        let partial = try XCTUnwrap(landmarkOverlay(missingAnchor: .rightEye))
        let fullTarget = FaceDotTarget(full)
        let sideTarget = try XCTUnwrap(FaceDotTarget.sideBaseline(from: partial))

        XCTAssertNil(
            FaceDotAlignmentAssessment.assess(live: partial, target: fullTarget),
            "The default frontal assessment must remain four-dot strict"
        )
        XCTAssertTrue(try XCTUnwrap(FaceDotAlignmentAssessment.assess(
            live: partial,
            target: sideTarget,
            minimumMatchedAnchors: FaceLandmarkOverlay.minimumVisibleAnchorCount
        )).matches)

        let jitteredSide = try XCTUnwrap(landmarkOverlay(
            missingAnchor: .rightEye,
            offset: CGPoint(x: 0.02, y: 0)
        ))
        XCTAssertTrue(try XCTUnwrap(FaceDotAlignmentAssessment.assess(
            live: jitteredSide,
            target: sideTarget,
            minimumMatchedAnchors: FaceLandmarkOverlay.minimumVisibleAnchorCount
        )).matches)

        let oppositeEyeOnly = try XCTUnwrap(landmarkOverlay(missingAnchor: .leftEye))
        XCTAssertNil(
            FaceDotAlignmentAssessment.assess(
                live: oppositeEyeOnly,
                target: sideTarget,
                minimumMatchedAnchors: FaceLandmarkOverlay.minimumVisibleAnchorCount
            ),
            "Never turn green from only a nose and mouth when eye tracking changes"
        )
        let replacement = try XCTUnwrap(SkinScanView.replacementSideDotTarget(
            current: sideTarget,
            live: oppositeEyeOnly,
            pose: .left
        ))
        XCTAssertEqual(
            replacement,
            try XCTUnwrap(FaceDotTarget.sideBaseline(from: oppositeEyeOnly))
        )
        XCTAssertTrue(try XCTUnwrap(FaceDotAlignmentAssessment.assess(
            live: oppositeEyeOnly,
            target: replacement,
            minimumMatchedAnchors: FaceLandmarkOverlay.minimumVisibleAnchorCount
        )).matches)
        XCTAssertNil(SkinScanView.replacementSideDotTarget(
            current: sideTarget,
            live: oppositeEyeOnly,
            pose: .front
        ))
    }

    func testDotGuidanceUsesDisplayDirectionForVerticalPhoneMovement() throws {
        let reference = try XCTUnwrap(landmarkOverlay())
        let target = FaceDotTarget(reference)

        // Positive Vision y renders above the target in the selfie preview.
        let above = try XCTUnwrap(landmarkOverlay(offset: CGPoint(x: 0, y: 0.08)))
        XCTAssertEqual(
            FaceDotAlignmentAssessment.assess(live: above, target: target)?.adjustment,
            .raisePhone
        )

        // Negative Vision y renders below; lowering the phone lifts the face.
        let below = try XCTUnwrap(landmarkOverlay(offset: CGPoint(x: 0, y: -0.08)))
        XCTAssertEqual(
            FaceDotAlignmentAssessment.assess(live: below, target: target)?.adjustment,
            .lowerPhone
        )
    }

    func testOneVisiblyOutsideDotCannotTurnTheOverlayGreen() throws {
        let reference = try XCTUnwrap(landmarkOverlay())
        let target = FaceDotTarget(reference)
        var anchors = reference.anchors
        let mouth = try XCTUnwrap(anchors[.mouth])
        anchors[.mouth] = CGPoint(x: mouth.x + 0.04, y: mouth.y)
        let outlier = try XCTUnwrap(FaceLandmarkOverlay(
            anchors: anchors,
            boundingBox: reference.boundingBox,
            sourceAspectRatio: reference.sourceAspectRatio,
            observationConfidence: reference.observationConfidence
        ))

        let assessment = try XCTUnwrap(
            FaceDotAlignmentAssessment.assess(live: outlier, target: target)
        )
        XCTAssertFalse(assessment.matches)
        XCTAssertGreaterThan(assessment.maximumError, FaceDotAlignmentAssessment.maximumPointError)
    }

    func testGreenMeansExactlyGoodDistanceAndMatchingDots() throws {
        let reference = try XCTUnwrap(landmarkOverlay())
        let target = FaceDotTarget(reference)
        let exact = try XCTUnwrap(
            FaceDotAlignmentAssessment.assess(live: reference, target: target)
        )
        let shifted = try XCTUnwrap(landmarkOverlay(offset: CGPoint(x: 0.08, y: 0)))
        let mismatch = try XCTUnwrap(
            FaceDotAlignmentAssessment.assess(live: shifted, target: target)
        )

        let aligned = FaceOverlayReadiness.alignmentHint(framing: .good, dots: exact)
        XCTAssertTrue(FaceOverlayReadiness.isGreen(alignmentHint: aligned))
        XCTAssertFalse(FaceOverlayReadiness.isGreen(alignmentHint:
            FaceOverlayReadiness.alignmentHint(framing: .closer, dots: exact)
        ))
        XCTAssertFalse(FaceOverlayReadiness.isGreen(alignmentHint:
            FaceOverlayReadiness.alignmentHint(framing: .good, dots: mismatch)
        ))

        // Motion can delay the shutter without changing the meaning of green.
        let moving = FaceCaptureFrameQuality(laplacianVariance: 120, movementScore: 2)
        XCTAssertEqual(
            FaceCaptureFraming.readinessHint(framing: aligned, quality: moving),
            .holdStill
        )
        XCTAssertTrue(FaceOverlayReadiness.isGreen(alignmentHint: aligned))
    }

    func testSkinSidePosesMustComeFromOppositeTurns() {
        func position(yaw: Double, roll: Double = 0) -> FacePositionObservation {
            FacePositionObservation(
                faceCount: 1,
                boundingBox: CGRect(x: 0.27, y: 0.22, width: 0.46, height: 0.58),
                yawDegrees: yaw,
                rollDegrees: roll
            )
        }

        XCTAssertTrue(SkinScanView.poseIsReady(position(yaw: 0), for: .front, firstSideYaw: nil))
        XCTAssertFalse(SkinScanView.poseIsReady(position(yaw: 45), for: .front, firstSideYaw: nil))
        XCTAssertTrue(SkinScanView.poseIsReady(position(yaw: 45), for: .left, firstSideYaw: nil))
        XCTAssertFalse(SkinScanView.poseIsReady(position(yaw: -45), for: .left, firstSideYaw: nil))
        XCTAssertFalse(SkinScanView.poseIsReady(position(yaw: 90), for: .left, firstSideYaw: nil))
        XCTAssertFalse(SkinScanView.poseIsReady(position(yaw: 45), for: .right, firstSideYaw: 45))
        XCTAssertTrue(SkinScanView.poseIsReady(position(yaw: -45), for: .right, firstSideYaw: 45))
        XCTAssertFalse(SkinScanView.poseIsReady(position(yaw: -45), for: .right, firstSideYaw: -45))
        XCTAssertFalse(SkinScanView.poseIsReady(position(yaw: -45, roll: 10), for: .right, firstSideYaw: 45))
        XCTAssertFalse(
            SkinScanView.poseIsReady(position(yaw: -60), for: .right, firstSideYaw: 12),
            "The two sides must use comparable turn angles"
        )
    }

    func testSkinSideGuideShowsRingsBeforeItsCaptureTargetLocks() throws {
        let live = try XCTUnwrap(landmarkOverlay())
        let provisional = try XCTUnwrap(
            SkinScanView.displayDotTarget(saved: nil, live: live, pose: .left)
        )
        XCTAssertEqual(provisional, FaceDotTarget(live))

        let savedOverlay = try XCTUnwrap(
            landmarkOverlay(offset: CGPoint(x: 0.015, y: -0.01))
        )
        let saved = FaceDotTarget(savedOverlay)
        XCTAssertEqual(
            SkinScanView.displayDotTarget(saved: saved, live: live, pose: .left),
            saved,
            "Once a side target locks, live landmarks must not move its rings"
        )
        XCTAssertNil(SkinScanView.displayDotTarget(saved: nil, live: nil, pose: .left))

        let partial = try XCTUnwrap(landmarkOverlay(missingAnchor: .rightEye))
        XCTAssertNil(SkinScanView.displayDotTarget(saved: nil, live: partial, pose: .front))
        XCTAssertNotNil(SkinScanView.displayDotTarget(saved: nil, live: partial, pose: .left))
    }

    func testSkinSideInstructionsNameTheRequestedShoulder() {
        XCTAssertEqual(SkinScanView.Pose.left.title, "Turn your face left")
        XCTAssertTrue(SkinScanView.Pose.left.hint.contains("left shoulder"))
        XCTAssertEqual(SkinScanView.Pose.right.title, "Turn your face right")
        XCTAssertTrue(SkinScanView.Pose.right.hint.contains("right shoulder"))
    }

    func testSkinSideAutoCaptureRequiresPoseDotsDistanceFocusAndStillness() throws {
        let landmarks = try XCTUnwrap(landmarkOverlay())
        let target = FaceDotTarget(landmarks)
        let sidePosition = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.27, y: 0.22, width: 0.46, height: 0.58),
            yawDegrees: 45,
            rollDegrees: 0
        )
        let ready = FaceCaptureFrameSample(
            id: 41,
            position: sidePosition,
            skinFraction: 0.7,
            quality: FaceCaptureFrameQuality(
                laplacianVariance: 120,
                movementScore: 0.2
            ),
            landmarkOverlay: landmarks
        )

        XCTAssertEqual(
            SkinScanView.captureHint(
                for: ready,
                target: target,
                pose: .left,
                firstSideYaw: nil
            ),
            .good
        )

        let partialLandmarks = try XCTUnwrap(landmarkOverlay(missingAnchor: .rightEye))
        let partialTarget = try XCTUnwrap(FaceDotTarget.sideBaseline(from: partialLandmarks))
        let partialReady = FaceCaptureFrameSample(
            id: 44,
            position: sidePosition,
            skinFraction: 0.7,
            quality: FaceCaptureFrameQuality(
                laplacianVariance: 120,
                movementScore: 0.2
            ),
            landmarkOverlay: partialLandmarks
        )
        XCTAssertEqual(
            SkinScanView.captureHint(
                for: partialReady,
                target: partialTarget,
                pose: .left,
                firstSideYaw: nil
            ),
            .good,
            "A missing far eye must not block a valid side auto-capture"
        )

        var gate = FaceAutoCaptureGate(
            requiredGoodSamples: 2,
            requiredStableDuration: 0.2,
            maximumSampleGap: 0.4
        )
        XCTAssertEqual(
            gate.sample(.good, at: 100),
            .stabilizing(goodSamples: 1, requiredSamples: 2)
        )
        XCTAssertEqual(gate.sample(.good, at: 100.25), .capture)
        XCTAssertEqual(gate.sample(.good, at: 100.3), .latched)

        XCTAssertEqual(
            SkinScanView.captureHint(
                for: ready,
                target: target,
                pose: .right,
                firstSideYaw: 45
            ),
            .faceForward,
            "The second side must turn opposite the first"
        )

        let moving = FaceCaptureFrameSample(
            id: 42,
            position: sidePosition,
            skinFraction: 0.7,
            quality: FaceCaptureFrameQuality(
                laplacianVariance: 120,
                movementScore: 1.1
            ),
            landmarkOverlay: landmarks
        )
        XCTAssertEqual(
            SkinScanView.captureHint(
                for: moving,
                target: target,
                pose: .left,
                firstSideYaw: nil
            ),
            .holdStill
        )

        let soft = FaceCaptureFrameSample(
            id: 43,
            position: sidePosition,
            skinFraction: 0.7,
            quality: FaceCaptureFrameQuality(
                laplacianVariance: 40,
                movementScore: 0.2
            ),
            landmarkOverlay: landmarks
        )
        XCTAssertEqual(
            SkinScanView.captureHint(
                for: soft,
                target: target,
                pose: .left,
                firstSideYaw: nil
            ),
            .focus
        )
        XCTAssertEqual(
            SkinScanView.captureHint(
                for: ready,
                target: nil,
                pose: .left,
                firstSideYaw: nil
            ),
            .improveLighting
        )
    }

    func testImportedSkinPhotosRequireOneReadableFaceAtTheRequestedAngle() {
        func position(
            faceCount: Int = 1,
            yaw: Double? = 0,
            roll: Double? = 0
        ) -> FacePositionObservation {
            FacePositionObservation(
                faceCount: faceCount,
                boundingBox: faceCount == 1
                    ? CGRect(x: 0.27, y: 0.22, width: 0.46, height: 0.58)
                    : nil,
                yawDegrees: yaw,
                rollDegrees: roll
            )
        }

        XCTAssertNotNil(SkinScanView.importValidationError(nil, for: .front, firstSideYaw: nil))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(faceCount: 0),
            for: .front,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(faceCount: 2),
            for: .front,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: nil),
            for: .front,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(roll: nil),
            for: .front,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(roll: 9),
            for: .front,
            firstSideYaw: nil
        ))

        XCTAssertNil(SkinScanView.importValidationError(
            position(yaw: 0),
            for: .front,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: 45),
            for: .front,
            firstSideYaw: nil
        ))
        XCTAssertNil(SkinScanView.importValidationError(
            position(yaw: 45),
            for: .left,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: -45),
            for: .left,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: 0),
            for: .left,
            firstSideYaw: nil
        ))
    }

    func testImportedFinalSideMustOpposeTheFirstImportedSide() {
        func position(yaw: Double) -> FacePositionObservation {
            FacePositionObservation(
                faceCount: 1,
                boundingBox: CGRect(x: 0.27, y: 0.22, width: 0.46, height: 0.58),
                yawDegrees: yaw,
                rollDegrees: 0
            )
        }

        XCTAssertNil(SkinScanView.importValidationError(
            position(yaw: -45),
            for: .right,
            firstSideYaw: 45
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: 45),
            for: .right,
            firstSideYaw: 45
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: -45),
            for: .right,
            firstSideYaw: nil
        ))
        XCTAssertNotNil(SkinScanView.importValidationError(
            position(yaw: -4),
            for: .right,
            firstSideYaw: 45
        ))
    }

    func testSkinCaptureLayoutPreservesPreviewAndScrollsControlsOnShortScreens() {
        let shortHeight = CGFloat(375)
        let compact = SkinScanView.captureLayoutMetrics(
            availableHeight: shortHeight,
            accessibilitySize: false
        )
        let compactPreview = shortHeight - compact.panelHeight

        XCTAssertGreaterThanOrEqual(compactPreview, compact.minimumPreviewHeight)
        XCTAssertGreaterThanOrEqual(compactPreview, 180)

        let regular = SkinScanView.captureLayoutMetrics(
            availableHeight: 800,
            accessibilitySize: false
        )
        let accessibility = SkinScanView.captureLayoutMetrics(
            availableHeight: 800,
            accessibilitySize: true
        )

        XCTAssertGreaterThan(accessibility.panelHeight, regular.panelHeight)
        XCTAssertGreaterThanOrEqual(
            800 - accessibility.panelHeight,
            accessibility.minimumPreviewHeight
        )
        XCTAssertGreaterThanOrEqual(
            800 - regular.panelHeight,
            regular.minimumPreviewHeight
        )
    }

    func testBaselineDotTargetKeepsFacialProportionsButMovesThemIntoIdealBox() throws {
        let live = try XCTUnwrap(landmarkOverlay(offset: CGPoint(x: -0.08, y: 0.06)))
        let target = try XCTUnwrap(FaceDotTarget.baseline(from: live))

        XCTAssertEqual(target.boundingBox.midX, 0.5, accuracy: 0.0001)
        XCTAssertEqual(target.boundingBox.midY, 0.5, accuracy: 0.0001)
        XCTAssertEqual(target.boundingBox.width, 0.47, accuracy: 0.0001)
    }

    func testSquareAndLandscapeReferencesAlignWithThePortraitLiveGuide() throws {
        let physicalFaceAspect = CGFloat(1.28)
        func box(
            sourceAspect: Double,
            width: CGFloat,
            origin: CGPoint
        ) -> CGRect {
            CGRect(
                origin: origin,
                size: CGSize(
                    width: width,
                    height: width * physicalFaceAspect * CGFloat(sourceAspect)
                )
            )
        }

        let liveBox = box(
            sourceAspect: FaceDotTarget.guideAspectRatio,
            width: FaceDotTarget.guideFaceWidth,
            origin: CGPoint(
                x: 0.5 - FaceDotTarget.guideFaceWidth / 2,
                y: 0.5 - (
                    FaceDotTarget.guideFaceWidth
                        * physicalFaceAspect
                        * CGFloat(FaceDotTarget.guideAspectRatio)
                ) / 2
            )
        )
        let live = try XCTUnwrap(faceLocalLandmarkOverlay(
            sourceAspectRatio: FaceDotTarget.guideAspectRatio,
            boundingBox: liveBox
        ))
        let livePosition = FacePositionObservation(
            faceCount: 1,
            boundingBox: liveBox,
            yawDegrees: 0,
            rollDegrees: 0
        )

        let references: [(aspect: Double, box: CGRect)] = [
            (1.0, box(
                sourceAspect: 1.0,
                width: 0.36,
                origin: CGPoint(x: 0.08, y: 0.18)
            )),
            (16.0 / 9.0, box(
                sourceAspect: 16.0 / 9.0,
                width: 0.24,
                origin: CGPoint(x: 0.62, y: 0.12)
            )),
        ]

        for reference in references {
            let overlay = try XCTUnwrap(faceLocalLandmarkOverlay(
                sourceAspectRatio: reference.aspect,
                boundingBox: reference.box
            ))
            let target = FaceDotTarget(overlay)
            let assessment = try XCTUnwrap(FaceDotAlignmentAssessment.assess(
                live: live,
                target: target
            ))
            XCTAssertTrue(assessment.matches)
            XCTAssertEqual(assessment.rmsError, 0, accuracy: 0.0001)
            XCTAssertEqual(assessment.maximumError, 0, accuracy: 0.0001)

            let rawReferencePosition = FacePositionObservation(
                faceCount: 1,
                boundingBox: reference.box,
                yawDegrees: 0,
                rollDegrees: 0
            )
            XCTAssertEqual(
                FaceCaptureFraming.referenceHint(
                    reference: target.referencePosition(preserving: rawReferencePosition),
                    current: livePosition
                ),
                .good,
                "The canonical distance gate must agree with its canonical dot rings"
            )
        }
    }

    func testCanonicalTargetDotsProjectIdenticallyRegardlessOfReferenceAspect() throws {
        let physicalFaceAspect = CGFloat(1.28)
        func overlay(aspect: Double, width: CGFloat, origin: CGPoint) throws -> FaceLandmarkOverlay {
            let box = CGRect(
                origin: origin,
                size: CGSize(
                    width: width,
                    height: width * physicalFaceAspect * CGFloat(aspect)
                )
            )
            return try XCTUnwrap(faceLocalLandmarkOverlay(
                sourceAspectRatio: aspect,
                boundingBox: box
            ))
        }

        let targets = [
            FaceDotTarget(try overlay(
                aspect: FaceDotTarget.guideAspectRatio,
                width: FaceDotTarget.guideFaceWidth,
                origin: CGPoint(x: 0.265, y: 0.2744)
            )),
            FaceDotTarget(try overlay(
                aspect: 1,
                width: 0.36,
                origin: CGPoint(x: 0.08, y: 0.18)
            )),
            FaceDotTarget(try overlay(
                aspect: 16.0 / 9.0,
                width: 0.24,
                origin: CGPoint(x: 0.62, y: 0.12)
            )),
        ]
        let preview = CGSize(width: 300, height: 400)
        let doublePreview = CGSize(width: 600, height: 800)
        let expected = targets[0]

        for target in targets {
            XCTAssertEqual(
                target.sourceAspectRatio,
                FaceDotTarget.guideAspectRatio,
                accuracy: 0.0001
            )
            XCTAssertEqual(target.boundingBox.minX, expected.boundingBox.minX, accuracy: 0.0001)
            XCTAssertEqual(target.boundingBox.minY, expected.boundingBox.minY, accuracy: 0.0001)
            XCTAssertEqual(target.boundingBox.width, expected.boundingBox.width, accuracy: 0.0001)
            XCTAssertEqual(target.boundingBox.height, expected.boundingBox.height, accuracy: 0.0001)

            for anchor in FaceLandmarkAnchor.allCases {
                let point = try XCTUnwrap(target.anchors[anchor])
                let expectedPoint = try XCTUnwrap(expected.anchors[anchor])
                let projected = target.previewPoint(for: point, in: preview)
                let expectedProjection = expected.previewPoint(for: expectedPoint, in: preview)
                XCTAssertEqual(projected.x, expectedProjection.x, accuracy: 0.001)
                XCTAssertEqual(projected.y, expectedProjection.y, accuracy: 0.001)

                let doubled = target.previewPoint(for: point, in: doublePreview)
                XCTAssertEqual(doubled.x, projected.x * 2, accuracy: 0.001)
                XCTAssertEqual(doubled.y, projected.y * 2, accuracy: 0.001)
            }
        }
    }

    func testBaselineDotsFreezeOnlyFromRepeatableSharpStableFraming() throws {
        let overlay = try XCTUnwrap(landmarkOverlay())
        let goodPosition = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.27, y: 0.22, width: 0.46, height: 0.58),
            yawDegrees: 0,
            rollDegrees: 0
        )
        func sample(
            position: FacePositionObservation,
            sharpness: Double = 120,
            movement: Double = 0.2
        ) -> FaceCaptureFrameSample {
            FaceCaptureFrameSample(
                id: 1,
                position: position,
                skinFraction: 0.5,
                quality: FaceCaptureFrameQuality(
                    laplacianVariance: sharpness,
                    movementScore: movement
                ),
                landmarkOverlay: overlay
            )
        }

        var turned = goodPosition
        turned = FacePositionObservation(
            faceCount: turned.faceCount,
            boundingBox: turned.boundingBox,
            yawDegrees: 18,
            rollDegrees: turned.rollDegrees
        )
        XCTAssertNil(FaceDotTarget.baselineCandidate(from: sample(position: turned)))
        XCTAssertNil(FaceDotTarget.baselineCandidate(from: sample(
            position: goodPosition,
            movement: 2
        )))
        XCTAssertNil(FaceDotTarget.baselineCandidate(from: sample(
            position: goodPosition,
            sharpness: 20
        )))
        XCTAssertNotNil(FaceDotTarget.baselineCandidate(from: sample(position: goodPosition)))
    }

    func testLiveLandmarkOverlayMirrorsOnlyAtPreviewConversion() throws {
        let overlay = try XCTUnwrap(landmarkOverlay())
        let visionPoint = CGPoint(x: 0.2, y: 0.75)
        let unmirrored = overlay.previewPoint(
            for: visionPoint,
            in: CGSize(width: 300, height: 400),
            mirrored: false
        )
        let mirrored = overlay.previewPoint(
            for: visionPoint,
            in: CGSize(width: 300, height: 400),
            mirrored: true
        )

        XCTAssertEqual(unmirrored.x, 60, accuracy: 0.001)
        XCTAssertEqual(unmirrored.y, 100, accuracy: 0.001)
        XCTAssertEqual(mirrored.x, 240, accuracy: 0.001)
        XCTAssertEqual(mirrored.y, 100, accuracy: 0.001)
    }

    func testLiveLandmarkOverlayMatchesAspectFillCrop() throws {
        let overlay = try XCTUnwrap(landmarkOverlay(sourceAspectRatio: 1))
        let unmirrored = overlay.previewPoint(
            for: CGPoint(x: 0.25, y: 0.75),
            in: CGSize(width: 300, height: 400),
            mirrored: false
        )

        // A square frame aspect-filled into 3:4 renders at 400 x 400 and is
        // cropped by 50 points on each horizontal edge.
        XCTAssertEqual(unmirrored.x, 50, accuracy: 0.001)
        XCTAssertEqual(unmirrored.y, 100, accuracy: 0.001)
    }

    func testFaceLocalLandmarkProjectsThroughBoundingBoxBeforePreview() throws {
        let imagePoint = FaceLandmarkOverlay.imagePoint(
            fromFaceLocalPoint: CGPoint(x: 0.25, y: 0.8),
            boundingBox: CGRect(x: 0.2, y: 0.3, width: 0.4, height: 0.5)
        )
        XCTAssertEqual(imagePoint.x, 0.3, accuracy: 0.0001)
        XCTAssertEqual(imagePoint.y, 0.7, accuracy: 0.0001)

        let overlay = try XCTUnwrap(landmarkOverlay())
        let mirrored = overlay.previewPoint(
            for: imagePoint,
            in: CGSize(width: 300, height: 400),
            mirrored: true
        )
        XCTAssertEqual(mirrored.x, 210, accuracy: 0.001)
        XCTAssertEqual(mirrored.y, 120, accuracy: 0.001)
    }

    func testThreeGoodSamplesSpanningOneSecondCapture() {
        var gate = legacyThreeSampleGate()

        XCTAssertEqual(
            gate.sample(.good, at: 10.0),
            .stabilizing(goodSamples: 1, requiredSamples: 3)
        )
        XCTAssertEqual(
            gate.sample(.good, at: 10.5),
            .stabilizing(goodSamples: 2, requiredSamples: 3)
        )
        XCTAssertEqual(gate.sample(.good, at: 11.0), .capture)
        XCTAssertTrue(gate.isLatched)
    }

    func testSampleCountDoesNotReplaceStableDuration() {
        var gate = legacyThreeSampleGate()

        _ = gate.sample(.good, at: 20.0)
        _ = gate.sample(.good, at: 20.4)
        XCTAssertEqual(
            gate.sample(.good, at: 20.8),
            .stabilizing(goodSamples: 3, requiredSamples: 3)
        )
        XCTAssertEqual(gate.sample(.good, at: 21.2), .capture)
    }

    func testNilAndNonGoodHintsResetTheStreak() {
        for interruption in [
            Optional<FaceCaptureFramingHint>.none,
            .some(.closer),
            .some(.back),
        ] {
            var gate = legacyThreeSampleGate()
            _ = gate.sample(.good, at: 0.0)
            _ = gate.sample(.good, at: 0.5)

            XCTAssertEqual(gate.sample(interruption, at: 0.6), .notReady)
            XCTAssertEqual(gate.consecutiveGoodSamples, 0)
            XCTAssertEqual(
                gate.sample(.good, at: 1.0),
                .stabilizing(goodSamples: 1, requiredSamples: 3)
            )
        }
    }

    func testGapPastMaximumStartsANewStreak() {
        var gate = legacyThreeSampleGate()
        _ = gate.sample(.good, at: 0.0)
        _ = gate.sample(.good, at: 0.5)

        XCTAssertEqual(
            gate.sample(.good, at: 1.76),
            .stabilizing(goodSamples: 1, requiredSamples: 3)
        )
        XCTAssertFalse(gate.isLatched)
    }

    func testGapAtMaximumRemainsContinuous() {
        var gate = legacyThreeSampleGate()
        _ = gate.sample(.good, at: 0.0)
        _ = gate.sample(.good, at: 1.25)

        XCTAssertEqual(gate.sample(.good, at: 2.5), .capture)
    }

    func testNonMonotonicAndNonFiniteTimestampsCannotCapture() {
        var gate = legacyThreeSampleGate()
        _ = gate.sample(.good, at: 5.0)
        _ = gate.sample(.good, at: 5.5)

        XCTAssertEqual(
            gate.sample(.good, at: 5.4),
            .stabilizing(goodSamples: 1, requiredSamples: 3)
        )
        XCTAssertEqual(gate.sample(.good, at: .infinity), .notReady)
        XCTAssertEqual(gate.consecutiveGoodSamples, 0)
    }

    func testCaptureLatchesUntilExplicitReset() {
        var gate = legacyThreeSampleGate()
        _ = gate.sample(.good, at: 0.0)
        _ = gate.sample(.good, at: 0.5)
        XCTAssertEqual(gate.sample(.good, at: 1.0), .capture)

        XCTAssertEqual(gate.sample(.back, at: 1.5), .latched)
        XCTAssertEqual(gate.sample(.good, at: 2.0), .latched)

        gate.reset()
        XCTAssertFalse(gate.isLatched)
        XCTAssertEqual(
            gate.sample(.good, at: 3.0),
            .stabilizing(goodSamples: 1, requiredSamples: 3)
        )
    }

    func testOnlyGoodCapturedFrameIsConfirmed() {
        XCTAssertEqual(
            FaceCaptureReviewConfidence(
                capturedFrameHint: .good,
                readinessWasVisible: true
            ),
            .confirmed
        )
        XCTAssertEqual(
            FaceCaptureReviewConfidence(
                capturedFrameHint: .closer,
                readinessWasVisible: true
            ),
            .unconfirmed
        )
        XCTAssertEqual(
            FaceCaptureReviewConfidence(
                capturedFrameHint: .back,
                readinessWasVisible: true
            ),
            .unconfirmed
        )
        XCTAssertEqual(
            FaceCaptureReviewConfidence(
                capturedFrameHint: nil,
                readinessWasVisible: true
            ),
            .unconfirmed
        )
    }

    func testAnExactGoodFrameStillWarnsWhenNoReadyCheckWasVisible() {
        XCTAssertEqual(
            FaceCaptureReviewConfidence(
                capturedFrameHint: .good,
                readinessWasVisible: false
            ),
            .unconfirmed
        )
    }

    func testOnlyUnconfirmedReviewShowsFramingWarning() {
        XCTAssertFalse(FaceCaptureReviewConfidence.confirmed.requiresFramingWarning)
        XCTAssertNil(FaceCaptureReviewConfidence.confirmed.warningText)

        XCTAssertTrue(FaceCaptureReviewConfidence.unconfirmed.requiresFramingWarning)
        XCTAssertEqual(
            FaceCaptureReviewConfidence.unconfirmed.warningText,
            "Axis couldn't confirm the pose, framing, and sharpness before this photo was taken. Are you sure you want to use it?"
        )
    }

    func testDefaultGateRequiresSixSharpStableSamplesOverMoreThanASecond() {
        var gate = FaceAutoCaptureGate()
        for index in 0..<5 {
            XCTAssertEqual(
                gate.sample(.good, at: Double(index) * 0.25),
                .stabilizing(goodSamples: index + 1, requiredSamples: 6)
            )
        }
        XCTAssertEqual(gate.sample(.good, at: 1.25), .capture)
    }

    func testReadinessRequiresBothStabilityAndSharpness() {
        let sharpAndStable = FaceCaptureFrameQuality(
            laplacianVariance: 120,
            movementScore: 0.4
        )
        let moving = FaceCaptureFrameQuality(
            laplacianVariance: 120,
            movementScore: 1.1
        )
        let blurry = FaceCaptureFrameQuality(
            laplacianVariance: 69,
            movementScore: 0.2
        )

        XCTAssertEqual(
            FaceCaptureFraming.readinessHint(framing: .good, quality: sharpAndStable),
            .good
        )
        XCTAssertEqual(
            FaceCaptureFraming.readinessHint(framing: .good, quality: moving),
            .holdStill
        )
        XCTAssertEqual(
            FaceCaptureFraming.readinessHint(framing: .good, quality: blurry),
            .focus
        )
        XCTAssertEqual(
            FaceCaptureFraming.readinessHint(framing: .center, quality: moving),
            .center,
            "Position guidance should take priority until the face is lined up"
        )
    }

    func testFaceMovementRejectsSmallButVisibleJumps() {
        let first = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.30, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 0
        )
        let still = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.305, y: 0.244, width: 0.404, height: 0.522),
            yawDegrees: 0,
            rollDegrees: 1
        )
        let moved = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.325, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 0
        )

        XCTAssertLessThanOrEqual(
            FaceCaptureFrameQuality.movement(from: first, to: still) ?? .infinity,
            1
        )
        XCTAssertGreaterThan(
            FaceCaptureFrameQuality.movement(from: first, to: moved) ?? 0,
            1
        )
        XCTAssertNil(FaceCaptureFrameQuality.movement(from: nil, to: first))
    }

    func testConfirmedReviewAlsoRequiresSharpCapturedPixels() {
        XCTAssertEqual(
            FaceCaptureReviewConfidence(
                capturedFrameHint: .good,
                readinessWasVisible: true,
                capturedFrameWasSharp: false
            ),
            .unconfirmed
        )
    }

    func testPixelFocusMeasureSeparatesSharpDetailFromAFlatFrame() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 320, height: 480)
        let sharp = UIGraphicsImageRenderer(size: size, format: format).image { context in
            for row in 0..<60 {
                for column in 0..<40 {
                    ((row + column).isMultiple(of: 2) ? UIColor.white : UIColor.black)
                        .setFill()
                    context.fill(CGRect(
                        x: column * 8,
                        y: row * 8,
                        width: 8,
                        height: 8
                    ))
                }
            }
        }
        let flat = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let faceBox = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)

        XCTAssertGreaterThan(
            FaceImageSharpness.laplacianVariance(in: sharp, faceBox: faceBox),
            FaceCaptureFrameQuality.minimumLaplacianVariance
        )
        XCTAssertLessThan(
            FaceImageSharpness.laplacianVariance(in: flat, faceBox: faceBox),
            FaceCaptureFrameQuality.minimumLaplacianVariance
        )
    }

    func testFirstCaptureCanBecomeReadyFromFacePositionAlone() {
        let position = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.30, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 0
        )

        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: position,
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .good
        )
    }

    func testFacePresencePositionAndPoseMustAllBeReady() {
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: nil,
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .noFace
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: FacePositionObservation(
                    faceCount: 2,
                    boundingBox: nil,
                    yawDegrees: nil,
                    rollDegrees: nil
                ),
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .multipleFaces
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: FacePositionObservation(
                    faceCount: 1,
                    boundingBox: CGRect(x: 0.40, y: 0.35, width: 0.20, height: 0.30),
                    yawDegrees: 0,
                    rollDegrees: 0
                ),
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .closer
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: FacePositionObservation(
                    faceCount: 1,
                    boundingBox: CGRect(x: 0.12, y: 0.24, width: 0.40, height: 0.52),
                    yawDegrees: 0,
                    rollDegrees: 0
                ),
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .center
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: FacePositionObservation(
                    faceCount: 1,
                    boundingBox: CGRect(x: 0.30, y: 0.24, width: 0.40, height: 0.52),
                    yawDegrees: 13,
                    rollDegrees: 0
                ),
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .faceForward
        )
    }

    func testReferenceDistanceMustAlsoMatch() {
        let position = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.30, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 0
        )

        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: position,
                referenceHint: .closer,
                referenceMatchRequired: true
            ),
            .closer
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: position,
                referenceHint: .back,
                referenceMatchRequired: true
            ),
            .back
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: position,
                referenceHint: .good,
                referenceMatchRequired: true
            ),
            .good
        )
    }

    func testReferenceMatchRequiresScaleCentreAndPose() {
        let reference = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.30, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 0
        )
        let exact = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.31, y: 0.25, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 1
        )
        let slightlyDifferent = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.30, y: 0.231, width: 0.432, height: 0.556),
            yawDegrees: 7,
            rollDegrees: 5
        )
        let shifted = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.36, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 0
        )
        let tooLarge = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.276, y: 0.209, width: 0.448, height: 0.582),
            yawDegrees: 0,
            rollDegrees: 0
        )
        let tilted = FacePositionObservation(
            faceCount: 1,
            boundingBox: CGRect(x: 0.30, y: 0.24, width: 0.40, height: 0.52),
            yawDegrees: 0,
            rollDegrees: 7
        )

        XCTAssertEqual(FaceCaptureFraming.referenceHint(reference: reference, current: exact), .good)
        XCTAssertEqual(
            FaceCaptureFraming.referenceHint(reference: reference, current: slightlyDifferent),
            .good,
            "Small hand-held differences from the baseline should not block capture"
        )
        XCTAssertEqual(FaceCaptureFraming.referenceHint(reference: reference, current: shifted), .center)
        XCTAssertEqual(FaceCaptureFraming.referenceHint(reference: reference, current: tooLarge), .back)
        XCTAssertEqual(FaceCaptureFraming.referenceHint(reference: reference, current: tilted), .faceForward)
    }

    func testTighterAbsoluteTargetDoesNotApproveLooseOldFraming() {
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: FacePositionObservation(
                    faceCount: 1,
                    boundingBox: CGRect(x: 0.22, y: 0.24, width: 0.40, height: 0.52),
                    yawDegrees: 0,
                    rollDegrees: 0
                ),
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .center
        )
        XCTAssertEqual(
            FaceCaptureFraming.hint(
                position: FacePositionObservation(
                    faceCount: 1,
                    boundingBox: CGRect(x: 0.285, y: 0.19, width: 0.57, height: 0.62),
                    yawDegrees: 0,
                    rollDegrees: 0
                ),
                referenceHint: nil,
                referenceMatchRequired: false
            ),
            .back
        )
    }

    func testVisionFaceWidthProvidesAReferenceDistanceFallback() {
        XCTAssertEqual(
            FaceCaptureFraming.referenceHint(
                referenceFaceWidth: 0.40,
                currentFaceWidth: 0.58
            ),
            .back
        )
        XCTAssertEqual(
            FaceCaptureFraming.referenceHint(
                referenceFaceWidth: 0.40,
                currentFaceWidth: 0.27
            ),
            .closer
        )
        XCTAssertEqual(
            FaceCaptureFraming.referenceHint(
                referenceFaceWidth: 0.40,
                currentFaceWidth: 0.42
            ),
            .good
        )
        XCTAssertNil(
            FaceCaptureFraming.referenceHint(
                referenceFaceWidth: 0,
                currentFaceWidth: 0.42
            )
        )
        XCTAssertNil(
            FaceCaptureFraming.referenceHint(
                referenceFaceWidth: 0.20,
                currentFaceWidth: 0.34
            ),
            "An accepted too-small baseline must not create an impossible relative framing gate"
        )
        XCTAssertNil(
            FaceCaptureFraming.referenceHint(
                referenceFaceWidth: 0.75,
                currentFaceWidth: 0.60
            ),
            "An accepted too-large baseline must fall back to ideal Vision positioning"
        )
    }

    func testReviewFlowAllowsExactlyOneSaveAndRetryNeverSaves() {
        var flow = FaceCaptureReviewFlow()

        XCTAssertTrue(flow.stage())
        XCTAssertEqual(flow.state, .reviewing)
        XCTAssertTrue(flow.retry())
        XCTAssertEqual(flow.state, .camera)

        XCTAssertTrue(flow.stage())
        XCTAssertTrue(flow.requestSubmit())
        XCTAssertFalse(flow.requestSubmit())
        XCTAssertTrue(flow.isSubmitting)

        flow.completeSubmit(succeeded: false)
        XCTAssertEqual(flow.state, .reviewing)
        XCTAssertTrue(flow.requestSubmit())
        flow.completeSubmit(succeeded: true)
        XCTAssertEqual(flow.state, .camera)
    }

    func testSuccessfulSaveReconcilesACanceledSubmission() {
        var flow = FaceCaptureReviewFlow()
        XCTAssertTrue(flow.stage())
        XCTAssertTrue(flow.requestSubmit())

        flow.cancelSubmit()
        XCTAssertEqual(flow.state, .reviewing)

        // Persistence may finish after navigation requested cancellation.
        flow.completeSubmit(succeeded: true)
        XCTAssertEqual(flow.state, .camera)
    }
}
