import Foundation
import XCTest

@testable import Axis

/// The three provider adapters, and the retry policy they share.
///
/// There were no judge tests at all before this: the only seam was an
/// injectable `URLSession`, which nothing used. Every assertion here is about a
/// case that would otherwise only be discovered by spending a real API call on
/// a real photograph.
final class JudgeProviderTests: XCTestCase {

    // MARK: - Gemini

    func testGeminiParsesAWellFormedVerdict() async throws {
        let transport = JudgeStubTransport([.ok(JudgeFixture.geminiReply(JudgeFixture.verdictJSON()))])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        let verdict = try await judge.compare(JudgeFixture.request())

        XCTAssertEqual(verdict.direction, .improved)
        XCTAssertEqual(verdict.magnitude, .slight)
        XCTAssertEqual(verdict.confidence, 0.72, accuracy: 0.0001)
        XCTAssertEqual(verdict.evidence, ["Fewer raised spots"])
        XCTAssertEqual(verdict.confounds, ["Warmer lighting"])
        XCTAssertEqual(judge.id, "gemini:gemini-3.5-flash-lite")
    }

    func testGeminiSendsBothImagesAndAskesForDeterministicJSON() async throws {
        let transport = JudgeStubTransport([.ok(JudgeFixture.geminiReply(JudgeFixture.verdictJSON()))])
        let judge = GeminiJudge(apiKey: "secret-key", transport: transport, policy: .immediate)

        _ = try await judge.compare(JudgeFixture.request())

        XCTAssertEqual(
            transport.requests[0].value(forHTTPHeaderField: "x-goog-api-key"),
            "secret-key"
        )

        let body = transport.requestBody()
        let config = body["generationConfig"] as? [String: Any]
        // Temperature 0 is not a style choice: the verdict cache assumes the
        // same pair judged twice gives the same answer.
        XCTAssertEqual(config?["temperature"] as? Int, 0)
        XCTAssertEqual(config?["responseMimeType"] as? String, "application/json")

        let contents = body["contents"] as? [[String: Any]]
        let parts = contents?[0]["parts"] as? [[String: Any]]
        let images = parts?.compactMap { $0["inlineData"] as? [String: Any] } ?? []
        XCTAssertEqual(images.count, 2, "both photographs must be sent")
        XCTAssertEqual(
            images[0]["data"] as? String,
            JudgeFixture.baselineJPEG.base64EncodedString(),
            "the baseline must be first — the prompt tells the model image one is earlier"
        )
    }

    func testGeminiTreatsAPromptFeedbackBlockAsRefusal() async {
        let transport = JudgeStubTransport([
            .ok(#"{"promptFeedback":{"blockReason":"SAFETY"},"candidates":[]}"#)
        ])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        await assertJudgeError(refusedFrom: judge)
    }

    func testGeminiTreatsASafetyFinishReasonAsRefusal() async {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.geminiReply(JudgeFixture.verdictJSON(), finishReason: "SAFETY"))
        ])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        await assertJudgeError(refusedFrom: judge)
    }

    // MARK: - OpenAI

    func testOpenAIParsesAWellFormedVerdict() async throws {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.openAIReply(JudgeFixture.verdictJSON(direction: "worse", magnitude: "major")))
        ])
        let judge = OpenAIJudge(apiKey: "k", transport: transport, policy: .immediate)

        let verdict = try await judge.compare(JudgeFixture.request())

        XCTAssertEqual(verdict.direction, .worse)
        XCTAssertEqual(verdict.magnitude, .major)
        XCTAssertEqual(judge.id, "openai:gpt-5.2")
    }

    func testOpenAIUsesBearerAuthAndStrictStructuredOutput() async throws {
        let transport = JudgeStubTransport([.ok(JudgeFixture.openAIReply(JudgeFixture.verdictJSON()))])
        let judge = OpenAIJudge(apiKey: "sk-test", transport: transport, policy: .immediate)

        _ = try await judge.compare(JudgeFixture.request())

        XCTAssertEqual(
            transport.requests[0].value(forHTTPHeaderField: "Authorization"),
            "Bearer sk-test"
        )
        let format = transport.requestBody()["response_format"] as? [String: Any]
        let schema = format?["json_schema"] as? [String: Any]
        XCTAssertEqual(schema?["strict"] as? Bool, true)
    }

    /// OpenAI signals a structured-output refusal in the body with a 200, not
    /// as an error status — so a naive adapter reads it as an empty answer.
    func testOpenAITreatsAPopulatedRefusalFieldAsRefusal() async {
        let transport = JudgeStubTransport([
            .ok(#"{"choices":[{"message":{"content":null,"refusal":"I can't help with that."}}]}"#)
        ])
        let judge = OpenAIJudge(apiKey: "k", transport: transport, policy: .immediate)

        await assertJudgeError(refusedFrom: judge)
    }

    func testOpenAITreatsAContentFilterFinishAsRefusal() async {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.openAIReply(JudgeFixture.verdictJSON(), finishReason: "content_filter"))
        ])
        let judge = OpenAIJudge(apiKey: "k", transport: transport, policy: .immediate)

        await assertJudgeError(refusedFrom: judge)
    }

    // MARK: - Claude

    func testClaudeReadsTheVerdictOutOfTheToolUseBlock() async throws {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.claudeReply(JudgeFixture.verdictJSON(direction: "unchanged")))
        ])
        let judge = ClaudeJudge(apiKey: "k", transport: transport, policy: .immediate)

        let verdict = try await judge.compare(JudgeFixture.request())

        XCTAssertEqual(verdict.direction, .unchanged)
        XCTAssertNil(verdict.magnitude, "unchanged carries no magnitude")
        XCTAssertEqual(judge.id, "anthropic:claude-sonnet-5")
    }

    func testClaudeForcesTheVerdictTool() async throws {
        let transport = JudgeStubTransport([
            .ok(JudgeFixture.claudeReply(JudgeFixture.verdictJSON()))
        ])
        let judge = ClaudeJudge(apiKey: "k", transport: transport, policy: .immediate)

        _ = try await judge.compare(JudgeFixture.request())

        let request = transport.requests[0]
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "k")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")

        let choice = transport.requestBody()["tool_choice"] as? [String: Any]
        XCTAssertEqual(choice?["type"] as? String, "tool")
        XCTAssertEqual(choice?["name"] as? String, "record_verdict")
    }

    func testClaudeReportsAMissingToolUseBlockRatherThanGuessing() async {
        let transport = JudgeStubTransport([
            .ok(#"{"stop_reason":"end_turn","content":[{"type":"text","text":"I think it improved."}]}"#)
        ])
        let judge = ClaudeJudge(apiKey: "k", transport: transport, policy: .immediate)

        do {
            _ = try await judge.compare(JudgeFixture.request())
            XCTFail("expected a malformed error")
        } catch let error as JudgeError {
            guard case .malformed = error else {
                return XCTFail("expected .malformed, got \(error)")
            }
        } catch {
            XCTFail("expected JudgeError, got \(error)")
        }
    }

    // MARK: - Shared retry behaviour

    func testARetryableStatusIsRetriedThenReportedAsBusy() async {
        let transport = JudgeStubTransport([.status(503, "unavailable")])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        do {
            _ = try await judge.compare(JudgeFixture.request())
            XCTFail("expected a busy error")
        } catch let error as JudgeError {
            guard case .busy = error else {
                return XCTFail("expected .busy, got \(error)")
            }
        } catch {
            XCTFail("expected JudgeError, got \(error)")
        }

        XCTAssertEqual(transport.attempts, 3, "the policy allows three attempts")
    }

    func testARetryableStatusThatThenSucceedsReturnsTheVerdict() async throws {
        let transport = JudgeStubTransport([
            .status(429, "slow down"),
            .ok(JudgeFixture.geminiReply(JudgeFixture.verdictJSON())),
        ])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        let verdict = try await judge.compare(JudgeFixture.request())

        XCTAssertEqual(verdict.direction, .improved)
        XCTAssertEqual(transport.attempts, 2)
    }

    /// A refusal is a decision, not a transient failure. Retrying it spends
    /// calls to be told the same thing.
    func testANonRetryableStatusIsNotRetried() async {
        let transport = JudgeStubTransport([.status(400, "blocked for safety reasons")])
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        await assertJudgeError(refusedFrom: judge)
        XCTAssertEqual(transport.attempts, 1)
    }

    func testARejectedKeyIsReportedAsSuchRatherThanAsBusy() async {
        let transport = JudgeStubTransport([.status(401, "invalid api key")])
        let judge = GeminiJudge(apiKey: "bad", transport: transport, policy: .immediate)

        do {
            _ = try await judge.compare(JudgeFixture.request())
            XCTFail("expected an error")
        } catch let error as JudgeError {
            guard case .malformed(let message) = error else {
                return XCTFail("expected .malformed, got \(error)")
            }
            XCTAssertTrue(message.contains("key"), "the message should point at the key: \(message)")
        } catch {
            XCTFail("expected JudgeError, got \(error)")
        }
        XCTAssertEqual(transport.attempts, 1)
    }

    func testATransportFailureIsReportedAsNetwork() async {
        let transport = JudgeStubTransport(throwing: URLError(.notConnectedToInternet))
        let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)

        do {
            _ = try await judge.compare(JudgeFixture.request())
            XCTFail("expected an error")
        } catch let error as JudgeError {
            guard case .network = error else {
                return XCTFail("expected .network, got \(error)")
            }
        } catch {
            XCTFail("expected JudgeError, got \(error)")
        }
    }

    // MARK: - Retry-After

    func testRetryAfterInSecondsIsHonouredWithinTheCeiling() {
        let response = stubResponse(headers: ["Retry-After": "3"])
        XCTAssertEqual(JudgeRequestRunner.retryAfterSeconds(response), 3)

        let policy = JudgeRetryPolicy.default
        XCTAssertEqual(policy.delay(forAttempt: 1, retryAfter: 3), 3)
    }

    /// A provider asking for two minutes should not hang the check-in behind a
    /// sleep the person cannot see or cancel.
    func testAnExcessiveRetryAfterIsCappedRatherThanObeyed() {
        let policy = JudgeRetryPolicy.default
        XCTAssertEqual(policy.delay(forAttempt: 1, retryAfter: 120), policy.maximumHonouredRetryAfter)
    }

    func testAnAbsentRetryAfterFallsBackToExponentialBackoff() {
        let policy = JudgeRetryPolicy(maxAttempts: 3, baseDelay: 0.4)
        XCTAssertEqual(policy.delay(forAttempt: 1, retryAfter: nil), 0.4, accuracy: 0.0001)
        XCTAssertEqual(policy.delay(forAttempt: 2, retryAfter: nil), 0.8, accuracy: 0.0001)
        XCTAssertEqual(policy.delay(forAttempt: 3, retryAfter: nil), 1.6, accuracy: 0.0001)
    }

    func testAnUnparseableRetryAfterIsIgnored() {
        let response = stubResponse(headers: ["Retry-After": "soon"])
        XCTAssertNil(JudgeRequestRunner.retryAfterSeconds(response))
    }

    // MARK: - Helpers

    private func stubResponse(headers: [String: String]) -> HTTPURLResponse {
        HTTPURLResponse(
            url: URL(string: "https://example.invalid")!,
            statusCode: 429,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        )!
    }

    private func assertJudgeError(
        refusedFrom judge: VisualJudge,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            _ = try await judge.compare(JudgeFixture.request())
            XCTFail("expected a refusal", file: file, line: line)
        } catch let error as JudgeError {
            guard case .refused = error else {
                return XCTFail("expected .refused, got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("expected JudgeError, got \(error)", file: file, line: line)
        }
    }
}
