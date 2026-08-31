import Foundation
import XCTest

@testable import Axis

/// The statistics, against values from published worked examples.
///
/// `Tools/verify-stats.sh` compares 141 quantities against SciPy and against an
/// independent NumPy transcription of the formulas, which is the stronger
/// check and the one that runs on a machine with no Xcode. This suite covers
/// what that harness cannot: the behaviour a person would actually rely on, and
/// the refusals.
///
/// The literals below come from Shrout & Fleiss (1979) Table 1, whose published
/// answers are ICC(1,1)=0.17, ICC(2,1)=0.29 and ICC(3,1)=0.71.
final class StatisticsTests: XCTestCase {

    /// Six targets rated by four judges — the canonical worked example.
    private let shroutFleiss: [[Double]] = [
        [9, 2, 5, 8],
        [6, 1, 3, 2],
        [8, 4, 6, 8],
        [7, 1, 2, 6],
        [10, 5, 6, 9],
        [6, 2, 4, 7],
    ]

    // MARK: - Distributions

    func testStudentTMatchesKnownCriticalValues() {
        // The two every table lists.
        XCTAssertEqual(
            StatsDistribution.studentTCriticalValue(confidence: 0.95, degreesOfFreedom: 30),
            2.042, accuracy: 0.001)
        XCTAssertEqual(
            StatsDistribution.studentTCriticalValue(confidence: 0.95, degreesOfFreedom: 5),
            2.571, accuracy: 0.001)
    }

    func testNormalQuantileMatchesTheStandardValue() {
        XCTAssertEqual(StatsDistribution.normalQuantile(0.975), 1.959964, accuracy: 1e-6)
        XCTAssertEqual(StatsDistribution.normalQuantile(0.5), 0, accuracy: 1e-12)
    }

    func testCDFsAndQuantilesAreInverses() {
        for p in [0.01, 0.25, 0.5, 0.75, 0.99] {
            let t = StatsDistribution.studentTQuantile(p, degreesOfFreedom: 12)
            XCTAssertEqual(
                StatsDistribution.studentTCDF(t, degreesOfFreedom: 12), p, accuracy: 1e-7)
            let f = StatsDistribution.fQuantile(p, 4, 20)
            XCTAssertEqual(StatsDistribution.fCDF(f, 4, 20), p, accuracy: 1e-7)
        }
    }

    // MARK: - Sample validation

    /// The rules are in the types, not in a helper, because STATE.md records
    /// what happened the last time a rule like this lived in a helper:
    /// `JudgeAgreement.partitioned` was tested and called by nothing.
    func testRepeatedMeasuresRejectsMalformedDesigns() {
        XCTAssertThrowsError(try StatsSample.RepeatedMeasures([]))
        XCTAssertThrowsError(try StatsSample.RepeatedMeasures([[1, 2], [3]]))
        XCTAssertThrowsError(try StatsSample.RepeatedMeasures([[1]]))
        XCTAssertThrowsError(try StatsSample.RepeatedMeasures([[1, .nan], [3, 4]]))
    }

    func testPairedRejectsMismatchedSeries() {
        XCTAssertThrowsError(try StatsSample.Paired(a: [1, 2, 3], b: [1, 2]))
        XCTAssertThrowsError(try StatsSample.Paired(a: [1, 2], b: [1, 2]))
    }

    func testPairedAveragesAgainstNeitherSeriesAlone() throws {
        let paired = try StatsSample.Paired(a: [10, 20, 30], b: [12, 18, 33])
        XCTAssertEqual(paired.differences, [2, -2, 3])
        // Plotting differences against one series manufactures a correlation
        // out of nothing, which is the most common error in applying the
        // method. The average is the correct x-axis.
        XCTAssertEqual(paired.averages, [11, 19, 31.5])
    }

    // MARK: - ICC

    func testShroutFleissWorkedExample() throws {
        let sample = try StatsSample.RepeatedMeasures(shroutFleiss)
        XCTAssertEqual(
            StatsReliability.icc(sample, form: .oneWaySingle).value, 0.166, accuracy: 0.002)
        XCTAssertEqual(
            StatsReliability.icc(sample, form: .twoWayAbsoluteSingle).value, 0.290, accuracy: 0.002)
        XCTAssertEqual(
            StatsReliability.icc(sample, form: .twoWayConsistencySingle).value, 0.715, accuracy: 0.002)
    }

    /// The gap between consistency and absolute agreement is the signature of a
    /// systematic between-session offset. In Shrout & Fleiss's data the judges
    /// differ in severity, so ICC(3,1) far exceeds ICC(2,1) — and that gap is a
    /// finding, not a nuisance.
    func testConsistencyForgivesWhatAbsoluteAgreementDoesNot() throws {
        let sample = try StatsSample.RepeatedMeasures(shroutFleiss)
        let absolute = StatsReliability.icc(sample, form: .twoWayAbsoluteSingle)
        let consistency = StatsReliability.icc(sample, form: .twoWayConsistencySingle)
        XCTAssertGreaterThan(consistency.value, absolute.value + 0.3)
    }

    func testIntervalsBracketThePointEstimate() throws {
        let sample = try StatsSample.RepeatedMeasures(shroutFleiss)
        for result in StatsReliability.allForms(sample) {
            XCTAssertLessThanOrEqual(result.lowerBound, result.value, result.form.rawValue)
            XCTAssertGreaterThanOrEqual(result.upperBound, result.value, result.form.rawValue)
        }
    }

    /// Koo & Li are explicit that the bands apply to the lower bound, not the
    /// point estimate. Reporting 0.91 from twelve subjects as "excellent" when
    /// the interval starts at 0.62 is the error the bands exist to prevent.
    ///
    /// The number is written down here because this assertion previously read
    /// `.good` and had never been executed -- the suite it lives in could not
    /// compile. ICC(3,1) on Shrout & Fleiss's own worked example is 0.7148,
    /// which is their published value and confirmed independently, and 0.7148
    /// falls in Koo & Li's 0.5-0.75 band. So `.moderate` is the right answer
    /// and the implementation was never wrong; the expectation was.
    func testBandUsesTheLowerBoundNotThePointEstimate() throws {
        let sample = try StatsSample.RepeatedMeasures(shroutFleiss)
        let result = StatsReliability.icc(sample, form: .twoWayConsistencySingle)
        XCTAssertEqual(result.value, 0.7148, accuracy: 1e-4)
        XCTAssertEqual(result.pointBand, .moderate)
        // The point of the test: the reported band comes from the lower bound,
        // so it is more conservative than the point estimate's would be.
        XCTAssertNotEqual(result.band, result.pointBand)
        XCTAssertEqual(result.band, .poor)
    }

    func testRecommendedFormIsAbsoluteAgreementSingleMeasurement() {
        XCTAssertEqual(StatsReliability.recommendedForm, .twoWayAbsoluteSingle)
        XCTAssertFalse(StatsReliability.recommendedFormRationale.isEmpty)
    }

    /// A negative variance ratio is not interpretable, and reporting "-0.08"
    /// invites someone to read a sign into it.
    func testNoiseOnlyDataClampsToZeroRatherThanGoingNegative() throws {
        let sample = try StatsSample.RepeatedMeasures([
            [1, 9], [9, 1], [1, 9], [9, 1], [1, 9], [9, 1],
        ])
        let result = StatsReliability.icc(sample)
        XCTAssertGreaterThanOrEqual(result.value, 0)
        XCTAssertEqual(result.band, .poor)
    }

    // MARK: - Agreement

    func testBlandAltmanRecoversAKnownOffset() throws {
        let a = (0..<40).map { Double($0) }
        let b = a.map { $0 + 3 }
        let result = StatsAgreement.analyse(try StatsSample.Paired(a: a, b: b))
        XCTAssertEqual(result.bias.estimate, 3, accuracy: 1e-9)
        // A constant offset has zero scatter, so the limits collapse onto it.
        XCTAssertEqual(result.differenceSD, 0, accuracy: 1e-9)
    }

    func testProportionalBiasIsDetectedAndNotInvented() throws {
        let a = (1...50).map { Double($0) }

        // The second method reads 20% high, so the difference grows with size
        // and a single pair of limits does not describe the data.
        let proportional = StatsAgreement.analyse(
            try StatsSample.Paired(a: a, b: a.map { $0 * 1.2 }))
        XCTAssertTrue(proportional.hasProportionalBias)
        XCTAssertGreaterThan(proportional.proportionalBiasSlope, 0.1)
        XCTAssertTrue(proportional.summary.contains("PROPORTIONAL BIAS"))

        // A constant offset must not be flagged. A test that fires on
        // everything is not a test.
        let constant = StatsAgreement.analyse(
            try StatsSample.Paired(a: a, b: a.map { $0 + 5 }))
        XCTAssertFalse(constant.hasProportionalBias)
    }

    /// The limit-of-agreement standard error carries the uncertainty in sd
    /// itself. Dropping that term is easy and understates the interval by about
    /// a third at small n, which is exactly where it matters.
    func testLimitIntervalsAreWiderThanTheBiasInterval() throws {
        let a = (0..<12).map { Double($0) }
        let b = a.map { $0 + Double(Int($0) % 3) }
        let result = StatsAgreement.analyse(try StatsSample.Paired(a: a, b: b))
        let biasWidth = result.bias.upperBound - result.bias.lowerBound
        let limitWidth = result.upperLimit.upperBound - result.upperLimit.lowerBound
        XCTAssertGreaterThan(limitWidth, biasWidth)
    }

    // MARK: - Repeatability

    func testSmallestDetectableChangeFollowsFromTheStandardError() throws {
        let sample = try StatsSample.RepeatedMeasures([
            [10, 12], [20, 18], [30, 33], [40, 38], [50, 52], [60, 59],
        ])
        let result = StatsRepeatability.analyse(sample)
        XCTAssertEqual(
            result.smallestDetectableChange,
            1.959963984540054 * 2.0.squareRoot() * result.sem,
            accuracy: 1e-9)
        XCTAssertGreaterThan(result.sem, 0)
    }

    /// Three answers, and no fourth. "We measured and it did not move" and "we
    /// have no idea whether it moved" are different statements.
    func testChangeClassificationSeparatesNoiseFromSignalFromIgnorance() throws {
        let sample = try StatsSample.RepeatedMeasures([
            [10, 12], [20, 18], [30, 33], [40, 38], [50, 52], [60, 59],
        ])
        let result = StatsRepeatability.analyse(sample)
        let sdc = result.smallestDetectableChange

        XCTAssertEqual(
            StatsRepeatability.classify(change: sdc * 0.5, repeatability: result),
            .indistinguishable)
        XCTAssertEqual(
            StatsRepeatability.classify(change: sdc * 1.5, repeatability: result),
            .detected)
        XCTAssertEqual(
            StatsRepeatability.classify(change: 1000, repeatability: nil),
            .unknown)
    }

    /// Averaging k captures divides the error by root k, so the gain goes as
    /// root k while the friction goes as k. This is the function that makes
    /// that trade-off arguable rather than assumed.
    func testRepeatsNeededInvertsTheRootKRule() throws {
        let sample = try StatsSample.RepeatedMeasures([
            [10, 14], [20, 16], [30, 35], [40, 36], [50, 54], [60, 57],
        ])
        let result = StatsRepeatability.analyse(sample)
        XCTAssertNil(
            StatsRepeatability.repeatsNeeded(
                for: result.smallestDetectableChange * 2, given: result),
            "an already-met target needs no extra repeats")
        let needed = StatsRepeatability.repeatsNeeded(
            for: result.smallestDetectableChange / 2, given: result)
        XCTAssertEqual(needed, 4, "halving the detectable change needs four times the captures")
        XCTAssertNil(
            StatsRepeatability.repeatsNeeded(
                for: result.smallestDetectableChange / 100, given: result),
            "beyond 25 repeats the protocol needs changing, not more of the same")
    }

    // MARK: - Descriptive

    /// A CV is a ratio to the mean, and for a quantity on an interval rather
    /// than a ratio scale it is not merely unstable but undefined. Several
    /// published skin studies quote one on exactly such a quantity.
    func testCoefficientOfVariationRefusesANearZeroMean() {
        XCTAssertNil(StatsDescriptive.coefficientOfVariation([-1, 0, 1]))
        XCTAssertNotNil(StatsDescriptive.coefficientOfVariation([10, 11, 12]))
    }

    /// Correlation is not agreement. Two methods where one reads double the
    /// other correlate at 1.0, and that is the specific error Bland & Altman
    /// was written to stop.
    func testCorrelationIsPerfectForMethodsThatDoNotAgree() throws {
        let a = (1...20).map(Double.init)
        let b = a.map { $0 * 2 }
        XCTAssertEqual(StatsDescriptive.pearson(a, b), 1, accuracy: 1e-12)

        let result = StatsAgreement.analyse(try StatsSample.Paired(a: a, b: b))
        XCTAssertGreaterThan(result.bias.estimate, 9)
        XCTAssertTrue(result.hasProportionalBias)
    }
}
