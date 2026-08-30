import Foundation

/// Anthropic adapter for the visual judge.
///
/// Anthropic has no `response_format`, so the schema is expressed as a tool
/// with `tool_choice` forcing it. That is the supported way to constrain the
/// shape of an answer, and it means the verdict arrives as a `tool_use` block's
/// `input` — already an object, with no text to unfence.
struct ClaudeJudge: VisualJudge {
    let id: String
    private let apiKey: String
    private let model: String
    private let transport: JudgeTransport
    private let policy: JudgeRetryPolicy
    /// The question to ask. Defaults to the shipping prompt; overridden only by
    /// the prompt-variant harness, never in production.
    private let promptText: @Sendable (CompareRequest) -> String

    private static let endpoint = "https://api.anthropic.com/v1/messages"
    private static let apiVersion = "2023-06-01"
    private static let toolName = "record_verdict"

    init(
        apiKey: String,
        model: String = JudgeProvider.anthropic.defaultModel.identifier,
        transport: JudgeTransport = URLSessionJudgeTransport(),
        policy: JudgeRetryPolicy = .default,
        promptText: @escaping @Sendable (CompareRequest) -> String = JudgePrompt.text(for:)
    ) {
        self.apiKey = apiKey
        self.model = model
        self.transport = transport
        self.policy = policy
        self.promptText = promptText
        self.id = "\(JudgeProvider.anthropic.judgeIdPrefix):\(model)"
    }

    /// Split from `compare` so the transparency screen can describe exactly
    /// what would be sent, using the same code that sends it.
    func makeURLRequest(_ request: CompareRequest) throws -> URLRequest {
        func imageBlock(_ jpeg: Data) -> [String: Any] {
            [
                "type": "image",
                "source": [
                    "type": "base64",
                    "media_type": "image/jpeg",
                    "data": jpeg.base64EncodedString(),
                ],
            ]
        }

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "temperature": 0,
            "tools": [[
                "name": Self.toolName,
                "description": "Record the comparison verdict.",
                "input_schema": JudgePrompt.responseSchema,
            ]],
            "tool_choice": ["type": "tool", "name": Self.toolName],
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "text", "text": promptText(request)],
                    ["type": "text", "text": JudgePrompt.baselineCaption],
                    imageBlock(request.baselineJPEG),
                    ["type": "text", "text": JudgePrompt.currentCaption],
                    imageBlock(request.currentJPEG),
                ],
            ]],
        ]

        guard let url = URL(string: Self.endpoint) else {
            throw JudgeError.malformed("Invalid endpoint URL.")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)

        return urlRequest
    }

    func outboundRequest(for request: CompareRequest) throws -> URLRequest? {
        try makeURLRequest(request)
    }

    func compare(_ request: CompareRequest) async throws -> Verdict {
        let urlRequest = try makeURLRequest(request)
        let data = try await JudgeRequestRunner.perform(
            urlRequest,
            transport: transport,
            policy: policy
        ) { status, responseBody in
            JudgeError.fromStatus(status, body: responseBody) {
                $0.contains("safety") || $0.contains("blocked")
            }
        }

        // Scored against what Axis predicted, before the body is discarded.
        //
        // The estimate in `JudgeCost` models this provider's tiling rules from
        // their documentation, and documentation lags. The response says what
        // the request actually cost, so recording the pair turns the estimate
        // from a claim into a prediction with a score attached. Never fatal:
        // a comparison must not fail because a calibration figure was missing.
        if let estimated = JudgeCost.estimatedInput(for: request, provider: .anthropic) {
            await JudgeUsageMonitor.shared.record(
                responseBody: data, provider: .anthropic, estimatedInput: estimated)
        }

        return try parse(data)
    }

    private func parse(_ data: Data) throws -> Verdict {
        guard
            let top = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            throw JudgeError.malformed("Judge returned malformed JSON.")
        }

        if (top["stop_reason"] as? String) == "refusal" {
            throw JudgeError.refused("The provider declined to analyse this photo.")
        }

        guard let content = top["content"] as? [[String: Any]] else {
            throw JudgeError.malformed("Judge returned no content.")
        }
        guard
            let toolUse = content.first(where: { $0["type"] as? String == "tool_use" }),
            let input = toolUse["input"]
        else {
            throw JudgeError.malformed("Judge did not record a verdict.")
        }

        return try VerdictDecoder.decode(JSONSerialization.data(withJSONObject: input))
    }
}
