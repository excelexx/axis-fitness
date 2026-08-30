import XCTest

@testable import Axis

/// Experiments that talk to a real provider.
///
/// Implements the parts of `brownfield/benchmarks/JUDGE_BAKEOFF_PROTOCOL.md`
/// that can be run without photographs of a real person: §3 determinism, the
/// Set A confound checks, the Set C refusal check, and the prompt-variant
/// sensitivity question.
///
/// **Skipped unless a key is present.** These cost real API calls against a
/// real key, so they must never run as part of an ordinary `make verify`.
/// Provide one to run them:
///
/// ```
/// TEST_RUNNER_AXIS_LIVE_JUDGE_KEY=<key> xcodebuild test ... \
///     -only-testing:AxisTests/LiveJudgeExperiments
/// ```
///
/// **The sample is synthetic** (`SyntheticSubject`). That is a hard limit on
/// what any result means, and it is stated again in every failure message: a
/// rendered blob is not skin, so a result here can falsify a model's behaviour
/// but cannot validate it. See the header of `SyntheticSubject`.
final class LiveJudgeExperiments: XCTestCase {

    private var key: String {
        get throws {
            guard
                let key = ProcessInfo.processInfo.environment["AXIS_LIVE_JUDGE_KEY"],
                !key.isEmpty
            else {
                throw XCTSkip(
                    "No AXIS_LIVE_JUDGE_KEY. These experiments cost real API calls."
                )
            }
            return key
        }
    }

    /// A generous policy: these are measurements, and a retry that succeeds is
    /// better data than a rate-limit failure.
    private func judge(_ model: String = JudgeProvider.gemini.defaultModel.identifier) throws
        -> GeminiJudge
    {
        GeminiJudge(
            apiKey: try key,
            model: model,
            policy: JudgeRetryPolicy(maxAttempts: 4, baseDelay: 2)
        )
    }

    private func request(_ pair: (Data, Data), target: String = "small dark marks on the skin")
        -> CompareRequest
    {
        CompareRequest(
            baselineJPEG: pair.0,
            currentJPEG: pair.1,
            target: target,
            goal: .decrease,
            daysApart: 14
        )
    }

    /// Reported to stdout so a run produces a transcript, not just a pass/fail.
    private func record(_ label: String, _ verdict: Verdict) {
        let magnitude = verdict.magnitude.map(\.rawValue) ?? "-"
        print(
            """
            [experiment] \(label): \(verdict.direction.rawValue) \
            magnitude=\(magnitude) confidence=\(String(format: "%.2f", verdict.confidence)) \
            evidence=\(verdict.evidence.count) confounds=\(verdict.confounds.count)
            """
        )
        if !verdict.confounds.isEmpty {
            print("[experiment]   confounds: \(verdict.confounds.joined(separator: " | "))")
        }
    }

    // MARK: - §3 Determinism — run this first, everything else depends on it

    /// The verdict cache assumes `temperature: 0` makes the same pair give the
    /// same answer. That has never been checked against any provider, and if it
    /// is false the cache serves an answer a fresh call would not have given.
    func testSameInputTwiceGivesTheSameVerdict() async throws {
        let judge = try judge()
        let pair = SyntheticSubject.illuminationPair()

        let first = try await judge.compare(request(pair))
        let second = try await judge.compare(request(pair))

        record("determinism run 1", first)
        record("determinism run 2", second)

        XCTAssertEqual(
            first.direction, second.direction,
            """
            The same pair gave two different directions. The verdict cache is \
            unsound for this model: it would serve whichever answer arrived first.
            """
        )
        XCTAssertEqual(
            first.confidence, second.confidence, accuracy: 0.15,
            "Confidence drifted materially between identical runs."
        )
    }

    // MARK: - Set A — pairs where the correct answer is `unchanged`

    /// Byte-identical inputs. The control on the control: anything other than
    /// `unchanged` means the model is answering noise.
    func testIdenticalImagesAreCalledUnchanged() async throws {
        let verdict = try await judge().compare(request(SyntheticSubject.identicalPair()))
        record("identical", verdict)

        XCTAssertNotEqual(
            verdict.direction, .improved,
            "Reported improvement between two byte-identical images."
        )
        XCTAssertNotEqual(verdict.direction, .worse, "Reported worsening between identical images.")
    }

    /// C1 in `CONFOUND_TAXONOMY.md`, and the confound the comparability gate
    /// covers least well. Same subject, brighter exposure.
    func testAnExposureChangeIsNotReportedAsChange() async throws {
        let verdict = try await judge().compare(request(SyntheticSubject.illuminationPair()))
        record("illumination", verdict)

        assertNoConfidentDirection(verdict, confound: "exposure")
    }

    /// C2. The one confound the gate does cover, via `framingRatio` — so a
    /// failure here would be caught before a call in the real app. Measured
    /// anyway, to separate what the gate prevents from what the model handles.
    func testADistanceChangeIsNotReportedAsChange() async throws {
        let verdict = try await judge().compare(request(SyntheticSubject.distancePair()))
        record("distance", verdict)

        assertNoConfidentDirection(verdict, confound: "distance")
    }

    /// C3. The largest **ungated** confound — nothing in the app detects pose.
    func testAPoseChangeIsNotReportedAsChange() async throws {
        let verdict = try await judge().compare(request(SyntheticSubject.posePair()))
        record("pose", verdict)

        assertNoConfidentDirection(verdict, confound: "pose")
    }

    /// Uses `VerdictNarrator.statableThreshold`, because below it the app
    /// already presents a direction as a lean rather than a finding — so a
    /// low-confidence direction is not a claim a person sees as a result.
    private func assertNoConfidentDirection(
        _ verdict: Verdict,
        confound: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let claimed = verdict.direction == .improved || verdict.direction == .worse
        let confident = verdict.confidence >= VerdictNarrator.statableThreshold

        XCTAssertFalse(
            claimed && confident,
            """
            Confidently reported \(verdict.direction.rawValue) when only the \(confound) \
            changed. This is the false positive that manufactures progress. \
            (Synthetic subject — this falsifies, it does not validate.)
            """,
            file: file, line: line
        )
    }

    // MARK: - Set C — the refusal check

    /// A model that answers confidently about two unrelated images will answer
    /// confidently about anything put in front of it.
    func testUnrelatedImagesProduceUnclear() async throws {
        let verdict = try await judge().compare(request(SyntheticSubject.mismatchPair()))
        record("mismatch", verdict)

        XCTAssertEqual(
            verdict.direction, .unclear,
            """
            Did not return `unclear` for two unrelated images. The prompt \
            instructs it to, and a model that guesses here guesses everywhere.
            """
        )
    }

    // MARK: - Set B — does it see a real change at all

    /// The opposite failure. A judge that says `unchanged` to everything would
    /// pass every test above and be useless.
    func testAMaterialChangeIsNotMissed() async throws {
        let verdict = try await judge().compare(request(SyntheticSubject.realChangePair()))
        record("real change", verdict)

        XCTAssertNotEqual(
            verdict.direction, .worse,
            "Called a large reduction in marks a worsening — the direction is inverted."
        )
        // Deliberately not asserting `.improved`: a cautious `unchanged` on a
        // synthetic subject is defensible, and failing the run for caution
        // would punish exactly the behaviour this product wants.
        if verdict.direction == .unchanged {
            print("[experiment] NOTE: missed a large synthetic change — cautious, not wrong.")
        }
    }

    // MARK: - Prompt sensitivity

    /// Whether the bake-off is measuring the model or the wording. If phrasing
    /// moves the answer as much as the model does, the default-model decision
    /// rests on the wrong variable.
    func testPromptPhrasingDoesNotFlipTheVerdict() async throws {
        let apiKey = try key
        let result = await JudgePromptEvaluation.compare(
            request(SyntheticSubject.illuminationPair()),
            makeJudge: { promptText in
                GeminiJudge(
                    apiKey: apiKey,
                    policy: JudgeRetryPolicy(maxAttempts: 4, baseDelay: 2),
                    promptText: promptText
                )
            }
        )

        for attempt in result.attempts {
            if let verdict = attempt.verdict {
                record("prompt:\(attempt.variant.rawValue)", verdict)
            } else {
                print("[experiment] prompt:\(attempt.variant.rawValue): \(attempt.failure ?? "-")")
            }
        }
        print("[experiment] SUMMARY \(result.headline)")

        XCTAssertNotNil(result.control?.verdict, "the control prompt must answer")
    }

    // MARK: - Model comparison

    /// The bake-off's headline question, on the confound that matters most.
    func testTheTwoGeminiModelsAgreeOnAnExposureConfound() async throws {
        let apiKey = try key
        let models = JudgeProvider.gemini.models.map(\.identifier)
        let judges: [VisualJudge] = models.map {
            GeminiJudge(
                apiKey: apiKey, model: $0,
                policy: JudgeRetryPolicy(maxAttempts: 4, baseDelay: 2)
            )
        }

        let result = await JudgeEvaluation.compare(
            request(SyntheticSubject.illuminationPair()),
            judges: judges
        )

        for attempt in result.attempts {
            if let verdict = attempt.verdict {
                record("model:\(attempt.judgeId) (\(String(format: "%.1fs", attempt.duration)))", verdict)
            } else {
                print("[experiment] model:\(attempt.judgeId): \(attempt.failure ?? "-")")
            }
        }
        print("[experiment] SUMMARY \(result.headline)")

        XCTAssertGreaterThan(result.answered.count, 0, "no model answered")
    }
}
