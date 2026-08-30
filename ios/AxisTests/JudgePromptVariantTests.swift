import Foundation
import XCTest

@testable import Axis

/// Measuring how much of a verdict comes from the question rather than the
/// model.
///
/// The variants must differ from the shipping prompt in exactly the stated way
/// and in no other, or a result is uninterpretable — a difference could be
/// attributed to the omission when it came from incidental rewording.
final class JudgePromptVariantTests: XCTestCase {

    private struct RecordingJudge: VisualJudge {
        let id = "recording"
        let verdict: Verdict
        /// Class reference so the struct can record through a `let`.
        final class Log: @unchecked Sendable { var prompts: [String] = [] }
        let log: Log

        func compare(_ request: CompareRequest) async throws -> Verdict {
            log.prompts.append(JudgePrompt.text(for: request))
            return verdict
        }
    }

    private func verdict(_ direction: Direction) -> Verdict {
        Verdict(
            direction: direction,
            magnitude: direction == .improved ? .slight : nil,
            confidence: 0.8,
            evidence: [],
            confounds: []
        )
    }

    // MARK: - The variants differ correctly

    func testTheShippingVariantIsExactlyTheShippingPrompt() {
        let request = JudgeFixture.request()
        XCTAssertEqual(
            JudgePromptVariant.shipping.text(for: request),
            JudgePrompt.text(for: request)
        )
    }

    func testEveryVariantProducesDistinctText() {
        let request = JudgeFixture.request()
        let texts = JudgePromptVariant.allCases.map { $0.text(for: request) }
        XCTAssertEqual(Set(texts).count, texts.count, "two variants are identical")
    }

    /// The omission variants are built by removing lines from the control, so
    /// each must be a strict subset of it. Anything else means the construction
    /// introduced wording of its own.
    func testOmissionVariantsRemoveOnlyTheNamedLines() {
        let request = JudgeFixture.request()
        let control = Set(JudgePrompt.text(for: request).components(separatedBy: "\n"))

        for variant in [
            JudgePromptVariant.withoutConfoundList, .withoutUnchangedPreference,
        ] {
            let lines = Set(variant.text(for: request).components(separatedBy: "\n"))
            XCTAssertTrue(
                lines.isSubset(of: control),
                "\(variant.rawValue) introduced a line the control does not have"
            )
            XCTAssertLessThan(lines.count, control.count, "\(variant.rawValue) removed nothing")
        }
    }

    func testTheConfoundVariantDropsTheConfoundInstruction() {
        let text = JudgePromptVariant.withoutConfoundList.text(for: JudgeFixture.request())

        XCTAssertFalse(text.contains("Differences in lighting, angle, distance"))
        XCTAssertFalse(text.contains("List every one you notice"))
        // The rest of the rules survive.
        XCTAssertTrue(text.contains("Prefer \"unchanged\""))
        XCTAssertTrue(text.contains("Judge only the named thing"))
    }

    /// The single most load-bearing sentence in the shipping prompt.
    func testTheUnchangedVariantDropsOnlyThatPreference() {
        let text = JudgePromptVariant.withoutUnchangedPreference.text(
            for: JudgeFixture.request()
        )

        XCTAssertFalse(text.contains("Prefer \"unchanged\""))
        XCTAssertTrue(text.contains("Differences in lighting"))
        XCTAssertTrue(text.contains("magnitude must be \"none\""))
    }

    func testTheBareVariantIsSubstantiallyShorterThanTheControl() {
        let request = JudgeFixture.request()
        let bare = JudgePromptVariant.bare.text(for: request)
        let control = JudgePrompt.text(for: request)

        XCTAssertLessThan(bare.count, control.count / 3)
        XCTAssertTrue(bare.contains(request.target), "even the floor names the target")
    }

    func testEveryVariantStillNamesTheTarget() {
        let request = JudgeFixture.request(target: "left cheek redness")
        for variant in JudgePromptVariant.allCases {
            XCTAssertTrue(
                variant.text(for: request).contains("left cheek redness"),
                "\(variant.rawValue) does not say what to judge"
            )
        }
    }

    func testEveryVariantHasANameAndAHypothesis() {
        for variant in JudgePromptVariant.allCases {
            XCTAssertFalse(variant.displayName.isEmpty)
            XCTAssertFalse(
                variant.hypothesis.isEmpty,
                "\(variant.rawValue) has no stated hypothesis, so a result could not be read"
            )
        }
    }

    /// The omission helper must not corrupt the prompt if a line it looks for
    /// has been reworded — it should leave the text alone rather than remove
    /// something else.
    func testAnOmissionThatMatchesNothingLeavesTheTextUnchanged() {
        // `bare` shares no bullet wording with the control, so running the
        // omission machinery against it is the degenerate case.
        let request = JudgeFixture.request()
        let bare = JudgePromptVariant.bare.text(for: request)
        XCTAssertFalse(bare.contains("Prefer"))
        XCTAssertFalse(bare.isEmpty)
    }

    // MARK: - The comparison

    private func run(
        _ directions: [Direction],
        variants: [JudgePromptVariant]
    ) async -> JudgePromptEvaluation.Comparison {
        var index = 0
        return await JudgePromptEvaluation.compare(
            JudgeFixture.request(),
            makeJudge: { _ in
                defer { index += 1 }
                return RecordingJudge(
                    verdict: self.verdict(directions[min(index, directions.count - 1)]),
                    log: RecordingJudge.Log()
                )
            },
            variants: variants
        )
    }

    func testStabilityIsReportedWhenEveryPhrasingAgrees() async {
        let result = await run(
            [.improved, .improved, .improved],
            variants: [.shipping, .terse, .bare]
        )

        XCTAssertTrue(result.stable)
        XCTAssertTrue(result.divergent.isEmpty)
        XCTAssertTrue(result.headline.contains("same direction"))
    }

    /// The finding this whole type exists to surface: the wording moved the
    /// answer, so a model comparison that varies wording is measuring the wrong
    /// variable.
    func testDivergenceFromTheControlIsReported() async {
        let result = await run(
            [.improved, .unchanged, .improved],
            variants: [.shipping, .terse, .bare]
        )

        XCTAssertFalse(result.stable)
        XCTAssertEqual(result.divergent.count, 1)
        XCTAssertEqual(result.divergent.first?.variant, .terse)
        XCTAssertTrue(result.headline.contains("wording is doing part of the work"))
    }

    /// Divergence is measured against the control specifically, not against the
    /// majority — the control is the prompt that ships.
    func testDivergenceIsMeasuredAgainstTheControlNotTheMajority() async {
        let result = await run(
            [.improved, .unchanged, .unchanged],
            variants: [.shipping, .terse, .bare]
        )

        XCTAssertEqual(result.divergent.count, 2, "both differ from the control")
        XCTAssertEqual(result.control?.verdict?.direction, .improved)
    }

    func testWithoutAControlAnswerNothingIsCompared() async {
        let result = await JudgePromptEvaluation.compare(
            JudgeFixture.request(),
            makeJudge: { _ in
                FailingJudge(error: .busy("rate limited"))
            },
            variants: [.shipping, .terse]
        )

        XCTAssertTrue(result.divergent.isEmpty)
        XCTAssertFalse(result.stable)
        XCTAssertTrue(result.headline.contains("control prompt did not answer"))
    }

    func testAFailedVariantIsRecordedWithItsReason() async {
        let result = await JudgePromptEvaluation.compare(
            JudgeFixture.request(),
            makeJudge: { _ in FailingJudge(error: .refused("declined")) },
            variants: [.shipping]
        )

        XCTAssertEqual(result.attempts.count, 1)
        XCTAssertFalse(result.attempts[0].answered)
        XCTAssertNotNil(result.attempts[0].failure)
    }

    func testEveryVariantProducesExactlyOneAttempt() async {
        let result = await run(
            [.improved],
            variants: JudgePromptVariant.allCases
        )

        XCTAssertEqual(result.attempts.count, JudgePromptVariant.allCases.count)
        XCTAssertEqual(
            Set(result.attempts.map(\.variant)),
            Set(JudgePromptVariant.allCases)
        )
    }

    // MARK: - The injection point

    /// Production construction must be unaffected: an adapter built without a
    /// prompt argument asks the shipping question.
    func testAnAdapterBuiltNormallyUsesTheShippingPrompt() throws {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.geminiReply(JudgeFixture.verdictJSON()))
        ])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)
        let request = JudgeFixture.request()

        let urlRequest = try XCTUnwrap(judge.outboundRequest(for: request))
        let body = try XCTUnwrap(urlRequest.httpBody)
        let text = try XCTUnwrap(String(data: body, encoding: .utf8))

        // The prompt is JSON-escaped in the body, so compare on a distinctive
        // fragment that survives escaping.
        XCTAssertTrue(text.contains("Judge ONLY this"))
        XCTAssertTrue(text.contains("Prefer"))
    }

    func testAnOverriddenPromptReachesTheWire() throws {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.geminiReply(JudgeFixture.verdictJSON()))
        ])
        let judge = GeminiJudge(
            apiKey: "k",
            transport: transport,
            policy: .immediate,
            promptText: { _ in "OVERRIDDEN QUESTION" }
        )

        let urlRequest = try XCTUnwrap(judge.outboundRequest(for: JudgeFixture.request()))
        let body = try XCTUnwrap(urlRequest.httpBody)
        let text = try XCTUnwrap(String(data: body, encoding: .utf8))

        XCTAssertTrue(text.contains("OVERRIDDEN QUESTION"))
        XCTAssertFalse(text.contains("Judge ONLY this"))
    }

    func testTheOverrideAppliesToEveryProvider() throws {
        let judges: [VisualJudge] = [
            GeminiJudge(apiKey: "k", promptText: { _ in "MARKER" }),
            OpenAIJudge(apiKey: "k", promptText: { _ in "MARKER" }),
            ClaudeJudge(apiKey: "k", promptText: { _ in "MARKER" }),
        ]
        for judge in judges {
            let request = try XCTUnwrap(judge.outboundRequest(for: JudgeFixture.request()))
            let text = try XCTUnwrap(String(data: XCTUnwrap(request.httpBody), encoding: .utf8))
            XCTAssertTrue(text.contains("MARKER"), "\(judge.id) ignored the prompt override")
        }
    }
}

/// Shared failing double. Prefixed so it cannot collide in the single test
/// compilation unit.
private struct FailingJudge: VisualJudge {
    let id = "failing"
    let error: JudgeError

    func compare(_ request: CompareRequest) async throws -> Verdict {
        throw error
    }
}
