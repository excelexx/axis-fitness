import Foundation
import XCTest

@testable import Axis

/// Comparing judges against each other.
///
/// The rules under test are all the same rule the rest of the app follows: do
/// not turn an ambiguous result into a confident one. A tie is a tie, a failed
/// judge is not a dissenting judge, and one answer is not a consensus.
final class JudgeEvaluationTests: XCTestCase {

    /// A judge that returns a fixed answer, or fails.
    private struct FixedJudge: VisualJudge {
        let id: String
        var verdict: Verdict?
        var error: JudgeError?

        func compare(_ request: CompareRequest) async throws -> Verdict {
            if let error { throw error }
            return verdict!
        }
    }

    private func judge(
        _ id: String,
        _ direction: Direction,
        confidence: Double = 0.8
    ) -> FixedJudge {
        FixedJudge(
            id: id,
            verdict: Verdict(
                direction: direction,
                magnitude: direction == .unchanged || direction == .unclear ? nil : .slight,
                confidence: confidence,
                evidence: [],
                confounds: []
            ),
            error: nil
        )
    }

    private func failing(_ id: String, _ error: JudgeError = .busy("busy")) -> FixedJudge {
        FixedJudge(id: id, verdict: nil, error: error)
    }

    // MARK: - Agreement

    func testUnanimityIsReportedWhenEveryJudgeAgrees() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .improved), judge("c", .improved)]
        )

        XCTAssertTrue(result.unanimous)
        XCTAssertFalse(result.disagreed)
        XCTAssertEqual(result.directions, [.improved])
        XCTAssertTrue(result.headline.contains("All 3 agreed"))
    }

    func testDisagreementIsReported() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .worse)]
        )

        XCTAssertFalse(result.unanimous)
        XCTAssertTrue(result.disagreed)
        XCTAssertEqual(result.directions, [.improved, .worse])
    }

    /// One answer is not a consensus, and calling it one would be the same
    /// overclaiming the verdict narrator exists to prevent.
    func testASingleAnswerIsNotUnanimity() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved)]
        )

        XCTAssertFalse(result.unanimous)
        XCTAssertFalse(result.disagreed)
        XCTAssertTrue(result.headline.contains("nothing to compare"))
    }

    func testNoAnswersAtAllIsStatedPlainly() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [failing("a"), failing("b")]
        )

        XCTAssertTrue(result.answered.isEmpty)
        XCTAssertEqual(result.headline, "No judge answered.")
    }

    // MARK: - Failures are not opinions

    /// A rate limit is not a dissenting view. Counting it as one would turn
    /// "two agreed, one was throttled" into a disagreement.
    func testAFailedJudgeIsExcludedRatherThanCountedAsDisagreement() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .improved), failing("c")]
        )

        XCTAssertTrue(result.unanimous)
        XCTAssertEqual(result.answered.count, 2)
        XCTAssertEqual(result.attempts.count, 3, "the failure is still reported")
    }

    func testAFailureKeepsItsReason() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [failing("a", .refused("declined these images"))]
        )

        let attempt = result.attempts.first
        XCTAssertNotNil(attempt?.failure)
        XCTAssertFalse(attempt!.answered)
    }

    // MARK: - Majority

    func testAMajorityIsReportedWhenOneDirectionLeads() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .improved), judge("c", .worse)]
        )

        let majority = result.majority
        XCTAssertEqual(majority?.direction, .improved)
        XCTAssertEqual(majority?.count, 2)
        XCTAssertTrue(result.headline.contains("2 of 3"))
    }

    /// A tie is a real result. Rounding it to a winner would be exactly the
    /// kind of manufactured confidence this app refuses elsewhere.
    func testATieHasNoMajority() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .worse)]
        )

        XCTAssertNil(result.majority)
        XCTAssertTrue(result.headline.contains("no majority"))
    }

    func testAThreeWaySplitHasNoMajority() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .worse), judge("c", .unchanged)]
        )

        XCTAssertNil(result.majority)
    }

    // MARK: - Confidence spread

    /// Agreement at wildly different confidences is weaker evidence than
    /// agreement at similar ones, and the number says so.
    func testTheConfidenceSpreadIsReported() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [
                judge("a", .improved, confidence: 0.4),
                judge("b", .improved, confidence: 0.9),
            ]
        )

        XCTAssertEqual(result.confidenceSpread ?? 0, 0.5, accuracy: 0.0001)
    }

    func testASingleAnswerHasNoSpread() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved)]
        )

        XCTAssertNil(result.confidenceSpread)
    }

    // MARK: - Ordering and shape

    /// Task groups complete in whatever order they finish, which would make the
    /// results table reorder itself between runs on the same input.
    func testResultsAreOrderedDeterministically() async {
        let judges = [judge("zebra", .improved), judge("alpha", .improved), judge("mid", .worse)]

        let first = await JudgeEvaluation.compare(JudgeFixture.request(), judges: judges)
        let second = await JudgeEvaluation.compare(JudgeFixture.request(), judges: judges)

        XCTAssertEqual(first.attempts.map(\.judgeId), ["alpha", "mid", "zebra"])
        XCTAssertEqual(first.attempts.map(\.judgeId), second.attempts.map(\.judgeId))
    }

    func testEveryJudgeProducesExactlyOneAttempt() async {
        let judges = [judge("a", .improved), failing("b"), judge("c", .unchanged)]

        let result = await JudgeEvaluation.compare(JudgeFixture.request(), judges: judges)

        XCTAssertEqual(result.attempts.count, 3)
        XCTAssertEqual(Set(result.attempts.map(\.judgeId)), ["a", "b", "c"])
    }

    func testComparingNoJudgesIsHarmless() async {
        let result = await JudgeEvaluation.compare(JudgeFixture.request(), judges: [])

        XCTAssertTrue(result.attempts.isEmpty)
        XCTAssertFalse(result.unanimous)
        XCTAssertNil(result.majority)
        XCTAssertFalse(result.headline.isEmpty)
    }

    func testTheFastestAnsweringJudgeIsIdentified() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [judge("a", .improved), judge("b", .improved)]
        )

        // Both are effectively instantaneous here, so the assertion is that one
        // is chosen at all rather than which; the ordering is covered below.
        XCTAssertNotNil(result.fastest)
        XCTAssertTrue(result.fastest!.answered)
    }

    func testAFailingJudgeIsNeverReportedAsFastest() async {
        let result = await JudgeEvaluation.compare(
            JudgeFixture.request(),
            judges: [failing("instant-failure"), judge("real", .improved)]
        )

        XCTAssertEqual(result.fastest?.judgeId, "real")
    }
}
