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
    /// Where preferences are read from and written to.
    ///
    /// Injectable for one specific reason. These are `static` accessors over
    /// `UserDefaults.standard`, and the **test host shares that suite with the
    /// installed app** — so a panel configured by hand in the simulator becomes
    /// the state a later `xcodebuild test` starts from. That is not
    /// hypothetical: seven tests failed exactly once here, immediately after a
    /// two-model panel was selected by hand on the device, and passed on every
    /// run before and after. A flake that reproduces only after someone touches
    /// the app is worse than a consistent failure, because the first thing
    /// anyone does with it is run it again.
    ///
    /// Tests point this at a private suite in `setUp` and restore it after.
    /// Nothing in the app ever sets it.
    nonisolated(unsafe) static var store: UserDefaults = .standard

    private static let modelKey = "axis.judge.selectedModel"
    private static let scriptedKey = "axis.judge.useScripted"
    private static let scriptedBehaviourKey = "axis.judge.scriptedBehaviour"
    private static let panelKey = "axis.judge.panelMembers"

    static var selectedModel: JudgeModel {
        get {
            guard
                let id = store.string(forKey: modelKey),
                let model = JudgeModel.named(id)
            else { return JudgeProvider.gemini.defaultModel }
            return model
        }
        set { store.set(newValue.id, forKey: modelKey) }
    }

    static var selectedProvider: JudgeProvider { selectedModel.provider }

    // MARK: - The panel

    /// Which models are asked when more than one is.
    ///
    /// Stored as model identifiers rather than providers so a panel can hold
    /// two models from one provider — which is a legitimate thing to want and a
    /// cheaper one, since it needs a single key. Unknown identifiers are
    /// dropped on read: the catalogue is a compile-time constant, so a stored
    /// choice can outlive the model it names across an app update, and a crash
    /// on launch would be an absurd price for a stale preference.
    static var panelMembers: [JudgeModel] {
        get {
            let stored = store.stringArray(forKey: panelKey) ?? []
            return stored.compactMap(JudgeModel.named)
        }
        set {
            store.set(newValue.map(\.id), forKey: panelKey)
        }
    }

    /// Whether a comparison should ask the panel rather than the single model.
    ///
    /// Not a separate flag. A panel of fewer than two is not a panel, and a
    /// boolean that can disagree with the membership list is a boolean that
    /// eventually does — the app would show "panel on" above a list with one
    /// model in it and nobody would know which was true.
    static var usesPanel: Bool { panelMembers.count >= EnsembleJudge.minimumForConsensus }

    /// Every provider a comparison will actually reach.
    ///
    /// One element when a single model is selected, and the panel's distinct
    /// providers when it is not. `JudgeImagePipeline` needs the whole set, not
    /// just the headline choice: a panel sends one prepared pair to several
    /// providers, so it has to be prepared for the tightest of them.
    static var providersInUse: [JudgeProvider] {
        guard usesPanel else { return [selectedProvider] }
        var seen = Set<JudgeProvider>()
        return panelMembers.map(\.provider).filter { seen.insert($0).inserted }
    }

    #if AXIS_MOCK_AUTH
    static var useScriptedJudge: Bool {
        get { store.bool(forKey: scriptedKey) }
        set { store.set(newValue, forKey: scriptedKey) }
    }

    static var scriptedBehaviour: ScriptedJudge.Behaviour {
        get {
            guard
                let raw = store.string(forKey: scriptedBehaviourKey),
                let behaviour = ScriptedJudge.Behaviour(rawValue: raw)
            else { return .derived }
            return behaviour
        }
        set { store.set(newValue.rawValue, forKey: scriptedBehaviourKey) }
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

        if JudgeSettings.usesPanel {
            return makePanel(accountID: accountID)
        }

        let model = JudgeSettings.selectedModel
        return single(model, accountID: accountID).map { $0 }
    }

    /// One judge for one model, or the reason there is none.
    static func single(
        _ model: JudgeModel,
        accountID: String
    ) -> Result<VisualJudge, Unavailable> {
        guard let key = JudgeCredentials.key(for: model.provider, accountID: accountID) else {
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

    /// The panel, built from whichever members have a key.
    ///
    /// A member without a key is skipped rather than fatal. Someone who
    /// configured three providers and later removed one key should get a
    /// two-model panel, not an error — and `EnsembleJudge` already reports
    /// which members answered, so the reduction is visible rather than silent.
    ///
    /// Falls back to the single selected model when fewer than two members
    /// survive, because a "panel" of one is the single-model path wearing a
    /// different name and would report itself as a consensus.
    static func makePanel(accountID: String) -> Result<VisualJudge, Unavailable> {
        var members: [VisualJudge] = []
        var firstFailure: Unavailable?

        for model in JudgeSettings.panelMembers {
            switch single(model, accountID: accountID) {
            case .success(let judge): members.append(judge)
            case .failure(let reason): firstFailure = firstFailure ?? reason
            }
        }

        guard members.count >= EnsembleJudge.minimumForConsensus else {
            let fallback = single(JudgeSettings.selectedModel, accountID: accountID)
            if case .failure = fallback, let firstFailure {
                return .failure(firstFailure)
            }
            return fallback
        }

        return .success(EnsembleJudge(members: members))
    }
}
