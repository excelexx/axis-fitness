import CoreGraphics
import Foundation
import XCTest

@testable import Axis

/// The capture-quality gate, one property at a time.
///
/// `QualityFixtures` builds a clean synthetic face and perturbs exactly one
/// physical property per case, for the reason `SkinFixtures` does: the six
/// silent bugs in the skin pipeline all produced a confident wrong number
/// rather than an error, and a quality gate is more exposed to that than
/// anything else here — its whole output is a judgement, and a wrong judgement
/// looks exactly like a right one.
///
/// Each defect gets two assertions: that it fires, and that its neighbours do
/// not. The second is the one that catches a metric responding to the wrong
/// thing, which is how the focus metric was found firing on frames too dark to
/// focus-measure and the screen detector on motion blur.
final class QualityGateTests: XCTestCase {

    private let mask = QualityFixtures.faceMask()
    private let framing = QualityFixtures.framing()

    private func assess(
        _ raster: SkinRaster,
        framing override: QualityFraming.Input? = nil
    ) -> QualityReport {
        QualityAssessor.assess(
            raster: raster,
            faceMask: mask,
            framing: override ?? framing,
            now: Date(timeIntervalSince1970: 0))
    }

    private func fired(_ report: QualityReport, _ defect: QualityMeasure.Defect) -> Bool {
        report.activeFindings.contains { $0.defect == defect }
    }

    // MARK: - The baseline

    /// If this fails, every other test in the file is meaningless.
    func testCleanFaceTripsNothing() {
        let report = assess(QualityFixtures.cleanFace())
        XCTAssertTrue(
            report.activeFindings.isEmpty,
            report.activeFindings.map(\.debugLine).joined(separator: " | "))
        XCTAssertFalse(report.isUnusable)
        XCTAssertEqual(QualityGate.decide(report), .accept)
    }

    func testCleanFaceIsStableAcrossSeedsAndBrightness() {
        for seed in UInt32(1)...UInt32(4) {
            XCTAssertTrue(
                assess(QualityFixtures.cleanFace(seed: seed)).activeFindings.isEmpty,
                "seed \(seed)")
        }
        for luma in [96.0, 148.0, 196.0] {
            XCTAssertTrue(
                assess(QualityFixtures.cleanFace(baseLuma: luma)).activeFindings.isEmpty,
                "baseLuma \(luma)")
        }
    }

    /// The running-window implementation must retain the edge-clamped box
    /// filter's exact semantics, including narrow images and radii larger than
    /// an image dimension.
    func testBoxBlurMatchesNaiveEdgeClampedReference() {
        func reference(_ source: [Double], width: Int, height: Int, radius: Int) -> [Double] {
            guard radius > 0, width > 0, height > 0 else { return source }
            let window = Double(radius * 2 + 1)
            var horizontal = [Double](repeating: 0, count: source.count)
            for y in 0..<height {
                let row = y * width
                for x in 0..<width {
                    var total = 0.0
                    for offset in -radius...radius {
                        let sx = min(max(x + offset, 0), width - 1)
                        total += source[row + sx]
                    }
                    horizontal[row + x] = total / window
                }
            }

            var output = [Double](repeating: 0, count: source.count)
            for y in 0..<height {
                for x in 0..<width {
                    var total = 0.0
                    for offset in -radius...radius {
                        let sy = min(max(y + offset, 0), height - 1)
                        total += horizontal[sy * width + x]
                    }
                    output[y * width + x] = total / window
                }
            }
            return output
        }

        for (width, height, radius) in [(1, 1, 3), (4, 3, 0), (4, 3, 1), (3, 5, 4), (2, 3, 8)] {
            let source = (0..<(width * height)).map { Double(($0 * 17 + 3) % 23) / 7 }
            let expected = reference(source, width: width, height: height, radius: radius)
            let actual = QualitySignal.boxBlur(source, width: width, height: height, radius: radius)
            XCTAssertEqual(actual.count, expected.count)
            for index in expected.indices {
                XCTAssertEqual(actual[index], expected[index], accuracy: 1e-10)
            }
        }
    }

    // MARK: - Focus

    func testDefocusFiresDefocusedAndNotMotion() {
        let report = assess(QualityFixtures.defocused(QualityFixtures.cleanFace(), sigma: 3))
        XCTAssertTrue(fired(report, .defocused))
        XCTAssertFalse(fired(report, .motionBlurred))
    }

    func testMotionBlurIsDistinguishedFromDefocus() {
        let report = assess(QualityFixtures.motionBlurred(QualityFixtures.cleanFace(), extent: 5))
        XCTAssertTrue(fired(report, .motionBlurred), report.debugDescription)
        XCTAssertFalse(fired(report, .defocused))
    }

    /// Defocus removes high frequencies equally in every direction; motion
    /// removes them along one axis. That is the whole discriminator, so it is
    /// asserted directly rather than only through the defect.
    func testDefocusIsIsotropicAndMotionIsNot() {
        let clean = QualityFixtures.cleanFace()
        let luma = QualityFixtures.defocused(clean, sigma: 3).luma()
        let motion = QualityFixtures.motionBlurred(clean, extent: 5).luma()
        let defocusReading = QualityFocus.measure(
            luma: luma, mask: mask, width: QualityFixtures.edge, height: QualityFixtures.edge)
        let motionReading = QualityFocus.measure(
            luma: motion, mask: mask, width: QualityFixtures.edge, height: QualityFixtures.edge)
        XCTAssertLessThan(defocusReading.anisotropy, 0.1)
        XCTAssertGreaterThan(motionReading.anisotropy, 0.4)
    }

    /// Noise inflates the Laplacian enormously — 9-sigma noise scores fifty
    /// times the clean value. A Laplacian-only focus gate would call the
    /// noisiest possible frame the sharpest, which is why Tenengrad is required
    /// alongside it.
    func testNoiseDoesNotReadAsSharpness() {
        let noisy = QualityFixtures.noisy(QualityFixtures.cleanFace(), sigma: 9)
        let report = assess(noisy)
        XCTAssertTrue(fired(report, .noisy))
        XCTAssertFalse(fired(report, .defocused))
    }

    // MARK: - Validity preconditions

    /// A frame too dark to measure focus in must not be reported as blurry.
    /// The remedy for `defocused` is "hold still and let it focus", and someone
    /// told that will take an identically dark frame and be told it again.
    func testFocusIsNotReportedThroughCrushedShadows() {
        let report = assess(QualityFixtures.crushedShadows(QualityFixtures.cleanFace(), gain: 0.28))
        XCTAssertTrue(fired(report, .shadowClipped))
        XCTAssertFalse(fired(report, .defocused), report.debugDescription)
        XCTAssertFalse(fired(report, .motionBlurred))
    }

    func testFocusIsNotReportedThroughFlatLighting() {
        let report = assess(QualityFixtures.flatLighting(QualityFixtures.cleanFace(), compression: 0.12))
        XCTAssertTrue(fired(report, .flatDynamicRange))
        XCTAssertFalse(fired(report, .defocused), report.debugDescription)
    }

    func testFocusStatisticsAreStillRecordedWhenNotReported() {
        let report = assess(QualityFixtures.flatLighting(QualityFixtures.cleanFace(), compression: 0.12))
        // Suppressed as a finding, kept as a number: re-thresholding later
        // needs the raw statistics from past captures, not the verdicts those
        // statistics produced under the old thresholds.
        XCTAssertNotNil(report.statistics["laplacianVariance"])
        XCTAssertEqual(report.statistics["focusMeasurable"], 0)
    }

    // MARK: - Exposure

    func testBlownHighlightsBlockSebumButNotPores() {
        let report = assess(QualityFixtures.blownHighlights(QualityFixtures.cleanFace(), gain: 1.6))
        XCTAssertTrue(fired(report, .highlightClipped))
        XCTAssertTrue(report.blockedMeasurands.contains(.sebum))
        XCTAssertFalse(report.blockedMeasurands.contains(.pores))
    }

    /// A face crushed to mean luma 25 has a shadow *clip* fraction of exactly
    /// zero — nothing is literally at 0 — so clipping alone does not catch it.
    /// Darkness and clipping are different failures.
    func testSevereUnderexposureDisqualifiesEvenWithoutClipping() {
        let raster = QualityFixtures.crushedShadows(QualityFixtures.cleanFace(), gain: 0.28)
        let reading = QualityExposure.measure(raster: raster, mask: mask)
        XCTAssertEqual(reading.shadowClipFraction, 0, accuracy: 1e-9)
        XCTAssertLessThan(reading.meanLuma, QualityThresholds.meanLumaHardFloor)
        XCTAssertTrue(assess(raster).blockedMeasurands.contains(.darkCircles))
    }

    func testFlatLightingLeavesColourReadable() {
        let report = assess(QualityFixtures.flatLighting(QualityFixtures.cleanFace(), compression: 0.12))
        XCTAssertTrue(report.readableMeasurands.contains(.pigmentation))
    }

    // MARK: - Illumination

    func testSideLightingBlocksSymmetryButNotTexture() {
        let report = assess(QualityFixtures.sideLit(QualityFixtures.cleanFace(), strength: 0.45))
        XCTAssertTrue(fired(report, .unevenIllumination))
        XCTAssertTrue(report.blockedMeasurands.contains(.symmetry))
        XCTAssertTrue(report.readableMeasurands.contains(.texture))
    }

    func testHardShadowBlocksSpots() {
        let report = assess(QualityFixtures.hardShadow(QualityFixtures.cleanFace()))
        XCTAssertTrue(fired(report, .hardShadow))
        XCTAssertTrue(report.blockedMeasurands.contains(.spots))
    }

    // MARK: - Colour

    func testMildCastIsAbsorbedAndStrongCastIsNot() {
        let clean = QualityFixtures.cleanFace()
        let mild = assess(QualityFixtures.colourCast(clean, red: 0.92, blue: 1.10))
        XCTAssertFalse(fired(mild, .strongColourCast))

        let strong = assess(QualityFixtures.colourCast(clean, red: 0.62, blue: 1.55))
        XCTAssertTrue(fired(strong, .strongColourCast))
        XCTAssertTrue(strong.blockedMeasurands.contains(.pigmentation))
        XCTAssertTrue(strong.readableMeasurands.contains(.lines))
    }

    // MARK: - Noise

    func testNoiseEstimatorRecoversInjectedSigma() {
        for injected in [4.0, 9.0] {
            let raster = QualityFixtures.noisy(QualityFixtures.cleanFace(), sigma: injected)
            let reading = QualityNoise.measure(
                luma: raster.luma(), mask: mask,
                width: QualityFixtures.edge, height: QualityFixtures.edge)
            // Within 15%: the clean fixture carries a little noise of its own,
            // which adds in quadrature.
            XCTAssertEqual(reading.sigma, injected, accuracy: injected * 0.15)
        }
    }

    // MARK: - Screen capture

    /// A blurred frame is correlated at every small lag — that is what blurring
    /// is — so peak height alone reported motion blur as a photograph of a
    /// monitor. The discriminator is prominence.
    func testMotionBlurIsNotReportedAsAScreen() {
        let report = assess(QualityFixtures.motionBlurred(QualityFixtures.cleanFace(), extent: 5))
        XCTAssertFalse(fired(report, .screenCapture), report.debugDescription)
    }

    func testScreenGridIsDetected() {
        let report = assess(QualityFixtures.screenGrid(QualityFixtures.cleanFace(), period: 6, amplitude: 12))
        XCTAssertTrue(fired(report, .screenCapture), report.debugDescription)
    }

    /// A photographed display also reads as noise. What matters is which remedy
    /// the person is shown — "it's quite dark here" about a screenshot is both
    /// false and unfollowable.
    func testScreenCaptureOutranksNoiseAsTheRemedy() {
        let report = assess(QualityFixtures.screenGrid(QualityFixtures.cleanFace(), period: 6, amplitude: 12))
        XCTAssertEqual(report.activeFindings.first?.defect, .screenCapture)
    }

    // MARK: - Framing

    func testFramingDefects() {
        XCTAssertTrue(fired(
            assess(QualityFixtures.cleanFace(),
                   framing: QualityFixtures.framing(widthFraction: 0.20)), .faceTooSmall))
        XCTAssertTrue(fired(
            assess(QualityFixtures.cleanFace(),
                   framing: QualityFixtures.framing(yawOffset: 0.42)), .posed))
        XCTAssertTrue(fired(
            assess(QualityFixtures.cleanFace(),
                   framing: QualityFixtures.framing(rollDegrees: 26)), .posed))
        XCTAssertTrue(fired(
            assess(QualityFixtures.cleanFace(),
                   framing: QualityFixtures.framing(faceCount: 2)), .multipleFaces))
    }

    func testNoFaceSkipsEveryPixelMetric() {
        let report = assess(
            QualityFixtures.cleanFace(), framing: QualityFixtures.framing(faceCount: 0))
        XCTAssertTrue(fired(report, .noFace))
        XCTAssertTrue(report.isUnusable)
        // Reporting focus statistics for a photograph of a wall would be
        // actively misleading in the stored record.
        XCTAssertNil(report.statistics["laplacianVariance"])
    }

    // MARK: - Gate policy

    func testPolicyNarrowsRatherThanBlockingWherePossible() {
        let report = assess(QualityFixtures.sideLit(QualityFixtures.cleanFace(), strength: 0.45))
        let decision = QualityGate.decide(report, policy: .permissive)
        XCTAssertTrue(decision.allowsCapture)
        guard case .acceptNarrowed(let readable) = decision else {
            return XCTFail("expected a narrowed accept, got \(decision)")
        }
        XCTAssertFalse(readable.contains(.symmetry))
    }

    func testNarrowedAcceptSaysNothingAtCaptureTime() {
        XCTAssertNil(QualityGate.message(for: .acceptNarrowed(readable: [])))
        XCTAssertNotNil(QualityGate.message(for: .retake(reason: .defocused)))
    }

    /// Noise is not actionable — on an old phone in a dim room the next frame
    /// will be just as noisy, and asking again is a loop with no exit.
    func testPermissivePolicyNeverBlocksOnAnUnactionableDefect() {
        let report = assess(QualityFixtures.noisy(QualityFixtures.cleanFace(), sigma: 9))
        XCTAssertTrue(QualityGate.decide(report, policy: .permissive).allowsCapture)
    }

    func testUnassessedReportNeverBlocks() {
        let report = QualityReport.unassessed(at: Date(timeIntervalSince1970: 0))
        XCTAssertTrue(report.isUnassessed)
        XCTAssertEqual(QualityGate.decide(report), .accept)
    }

    // MARK: - Persistence

    func testReportRoundTripsAndRecomputesStatus() throws {
        let report = assess(QualityFixtures.sideLit(QualityFixtures.cleanFace(), strength: 0.45))
        let decoded = try JSONDecoder().decode(
            QualityReport.self, from: JSONEncoder().encode(report))
        XCTAssertEqual(decoded.findings, report.findings)
        // Status is derived, not stored, so a decoded report cannot disagree
        // with QualityImpact after the table is corrected.
        XCTAssertEqual(decoded.measurandStatus, report.measurandStatus)
        XCTAssertEqual(decoded.statistics.count, report.statistics.count)
    }

    // MARK: - Impact table

    func testEveryDefectInvalidatesSomething() {
        for defect in QualityMeasure.Defect.allCases {
            XCTAssertFalse(
                QualityImpact.invalidated(by: defect).isEmpty,
                "\(defect.rawValue) invalidates nothing, so it can never matter")
        }
    }

    func testMarginalIsNeverBroaderThanDisqualifying() {
        for defect in QualityMeasure.Defect.allCases {
            XCTAssertTrue(
                QualityImpact.degraded(by: defect)
                    .isSubset(of: QualityImpact.invalidated(by: defect)),
                "\(defect.rawValue) degrades something it does not invalidate")
        }
    }

    func testEveryDefectHasARemedyAndAUniquePriority() {
        var priorities = Set<Int>()
        for defect in QualityMeasure.Defect.allCases {
            XCTAssertFalse(defect.remedy.isEmpty)
            XCTAssertFalse(defect.label.isEmpty)
            XCTAssertTrue(
                priorities.insert(defect.remedyPriority).inserted,
                "\(defect.rawValue) shares a remedy priority, so ordering is arbitrary")
        }
    }
}
