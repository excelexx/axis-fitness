import Foundation

/// OpenAI adapter for the visual judge.
///
/// Uses the chat completions shape with `image_url` parts carrying data URIs,
/// and `response_format: json_schema` with `strict: true` so the model is
/// constrained to the same object the other providers return rather than being
/// asked politely for it.
struct OpenAIJudge: VisualJudge {
    let id: String
    private let apiKey: String
    private let model: String
    private let transport: JudgeTransport
    private let policy: JudgeRetryPolicy
    /// The question to ask. Defaults to the shipping prompt; overridden only by
    /// the prompt-variant harness, never in production.
    private let promptText: @Sendable (CompareRequest) -> String

    private static let endpoint = "https://api.openai.com/v1/chat/completions"

    init(
        apiKey: String,
        model: String = JudgeProvider.openAI.defaultModel.identifier,
        transport: JudgeTransport = URLSessionJudgeTransport(),
        policy: JudgeRetryPolicy = .default,
        promptText: @escaping @Sendable (CompareRequest) -> String = JudgePrompt.text(for:)
    ) {
        self.apiKey = apiKey
        self.model = model
        self.transport = transport
        self.policy = policy
        self.promptText = promptText
        self.id = "\(JudgeProvider.openAI.judgeIdPrefix):\(model)"
    }

    /// Split from `compare` so the transparency screen can describe exactly
    /// what would be sent, using the same code that sends it.
    func makeURLRequest(_ request: CompareRequest) throws -> URLRequest {
        func imagePart(_ jpeg: Data) -> [String: Any] {
            [
                "type": "image_url",
                "image_url": ["url": "data:image/jpeg;base64,\(jpeg.base64EncodedString())"],
            ]
        }

        let body: [String: Any] = [
            "model": model,
            "temperature": 0,
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "text", "text": promptText(request)],
                    ["type": "text", "text": JudgePrompt.baselineCaption],
                    imagePart(request.baselineJPEG),
                    ["type": "text", "text": JudgePrompt.currentCaption],
                    imagePart(request.currentJPEG),
                ],
            ]],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "verdict",
                    "strict": true,
                    "schema": JudgePrompt.strictSchema,
                ],
            ],
        ]

        guard let url = URL(string: Self.endpoint) else {
            throw JudgeError.malformed("Invalid endpoint URL.")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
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
                $0.contains("content_policy") || $0.contains("safety")
            }
        }

        // Scored against what Axis predicted, before the body is discarded.
        //
        // The estimate in `JudgeCost` models this provider's tiling rules from
        // their documentation, and documentation lags. The response says what
        // the request actually cost, so recording the pair turns the estimate
        // from a claim into a prediction with a score attached. Never fatal:
        // a comparison must not fail because a calibration figure was missing.
        if let estimated = JudgeCost.estimatedInput(for: request, provider: .openAI) {
            await JudgeUsageMonitor.shared.record(
                responseBody: data, provider: .openAI, estimatedInput: estimated)
        }

        return try parse(data)
    }

    private func parse(_ data: Data) throws -> Verdict {
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String?
                let refusal: String?
            }
            let message: Message?
            let finish_reason: String?
        }
        struct TopLevel: Decodable { let choices: [Choice]? }

        let top = try JSONDecoder().decode(TopLevel.self, from: data)
        guard let choice = top.choices?.first, let message = choice.message else {
            throw JudgeError.malformed("Judge returned no choices.")
        }
        // A structured-output refusal comes back as a populated `refusal` with
        // a null `content`, not as an error status.
        if let refusal = message.refusal, !refusal.isEmpty {
            throw JudgeError.refused("The provider declined to analyse this photo.")
        }
        if choice.finish_reason == "content_filter" {
            throw JudgeError.refused("The provider declined to analyse this photo.")
        }

        return try VerdictDecoder.decode(text: message.content ?? "")
    }
}
