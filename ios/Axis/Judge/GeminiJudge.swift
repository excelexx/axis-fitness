import Foundation

/// Gemini adapter for the visual judge.
///
/// The prompt, response schema, retry policy and verdict decoding used to live
/// here. They now live in `JudgePrompt`, `JudgeRetryPolicy` and
/// `VerdictDecoder`, because they are not Gemini's — asking three providers the
/// same question means asking it once. What is left is the part that genuinely
/// is Gemini's: the URL, the `x-goog-api-key` header, the `contents`/`parts`
/// envelope, and where a refusal hides in the response.
struct GeminiJudge: VisualJudge {
    let id: String
    private let apiKey: String
    private let model: String
    private let transport: JudgeTransport
    private let policy: JudgeRetryPolicy
    /// The question to ask. Defaults to the shipping prompt; overridden only by
    /// the prompt-variant harness, never in production.
    private let promptText: @Sendable (CompareRequest) -> String

    private static let endpoint = "https://generativelanguage.googleapis.com/v1beta/models"

    init(
        apiKey: String,
        model: String = JudgeProvider.gemini.defaultModel.identifier,
        transport: JudgeTransport = URLSessionJudgeTransport(),
        policy: JudgeRetryPolicy = .default,
        promptText: @escaping @Sendable (CompareRequest) -> String = JudgePrompt.text(for:)
    ) {
        self.apiKey = apiKey
        self.model = model
        self.transport = transport
        self.policy = policy
        self.promptText = promptText
        self.id = "\(JudgeProvider.gemini.judgeIdPrefix):\(model)"
    }

    /// Split from `compare` so the transparency screen can describe exactly
    /// what would be sent, using the same code that sends it. A hand-written
    /// description of an outbound request is a claim that drifts.
    func makeURLRequest(_ request: CompareRequest) throws -> URLRequest {
        let body: [String: Any] = [
            "contents": [[
                "role": "user",
                "parts": [
                    ["text": promptText(request)],
                    ["text": JudgePrompt.baselineCaption],
                    ["inlineData": [
                        "mimeType": "image/jpeg",
                        "data": request.baselineJPEG.base64EncodedString(),
                    ]],
                    ["text": JudgePrompt.currentCaption],
                    ["inlineData": [
                        "mimeType": "image/jpeg",
                        "data": request.currentJPEG.base64EncodedString(),
                    ]],
                ],
            ]],
            "generationConfig": [
                "responseMimeType": "application/json",
                "responseSchema": JudgePrompt.responseSchema,
                // Deterministic: the same pair of photos should not swing the
                // verdict between check-ins because of sampling. It is also
                // what makes the verdict cache coherent.
                "temperature": 0,
            ],
        ]

        guard let url = URL(string: "\(Self.endpoint)/\(model):generateContent") else {
            throw JudgeError.malformed("Invalid endpoint URL.")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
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
        if let estimated = JudgeCost.estimatedInput(for: request, provider: .gemini) {
            await JudgeUsageMonitor.shared.record(
                responseBody: data, provider: .gemini, estimatedInput: estimated)
        }

        return try parse(data)
    }

    private func parse(_ data: Data) throws -> Verdict {
        struct Candidate: Decodable {
            struct Content: Decodable {
                struct Part: Decodable { let text: String? }
                let parts: [Part]?
            }
            let content: Content?
            let finishReason: String?
        }
        struct PromptFeedback: Decodable { let blockReason: String? }
        struct TopLevel: Decodable {
            let candidates: [Candidate]?
            let promptFeedback: PromptFeedback?
        }

        let top = try JSONDecoder().decode(TopLevel.self, from: data)
        if top.promptFeedback?.blockReason != nil {
            throw JudgeError.refused("The provider declined to analyse this photo.")
        }
        guard let candidate = top.candidates?.first else {
            throw JudgeError.malformed("Judge returned no candidates.")
        }
        if candidate.finishReason == "SAFETY" {
            throw JudgeError.refused("The provider declined to analyse this photo.")
        }

        let text = candidate.content?.parts?.compactMap(\.text).joined() ?? ""
        return try VerdictDecoder.decode(text: text)
    }
}
