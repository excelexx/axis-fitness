import XCTest

@testable import Axis

/// Does asking more than one model actually catch the failure it was built for?
///
/// This is the experiment that decides whether `EnsembleJudge` is worth its
/// cost. The claim is specific and falsifiable: on the pair that produced a
/// confident false positive in
/// `brownfield/benchmarks/results/2026-08-30-judge-trials.md`, a panel should
/// either outvote the wrong answer or report `unclear` — and on a pair where
/// something genuinely changed, it should still say so rather than dissolving
/// every answer into uncertainty.
///
/// **Both halves matter.** A panel that reports `unclear` for everything would
/// pass the first check trivially and be useless. The second check is what
/// stops the first from being a way of never being wrong by never saying
/// anything.
///
/// **Skipped unless a key is present**, and it costs several calls per test —
/// one per member, per pair.
///
/// ```
/// TEST_RUNNER_AXIS_LIVE_JUDGE_KEY=<key> xcodebuild test ... \
///     -only-testing:AxisTests/LiveEnsembleTrials
/// ```
///
/// **The sample is synthetic.** A rendered blob is not skin. A result here can
/// falsify — a panel that still misattributes a pure exposure change is not
/// doing its job — but it cannot validate. See `SyntheticSubject`.
///
/// **The panel is homogeneous.** Both members are Gemini models, because that
/// is what one key buys. This is the *weakest* form of the idea: two models
/// from one provider share training data and a serving stack, so they should
/// correlate more than two models from different vendors would. Whatever
/// disagreement survives that is a floor on what a mixed panel would find, not
/// an estimate of it — a result here understates the effect rather than
/// overstating it, which is the safe direction for a measurement to be wrong in.
final class LiveEnsembleTrials: XCTestCase {

    private var key: String {
        get throws {
            guard
                let key = ProcessInfo.processInfo.environment["AXIS_LIVE_JUDGE_KEY"],
                !key.isEmpty
            else {
                throw XCTSkip(
                    "No AXIS_LIVE_JUDGE_KEY. These trials cost several real API calls each."
                )
            }
            return key
        }
    }

    private func panel() throws -> EnsembleJudge {
        let key = try key
        let policy = JudgeRetryPolicy(maxAttempts: 4, baseDelay: 2)
        return EnsembleJudge(members: [
            GeminiJudge(
                apiKey: key,
                model: "gemini-3.5-flash-lite",
                policy: policy
            ),
            GeminiJudge(
                apiKey: key,
                model: "gemini-3.7-flash",
                policy: policy
            ),
        ])
    }

    private func request(_ pair: (Data, Data)) -> CompareRequest {
        // Prepared exactly as the app would prepare it, so the trial measures
        // the pixels that actually get sent.
        JudgeImagePipeline.prepare(
            CompareRequest(
                baselineJPEG: pair.0,
                currentJPEG: pair.1,
                target: "small dark marks on the skin",
                goal: .decrease,
                daysApart: 30
            ),
            for: [.gemini]
        ).request
    }

    private func report(_ label: String, _ consensus: EnsembleJudge.Consensus) {
        print("── \(label) ──")
        for opinion in consensus.opinions {
            if let verdict = opinion.verdict {
                print(
                    "   \(opinion.judgeId): \(verdict.direction.rawValue) "
                        + "@ \(String(format: "%.2f", verdict.confidence))"
                        + (verdict.magnitude.map { " (\($0.rawValue))" } ?? "")
                )
            } else {
                print("   \(opinion.judgeId): failed — \(opinion.failure ?? "no reason")")
            }
        }
        print(
            "   panel: \(consensus.verdict.direction.rawValue) "
                + "@ \(String(format: "%.2f", consensus.verdict.confidence)) — \(consensus.summary)"
        )
        print("   confounds: \(consensus.verdict.confounds)")
    }

    // MARK: - The measured failure

    /// The case the panel exists for.
    ///
    /// A brightened pair where nothing about the subject changed. The default
    /// model called this `improved` once in five, confidently, having named the
    /// lighting difference in its own answer.
    func testTheExposureConfoundDoesNotProduceAConfidentFalsePositive() async throws {
        let panel = try panel()
        let consensus = try await panel.consensus(request(SyntheticSubject.illuminationPair()))
        report("exposure confound", consensus)

        if consensus.verdict.direction == .improved || consensus.verdict.direction == .worse {
            XCTAssertLessThan(
                consensus.verdict.confidence,
                VerdictNarrator.statableThreshold,
                """
                The panel claimed \(consensus.verdict.direction.rawValue) at \
                \(consensus.verdict.confidence) on a pair where only the exposure \
                changed, which is confident enough to state as a sentence. \
                \(consensus.summary) Synthetic subject: this falsifies, it does not \
                validate.
                """
            )
        }
    }

    /// The check that stops the one above from being satisfied by a panel that
    /// says `unclear` to everything.
    func testARealChangeIsStillReported() async throws {
        let panel = try panel()
        let consensus = try await panel.consensus(request(SyntheticSubject.realChangePair()))
        report("real change", consensus)

        XCTAssertNotEqual(
            consensus.verdict.direction, .unclear,
            """
            The panel reported unclear on a pair where marks were genuinely \
            removed. A panel that never commits is not a cautious instrument, it \
            is a broken one. \(consensus.summary)
            """
        )
    }

    /// A pair that is byte-identical. Any claim of movement here is a claim
    /// about noise.
    func testAnIdenticalPairDrawsNoClaimOfMovement() async throws {
        let panel = try panel()
        let consensus = try await panel.consensus(request(SyntheticSubject.identicalPair()))
        report("identical", consensus)

        XCTAssertTrue(
            consensus.verdict.direction == .unchanged
                || consensus.verdict.direction == .unclear,
            """
            The panel reported \(consensus.verdict.direction.rawValue) on a \
            byte-identical pair. \(consensus.summary)
            """
        )
    }

    // MARK: - How much the members actually disagree

    /// The number that decides whether a panel is worth paying for.
    ///
    /// If two models agree on everything, the second call buys nothing and this
    /// feature should be withdrawn rather than shipped. Deliberately **not** an
    /// assertion — it is a measurement, printed, for the results file. Asserting
    /// a disagreement rate would be asserting that models are unreliable, which
    /// is not a property this repository gets to fix.
    func testMeasureDisagreementAcrossEveryConfound() async throws {
        let panel = try panel()
        let cases: [(String, (Data, Data))] = [
            ("identical", SyntheticSubject.identicalPair()),
            ("illumination", SyntheticSubject.illuminationPair()),
            ("distance", SyntheticSubject.distancePair()),
            ("pose", SyntheticSubject.posePair()),
            ("colour temperature", SyntheticSubject.colourTemperaturePair()),
            ("expression", SyntheticSubject.expressionPair()),
            ("skin state", SyntheticSubject.skinStatePair()),
            ("encoding", SyntheticSubject.encodingPair()),
            ("real change", SyntheticSubject.realChangePair()),
        ]

        var split = 0
        var answered = 0

        for (label, pair) in cases {
            do {
                let consensus = try await panel.consensus(request(pair))
                report(label, consensus)
                answered += 1
                if consensus.dissented > 0 { split += 1 }
            } catch {
                print("── \(label) ── failed: \(error)")
            }
        }

        print("")
        print("DISAGREEMENT: \(split) of \(answered) pairs split the panel.")
        print(
            """
            Synthetic subject, homogeneous panel (two Gemini models, one key). \
            A mixed-vendor panel should split at least this often, not less.
            """
        )

        XCTAssertGreaterThan(answered, 0, "no pair completed; the trial measured nothing")
    }
}
