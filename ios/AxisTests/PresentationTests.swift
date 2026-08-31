import Foundation
import XCTest

@testable import Axis

/// How a marginal result is presented, and what a percentile may compare
/// against.
///
/// One thing dominates. The corpus's warning about difference magnification is
/// that it "amplifies registration error and artefacts just as happily as it
/// amplifies signal — it must be gated on a passing negative-control check, or
/// it becomes a hallucination engine". A convincing one, which is worse than a
/// wrong number.
final class PresentationTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 0)
    private let width = 32
    private let height = 32

    private var flat: [Double] { [Double](repeating: 128, count: width * height) }

    private var nudged: [Double] {
        var values = flat
        for index in 0..<values.count where index % 7 == 0 { values[index] += 1.2 }
        return values
    }

    private var clean: QualityReport {
        QualityReport(findings: [], statistics: [:], workingEdge: 448, assessedAt: epoch)
    }

    private func prepare(
        _ second: [Double],
        control: ControlDrift.Verdict = .stable(drift: 0.01),
        quality: QualityReport? = nil,
        stationarity: Stationarity = .globalShape,
        noiseFloor: Double = 0.5
    ) -> Result<DifferenceMagnification.Prepared, DifferenceMagnification.Refusal> {
        DifferenceMagnification.prepare(
            first: flat, second: second, width: width, height: height,
            stationarity: stationarity, quality: quality ?? clean,
            control: control, noiseFloor: noiseFloor)
    }

    // MARK: - The gate

    func testAWellControlledPairIsMagnified() throws {
        guard case .success(let prepared) = prepare(nudged) else {
            return XCTFail("expected success")
        }
        XCTAssertGreaterThan(prepared.gain, 1)
        XCTAssertGreaterThan(prepared.difference.map(abs).max() ?? 0, 1.2)
    }

    /// Anything but a stable control produces no image at all — not a warning,
    /// not a caveat.
    func testADriftedControlProducesNoImage() {
        guard case .failure(let refusal) = prepare(
            nudged, control: .drifted(by: 0.5, threshold: 0.15)) else {
            return XCTFail("expected a refusal")
        }
        XCTAssertEqual(refusal, .controlDrifted)
    }

    func testNoControlProducesNoImage() {
        for verdict: ControlDrift.Verdict in [.noBaseline, .notAssessable] {
            guard case .failure(let refusal) = prepare(nudged, control: verdict) else {
                return XCTFail("expected a refusal for \(verdict)")
            }
            XCTAssertEqual(refusal, .noControl)
        }
    }

    func testAnUnusableFrameIsRefused() {
        let unusable = QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .noFace, severity: .disqualifying,
                value: 0, threshold: 1, metric: "synthetic")],
            statistics: [:], workingEdge: 448, assessedAt: epoch)
        guard case .failure(let refusal) = prepare(nudged, quality: unusable) else {
            return XCTFail("expected a refusal")
        }
        XCTAssertEqual(refusal, .frameUnusable)
    }

    /// Two photos at different times of day are not comparable, so there is
    /// nothing honest to magnify.
    func testAnEphemeralTargetIsRefused() {
        guard case .failure(let refusal) = prepare(nudged, stationarity: .ephemeral) else {
            return XCTFail("expected a refusal")
        }
        XCTAssertEqual(refusal, .ephemeralTarget)
    }

    func testAGrosslyMisalignedPairIsRefused() {
        var wild = flat
        for index in 0..<wild.count { wild[index] += Double(index % 40) }
        guard case .failure(let refusal) = prepare(wild) else {
            return XCTFail("expected a refusal")
        }
        XCTAssertEqual(refusal, .alignmentTooPoor)
    }

    func testMismatchedDimensionsAreRefused() {
        guard case .failure(let refusal) = DifferenceMagnification.prepare(
            first: flat, second: Array(flat.dropLast()),
            width: width, height: height, stationarity: .globalShape,
            quality: clean, control: .stable(drift: 0), noiseFloor: 0.5) else {
            return XCTFail("expected a refusal")
        }
        XCTAssertEqual(refusal, .dimensionMismatch)
    }

    // MARK: - Gain

    /// The instinct is that a subtle change wants more amplification. It is
    /// exactly wrong: a poorly aligned pair has more artefact to amplify.
    func testWorseAlignmentEarnsLessGain() {
        let tight = DifferenceMagnification.Alignment(
            residual: 0.5, noiseFloor: 0.5, sampleCount: 1024)
        let loose = DifferenceMagnification.Alignment(
            residual: 2.5, noiseFloor: 0.5, sampleCount: 1024)
        XCTAssertGreaterThan(
            DifferenceMagnification.gain(for: tight),
            DifferenceMagnification.gain(for: loose))
        XCTAssertLessThanOrEqual(
            DifferenceMagnification.gain(for: tight),
            DifferenceMagnification.maximumGain)
        XCTAssertEqual(
            DifferenceMagnification.gain(for: DifferenceMagnification.Alignment(
                residual: 100, noiseFloor: 0.5, sampleCount: 1024)), 0)
    }

    /// Choosing an image over a number for a marginal effect is pointless if
    /// the caption then makes the claim anyway.
    func testTheCaptionMakesNoClaim() throws {
        guard case .success(let prepared) = prepare(nudged) else {
            return XCTFail("expected success")
        }
        XCTAssertTrue(prepared.caption.contains("not a measurement"))
        XCTAssertTrue(prepared.caption.contains("×"))
    }

    // MARK: - Appropriateness

    func testMagnificationIsOfferedOnlyForTheMarginalSet() {
        let offered = QuestionCorpus.all.filter(DifferenceMagnification.isAppropriate)
        XCTAssertGreaterThan(offered.count, 30)
        XCTAssertFalse(offered.contains { $0.signalToNoise == .undetectable })
        XCTAssertFalse(offered.contains { $0.signalToNoise == .detectable })
        XCTAssertFalse(offered.contains { $0.stationarity == .ephemeral })
    }

    // MARK: - References

    /// The corpus catalogued no population distribution for any measurand in
    /// this product, and a fabricated one would be indistinguishable from a
    /// real one on screen.
    func testThisBuildShipsNoPopulationReference() {
        XCTAssertTrue(ReferenceDistribution.available.isEmpty)
    }

    private func personalReference() -> ReferenceDistribution.Reference? {
        ReferenceDistribution.personalReference(
            (0..<40).compactMap { index in
                Observation(
                    id: "o\(index)",
                    measurand: Measurand(
                        property: .colour,
                        target: TargetIdentity(anatomy: .cheek, laterality: .left),
                        unit: .ratio, stationarity: .globalShape),
                    quantity: Quantity(Double(index), .ratio, uncertainty: .standard(0.1)),
                    provenance: MeasurementProvenance(
                        deviceModel: "d", osVersion: "o", appVersion: "a",
                        weightsHash: "w", capturedAt: epoch, localHour: 10))
            },
            unit: .ratio)
    }

    /// A person's own history selects on nothing, because it is one person —
    /// and "higher than it usually is for you" is what people are asking.
    func testAPersonsOwnHistoryIsAnHonestReference() throws {
        let reference = try XCTUnwrap(personalReference())
        XCTAssertFalse(reference.isSelfSelected)
        XCTAssertTrue(reference.isUsable)
    }

    func testPercentilesLandWhereTheyShould() throws {
        let reference = personalReference()
        guard case .percentile(let middle, _, _) = ReferenceDistribution.percentile(
            of: Quantity(20, .ratio, uncertainty: .unknown), in: reference) else {
            return XCTFail("expected a percentile")
        }
        XCTAssertEqual(middle, 0.5, accuracy: 0.06)

        guard case .percentile(let low, _, _) = ReferenceDistribution.percentile(
            of: Quantity(0, .ratio, uncertainty: .unknown), in: reference) else {
            return XCTFail("expected a percentile")
        }
        XCTAssertLessThan(low, 0.05)
    }

    /// Below twenty values the percentile granularity is coarser than the
    /// claim, so it refuses rather than guessing.
    func testASmallReferenceRefuses() {
        guard case .referenceTooSmall = ReferenceDistribution.percentile(
            of: Quantity(1, .ratio, uncertainty: .unknown),
            in: ReferenceDistribution.Reference(
                label: "tiny", values: [1, 2, 3], unit: .ratio,
                isSelfSelected: false, source: "test")) else {
            return XCTFail("expected referenceTooSmall")
        }
    }

    func testAnUncomputablePercentileShowsNothing() {
        XCTAssertNil(ReferenceDistribution.Verdict.noReference.sentence)
        XCTAssertNil(ReferenceDistribution.Verdict
            .referenceTooSmall(have: 3, need: 20).sentence)
        XCTAssertNil(ReferenceDistribution.Verdict.incommensurable.sentence)
    }

    /// A percentile against app users is a real number about the wrong
    /// population: users of a skin-tracking app are a sample of people who
    /// downloaded a skin-tracking app.
    func testASelfSelectedReferenceSaysSo() {
        let selfSelected = ReferenceDistribution.Reference(
            label: "other Axis users", values: (0..<40).map(Double.init),
            unit: .ratio, isSelfSelected: true, source: "app users")
        let sentence = ReferenceDistribution.percentile(
            of: Quantity(35, .ratio, uncertainty: .unknown), in: selfSelected).sentence
        XCTAssertTrue(sentence?.contains("not a cross-section") == true)
    }

    func testIncommensurableUnitsAreRefused() {
        XCTAssertEqual(
            ReferenceDistribution.percentile(
                of: Quantity(1, .millimetre, uncertainty: .unknown),
                in: personalReference()),
            .incommensurable)
    }

    // MARK: - Buckets

    func testBucketingRequiresOneMoreLabelThanBound() {
        XCTAssertEqual(
            ReferenceDistribution.bucket(1, bounds: [2], labels: ["low", "high"]), "low")
        XCTAssertEqual(
            ReferenceDistribution.bucket(3, bounds: [2], labels: ["low", "high"]), "high")
        XCTAssertNil(ReferenceDistribution.bucket(1, bounds: [2], labels: ["only"]))
    }

    func testThePhotonumericScaleHasFiveBands() {
        XCTAssertEqual(ReferenceDistribution.photonumericLabels.count, 5)
        XCTAssertEqual(ReferenceDistribution.photonumericBucket(0), "none")
        XCTAssertEqual(ReferenceDistribution.photonumericBucket(2), "mild")
        XCTAssertEqual(ReferenceDistribution.photonumericBucket(4), "marked")
    }
}
