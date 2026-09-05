import XCTest
import SwiftUI
import UIKit
@testable import Axis

final class FaceCaptureGuidanceTests: XCTestCase {
    private func position(x: Double = 0.5, y: Double = 0.5, width: Double = 0.47,
                          yaw: Double? = 0, roll: Double? = 0) -> FacePositionObservation {
        FacePositionObservation(faceCount: 1,
            boundingBox: CGRect(x: x - width / 2, y: y - 0.3, width: width, height: 0.6),
            yawDegrees: yaw, rollDegrees: roll)
    }

    func testCorrectionsFollowTheMirroredPreviewAndPhoneMovement() {
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(x: 0.62), pose: .front), .moveRight)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(x: 0.38), pose: .front), .moveLeft)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(y: 0.62), pose: .front), .raisePhone)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(y: 0.38), pose: .front), .lowerPhone)
    }

    func testCoachGivesOneCorrectionInPositionDistanceAngleOrder() {
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(x: 0.64, width: 0.3, yaw: 45), pose: .front), .moveRight)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(width: 0.3, yaw: 45), pose: .front), .closer)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(yaw: 45), pose: .front), .faceForward)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(), pose: .front), .ready)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(width: 0.62), pose: .front), .back)
    }

    func testSideGuidanceReversesAfterOvershootingAndAcceptsVisionQuarterTurns() {
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: 0), pose: .left), .turnLeft)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: -45), pose: .left), .turnLeft)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: 45), pose: .left), .ready)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: 75), pose: .left), .easeLeft)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: 0), pose: .right, firstSideYaw: 45), .turnRight)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: -45), pose: .right, firstSideYaw: 45), .ready)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: -75), pose: .right, firstSideYaw: 45), .easeRight)
        // A requested second angle must remain comparable to the first.
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: -12), pose: .right, firstSideYaw: 45), .turnRight)
        XCTAssertEqual(FaceCaptureGuidance.angle(position(yaw: -60), pose: .right, firstSideYaw: 12), .easeRight)
    }

    func testUnreadableOrInvalidGeometryNeverBecomesReady() {
        XCTAssertEqual(FaceCaptureGuidance.positioning(nil, pose: .front), .findFace)
        XCTAssertEqual(FaceCaptureGuidance.positioning(FacePositionObservation(
            faceCount: 2, boundingBox: nil, yawDegrees: nil, rollDegrees: nil), pose: .front), .oneFace)
        for observation in [position(yaw: nil), position(yaw: .nan), position(roll: nil), position(roll: 15)] {
            XCTAssertNotEqual(FaceCaptureGuidance.positioning(observation, pose: .front), .ready)
        }
        XCTAssertNotEqual(FaceCaptureGuidance.positioning(position(x: .nan), pose: .front), .ready)
        XCTAssertNotEqual(FaceCaptureGuidance.positioning(position(width: -1), pose: .front), .ready)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(y: 0.75), pose: .front), .raisePhone)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(x: 0.18), pose: .front), .moveLeft)
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(width: 0.98), pose: .front), .back)
    }

    func testSideDistanceUsesFrontHeightSoTurningDoesNotAskForACloserPhone() {
        XCTAssertEqual(FaceCaptureGuidance.positioning(position(width: 0.29, yaw: 45),
            pose: .left, frontFaceHeight: 0.6), .ready)
        let farther = FacePositionObservation(faceCount: 1,
            boundingBox: CGRect(x: 0.37, y: 0.28, width: 0.26, height: 0.44),
            yawDegrees: 45, rollDegrees: 0)
        XCTAssertEqual(FaceCaptureGuidance.positioning(farther, pose: .left, frontFaceHeight: 0.6), .closer)
        let closer = FacePositionObservation(faceCount: 1,
            boundingBox: CGRect(x: 0.3, y: 0.12, width: 0.4, height: 0.76),
            yawDegrees: 45, rollDegrees: 0)
        XCTAssertEqual(FaceCaptureGuidance.positioning(closer, pose: .left, frontFaceHeight: 0.6), .back)
    }

    func testNoFrozenDotsAreNeededButConfidenceFocusAndMotionStillGateCapture() throws {
        let anchors: [FaceLandmarkAnchor: CGPoint] = [
            .leftEye: CGPoint(x: 0.35, y: 0.65),
            .nose: CGPoint(x: 0.44, y: 0.46),
            .mouth: CGPoint(x: 0.47, y: 0.32)
        ]
        let overlay = try XCTUnwrap(FaceLandmarkOverlay(anchors: anchors,
            boundingBox: position().boundingBox!, sourceAspectRatio: 0.75, observationConfidence: 0.9))
        func sample(sharpness: Double = 120, movement: Double = 0.2,
                    landmarks: FaceLandmarkOverlay? = overlay) -> FaceCaptureFrameSample {
            FaceCaptureFrameSample(id: 1, position: position(yaw: 45), skinFraction: 0.7,
                quality: FaceCaptureFrameQuality(laplacianVariance: sharpness, movementScore: movement),
                landmarkOverlay: landmarks)
        }
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(), pose: .left), .ready)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(sharpness: 20), pose: .left), .focusing)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(movement: 2), pose: .left), .holdStill)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(landmarks: nil), pose: .left), .lighting)
    }

    func testVisibleProgressCannotOutrunCaptureEvidenceAndResetsOnMovement() {
        var gate = FaceAutoCaptureGate()
        XCTAssertEqual(gate.progress, 0)
        for index in 0..<5 {
            _ = gate.sample(.good, at: 100 + Double(index) * 0.25)
            XCTAssertLessThan(gate.progress, 1)
        }
        XCTAssertEqual(gate.progress, 0.8, accuracy: 0.001)
        _ = gate.sample(.holdStill, at: 101.1)
        XCTAssertEqual(gate.progress, 0)
        for index in 0..<6 { _ = gate.sample(.good, at: 102 + Double(index) * 0.25) }
        XCTAssertEqual(gate.progress, 1)
        gate.reset()
        XCTAssertEqual(gate.progress, 0)
        _ = gate.sample(.good, at: 200)
        _ = gate.sample(.good, at: 202)
        XCTAssertEqual(gate.progress, 0, "A gap in camera readings restarts visible progress")
    }

    func testInstructionSmoothingNeverLeavesReadyTextOnAnInvalidFrame() {
        var feedback = FaceGuidanceFeedback()
        feedback.update(.turnLeft)
        XCTAssertEqual(feedback.instruction, .turnLeft)
        feedback.update(.closer)
        XCTAssertEqual(feedback.instruction, .turnLeft)
        feedback.update(.closer)
        XCTAssertEqual(feedback.instruction, .closer)
        feedback.update(.ready)
        XCTAssertEqual(feedback.instruction, .ready)
        feedback.update(.easeLeft)
        XCTAssertEqual(feedback.instruction, .easeLeft)
        feedback.update(.findFace)
        XCTAssertEqual(feedback.instruction, .findFace)
    }

    /// Render the actual guide components at phone sizes for visual inspection.
    /// Attachments stay in the test result; no preview hooks ship in the app.
    @MainActor
    func testPhoneGuideLayouts() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousWindow = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        defer {
            window.isHidden = true
            window.rootViewController = nil
            window.windowScene = nil
            previousWindow?.makeKeyAndVisible()
        }
        for (name, width, height, scheme, instruction, typeSize) in [
            ("light-turn", 390.0, 730.0, ColorScheme.light, FaceCaptureInstruction.turnLeft, DynamicTypeSize.large),
            ("slide-left", 390.0, 730.0, ColorScheme.light, FaceCaptureInstruction.moveLeft, DynamicTypeSize.large),
            ("phone-closer", 390.0, 730.0, ColorScheme.light, FaceCaptureInstruction.closer, DynamicTypeSize.large),
            ("phone-up", 390.0, 730.0, ColorScheme.light, FaceCaptureInstruction.raisePhone, DynamicTypeSize.large),
            ("reduce-motion", 390.0, 730.0, ColorScheme.dark, FaceCaptureInstruction.turnRight, DynamicTypeSize.large),
            ("dark-ready", 390.0, 730.0, ColorScheme.dark, FaceCaptureInstruction.ready, DynamicTypeSize.large),
            ("compact-correction", 320.0, 560.0, ColorScheme.light, FaceCaptureInstruction.easeRight, DynamicTypeSize.large),
            ("large-text", 390.0, 730.0, ColorScheme.dark, FaceCaptureInstruction.turnRight, DynamicTypeSize.accessibility3)
        ] {
            let metrics = SkinScanView.captureLayoutMetrics(availableHeight: height, accessibilitySize: typeSize.isAccessibilitySize)
            let cameraHeight = height - metrics.panelHeight
            let previewHeight = min(cameraHeight, width / 0.75)
            let content = VStack(spacing: 0) {
                ZStack {
                    Color(white: 0.22)
                    FaceCaptureGuideOverlay(instruction: instruction, progress: instruction == .ready ? 0.65 : 0, pose: .left)
                }
                .frame(width: previewHeight * 0.75, height: previewHeight)
                .frame(width: width, height: cameraHeight)
                .background(.black)
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 12) {
                            FaceCaptureCoachPanel(instruction: instruction, pose: .left,
                                setupMessage: name == "dark-ready"
                                    ? "Lighting looks different. Try your usual spot and light source; auto-capture is still available."
                                    : "Matching your setup from Sep 4, 2026. Keep the phone upright, at eye level.")
                            Text("Import a photograph instead").font(AxisFont.text(13, .bold))
                                .frame(minHeight: 44)
                        }.padding(20)
                    }
                    PrimaryButton(title: "Take now") {}
                        .frame(maxWidth: 210)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                }
                .frame(height: metrics.panelHeight)
                .background(Tokens.bg)
            }
            .frame(width: width, height: height)
            .environment(\.colorScheme, scheme)
            .environment(\.dynamicTypeSize, typeSize)
            .environment(\.axisAccessibility, AxisAccessibility(reduceMotion: name == "reduce-motion", reduceTransparency: false))
            .ignoresSafeArea()
            let host = UIHostingController(rootView: content)
            window.frame = CGRect(x: 0, y: 0, width: width, height: height)
            window.rootViewController = host
            window.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
            window.makeKeyAndVisible()
            host.view.frame = window.bounds
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(180))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
            let image = renderer.image { _ in
                host.view.drawHierarchy(in: CGRect(x: 0, y: 0, width: width, height: height), afterScreenUpdates: true)
            }
            XCTAssertEqual(image.size.width, width, accuracy: 0.5)
            XCTAssertEqual(image.size.height, height, accuracy: 0.5)
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
