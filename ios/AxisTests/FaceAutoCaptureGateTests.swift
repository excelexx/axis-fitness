import XCTest

@testable import Axis

final class FaceAutoCaptureGateTests: XCTestCase {
    func testThreeGoodSamplesSpanningOneSecondCapture() {
        var gate = FaceAutoCaptureGate()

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
        var gate = FaceAutoCaptureGate()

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
            var gate = FaceAutoCaptureGate()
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
        var gate = FaceAutoCaptureGate()
        _ = gate.sample(.good, at: 0.0)
        _ = gate.sample(.good, at: 0.5)

        XCTAssertEqual(
            gate.sample(.good, at: 1.76),
            .stabilizing(goodSamples: 1, requiredSamples: 3)
        )
        XCTAssertFalse(gate.isLatched)
    }

    func testGapAtMaximumRemainsContinuous() {
        var gate = FaceAutoCaptureGate()
        _ = gate.sample(.good, at: 0.0)
        _ = gate.sample(.good, at: 1.25)

        XCTAssertEqual(gate.sample(.good, at: 2.5), .capture)
    }

    func testNonMonotonicAndNonFiniteTimestampsCannotCapture() {
        var gate = FaceAutoCaptureGate()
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
        var gate = FaceAutoCaptureGate()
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
            "Axis couldn't confirm the framing before this photo was taken. Are you sure you want to use it?"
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
