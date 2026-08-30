import SwiftUI

/// Everything about how comparisons are made: which model answers, the key it
/// answers with, what the cache has saved, and what has been spent.
///
/// Kept as `ComparisonSettingsView` because it is presented from two places
/// that are not this module's to edit — the You tab and the Face check-in
/// sheet. The name and the `showsDismissButton` initialiser are the contract;
/// everything behind them is the judge layer's.
///
/// Built on the shared `Components`/`AxisFont` vocabulary rather than the You
/// tab's private one, so this file does not depend on internals of a view it
/// no longer lives in.
struct ComparisonSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var showsDismissButton = false

    @State private var selectedProvider: JudgeProvider = JudgeSettings.selectedProvider
    @State private var selectedModel: JudgeModel = JudgeSettings.selectedModel
    @State private var keyDraft = ""
    @State private var storedKeys: [JudgeProvider: String] = [:]
    @State private var note: Note?
    @State private var testing = false
    @State private var usage: JudgeBudgetLedger.Snapshot?
    @State private var cachedCount = 0
    @State private var health: JudgeDiagnostics.Summary?
    @State private var recentActivity: [JudgeDiagnosticEntry] = []
    @State private var bundleURL: URL?
    @State private var projection: JudgeCost.Projection?
    @State private var calibration: UsageCalibration?

    #if AXIS_MOCK_AUTH
    @State private var useScripted = JudgeSettings.useScriptedJudge
    @State private var scriptedBehaviour = JudgeSettings.scriptedBehaviour
    #endif

    private struct Note: Identifiable, Equatable {
        enum Tone { case neutral, good, bad }
        let id = UUID()
        let text: String
        let tone: Tone
    }

    private var accountID: String { model.currentUser?.id ?? "" }
    private var storedKey: String { storedKeys[selectedProvider] ?? "" }

    var body: some View {
        Screen {
            header
            providerPicker
            modelPicker
            keyCard
            usageCard
            healthCard
            cacheCard
            #if AXIS_MOCK_AUTH
            scriptedCard
            #endif
            ratesLink
            calibrationLink
            transparencyLink
            panelLink
            evaluationLink
            promptLabLink
            historyLink
            timelineLink
            agreementLink
            supportBundleCard
            footnote
        }
        .navigationTitle("Model comparisons")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDismissButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task { await reload() }
        // `.task` does not run again when a pushed screen is popped, so a rate
        // entered on "Your rates" — or a panel changed on "Panel" — would leave
        // the figures above describing the previous configuration. Recomputing
        // on appearance is cheap: the projection is arithmetic over constants,
        // with no I/O and no network.
        .onAppear { projection = Self.projectCost() }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Model comparisons")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                To compare two photos, Axis sends just those two images to the model \
                you choose. Your key is held in this device's keychain, for this \
                account only, and never leaves the device.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var providerPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Provider")
            Segmented(
                options: JudgeProvider.allCases,
                label: \.shortName,
                selection: Binding(
                    get: { selectedProvider },
                    set: { newValue in
                        selectedProvider = newValue
                        // Switching provider selects that provider's default
                        // model rather than leaving a model that belongs to
                        // another one.
                        selectedModel = newValue.defaultModel
                        JudgeSettings.selectedModel = selectedModel
                        keyDraft = ""
                        note = nil
                    }
                ),
                accessibilityLabel: "Comparison provider"
            )
        }
    }

    private var modelPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Model")
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(selectedProvider.models.enumerated()), id: \.element.id) { index, candidate in
                        if index > 0 {
                            Rectangle()
                                .fill(Tokens.hairline)
                                .frame(height: 1)
                                .accessibilityHidden(true)
                        }
                        Button {
                            selectedModel = candidate
                            JudgeSettings.selectedModel = candidate
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(candidate.displayName)
                                        .font(AxisFont.text(15, .semibold))
                                        .foregroundStyle(Tokens.ink)
                                    Text(candidate.note)
                                        .font(AxisFont.text(13, .regular))
                                        .foregroundStyle(Tokens.textMuted2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                if candidate.id == selectedModel.id {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Tokens.ink)
                                        .accessibilityHidden(true)
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(
                            candidate.id == selectedModel.id ? [.isButton, .isSelected] : .isButton
                        )
                    }
                }
            }
        }
    }

    private var keyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("\(selectedProvider.displayName) key")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    if storedKey.isEmpty {
                        FieldCard(label: "API key") {
                            SecureField("Paste your key", text: $keyDraft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                        PrimaryButton(title: "Save key") {
                            Task { await saveKey() }
                        }
                        .disabled(keyDraft.isEmpty)
                    } else {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Saved in the keychain")
                                    .font(AxisFont.text(15, .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text(maskKey(storedKey))
                                    .font(AxisFont.text(13, .regular))
                                    .foregroundStyle(Tokens.textMuted2)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Tokens.ink)
                                .accessibilityHidden(true)
                        }
                        .accessibilityElement(children: .combine)

                        HStack(spacing: 16) {
                            // A key that saves but does not work is the most
                            // confusing state available, and without this the
                            // only way to find out is to take a photograph.
                            TextButton(title: testing ? "Testing…" : "Test key") {
                                Task { await testKey() }
                            }
                            .disabled(testing)
                            TextButton(title: "Remove", role: .destructive) {
                                Task { await removeKey() }
                            }
                        }
                    }

                    if let note {
                        Text(note.text)
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(note.tone == .bad ? Tokens.ink : Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text("Get a key at \(selectedProvider.keyOrigin).")
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
        }
    }

    private var usageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Usage")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    if let usage {
                        settingRow(
                            "Today",
                            value: usage.dailyLimit == .max
                                ? "\(usage.usedToday)"
                                : "\(usage.usedToday) of \(usage.dailyLimit)"
                        )
                        settingRow("Comparisons made", value: "\(usage.lifetimeCalls)")
                        settingRow(
                            "Answered from cache",
                            value: usage.lifetimeCacheHits == 0
                                ? "None yet"
                                : "\(usage.lifetimeCacheHits) (\(Int(usage.cacheHitRate * 100))%)"
                        )
                        if let until = usage.coolingDownUntil {
                            Text(
                                "Waiting until \(until.formatted(date: .omitted, time: .standard)) "
                                    + "because the provider asked Axis to slow down."
                            )
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text("Loading…")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                    }

                    if let projection {
                        Rectangle()
                            .fill(Tokens.ink.opacity(0.06))
                            .frame(height: 1)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(projection.summary)
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(projection.method)
                                .font(AxisFont.text(12, .regular))
                                .foregroundStyle(Tokens.textFaint)
                            // How the estimate above has actually been doing.
                            // An estimate nobody checks is a claim; the
                            // providers report the real number in every
                            // response, so it can be a scored prediction
                            // instead.
                            if let calibration, calibration.observations > 0 {
                                Text(calibration.summary)
                                    .font(AxisFont.text(12, .regular))
                                    .foregroundStyle(Tokens.textFaint)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            Text(
                """
                The daily limit exists to catch a runaway loop, not to ration normal use. \
                Check-ins are still saved when it is reached.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Answers "is this working" without asking someone to reproduce a failure
    /// while describing it.
    private var healthCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Recent activity")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    if let health, health.total > 0 {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Circle()
                                .fill(health.isHealthy ? Tokens.ink : Tokens.warn)
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            Text(health.headline)
                                .font(AxisFont.text(15, .semibold))
                                .foregroundStyle(Tokens.ink)
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)

                        if let duration = health.durationLabel {
                            settingRow("Typical response", value: duration)
                        }

                        // The remedy matters more than the label: a failure
                        // someone cannot act on is an error message with extra
                        // steps.
                        if let failure = health.mostCommonFailure, let remedy = failure.remedy {
                            Text(remedy)
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        ForEach(recentActivity.prefix(5)) { entry in
                            HStack(alignment: .firstTextBaseline) {
                                Text(entry.outcome.label)
                                    .font(AxisFont.text(13, .semibold))
                                    .foregroundStyle(
                                        entry.outcome.isFailure ? Tokens.ink : Tokens.textMuted2
                                    )
                                Spacer(minLength: 8)
                                Text(entry.at.formatted(date: .omitted, time: .shortened))
                                    .font(AxisFont.text(12, .regular))
                                    .foregroundStyle(Tokens.textFaint)
                            }
                            .accessibilityElement(children: .combine)
                        }

                        TextButton(title: "Clear activity", role: .destructive) {
                            Task { await clearDiagnostics() }
                        }
                    } else {
                        Text("Nothing to show yet. This fills in as comparisons are made.")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text("Kept on this device only, and never includes your photos.")
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
        }
    }

    private var cacheCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Cache")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    settingRow(
                        "Stored verdicts",
                        value: cachedCount == 0 ? "None" : "\(cachedCount)"
                    )
                    Text(
                        """
                        The same two photos judged twice give the same answer, so Axis \
                        keeps it rather than paying for it again. Changing model clears \
                        nothing — it simply stops matching.
                        """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)

                    if cachedCount > 0 {
                        TextButton(title: "Clear cache", role: .destructive) {
                            Task { await clearCache() }
                        }
                    }
                }
            }
        }
    }

    #if AXIS_MOCK_AUTH
    private var scriptedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Development")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $useScripted) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Offline judge")
                                .font(AxisFont.text(15, .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("Answer from the photos themselves, with no key and no network.")
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .onChange(of: useScripted) { _, newValue in
                        JudgeSettings.useScriptedJudge = newValue
                    }

                    if useScripted {
                        Segmented(
                            options: ScriptedJudge.Behaviour.allCases,
                            label: \.shortName,
                            selection: Binding(
                                get: { scriptedBehaviour },
                                set: {
                                    scriptedBehaviour = $0
                                    JudgeSettings.scriptedBehaviour = $0
                                }
                            ),
                            accessibilityLabel: "Offline judge behaviour"
                        )
                        Text(scriptedBehaviour.displayName)
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.textFaint)
                    }
                }
            }
            Text("Debug builds only. Never present in a release build.")
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
        }
    }
    #endif

    /// Placed here rather than buried in a privacy screen: this is the page
    /// where someone decides whether to hand over a key, so it is the page
    /// where "what does this actually send" is a live question.
    private var transparencyLink: some View {
        NavigationLink {
            WhatGetsSentView()
        } label: {
            Card {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("What gets sent")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text("Built from the request Axis would actually make.")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// Reachable next to the model picker because that is where the question
    /// "which one should I use" is actually being asked.
    private var evaluationLink: some View {
        NavigationLink {
            JudgeEvaluationView()
        } label: {
            Card {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Compare models")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text("Ask every model you have a key for the same question.")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// Next to the model picker, because "which one should I use" and "why not
    /// several" are the same question asked twice.
    private var panelLink: some View {
        navigationCard(
            title: "Panel",
            detail: panelDetail,
            destination: { JudgePanelView() }
        )
    }

    private var panelDetail: String {
        let members = JudgeSettings.panelMembers
        guard members.count >= EnsembleJudge.minimumForConsensus else {
            return "Ask several models and treat disagreement as information."
        }
        return "\(members.count) models, \(members.count) requests per check-in."
    }

    /// Directly under the usage card, because that is where the token count
    /// appears and where "what does that cost me" is being asked.
    private var ratesLink: some View {
        navigationCard(
            title: "Your rates",
            detail: JudgeCost.Rates.configured.isEmpty
                ? "Turn the token count into money, using your own numbers."
                : "\(JudgeCost.Rates.configured.count) entered.",
            destination: { JudgeRateView() }
        )
    }

    /// Next to the rates, because both are about the same figure — one supplies
    /// the price, the other says how much to trust the count it multiplies.
    private var calibrationLink: some View {
        navigationCard(
            title: "Estimate accuracy",
            detail: "How the token estimate compares to what providers reported.",
            destination: { JudgeCalibrationView() }
        )
    }

    /// Beside the agreement screen, because both are about the record of
    /// verdicts rather than about how one is produced.
    private var timelineLink: some View {
        navigationCard(
            title: "Over time",
            detail: "Every verdict for each thing you track, in order.",
            destination: { JudgeTimelineView() }
        )
    }

    private var promptLabLink: some View {
        navigationCard(
            title: "Prompt lab",
            detail: "Ask one model the same pair five ways.",
            destination: { JudgePromptLabView() }
        )
    }

    private var historyLink: some View {
        navigationCard(
            title: "Comparison history",
            detail: "Everything Compare models has found, kept.",
            destination: { JudgeRunHistoryView() }
        )
    }

    /// The four navigation cards were identical apart from their strings.
    private func navigationCard<Destination: View>(
        title: String,
        detail: String,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            Card {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text(detail)
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    private var agreementLink: some View {
        NavigationLink {
            JudgeAgreementView()
        } label: {
            Card {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Agreement")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text("How often the model matched what you saw.")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// There is no server, no crash reporter and no telemetry -- deliberately.
    /// The cost is that a "comparisons stopped working" report has nothing
    /// behind it. This is the version that respects the constraint: the person
    /// generates it, reads it, and decides whether to send it.
    private var supportBundleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Diagnostics")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(
                        """
                        If comparisons stop working, this collects the settings and \
                        recent outcomes into a text file you can read before sharing. \
                        It contains no photos and no keys.
                        """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)

                    DarkButton(title: "Create support file") {
                        Task { await makeBundle() }
                    }
                }
            }
        }
        .sheet(
            isPresented: Binding(
                get: { bundleURL != nil },
                set: { if !$0 { bundleURL = nil } }
            )
        ) {
            if let bundleURL {
                JudgeShareSheet(items: [bundleURL])
            }
        }
    }

    private var footnote: some View {
        Text(
            """
            Face check-ins are still saved when no key is configured — Axis simply \
            cannot compare them, and says so on the check-in.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func settingRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(AxisFont.text(14, .regular))
                .foregroundStyle(Tokens.textMuted2)
            Spacer(minLength: 8)
            Text(value)
                .font(AxisFont.text(14, .semibold))
                .foregroundStyle(Tokens.ink)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Actions

    @MainActor
    private func reload() async {
        var found: [JudgeProvider: String] = [:]
        for provider in JudgeProvider.allCases {
            if let key = JudgeCredentials.key(for: provider, accountID: accountID) {
                found[provider] = key
            }
        }
        storedKeys = found
        selectedModel = JudgeSettings.selectedModel
        selectedProvider = selectedModel.provider
        await refreshCounters()
    }

    @MainActor
    private func refreshCounters() async {
        usage = await JudgeLedgers.shared(for: accountID).snapshot()
        cachedCount = await JudgeCache.shared(for: accountID).count()
        let log = await JudgeDiagnostics.shared(for: accountID)
        health = await log.summary()
        recentActivity = await log.recent(limit: 5)
        projection = Self.projectCost()
        calibration = await JudgeUsageMonitor.shared.calibration(
            provider: JudgeSettings.usesPanel ? nil : JudgeSettings.selectedProvider)
    }

    /// What one comparison is expected to cost, in tokens.
    ///
    /// Built from a **representative prepared pair** rather than from a real
    /// capture, because this screen runs before any check-in exists. The
    /// dimensions come from the shipping image policy, so the figure moves if
    /// the policy does — which is the only way a projection stays true rather
    /// than becoming a number someone typed once.
    private static func projectCost() -> JudgeCost.Projection? {
        let providers = JudgeSettings.providersInUse
        let policy = JudgeImagePipeline.Policy.satisfying(providers)

        // Portrait at the policy ceiling: the shape a face check-in produces.
        let long = policy.maxDimension
        let short = Int(Double(long) * 0.75)
        let image = JudgeImagePipeline.Prepared(
            data: Data(),
            pixelWidth: short,
            pixelHeight: long,
            originalByteCount: 0,
            originalPixelWidth: short,
            originalPixelHeight: long,
            quality: policy.jpegQuality
        )
        let pair = JudgeImagePipeline.PreparedPair(
            baseline: image, current: image, policy: policy)
        let request = CompareRequest(
            baselineJPEG: Data(),
            currentJPEG: Data(),
            target: "the thing you are tracking",
            goal: .decrease,
            daysApart: 14
        )

        guard JudgeSettings.usesPanel else {
            guard let provider = providers.first else { return nil }
            return JudgeCost.project(
                JudgeCost.estimate(pair: pair, request: request, provider: provider),
                provider: provider
            )
        }
        return JudgeCost.project(
            panel: JudgeSettings.panelMembers, pair: pair, request: request)
    }

    @MainActor
    private func saveKey() async {
        guard looksLikeApiKey(keyDraft) else {
            note = Note(
                text: "That does not look like a key. Paste the whole thing, with no spaces.",
                tone: .bad
            )
            return
        }
        guard JudgeCredentials.save(keyDraft, for: selectedProvider, accountID: accountID) else {
            note = Note(text: "The key could not be saved to the keychain.", tone: .bad)
            return
        }
        storedKeys[selectedProvider] = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        keyDraft = ""
        note = Note(text: "Saved. Test it to confirm the provider accepts it.", tone: .good)
    }

    @MainActor
    private func removeKey() async {
        guard JudgeCredentials.remove(provider: selectedProvider, accountID: accountID) else {
            note = Note(text: "The key could not be removed.", tone: .bad)
            return
        }
        storedKeys[selectedProvider] = nil
        note = Note(
            text: "Removed. New check-ins are saved but not compared.",
            tone: .neutral
        )
    }

    /// Sends the smallest real request the provider will accept and reports
    /// what came back. Two 1×1 JPEGs cost effectively nothing and answer the
    /// only question that matters: does this key work.
    @MainActor
    private func testKey() async {
        testing = true
        defer { testing = false }
        note = nil

        switch JudgeFactory.make(accountID: accountID) {
        case .failure(let reason):
            note = Note(text: reason.message, tone: .bad)
        case .success(let judge):
            do {
                _ = try await judge.compare(
                    CompareRequest(
                        baselineJPEG: JudgeProbe.tinyJPEG,
                        currentJPEG: JudgeProbe.tinyJPEG,
                        target: "a test pattern",
                        goal: .unspecified,
                        daysApart: nil
                    )
                )
                note = Note(text: "The provider accepted the key and answered.", tone: .good)
            } catch let error as JudgeError {
                // A refusal still proves the key works — the provider
                // authenticated the request before declining the images.
                if case .refused = error {
                    note = Note(
                        text: "The key works. The provider declined the test images, which is expected.",
                        tone: .good
                    )
                } else {
                    note = Note(text: error.localizedDescription, tone: .bad)
                }
            } catch {
                note = Note(text: error.localizedDescription, tone: .bad)
            }
            await refreshCounters()
        }
    }

    @MainActor
    private func makeBundle() async {
        let log = await JudgeDiagnostics.shared(for: accountID)
        let bundle = JudgeSupportBundle.build(
            selectedModel: JudgeSettings.selectedModel,
            configuredProviders: JudgeCredentials.configuredProviders(accountID: accountID),
            usage: await JudgeLedgers.shared(for: accountID).snapshot(),
            diagnostics: await log.recent(),
            health: await log.summary(),
            agreement: await JudgeLabelStore.shared(for: accountID).report(),
            cachedVerdicts: await JudgeCache.shared(for: accountID).count(),
            appVersion: Bundle.main.shortVersion,
            systemVersion: UIDevice.current.systemVersion,
            deviceModel: UIDevice.current.model
        )

        // Written to a temporary file rather than shared as a String, so the
        // share sheet offers "Save to Files" and Mail attachment rather than
        // pasting a wall of text into a message body.
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(bundle.suggestedFilename)
        do {
            try bundle.text.write(to: url, atomically: true, encoding: .utf8)
            bundleURL = url
        } catch {
            note = Note(text: "The support file could not be written.", tone: .bad)
        }
    }

    @MainActor
    private func clearDiagnostics() async {
        await JudgeDiagnostics.shared(for: accountID).clear()
        await refreshCounters()
    }

    @MainActor
    private func clearCache() async {
        await JudgeCache.shared(for: accountID).clear()
        await refreshCounters()
        note = Note(text: "Cache cleared.", tone: .neutral)
    }
}

// MARK: - Supporting

private extension JudgeProvider {
    /// Short enough for a segmented control at an accessibility text size.
    var shortName: String {
        switch self {
        case .gemini: "Gemini"
        case .openAI: "OpenAI"
        case .anthropic: "Claude"
        }
    }
}

#if AXIS_MOCK_AUTH
private extension ScriptedJudge.Behaviour {
    var shortName: String {
        switch self {
        case .derived: "Real"
        case .refused: "Refused"
        case .busy: "Busy"
        case .malformed: "Bad JSON"
        case .offline: "Offline"
        }
    }
}
#endif

/// The smallest valid JPEG, for a key round trip that costs nothing.
enum JudgeProbe {
    /// A 1×1 pixel baseline JPEG. Small enough that a test call is free in
    /// every practical sense, and valid enough that a provider will accept it
    /// rather than rejecting the request for a malformed image.
    static let tinyJPEG: Data = {
        let base64 = """
            /9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0a\
            HBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAA\
            AAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AKp//2Q==
            """
        return Data(base64Encoded: base64.replacingOccurrences(of: "\n", with: "")) ?? Data()
    }()
}
