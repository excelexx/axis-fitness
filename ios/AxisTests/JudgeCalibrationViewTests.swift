import SwiftUI
import XCTest

@testable import Axis

/// The screen whose subject is Axis's own arithmetic.
///
/// What is asserted is the copy and the signage, because that is where the
/// mistakes are. A screen reporting a 12% error without saying which direction
/// it went would be worse than useless: over is safe and under is not, and the
/// unsigned figure hides which happened.
@MainActor
final class JudgeCalibrationViewTests: XCTestCase {

    private var suiteName: String!
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "calibration-view-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        suite.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testTheScreenBuildsWithNothingMeasured() {
        XCTAssertNotNil(JudgeCalibrationView().body)
    }

    // MARK: - The three states a provider can be in

    /// Accurate, wrong, and not-yet-scored are three states, and the third is
    /// not the same as the first. A provider with two observations has not
    /// passed; it has not been examined.
    func testNotYetScoredIsDistinctFromAccurate() {
        let unscored = UsageCalibration(
            observations: 2, medianError: 0.0, worstError: 0.0, totalReportedTokens: 2000)
        let accurate = UsageCalibration(
            observations: 8, medianError: 0.01, worstError: 0.02, totalReportedTokens: 8000)

        XCTAssertNil(unscored.isAccurate, "two observations is not a verdict")
        XCTAssertEqual(accurate.isAccurate, true)
        XCTAssertNotEqual(unscored.summary, accurate.summary)
    }

    func testAWrongEstimateIsScoredAsWrong() {
        let wrong = UsageCalibration(
            observations: 8, medianError: 0.35, worstError: 0.5, totalReportedTokens: 8000)

        XCTAssertEqual(wrong.isAccurate, false)
        XCTAssertTrue(wrong.summary.contains("over"), wrong.summary)
    }

    /// The boundary is a decision, so it is asserted from both sides.
    func testTheAcceptableErrorBoundaryHoldsInBothDirections() {
        let inside = UsageCalibration(
            observations: 8,
            medianError: UsageCalibration.acceptableError - 0.001,
            worstError: 0.2,
            totalReportedTokens: 8000
        )
        let outside = UsageCalibration(
            observations: 8,
            medianError: UsageCalibration.acceptableError + 0.001,
            worstError: 0.2,
            totalReportedTokens: 8000
        )

        XCTAssertEqual(inside.isAccurate, true)
        XCTAssertEqual(outside.isAccurate, false)
    }

    /// Under-prediction is the direction that matters, and it must be named as
    /// such rather than reported as a magnitude.
    func testUnderAndOverAreDistinguishedInTheSummary() {
        let over = UsageCalibration(
            observations: 8, medianError: 0.4, worstError: 0.5, totalReportedTokens: 8000)
        let under = UsageCalibration(
            observations: 8, medianError: -0.4, worstError: 0.5, totalReportedTokens: 8000)

        XCTAssertTrue(over.summary.contains("over"), over.summary)
        XCTAssertTrue(under.summary.contains("under"), under.summary)
        XCTAssertNotEqual(over.summary, under.summary)
        // Same magnitude, opposite meaning. If these ever produce the same
        // sentence, the screen has stopped saying the thing that matters.
        XCTAssertEqual(abs(over.medianError ?? 0), abs(under.medianError ?? 0))
    }

    // MARK: - The worst case is never hidden

    /// A summary that reads well on average must not conceal a case that was
    /// badly wrong, so the worst is quoted alongside the median.
    func testAnAccurateSummaryStillQuotesItsWorstCase() {
        let calibration = UsageCalibration(
            observations: 10, medianError: 0.01, worstError: 0.44,
            totalReportedTokens: 10_000)

        XCTAssertEqual(calibration.isAccurate, true)
        XCTAssertTrue(calibration.summary.contains("worst case"), calibration.summary)
        XCTAssertTrue(calibration.summary.contains("44%"), calibration.summary)
    }

    // MARK: - Rendering with data

    func testTheScreenBuildsWithObservationsPresent() async {
        let monitor = JudgeUsageMonitor(defaults: suite)
        for provider in JudgeProvider.allCases {
            for index in 0..<6 {
                await monitor.record(
                    UsageObservation(
                        provider: provider,
                        estimatedInput: 1000 + index * 10,
                        reported: ReportedUsage(inputTokens: 1000, outputTokens: 80)
                    )
                )
            }
        }

        let calibration = await monitor.calibration(provider: .gemini)
        XCTAssertEqual(calibration.observations, 6)
        XCTAssertNotNil(JudgeCalibrationView().body)
    }

    /// The record holds nothing that identifies anybody, which is what lets the
    /// screen say so.
    func testAnObservationCarriesNoIdentifyingInformation() throws {
        let observation = UsageObservation(
            provider: .gemini,
            estimatedInput: 1362,
            reported: ReportedUsage(inputTokens: 1300, outputTokens: 80)
        )
        let encoded = try JSONEncoder().encode(observation)
        let json = try XCTUnwrap(String(data: encoded, encoding: .utf8)).lowercased()

        for forbidden in ["image", "jpeg", "prompt", "account", "email", "target"] {
            XCTAssertFalse(
                json.contains(forbidden),
                "a usage observation must not carry \(forbidden): \(json)")
        }
    }
}
