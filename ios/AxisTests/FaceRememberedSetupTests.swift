import XCTest
import SwiftUI
import UIKit
@testable import Axis

final class FaceRememberedSetupTests: XCTestCase {
    private func angle(height: Double = 0.6, yaw: Double = 0) -> SkinCaptureSetup.Angle {
        .init(centerX: 0.5, centerY: 0.5, faceHeight: height,
              yawDegrees: yaw, rollDegrees: 0, brightness: 0.5)
    }

    private func setup() -> SkinCaptureSetup {
        .init(deviceModel: "iPhone17,1", cameraPosition: "front-wide",
              angles: ["front": angle(), "left": angle(yaw: 45), "right": angle(yaw: -45)])
    }

    private func sample(height: Double = 0.6, yaw: Double = 0, movement: Double = 0.2,
                        sharpness: Double = 120, brightness: Double? = 0.5) -> FaceCaptureFrameSample {
        let box = CGRect(x: 0.265, y: 0.5 - height / 2, width: 0.47, height: height)
        let position = FacePositionObservation(faceCount: 1, boundingBox: box, yawDegrees: yaw, rollDegrees: 0)
        let overlay = FaceLandmarkOverlay(anchors: [.leftEye: CGPoint(x: 0.35, y: 0.65),
            .nose: CGPoint(x: 0.5, y: 0.46), .mouth: CGPoint(x: 0.5, y: 0.32)],
            boundingBox: box, sourceAspectRatio: 0.75, observationConfidence: 0.9)
        return .init(id: 1, position: position, skinFraction: 0.7,
                     quality: .init(laplacianVariance: sharpness, movementScore: movement),
                     landmarkOverlay: overlay, faceBrightness: brightness)
    }

    func testSetupAcceptsOnlyCompleteCompatibleCameraGeometry() {
        let reference = setup()
        XCTAssertTrue(reference.isValid)
        XCTAssertTrue(reference.isCompatible(deviceModel: "iPhone17,1", cameraPosition: "front-wide"))
        XCTAssertFalse(reference.isCompatible(deviceModel: "iPhone18,1", cameraPosition: "front-wide"))
        XCTAssertFalse(reference.isCompatible(deviceModel: "iPhone17,1", cameraPosition: "back"))
        XCTAssertFalse(SkinCaptureSetup(deviceModel: "phone", cameraPosition: "front",
                                       angles: ["front": angle()]).isValid)
        XCTAssertFalse(angle(height: .nan).isValid)
        XCTAssertFalse(SkinCaptureSetup(deviceModel: "phone", cameraPosition: "front",
            angles: ["front": angle(), "left": angle(yaw: 45), "right": angle(yaw: 45)]).isValid)
    }

    func testRelativeDistanceIsForgivingButStillGuidesMeaningfulChanges() {
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(height: 0.66), pose: .front,
                                                      rememberedAngle: angle()), .ready)
        // Both images fit the generic width rule, so these are saved-setup corrections.
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(height: 0.48), pose: .front,
                                                      rememberedAngle: angle()), .closer)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(height: 0.73), pose: .front,
                                                      rememberedAngle: angle()), .back)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(height: 0.48), pose: .front), .ready)
    }

    func testSidePoseMatchesSavedTurnWithoutRequiringExactLandmarks() {
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(yaw: 35), pose: .left,
                                                      rememberedAngle: angle(yaw: 45)), .ready)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(yaw: 15), pose: .left,
                                                      rememberedAngle: angle(yaw: 45)), .turnLeft)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(yaw: -15), pose: .right,
            firstSideYaw: 30, rememberedAngle: angle(yaw: -45)), .turnRight)
    }

    func testMirroredPositionAndRelativeHeightCorrections() {
        let offset = SkinCaptureSetup.Angle(centerX: 0.4, centerY: 0.5, faceHeight: 0.6,
                                           yawDegrees: 0, rollDegrees: 0, brightness: nil)
        XCTAssertEqual(FaceRememberedSetup.correction(for: sample().position, pose: .front, target: offset), .moveRight)
        let height = SkinCaptureSetup.Angle(centerX: 0.5, centerY: 0.38, faceHeight: 0.6,
                                           yawDegrees: 0, rollDegrees: 0, brightness: nil)
        XCTAssertEqual(FaceRememberedSetup.correction(for: sample().position, pose: .front, target: height), .raisePhone)
    }

    func testLightingIsAdvisoryAndFocusAndMotionRemainRequired() {
        XCTAssertNotNil(FaceRememberedSetup.lightingReminder(current: 0.8, target: angle()))
        XCTAssertNil(FaceRememberedSetup.lightingReminder(current: 0.6, target: angle()))
        XCTAssertNil(FaceRememberedSetup.lightingReminder(current: nil, target: angle()))
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(brightness: 0.8), pose: .front,
                                                      rememberedAngle: angle()), .ready)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(movement: 2), pose: .front,
                                                      rememberedAngle: angle()), .holdStill)
        XCTAssertEqual(FaceCaptureGuidance.instruction(for: sample(sharpness: 10), pose: .front,
                                                      rememberedAngle: angle()), .focusing)
        XCTAssertNil(FaceRememberedSetup.angle(from: sample(sharpness: 10)))
        XCTAssertNil(FaceRememberedSetup.angle(from: sample(movement: 2)))
        XCTAssertNotNil(FaceRememberedSetup.angle(from: sample()))
    }

    @MainActor
    func testManualShutterUsesTheSameSavedSetupGate() {
        XCTAssertEqual(SkinScanView.captureHint(for: sample(height: 0.48), pose: .front,
            firstSideYaw: nil, rememberedAngle: angle()), .closer)
        XCTAssertEqual(SkinScanView.captureHint(for: sample(), pose: .front,
            firstSideYaw: nil, rememberedAngle: angle()), .good)
    }

    func testFirstSetupDoesNotDriftAndOnlyExplicitReplacementWins() {
        let first = setup()
        let next = setup()
        let learn = SkinCaptureSetupUpdate(setup: first, replacingID: nil)
        XCTAssertEqual(learn.applying(to: nil), first)
        XCTAssertEqual(SkinCaptureSetupUpdate(setup: next, replacingID: nil).applying(to: first), first)
        XCTAssertEqual(SkinCaptureSetupUpdate(setup: next, replacingID: first.id).applying(to: first), next)
        XCTAssertEqual(learn.applying(to: next), next, "A stale scan cannot overwrite a newer setup")
    }

    func testImportsIncompleteCapturesAndStandardModeNeverProposeAReplacement() {
        let first = setup()
        func proposal(_ angles: [String: SkinCaptureSetup.Angle], relearn: Bool = true,
                      enabled: Bool = true) -> SkinCaptureSetupUpdate? {
            SkinCaptureSetupUpdate.proposal(existing: first, deviceModel: first.deviceModel,
                cameraPosition: first.cameraPosition, cameraAngles: angles, relearn: relearn, enabled: enabled)
        }
        XCTAssertNil(proposal([:]), "All imported photos have no live-camera metadata")
        XCTAssertNil(proposal(["front": angle(), "left": angle(yaw: 45)]), "Mixed camera/import scans cannot replace setup")
        XCTAssertNil(proposal(first.angles, enabled: false), "Standard mode or an unavailable vault disables learning")
        XCTAssertNil(proposal(first.angles, relearn: false), "Normal scans must retain the original setup")
        XCTAssertEqual(proposal(first.angles)?.replacingID, first.id)
        XCTAssertNotNil(SkinCaptureSetupUpdate.proposal(existing: first, deviceModel: "new-phone",
            cameraPosition: first.cameraPosition, cameraAngles: first.angles, relearn: false, enabled: true))
    }

    func testLegacyAccountsDecodeAndSetupSurvivesRestartAndBackup() async throws {
        XCTAssertNil(try Json.decoder.decode(AccountStoreData.self, from: Data("{}".utf8)).skinCaptureSetup)
        let accountID = "remembered-setup-\(UUID())"
        let store = try AccountStore(accountID: accountID)
        let destination = try AccountStore(accountID: "remembered-restore-\(UUID())")
        let first = setup()
        let profile = SkinProfile(code: "ORNT", primary: .oily, confidence: 0.8, severities: [:],
                                  features: Array(repeating: 0.35, count: SkinFeature.count), measuredAt: Date())
        try await SkinStore.record(profile, captureSetup: .init(setup: first, replacingID: nil), in: store)
        let reopened = try AccountStore(accountID: accountID)
        let reloaded = try await reopened.loadData()
        XCTAssertEqual(reloaded.skinCaptureSetup, first)
        XCTAssertEqual(reloaded.skinProfiles.count, 1)
        let archive = try await VaultArchive.build(from: store)
        let parsed = try VaultArchive.parse(VaultArchive.encode(archive))
        XCTAssertEqual(parsed.skinCaptureSetup, first)
        var missingOnlySetup = reloaded
        missingOnlySetup.skinCaptureSetup = nil
        let preview = VaultArchive.preview(parsed, against: missingOnlySetup)
        XCTAssertEqual(preview.total, 1, "The restore button must remain available when only setup is missing")
        XCTAssertEqual(preview.captureSetups, 1)
        let report = try await VaultArchive.restore(parsed, into: destination)
        XCTAssertEqual(report.captureSetups, 1)
        let restored = try await destination.loadData()
        XCTAssertEqual(restored.skinCaptureSetup, first)
        let next = setup()
        try await destination.updateData { $0.skinCaptureSetup = next }
        _ = try await VaultArchive.restore(parsed, into: destination)
        let preserved = try await destination.loadData()
        XCTAssertEqual(preserved.skinCaptureSetup, next)
        var damaged = parsed
        damaged.skinCaptureSetup = nil
        XCTAssertThrowsError(try VaultArchive.parse(VaultArchive.encode(damaged)))
        try await store.deleteAllData()
        try await destination.deleteAllData()
    }

    func testFailedAnalysisCannotReplaceSetup() async throws {
        let store = try AccountStore(accountID: "remembered-refusal-\(UUID())")
        let first = setup()
        try await store.updateData { $0.skinCaptureSetup = first }
        let result = try await SkinStore.analyse(images: [], in: store,
            captureSetup: .init(setup: setup(), replacingID: first.id))
        XCTAssertFalse(result.measured)
        let data = try await store.loadData()
        XCTAssertEqual(data.skinCaptureSetup, first)
        try await store.deleteAllData()
    }

    func testFaceLightingSamplesTheFaceRatherThanTheBackground() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 160)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 120, height: 160))
            UIColor(white: 0.4, alpha: 1).setFill()
            context.fill(CGRect(x: 30, y: 40, width: 60, height: 80))
        }
        let value = try XCTUnwrap(FaceImageLighting.brightness(in: image,
            faceBox: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)))
        XCTAssertEqual(value, 0.4, accuracy: 0.04)
        XCTAssertNil(FaceImageLighting.brightness(in: image, faceBox: nil))
    }
}
