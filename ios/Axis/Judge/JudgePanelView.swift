import SwiftUI

/// Choosing who sits on the panel.
///
/// The screen has one job that is harder than it looks: making the cost
/// obvious without making the feature feel like a trap. Asking three models
/// costs three requests, and someone who turns this on because "more models
/// sounds better" and discovers the arithmetic on a bill has been badly served
/// by the interface, not by the feature.
///
/// So the cost is stated in the same breath as the benefit, in requests rather
/// than in adjectives, and it updates as members are added.
struct JudgePanelView: View {
    @EnvironmentObject private var model: AppModel

    @State private var members: [JudgeModel] = JudgeSettings.panelMembers
    @State private var availableKeys: Set<JudgeProvider> = []
    @State private var report: PanelReport?

    private var accountID: String { model.currentUser?.id ?? "" }

    private var isActive: Bool { members.count >= EnsembleJudge.minimumForConsensus }

    /// Distinct providers on the panel. Two models from one provider need one
    /// key, which is the cheap way to run a panel and worth surfacing.
    private var providers: Set<JudgeProvider> { Set(members.map(\.provider)) }

    var body: some View {
        Screen {
            header
            statusCard
            if let report, report.total > 0 { evidenceCard(report) }
            membersSection
            if !missingKeys.isEmpty { missingKeysNotice }
            explanation
        }
        .navigationTitle("Panel")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            availableKeys = JudgeCredentials.providersWithKeys(accountID: accountID)
            await loadReport()
        }
        .onChange(of: members) { _, updated in
            JudgeSettings.panelMembers = updated
            // The rate is scoped to the panel, so changing the membership
            // changes which record is being read. Reloading keeps the figures
            // and the checkboxes describing the same thing.
            Task { await loadReport() }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ask more than one model")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                When models disagree about a pair of photos, that disagreement is \
                worth more than any single answer. A panel reports what they \
                agreed on and refuses to sound certain when they did not.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Status

    /// What is in force right now, and what it costs.
    ///
    /// A restrained surface with a leading accent rule rather than a filled
    /// panel: this is a statement of fact, and a full-width block of colour
    /// would give it the weight of a warning.
    private var statusCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(isActive ? "Panel of \(members.count)" : "Single model")
                        .font(AxisFont.text(16, .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer(minLength: 8)
                    Text(costLabel)
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .monospacedDigit()
                }
                Text(statusDetail)
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlay(alignment: .leading) { accentRule }
        .accessibilityElement(children: .combine)
    }

    private var accentRule: some View {
        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(isActive ? Tokens.ink.opacity(0.55) : Tokens.textFaint.opacity(0.35))
            .frame(width: 3)
            .padding(.vertical, 14)
            .padding(.leading, 1)
            .accessibilityHidden(true)
    }

    private var costLabel: String {
        let calls = max(1, members.count)
        return "\(calls) request\(calls == 1 ? "" : "s") per check-in"
    }

    private var statusDetail: String {
        guard isActive else {
            return """
                Pick two or more models below to turn the panel on. Until then, \
                comparisons use the single model chosen under Model.
                """
        }
        let keyCount = providers.count
        // "asks all 2" is what a template produces and not what a person would
        // say. Two is "both".
        let asks = members.count == 2 ? "asks both" : "asks all \(members.count)"
        return """
            Every check-in \(asks), concurrently, so it takes about as long as the \
            slowest one. It uses \(keyCount) key\(keyCount == 1 ? "" : "s") and counts \
            as \(members.count) against your daily limit.
            """
    }

    // MARK: - Is it earning its cost

    /// The panel's own record, on this person's photographs.
    ///
    /// Placed directly under the cost, because the cost is the question this
    /// answers. `LiveEnsembleTrials` measures the same rate on synthetic pairs,
    /// which bounds nothing — a rendered blob is not skin. This is the only
    /// measurement of the panel that is about the person reading it.
    private func evidenceCard(_ report: PanelReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("On your photos")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        figure("\(report.total)", "compared")
                        figure("\(report.split)", "split the panel")
                        if report.undecided > 0 {
                            figure("\(report.undecided)", "no majority")
                        }
                        Spacer(minLength: 0)
                    }

                    Text(report.verdict)
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)

                    if let dissenter = report.mostFrequentDissenter {
                        Text(
                            """
                            \(displayName(for: dissenter.judgeId)) disagreed most often \
                            (\(dissenter.count) time\(dissenter.count == 1 ? "" : "s")) — \
                            either the careful one or the broken one.
                            """
                        )
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(AxisFont.display(22))
                .foregroundStyle(Tokens.ink)
                .monospacedDigit()
            Text(label)
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textMuted2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }

    /// Judge identifiers are wire-level strings. A person should not have to
    /// read `gemini:gemini-3.5-flash-lite` to find out which model dissented.
    private func displayName(for judgeId: String) -> String {
        JudgeModel.catalogue.first { judgeId.contains($0.identifier) }?.displayName ?? judgeId
    }

    private func loadReport() async {
        let log = await JudgeDisagreementLog.shared(for: accountID)
        let scope = members.count >= EnsembleJudge.minimumForConsensus
            ? EnsembleJudge.panelIdentifier(for: members)
            : nil
        report = await log.report(panelId: scope)
    }

    // MARK: - Members

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Models")
            Card {
                VStack(spacing: 0) {
                    ForEach(Array(JudgeModel.catalogue.enumerated()), id: \.element.id) {
                        index, candidate in
                        if index > 0 { divider }
                        memberRow(candidate)
                    }
                }
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.ink.opacity(0.06))
            .frame(height: 1)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
    }

    private func memberRow(_ candidate: JudgeModel) -> some View {
        let selected = members.contains(candidate)
        let hasKey = availableKeys.contains(candidate.provider)

        return Button {
            toggle(candidate)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.displayName)
                        .font(AxisFont.text(15, .semibold))
                        .foregroundStyle(hasKey ? Tokens.ink : Tokens.textFaint)
                    Text(hasKey ? candidate.note : "No \(candidate.provider.displayName) key")
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(selected ? Tokens.ink : Tokens.textFaint.opacity(0.5))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Not disabled without a key. A row that cannot be tapped teaches
        // nothing; a row that can be tapped and then says why is how someone
        // finds out a key is what they are missing.
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(hasKey ? "" : "Needs a \(candidate.provider.displayName) key")
    }

    private func toggle(_ candidate: JudgeModel) {
        if let existing = members.firstIndex(of: candidate) {
            members.remove(at: existing)
        } else {
            members.append(candidate)
        }
    }

    // MARK: - Missing keys

    /// Members on the panel with no key behind them.
    ///
    /// Named rather than silently dropped. `JudgeFactory.makePanel` skips them,
    /// which is the right behaviour and an invisible one — a panel quietly
    /// running as two models while the screen says three is the sort of thing
    /// that stays wrong for months.
    private var missingKeys: [JudgeProvider] {
        var seen = Set<JudgeProvider>()
        return
            members
            .map(\.provider)
            .filter { !availableKeys.contains($0) && seen.insert($0).inserted }
    }

    private var missingKeysNotice: some View {
        Notice(
            text: """
                \(missingKeys.map(\.displayName).formatted(.list(type: .and))) \
                \(missingKeys.count == 1 ? "has" : "have") no key, so \
                \(missingKeys.count == 1 ? "that model" : "those models") will sit out. \
                Add one under \(missingKeys.count == 1 ? "its" : "their") provider on the \
                previous screen.
                """
        )
    }

    // MARK: - Explanation

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("How a panel decides")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    rule(
                        "A majority carries",
                        "If most models say the same thing, that is the answer."
                    )
                    rule(
                        "A split means unclear",
                        """
                        Two models saying opposite things is not an average of the two. \
                        It is the absence of an answer, and Axis says so.
                        """
                    )
                    rule(
                        "Agreement never raises confidence",
                        """
                        Models trained on overlapping data are wrong together. Agreement \
                        can only ever lower a claim, never strengthen one.
                        """
                    )
                    rule(
                        "Every caveat is kept",
                        """
                        A confound one model noticed is a confound whether or not the \
                        others did.
                        """
                    )
                }
            }
        }
    }

    private func rule(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(AxisFont.text(14, .semibold))
                .foregroundStyle(Tokens.ink)
            Text(detail)
                .font(AxisFont.text(13, .regular))
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
