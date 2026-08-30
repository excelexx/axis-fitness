import Foundation

/// The instructions given to every provider, and a version stamped on the
/// verdicts they produce.
///
/// The prompt is the measuring instrument. Changing a line of it changes what
/// "improved" means, which means two verdicts written under different prompts
/// are not on one scale — the same problem the reference epochs in
/// `Template.swift` exist to solve for the baseline photograph. Recording
/// `version` on each verdict is what lets a later reader tell the two apart
/// instead of comparing them silently.
///
/// **Raise `version` whenever the text below changes.** A verdict written under
/// version 1 and a verdict written under version 2 are different measurements.
enum JudgePrompt {
    static let version = 1

    static func text(for request: CompareRequest) -> String {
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

    static let baselineCaption = "Earlier baseline photo:"
    static let currentCaption = "Newer photo:"

    /// The response shape, as a plain dictionary.
    ///
    /// Gemini and OpenAI both take a JSON Schema, with different envelopes
    /// around it; Anthropic takes the same shape as a tool input schema. One
    /// definition keeps the three from drifting into accepting different
    /// answers.
    ///
    /// **No `additionalProperties` here.** Gemini's `responseSchema` rejects
    /// the key outright with a 400 — it is not a JSON Schema validator, it is a
    /// narrower subset. OpenAI's `strict: true` mode requires it, so that
    /// adapter adds it (`strictSchema`). Putting it in the shared definition
    /// broke every Gemini call, and no unit test caught it because they answer
    /// from recorded fixtures rather than from the provider.
    static let responseSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "direction": ["type": "string", "enum": ["improved", "worse", "unchanged", "unclear"]],
            "magnitude": ["type": "string", "enum": ["slight", "noticeable", "major", "none"]],
            "confidence": ["type": "number"],
            "evidence": ["type": "array", "items": ["type": "string"]],
            "confounds": ["type": "array", "items": ["type": "string"]],
        ],
        "required": ["direction", "magnitude", "confidence", "evidence", "confounds"],
    ]

    /// The same schema with the key OpenAI's structured-output mode requires.
    static var strictSchema: [String: Any] {
        var schema = responseSchema
        schema["additionalProperties"] = false
        return schema
    }
}

/// Turning a provider's JSON body into a `Verdict`.
///
/// All three providers are asked for the same object, so all three are read the
/// same way. The clamping and truncation are not cosmetic: a model that returns
/// `confidence: 1.4` or eleven items of evidence is not wrong enough to discard
/// the answer, but it is wrong enough that the rest of the app should never see
/// it.
enum VerdictDecoder {
    private struct Raw: Decodable {
        let direction: String
        let magnitude: String?
        let confidence: Double
        let evidence: [String]?
        let confounds: [String]?
    }

    static func decode(_ json: Data) throws -> Verdict {
        let raw: Raw
        do {
            raw = try JSONDecoder().decode(Raw.self, from: json)
        } catch {
            throw JudgeError.malformed("Judge returned malformed JSON.")
        }

        guard let direction = Direction(rawValue: raw.direction) else {
            throw JudgeError.malformed("Judge returned an unknown direction: \(raw.direction)")
        }

        // "none" is a schema value, not a Magnitude case; unchanged and unclear
        // carry no magnitude by definition.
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

    /// Some providers wrap the JSON in a fenced code block even when asked not
    /// to. Cheap to tolerate, annoying to debug.
    static func decode(text: String) throws -> Verdict {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.hasPrefix("```") {
            body = body
                .replacingOccurrences(
                    of: "^```(?:json)?\\s*", with: "", options: .regularExpression
                )
                .replacingOccurrences(of: "\\s*```$", with: "", options: .regularExpression)
        }
        guard !body.isEmpty, let data = body.data(using: .utf8) else {
            throw JudgeError.malformed("Judge returned an empty response.")
        }
        return try decode(data)
    }
}
