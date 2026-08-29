import Foundation

/// Gemini adapter for the visual judge.
///
/// Ports `src/judge/gemini.ts` line for line in intent: same prompt, same
/// response schema, same retry policy. `gemini-3.5-flash-lite` is the default
/// because it was measured against `gemini-3.7-flash` on a small bake-off and
/// matched it on every case that mattered — including the one that matters
/// most, correctly calling a same-skin/different-exposure pair "unchanged" —
/// while responding in ~1s instead of tens of seconds. See
/// `brownfield/` and the session history for the numbers.
struct GeminiJudge: VisualJudge {
    let id: String
    private let apiKey: String
    private let model: String
    private let session: URLSession

    static let defaultModel = "gemini-3.5-flash-lite"
    private static let endpoint = "https://generativelanguage.googleapis.com/v1beta/models"
    private static let retryableStatuses: Set<Int> = [429, 500, 502, 503, 504]

    init(apiKey: String, model: String = GeminiJudge.defaultModel, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
        self.id = "gemini:\(model)"
    }

    private func systemPrompt(_ request: CompareRequest) -> String {
        let goalLine: String
        switch request.goal {
        case .increase: goalLine = "The user wants this to get bigger or more pronounced."
        case .decrease: goalLine = "The user wants this to get smaller or less pronounced."
        case .unspecified: goalLine = ""
        }
        let gapLine = request.daysApart.map {
            "The photos are about \($0) days apart, so only changes plausible over that period are credible."
        } ?? ""

        return [
            "You compare two photographs of the same part of one person, taken at different times.",
            "Judge ONLY this: \(request.target).",
            "The first image is the earlier baseline. The second is the newer photo.",
            goalLine,
            gapLine,
            "",
            "Rules:",
            "- Judge only the named thing. Ignore overall attractiveness, mood, grooming and background.",
            "- \"improved\" means it moved the way the user wants. If no goal is given, \"improved\" means",
            "  reduced/less visible for blemishes, swelling, redness and marks, and larger/more defined",
            "  for muscles. Say \"unclear\" if that mapping does not obviously apply.",
            "- Differences in lighting, angle, distance, expression or skin wetness are NOT change.",
            "  List every one you notice in \"confounds\", and lower your confidence accordingly.",
            "- If the two images look like different body parts or different regions, return \"unclear\"",
            "  and say so in confounds. Do not guess.",
            "- Prefer \"unchanged\" over inventing a small change. Most short intervals show nothing.",
            "- magnitude must be \"none\" when direction is \"unchanged\" or \"unclear\".",
            "- evidence and confounds: at most 3 items each, under 12 words each, describing what you",
            "  actually see. No hedging phrases, no restating these instructions.",
        ].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private struct ResponseSchema: Encodable {
        let type = "object"
        let properties = Properties()
        let required = ["direction", "magnitude", "confidence", "evidence", "confounds"]

        struct Properties: Encodable {
            let direction = EnumField(enum: ["improved", "worse", "unchanged", "unclear"])
            let magnitude = EnumField(enum: ["slight", "noticeable", "major", "none"])
            let confidence = TypeField(type: "number")
            let evidence = ArrayField()
            let confounds = ArrayField()
        }
        struct EnumField: Encodable { let type = "string"; let `enum`: [String] }
        struct TypeField: Encodable { let type: String }
        struct ArrayField: Encodable {
            let type = "array"
            let items = TypeField(type: "string")
        }
    }

    func compare(_ request: CompareRequest) async throws -> Verdict {
        let body: [String: Any] = [
            "contents": [[
                "role": "user",
                "parts": [
                    ["text": systemPrompt(request)],
                    ["text": "Earlier baseline photo:"],
                    ["inlineData": ["mimeType": "image/jpeg", "data": request.baselineJPEG.base64EncodedString()]],
                    ["text": "Newer photo:"],
                    ["inlineData": ["mimeType": "image/jpeg", "data": request.currentJPEG.base64EncodedString()]],
                ],
            ]],
            "generationConfig": [
                "responseMimeType": "application/json",
                "responseSchema": try schemaDictionary(),
                // Deterministic: the same pair of photos should not swing the
                // verdict between check-ins because of sampling.
                "temperature": 0,
            ],
        ]
        let payload = try JSONSerialization.data(withJSONObject: body)

        guard let url = URL(string: "\(Self.endpoint)/\(model):generateContent") else {
            throw JudgeError.malformed("Invalid endpoint URL.")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        urlRequest.httpBody = payload

        var lastResponse: (Data, HTTPURLResponse)?
        let maxAttempts = 3
        for attempt in 1...maxAttempts {
            do {
                let (data, response) = try await session.data(for: urlRequest)
                guard let http = response as? HTTPURLResponse else {
                    throw JudgeError.network(.init(message: "Not an HTTP response"))
                }
                if http.statusCode == 200 {
                    return try parse(data)
                }
                lastResponse = (data, http)
                if !Self.retryableStatuses.contains(http.statusCode) || attempt == maxAttempts {
                    break
                }
                try await Task.sleep(nanoseconds: UInt64(0.4 * pow(2.0, Double(attempt - 1)) * 1_000_000_000))
            } catch is CancellationError {
                throw JudgeError.network(.init(message: "Cancelled"))
            } catch let error as JudgeError {
                throw error
            } catch {
                if attempt == maxAttempts {
                    throw JudgeError.network(.init(message: error.localizedDescription))
                }
                try await Task.sleep(nanoseconds: UInt64(0.4 * pow(2.0, Double(attempt - 1)) * 1_000_000_000))
            }
        }

        guard let (data, http) = lastResponse else {
            throw JudgeError.network(.init(message: "No response"))
        }
        let bodyText = String(data: data, encoding: .utf8) ?? ""
        if http.statusCode == 400, bodyText.lowercased().contains("safety") || bodyText.lowercased().contains("blocked") {
            throw JudgeError.refused("The provider declined to analyse this photo.")
        }
        if Self.retryableStatuses.contains(http.statusCode) {
            throw JudgeError.busy("The judge is busy right now. Your photo was saved — try again.")
        }
        throw JudgeError.malformed("Judge request failed (\(http.statusCode)). \(bodyText.prefix(200))")
    }

    private func schemaDictionary() throws -> [String: Any] {
        let data = try JSONEncoder().encode(ResponseSchema())
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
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
        let text = candidate.content?.parts?.compactMap { $0.text }.joined() ?? ""
        guard !text.isEmpty, let textData = text.data(using: .utf8) else {
            throw JudgeError.malformed("Judge returned an empty response.")
        }

        struct RawVerdict: Decodable {
            let direction: String
            let magnitude: String?
            let confidence: Double
            let evidence: [String]?
            let confounds: [String]?
        }
        let raw: RawVerdict
        do {
            raw = try JSONDecoder().decode(RawVerdict.self, from: textData)
        } catch {
            throw JudgeError.malformed("Judge returned malformed JSON.")
        }
        guard let direction = Direction(rawValue: raw.direction) else {
            throw JudgeError.malformed("Judge returned an unknown direction: \(raw.direction)")
        }
        let magnitude: Magnitude? = {
            if direction == .unchanged || direction == .unclear { return nil }
            return Magnitude(rawValue: raw.magnitude ?? "slight") ?? .slight
        }()
        return Verdict(
            direction: direction,
            magnitude: magnitude,
            confidence: min(1, max(0, raw.confidence)),
            evidence: Array((raw.evidence ?? []).prefix(3)),
            confounds: Array((raw.confounds ?? []).prefix(3))
        )
    }
}
