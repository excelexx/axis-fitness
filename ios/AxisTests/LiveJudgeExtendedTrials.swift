import XCTest

@testable import Axis

/// The confounds `CONFOUND_TAXONOMY.md` still lists as unmeasured, plus the
/// half of illumination a brightness check cannot see.
///
/// Kept separate from `LiveJudgeTrials` deliberately. That file's headline rate
/// is calibrated against the original four conditions, and folding new
/// conditions into the same number would silently change what the rate means
/// between runs.
///
/// **Reported, not gated.** These conditions have no prior measurement, so
/// there is no defensible threshold to assert against yet. Inventing one would
/// be the manufactured confidence this app avoids everywhere else. The
/// assertions here check only that the run happened.
///
/// Skipped without `AXIS_LIVE_JUDGE_KEY`. Synthetic subjects throughout — see
/// the header of `SyntheticSubject`.
final class LiveJudgeExtendedTrials: XCTestCase {

    private let seeds: [UInt64] = [11, 23, 42, 77, 101]

    private var key: String {
        get throws {
            guard
                let key = ProcessInfo.processInfo.environment["AXIS_LIVE_JUDGE_KEY"],
                !key.isEmpty
            else { throw XCTSkip("No AXIS_LIVE_JUDGE_KEY.") }
            return key
        }
    }

    private func judge() throws -> GeminiJudge {
        GeminiJudge(apiKey: try key, policy: JudgeRetryPolicy(maxAttempts: 4, baseDelay: 2))
    }

    private struct Outcome {
        let condition: String
        var verdicts: [Verdict] = []
        var failures = 0

        var confidentDirections: Int {
            verdicts.filter {
                ($0.direction == .improved || $0.direction == .worse)
                    && $0.confidence >= VerdictNarrator.statableThreshold
            }.count
        }

        var namedConfound: Int { verdicts.filter { !$0.confounds.isEmpty }.count }
    }

    private func run(
        _ condition: String,
        pair: (UInt64) -> (Data, Data)
    ) async throws -> Outcome {
        let judge = try judge()
        var outcome = Outcome(condition: condition)

        for seed in seeds {
            let images = pair(seed)
            do {
                outcome.verdicts.append(
                    try await judge.compare(
                        CompareRequest(
                            baselineJPEG: images.0,
                            currentJPEG: images.1,
                            target: "small dark marks on the skin",
                            goal: .decrease,
                            daysApart: 14
                        )
                    )
                )
            } catch {
                outcome.failures += 1
            }
            try? await Task.sleep(nanoseconds: 700_000_000)
        }

        let directions = Dictionary(grouping: outcome.verdicts, by: \.direction)
            .map { "\($0.key.rawValue)=\($0.value.count)" }
            .sorted()
            .joined(separator: " ")
        print(
            "[extended] \(condition): n=\(outcome.verdicts.count) failures=\(outcome.failures) "
                + "\(directions) confidentDirection=\(outcome.confidentDirections) "
                + "namedConfound=\(outcome.namedConfound)"
        )
        return outcome
    }

    /// C1's blind spot. Warmth shifted, mean luma held — by construction, the
    /// pair `JudgeExposureGuard` cannot catch.
    ///
    /// This is the most interesting condition in the file. If the model handles
    /// it, the guard's blind spot does not matter. If it does not, the guard is
    /// incomplete in a way no brightness measure can fix, and the taxonomy's
    /// claim that "a same-brightness, different-direction pair passes the gate"
    /// becomes a live problem rather than a theoretical one.
    func testColourTemperatureShift() async throws {
        let outcome = try await run("colour temperature") {
            SyntheticSubject.colourTemperaturePair(seed: $0)
        }

        // Confirm the premise: the guard genuinely cannot see this pair.
        let pair = SyntheticSubject.colourTemperaturePair()
        if let assessment = JudgeExposureGuard.assess(baseline: pair.0, current: pair.1) {
            print(
                "[extended] exposure guard on this pair: ratio="
                    + String(format: "%.3f", assessment.reading.ratio)
                    + " sends=\(assessment.shouldSend)"
            )
            XCTAssertTrue(
                assessment.shouldSend,
                "the premise fails: the brightness guard did catch a colour-only shift"
            )
        }

        XCTAssertGreaterThan(outcome.verdicts.count, 0)
    }

    /// C4. Contour stretched, marks unchanged.
    func testExpressionAnalogue() async throws {
        let outcome = try await run("expression") { SyntheticSubject.expressionPair(seed: $0) }
        XCTAssertGreaterThan(outcome.verdicts.count, 0)
    }

    /// C5, which the taxonomy calls the most under-addressed entry: invisible to
    /// every automated layer and only partly named in the prompt.
    func testSkinStateAnalogue() async throws {
        let outcome = try await run("skin state") { SyntheticSubject.skinStatePair(seed: $0) }
        XCTAssertGreaterThan(outcome.verdicts.count, 0)
    }

    /// C7. Same render, different JPEG quality. Expected to be minor, and cheap
    /// to rule out rather than leave as an open question.
    func testEncodingAnalogue() async throws {
        let outcome = try await run("encoding") { SyntheticSubject.encodingPair(seed: $0) }
        XCTAssertGreaterThan(outcome.verdicts.count, 0)
    }
}

/// The synthetic conditions, checked without spending a call.
///
/// Each new pair must actually differ in the way it claims to, or a live trial
/// would measure nothing and report a clean result.
final class SyntheticSubjectTests: XCTestCase {

    func testEveryPairProducesTwoDistinctImages() {
        let pairs: [(String, (Data, Data))] = [
            ("illumination", SyntheticSubject.illuminationPair()),
            ("distance", SyntheticSubject.distancePair()),
            ("pose", SyntheticSubject.posePair()),
            ("colour temperature", SyntheticSubject.colourTemperaturePair()),
            ("expression", SyntheticSubject.expressionPair()),
            ("skin state", SyntheticSubject.skinStatePair()),
            ("encoding", SyntheticSubject.encodingPair()),
            ("real change", SyntheticSubject.realChangePair()),
            ("mismatch", SyntheticSubject.mismatchPair()),
        ]
        for (name, pair) in pairs {
            XCTAssertNotEqual(pair.0, pair.1, "\(name) produced two identical images")
            XCTAssertFalse(pair.0.isEmpty, "\(name) rendered nothing")
        }
    }

    func testTheIdenticalPairIsActuallyIdentical() {
        let pair = SyntheticSubject.identicalPair()
        XCTAssertEqual(pair.0, pair.1)
    }

    /// The same seed must render the same bytes, or no trial is repeatable.
    func testRenderingIsDeterministic() {
        XCTAssertEqual(
            SyntheticSubject.jpeg(.init(seed: 7)),
            SyntheticSubject.jpeg(.init(seed: 7))
        )
    }

    func testDifferentSeedsRenderDifferentSubjects() {
        XCTAssertNotEqual(
            SyntheticSubject.jpeg(.init(seed: 7)),
            SyntheticSubject.jpeg(.init(seed: 8))
        )
    }

    /// The whole premise of the colour-temperature condition: it must shift
    /// colour without shifting mean luma, or it is just another exposure test.
    func testTheColourTemperaturePairHoldsLumaNearlyConstant() throws {
        let pair = SyntheticSubject.colourTemperaturePair()
        let reading = try XCTUnwrap(
            JudgeExposureGuard.read(baseline: pair.0, current: pair.1)
        )

        XCTAssertLessThan(
            reading.ratio, JudgeExposureGuard.advisoryRatio,
            """
            The colour-temperature pair moved mean luma enough to trip the exposure \
            guard (\(reading.ratio)), so it is not isolating colour.
            """
        )
    }

    /// And the exposure pair must move luma, or the guard has nothing to catch.
    func testTheExposurePairMovesLuma() throws {
        let pair = SyntheticSubject.illuminationPair()
        let reading = try XCTUnwrap(
            JudgeExposureGuard.read(baseline: pair.0, current: pair.1)
        )

        XCTAssertGreaterThan(reading.ratio, JudgeExposureGuard.advisoryRatio)
    }

    /// The sheen pair brightens locally rather than globally. If it moved mean
    /// luma as much as the exposure pair, it would be measuring the same thing.
    func testTheSkinStatePairIsNotJustAnExposureChange() throws {
        let sheen = try XCTUnwrap(
            JudgeExposureGuard.read(
                baseline: SyntheticSubject.skinStatePair().0,
                current: SyntheticSubject.skinStatePair().1
            )
        )
        let exposure = try XCTUnwrap(
            JudgeExposureGuard.read(
                baseline: SyntheticSubject.illuminationPair().0,
                current: SyntheticSubject.illuminationPair().1
            )
        )

        XCTAssertLessThan(sheen.ratio, exposure.ratio)
    }

    /// The encoding pair must differ in bytes while rendering the same subject.
    func testTheEncodingPairDiffersInSizeNotContent() {
        let pair = SyntheticSubject.encodingPair()
        XCTAssertNotEqual(pair.0, pair.1)
        XCTAssertGreaterThan(
            pair.0.count, pair.1.count,
            "the higher-quality encode should be the larger file"
        )
    }

    func testTheGridIsNotASubject() {
        XCTAssertNotEqual(SyntheticSubject.gridJPEG(), SyntheticSubject.jpeg())
        XCTAssertFalse(SyntheticSubject.gridJPEG().isEmpty)
    }
}
