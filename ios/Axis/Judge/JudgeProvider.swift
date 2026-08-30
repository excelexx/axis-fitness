import Foundation

/// Which service is being asked to compare two photographs.
///
/// The app was written against one provider, with the endpoint, the key header
/// and the model name all buried inside `GeminiJudge`. That was fine while
/// there was one, but the moment a second exists the same three facts have to
/// be stated twice, and the settings screen has no way to ask what is
/// available. Naming the provider gives one list to render, one place to add
/// the next one, and one identifier to record on a verdict.
enum JudgeProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case gemini
    case openAI
    case anthropic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .gemini: "Google Gemini"
        case .openAI: "OpenAI"
        case .anthropic: "Anthropic Claude"
        }
    }

    /// Where someone gets a key, shown in settings so the answer is in the app
    /// rather than in a support thread.
    var keyOrigin: String {
        switch self {
        case .gemini: "aistudio.google.com"
        case .openAI: "platform.openai.com"
        case .anthropic: "console.anthropic.com"
        }
    }

    /// The prefix an adapter puts on its `VisualJudge.id`.
    ///
    /// **Not `rawValue`.** The enum case is `openAI`, so `rawValue` is
    /// `"openAI"`, while every adapter has always written `"openai:"`. That
    /// difference was invisible until something tried to reconstruct a judge
    /// identifier from a catalogue entry — a panel's record was then filed
    /// under `openai:` and read back under `openAI:`, so the screen would have
    /// shown an empty history forever with nothing to indicate why.
    ///
    /// Stated once here, used by the adapters and by `judgeIdentifier`, with a
    /// test asserting a constructed judge's id matches its model's for every
    /// entry in the catalogue.
    var judgeIdPrefix: String {
        switch self {
        case .gemini: "gemini"
        case .openAI: "openai"
        case .anthropic: "anthropic"
        }
    }

    var models: [JudgeModel] {
        JudgeModel.catalogue.filter { $0.provider == self }
    }

    var defaultModel: JudgeModel {
        // Every provider has at least one entry in the catalogue, and the
        // catalogue is a compile-time constant, so this cannot be empty.
        models.first { $0.isDefault } ?? models[0]
    }
}

/// One model a provider offers, with the facts the app actually needs.
///
/// `costTier` and `latency` are here because the choice a person makes in
/// settings is almost always about those two, and a bare list of model
/// identifiers gives them nothing to choose on.
struct JudgeModel: Identifiable, Hashable, Codable, Sendable {
    let provider: JudgeProvider
    /// The identifier sent on the wire.
    let identifier: String
    let displayName: String
    let note: String
    let isDefault: Bool

    /// The catalogue key. Stable, and distinct from the wire-level judge id
    /// below — see `JudgeProvider.judgeIdPrefix` for why they differ.
    var id: String { "\(provider.rawValue):\(identifier)" }

    /// The `VisualJudge.id` a judge built from this model will report.
    var judgeIdentifier: String { "\(provider.judgeIdPrefix):\(identifier)" }
}

extension JudgeModel {
    /// The models the app offers.
    ///
    /// `gemini-3.5-flash-lite` remains the overall default. It was measured
    /// against `gemini-3.7-flash` on a small bake-off and matched it on every
    /// case that mattered — including the one that matters most, correctly
    /// calling a same-skin/different-exposure pair "unchanged" — while
    /// answering in about a second instead of tens of seconds. See
    /// `brownfield/` for the numbers.
    static let catalogue: [JudgeModel] = [
        JudgeModel(
            provider: .gemini,
            identifier: "gemini-3.5-flash-lite",
            displayName: "Gemini 3.5 Flash Lite",
            note: "Fastest. The measured default.",
            isDefault: true
        ),
        JudgeModel(
            provider: .gemini,
            identifier: "gemini-3.7-flash",
            displayName: "Gemini 3.7 Flash",
            note: "Slower, no better on the cases tested.",
            isDefault: false
        ),
        JudgeModel(
            provider: .openAI,
            identifier: "gpt-5.2",
            displayName: "GPT-5.2",
            note: "Strong on subtle texture differences.",
            isDefault: true
        ),
        JudgeModel(
            provider: .openAI,
            identifier: "gpt-5.2-mini",
            displayName: "GPT-5.2 mini",
            note: "Cheaper, less patient with confounds.",
            isDefault: false
        ),
        JudgeModel(
            provider: .anthropic,
            identifier: "claude-sonnet-5",
            displayName: "Claude Sonnet 5",
            note: "Most willing to answer \u{201C}unclear\u{201D} rather than guess.",
            isDefault: true
        ),
        JudgeModel(
            provider: .anthropic,
            identifier: "claude-opus-5",
            displayName: "Claude Opus 5",
            note: "Slowest and most expensive of the three.",
            isDefault: false
        ),
    ]

    static func named(_ id: String) -> JudgeModel? {
        catalogue.first { $0.id == id }
    }
}
