import Foundation

/// Which provider and model the person chose, and whether the offline judge is
/// standing in.
///
/// Stored in `UserDefaults` rather than the account record because it is a
/// preference, not data: losing it costs a re-pick, and keeping it out of
/// `AccountStoreData` means the judge layer does not touch the Codable shape
/// that Face history, Body fixtures and backup interchange all decode.
/// The keys themselves are in the Keychain; only the choice is here.
enum JudgeSettings {
    private static let modelKey = "axis.judge.selectedModel"
    private static let scriptedKey = "axis.judge.useScripted"
    private static let scriptedBehaviourKey = "axis.judge.scriptedBehaviour"

    static var selectedModel: JudgeModel {
        get {
            guard
                let id = UserDefaults.standard.string(forKey: modelKey),
                let model = JudgeModel.named(id)
            else { return JudgeProvider.gemini.defaultModel }
            return model
        }
        set { UserDefaults.standard.set(newValue.id, forKey: modelKey) }
    }

    static var selectedProvider: JudgeProvider { selectedModel.provider }

    #if AXIS_MOCK_AUTH
    static var useScriptedJudge: Bool {
        get { UserDefaults.standard.bool(forKey: scriptedKey) }
        set { UserDefaults.standard.set(newValue, forKey: scriptedKey) }
    }

    static var scriptedBehaviour: ScriptedJudge.Behaviour {
        get {
            guard
                let raw = UserDefaults.standard.string(forKey: scriptedBehaviourKey),
                let behaviour = ScriptedJudge.Behaviour(rawValue: raw)
            else { return .derived }
            return behaviour
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: scriptedBehaviourKey) }
    }
    #endif
}

/// Builds the judge the app should use right now.
///
/// One place that knows how a provider choice plus a stored key becomes a
/// `VisualJudge`. Everything else asks for a judge and gets one, or gets `nil`
/// with a reason worth showing.
enum JudgeFactory {
    enum Unavailable: Error, Equatable {
        case noKey(JudgeProvider)

        var message: String {
            switch self {
            case .noKey(let provider):
                "No \(provider.displayName) key set yet, so this photo was saved without a verdict. Add one under You."
            }
        }
    }

    static func make(accountID: String) -> Result<VisualJudge, Unavailable> {
        #if AXIS_MOCK_AUTH
        if JudgeSettings.useScriptedJudge {
            var judge = ScriptedJudge()
            judge.behaviour = JudgeSettings.scriptedBehaviour
            return .success(judge)
        }
        #endif

        let model = JudgeSettings.selectedModel
        guard
            let key = JudgeCredentials.key(for: model.provider, accountID: accountID)
        else {
            return .failure(.noKey(model.provider))
        }

        switch model.provider {
        case .gemini:
            return .success(GeminiJudge(apiKey: key, model: model.identifier))
        case .openAI:
            return .success(OpenAIJudge(apiKey: key, model: model.identifier))
        case .anthropic:
            return .success(ClaudeJudge(apiKey: key, model: model.identifier))
        }
    }
}
