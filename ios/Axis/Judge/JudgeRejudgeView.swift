import SwiftUI

/// Bringing an old record onto the current instrument.
///
/// The screen exists because the instrument split has a cost: switch model and
/// your twenty comparisons become two records of ten, neither of which clears
/// the floor for a rate. The readings are still good — a person's answer about
/// two photographs does not expire when a model does — and this is how they get
/// reattached.
///
/// **The cost is stated before anything runs, in requests.** A screen that
/// re-ran forty comparisons on a tap would be the arrives-as-a-bill failure the
/// budget ledger exists to prevent, so the count is the first thing on it and
/// the button says what it will spend.
struct JudgeRejudgeView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var runner = JudgeRejudgeRunner()

    @State private var plan: JudgeRejudge.Plan?
    @State private var unavailable: String?
    @State private var loading = true

    private var accountID: String { model.currentUser?.id ?? "" }

    var body: some View {
        Screen {
            header
            if loading {
                Card {
                    Text("Working out what would need asking…")
                        .font(AxisFont.text(14, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                }
            } else if let unavailable {
                Notice(text: unavailable)
            } else if let plan {
                planCard(plan)
                if !plan.isEmpty { action(plan) }
                explanation
            }
            footnote
        }
        .navigationTitle("Bring the record forward")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onDisappear { runner.cancel() }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ask again, with the model you use now")
                .font(AxisFont.display(26))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Answers from different models are not on one scale, so Axis keeps their \
                records apart. That means switching model splits what you have built. \
                Your readings do not expire though — asking the current model about the \
                same pairs reattaches them.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func planCard(_ plan: JudgeRejudge.Plan) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    figure("\(plan.callCount)", "to ask")
                    if plan.pairedCount > 0 {
                        figure("\(plan.pairedCount)", "already read")
                    }
                    if plan.alreadyAnswered > 0 {
                        // "already done" would imply these were re-judged. They
                        // were not: this model answered them the first time, or
                        // has answered them since, and either way asking again
                        // would be paying for an answer already held.
                        figure("\(plan.alreadyAnswered)", "already answered")
                    }
                    Spacer(minLength: 0)
                }
                Text(plan.summary)
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(plan.isEmpty ? Tokens.textFaint.opacity(0.35) : Tokens.ink.opacity(0.5))
                .frame(width: 3)
                .padding(.vertical, 14)
                .padding(.leading, 1)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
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

    @ViewBuilder
    private func action(_ plan: JudgeRejudge.Plan) -> some View {
        switch runner.state {
        case .idle, .failed:
            VStack(alignment: .leading, spacing: 8) {
                PrimaryButton(
                    title: "Ask \(plan.callCount) time\(plan.callCount == 1 ? "" : "s")"
                ) {
                    start(plan)
                }
                if case .failed(let reason) = runner.state {
                    Text(reason)
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .running(let done, let total):
            VStack(alignment: .leading, spacing: 10) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("\(done) of \(total) asked")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                            .monospacedDigit()
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Tokens.ink.opacity(0.08))
                                Capsule()
                                    .fill(Tokens.ink.opacity(0.45))
                                    .frame(
                                        width: geometry.size.width
                                            * (total > 0 ? Double(done) / Double(total) : 0))
                            }
                        }
                        .frame(height: 4)
                        .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(done) of \(total) asked")

                QuietButton(title: "Stop") { runner.cancel() }
            }
        case .finished(let summary):
            VStack(alignment: .leading, spacing: 8) {
                Notice(text: summary.text)
                QuietButton(title: "Check again") {
                    Task { await load() }
                }
            }
        }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("What this does and does not do")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    rule(
                        "Nothing is overwritten",
                        """
                        What the old model said stays on the check-in. A new answer is \
                        recorded beside it, attributed to the model that gave it.
                        """
                    )
                    rule(
                        "Your readings are reused, not re-asked",
                        """
                        You read those pairs already. The reading attaches to the new \
                        answer as well, which is the whole point.
                        """
                    )
                    rule(
                        "Pairs you have read go first",
                        """
                        If the run stops early, the requests already spent are the ones \
                        that produced comparisons you can use.
                        """
                    )
                    rule(
                        "It counts against your daily limit",
                        """
                        One request per pair, checked before each one. If the limit is \
                        reached the run stops there and says so.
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

    private var footnote: some View {
        Text(
            """
            Re-judging is never automatic. Changing the model in settings does not start \
            this, because forty requests spent by a picker tap is exactly the kind of bill \
            nobody expects.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Loading and running

    private func load() async {
        loading = true
        defer { loading = false }
        guard let vault = model.store else {
            unavailable = "No account is open."
            return
        }
        guard case .success(let judge) = JudgeFactory.make(accountID: accountID) else {
            if case .failure(let reason) = JudgeFactory.make(accountID: accountID) {
                unavailable = reason.message
            }
            return
        }
        unavailable = nil
        plan = await JudgeRejudge.plan(
            target: JudgeInstrument(
                judgeId: judge.id, promptVersion: JudgePrompt.version),
            accountID: accountID,
            in: vault
        )
    }

    private func start(_ plan: JudgeRejudge.Plan) {
        guard let vault = model.store else { return }
        guard case .success(let judge) = JudgeFactory.make(accountID: accountID) else { return }
        runner.run(plan, judge: judge, accountID: accountID, in: vault)
    }
}
