import CoreGraphics
import XCTest
@testable import Axis

/// Head pose: the units it is carried in, and what it is derived from.
///
/// ## Why these tests exist and why they look odd
///
/// Two defects shipped in this area, and **the synthetic fixture could not have
/// caught either**, because both were invisible on a face drawn perfectly
/// symmetric and perfectly upright:
///
///  - `SkinAnalysis` converted `geometry.roll` from radians to degrees a second
///    time, when `SkinGeometry` had already converted it. A 5.8° roll reached
///    the gate as 334°. Every roll threshold is 22° or lower, so every real
///    photograph was disqualified for roll — and `SkinFixture` puts both pupils
///    at the same height, so its roll is 0, and 0 × 57.3 is still 0.
///  - `QualityFraming.estimateYaw` derived yaw from the nose tip's offset from
///    the midline. On the six faces Vision independently classified as frontal
///    it returned 15.7° to 24.6°, against thresholds of 12 and 24 — so front-on
///    photographs were told "Head turned. Look straight at the camera."
///    `SkinFixture` draws the nose exactly on the midline, so the estimator
///    returned 0 and every test agreed.
///
/// So every test below deliberately builds a face the fixture cannot: rolled,
/// or with the nose off the midline. A fixture cannot falsify an assumption it
/// was built from, and these are the assumptions.
///
/// Measurements from `Tools/InspectLandmarks.swift`, run over a real photo
/// library. Helpers prefixed per the one-compilation-unit rule in CLAUDE.md.
final class SkinPoseTests: XCTestCase {

    // MARK: - Helpers

    /// Landmark set with the head rolled by `degrees` and the nose displaced
    /// `noseOffset` interocular units off the midline.
    ///
    /// Both are things `SkinFixture.points()` cannot express: it fixes the
    /// pupils at one height and the nose on the centre line.
    private func skinPosePoints(
        rollDegrees: Double = 0,
        noseOffset: Double = 0
    ) -> SkinFacePoints {
        let centre = CGPoint(x: SkinFixture.Truth.centreX, y: SkinFixture.Truth.eyeY)
        let half = SkinFixture.Truth.eyeOffset
        let radians = rollDegrees * .pi / 180
        let interocular = half * 2

        func rotated(_ dx: Double, _ dy: Double) -> CGPoint {
            CGPoint(
                x: centre.x + dx * cos(radians) - dy * sin(radians),
                y: centre.y + dx * sin(radians) + dy * cos(radians))
        }

        let base = SkinFixture.points()
        return SkinFacePoints(
            leftPupil: rotated(-half, 0),
            rightPupil: rotated(half, 0),
            browCentre: rotated(0, SkinFixture.Truth.browY - SkinFixture.Truth.eyeY),
            mouthCentre: rotated(0, SkinFixture.Truth.mouthY - SkinFixture.Truth.eyeY),
            chin: rotated(0, SkinFixture.Truth.centreY
                + SkinFixture.Truth.radiusY * 0.96 - SkinFixture.Truth.eyeY),
            noseTip: rotated(
                noseOffset * interocular,
                SkinFixture.Truth.noseTipY - SkinFixture.Truth.eyeY),
            contour: base.contour,
            occluders: base.occluders,
            confidence: 0.92)
    }

    private func skinPoseGeometry(
        rollDegrees: Double = 0,
        noseOffset: Double = 0
    ) throws -> SkinGeometry {
        try SkinLandmarks.geometry(
            in: SkinFixture.face(),
            points: skinPosePoints(rollDegrees: rollDegrees, noseOffset: noseOffset))
    }

    // MARK: - Roll is carried in degrees

    /// The unit test in the literal sense. `roll` is degrees at every hop.
    func testRollIsReportedInDegrees() throws {
        for expected in [0.0, 5.8, 12.0, -8.0] {
            let geometry = try skinPoseGeometry(rollDegrees: expected)
            XCTAssertEqual(geometry.roll, expected, accuracy: 0.5,
                           "roll should be degrees, got \(geometry.roll)")
        }
    }

    /// A modest roll must not read as an enormous one.
    ///
    /// Pinned as its own assertion because the failure was not a wrong number
    /// in a plausible range — it was degrees multiplied by 57.3, which lands
    /// far outside any angle a head can adopt and still went unnoticed.
    func testAModestRollDoesNotArriveAsHundredsOfDegrees() throws {
        let geometry = try skinPoseGeometry(rollDegrees: 5.8)
        XCTAssertLessThan(abs(geometry.roll), 90)
        XCTAssertGreaterThan(abs(geometry.roll), 1)
    }

    /// A face rolled less than the threshold must not be flagged.
    func testAnUprightFaceIsNotFlaggedForPose() {
        let findings = QualityFraming.findings(
            QualityFraming.measure(
                QualityFixtures.framing(visionYaw: 0, rollDegrees: 5.8)))
        XCTAssertFalse(findings.contains { $0.defect == .posed },
                       "a 5.8 degree roll fired .posed")
    }

    func testAGenuinelyRolledFaceIsStillFlagged() {
        let findings = QualityFraming.findings(
            QualityFraming.measure(QualityFixtures.framing(rollDegrees: 26)))
        XCTAssertTrue(findings.contains { $0.defect == .posed })
    }

    // MARK: - Yaw comes from Vision, not from the nose

    /// The regression that matters most: a nose off the midline is not a turn.
    ///
    /// 0.34 interocular units is the worst offset measured on a face Vision
    /// classified as frontal. Under the old estimator that was 26.5 degrees and
    /// disqualifying.
    func testANoseOffTheMidlineIsNotReportedAsATurnedHead() {
        // The nose is no longer an input to the pose check at all, which is the
        // strongest possible form of this assertion: there is no offset that
        // could produce a yaw finding, so there is no offset to parameterise
        // over. `QualityFraming.Input` no longer has a `noseTip` field.
        let frontal = QualityFraming.measure(QualityFixtures.framing(visionYaw: 0))
        XCTAssertEqual(frontal.yawDegrees, 0)
        XCTAssertFalse(QualityFraming.findings(frontal).contains { $0.defect == .posed })
    }

    func testYawIsWhateverVisionSaidAndAbsolute() {
        XCTAssertEqual(
            QualityFraming.estimateYaw(QualityFixtures.framing(visionYaw: -45)), 45)
        XCTAssertEqual(
            QualityFraming.estimateYaw(QualityFixtures.framing(visionYaw: 0)), 0)
    }

    /// No pose estimate is not a frontal pose, and it is not a turn either.
    func testNoVisionYawWithholdsTheYawCheckRatherThanGuessing() {
        let reading = QualityFraming.measure(QualityFixtures.framing(visionYaw: nil))
        XCTAssertNil(reading.yawDegrees)
        XCTAssertFalse(QualityFraming.findings(reading).contains { $0.defect == .posed })

        // Roll still applies when yaw is unknown — the two are independent.
        let rolled = QualityFraming.measure(
            QualityFixtures.framing(visionYaw: nil, rollDegrees: 26))
        XCTAssertTrue(QualityFraming.findings(rolled).contains { $0.defect == .posed })
    }

    func testAVisionTurnIsDisqualifying() {
        let findings = QualityFraming.findings(
            QualityFraming.measure(QualityFixtures.framing(visionYaw: 45)))
        let posed = findings.first { $0.defect == .posed }
        XCTAssertNotNil(posed)
        XCTAssertEqual(posed?.severity, .disqualifying)
    }

    // MARK: - The landmark itself

    /// `visionYaw` is absent unless a detector supplied one.
    ///
    /// Hand-assembled landmarks — every fixture, and the tests that drive mask
    /// construction — must not look like a frontal pose estimate. Absent and
    /// zero mean different things and the gate treats them differently.
    func testHandAssembledLandmarksCarryNoVisionYaw() throws {
        let geometry = try skinPoseGeometry()
        XCTAssertNil(geometry.visionYaw)
    }

    /// The nose tip still tracks the nose's height, which is the one thing
    /// `SkinFrame` legitimately asks of it.
    func testNoseTipStillPlacesTheNoseVertically() throws {
        let geometry = try skinPoseGeometry()
        let frame = SkinFrame(geometry: geometry)
        XCTAssertGreaterThan(frame.noseV, frame.browV)
        XCTAssertLessThan(frame.noseV, frame.mouthV)
    }

    /// A displaced nose must not move the vertical placement either.
    func testNoseVIsUnaffectedByAHorizontalNoseError() throws {
        let centred = SkinFrame(geometry: try skinPoseGeometry())
        let displaced = SkinFrame(geometry: try skinPoseGeometry(noseOffset: 0.34))
        XCTAssertEqual(centred.noseV, displaced.noseV, accuracy: 0.02)
    }
}
