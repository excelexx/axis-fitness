import Foundation
import XCTest

@testable import Axis

/// Test doubles for the judge layer.
///
/// Helper names are prefixed `Judge*` because `AxisTests` is one compilation
/// unit: two files defining `fixtureSession` or `makeImage` is a hard compile
/// error that blocks every test in the target, not just the two that collide.

/// A transport that answers from a script instead of the network.
///
/// This is why `JudgeTransport` exists rather than an injectable `URLSession`:
/// stating what the provider returned takes one line here, where the
/// `URLProtocol` equivalent needs a subclass, a custom configuration and a
/// global registry.
final class JudgeStubTransport: JudgeTransport, @unchecked Sendable {
    struct Reply {
        let status: Int
        let body: Data
        let headers: [String: String]

        init(status: Int = 200, body: Data = Data(), headers: [String: String] = [:]) {
            self.status = status
            self.body = body
            self.headers = headers
        }

        static func ok(_ json: String) -> Reply {
            Reply(status: 200, body: Data(json.utf8))
        }

        static func status(_ code: Int, _ body: String = "", headers: [String: String] = [:]) -> Reply {
            Reply(status: code, body: Data(body.utf8), headers: headers)
        }
    }

    private let replies: [Reply]
    private let thrown: Error?
    private(set) var requests: [URLRequest] = []

    init(_ replies: [Reply]) {
        self.replies = replies
        self.thrown = nil
    }

    init(throwing error: Error) {
        self.replies = []
        self.thrown = error
    }

    var attempts: Int { requests.count }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        if let thrown { throw thrown }
        // The last reply repeats, so "always 503" needs one entry rather than
        // one per attempt.
        let reply = replies[min(requests.count - 1, replies.count - 1)]
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: reply.status,
            httpVersion: "HTTP/1.1",
            headerFields: reply.headers
        )!
        return (reply.body, response)
    }

    /// The JSON body the adapter actually sent, for asserting request shape.
    func requestBody(_ index: Int = 0) -> [String: Any] {
        guard
            let data = requests[index].httpBody,
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [:] }
        return object
    }
}

enum JudgeFixture {
    /// Two distinguishable byte sequences. Content matters only in that the
    /// cache and the scripted judge digest them, so they must differ.
    static let baselineJPEG = Data("baseline-image-bytes".utf8)
    static let currentJPEG = Data("current-image-bytes".utf8)

    static func request(
        target: String = "forehead blemishes",
        goal: TargetGoal = .decrease,
        daysApart: Int? = 14,
        baseline: Data = baselineJPEG,
        current: Data = currentJPEG
    ) -> CompareRequest {
        CompareRequest(
            baselineJPEG: baseline,
            currentJPEG: current,
            target: target,
            goal: goal,
            daysApart: daysApart
        )
    }

    /// A well-formed verdict object, as the models are asked to return it.
    static func verdictJSON(
        direction: String = "improved",
        magnitude: String = "slight",
        confidence: Double = 0.72,
        evidence: [String] = ["Fewer raised spots"],
        confounds: [String] = ["Warmer lighting"]
    ) -> String {
        let quoted = { (items: [String]) in
            "[" + items.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        }
        return """
        {"direction":"\(direction)","magnitude":"\(magnitude)","confidence":\(confidence),\
        "evidence":\(quoted(evidence)),"confounds":\(quoted(confounds))}
        """
    }

    static func geminiReply(_ verdictJSON: String, finishReason: String = "STOP") -> String {
        let escaped = verdictJSON
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return """
        {"candidates":[{"content":{"parts":[{"text":"\(escaped)"}]},"finishReason":"\(finishReason)"}]}
        """
    }

    static func openAIReply(_ verdictJSON: String, finishReason: String = "stop") -> String {
        let escaped = verdictJSON
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return """
        {"choices":[{"message":{"content":"\(escaped)","refusal":null},"finish_reason":"\(finishReason)"}]}
        """
    }

    static func claudeReply(_ verdictObject: String, stopReason: String = "tool_use") -> String {
        """
        {"stop_reason":"\(stopReason)","content":[{"type":"tool_use","name":"record_verdict",\
        "input":\(verdictObject)}]}
        """
    }
}
