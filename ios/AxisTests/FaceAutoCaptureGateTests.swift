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
        pointCount: Int = 12
    ) -> FaceLandmarkOverlay? {
        let points = (0..<pointCount).map { index in
            CGPoint(
                x: 0.2 + CGFloat(index) * 0.01,
                y: 0.25 + CGFloat(index) * 0.01
            )
        }
        return FaceLandmarkOverlay(
            featureLines: [.init(points: points, closesPath: false)],
            meshLines: [],
            keyPoints: [],
            boundingBox: CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.65),
            sourceAspectRatio: sourceAspectRatio,
            observationConfidence: confidence
        )
    }

    func testLiveLandmarkOverlayFiltersUncertainOrIncompleteDetections() {
        XCTAssertNil(landmarkOverlay(
            confidence: FaceLandmarkOverlay.minimumObservationConfidence - 0.01
        ))
        XCTAssertNil(landmarkOverlay(pointCount: 11))
        XCTAssertNotNil(landmarkOverlay(
            confidence: FaceLandmarkOverlay.minimumObservationConfidence
        ))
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
