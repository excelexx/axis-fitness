import SwiftUI

/// Every model comparison this account has run.
///
/// The point of preserving them is stated in `JudgeRunLog`: a measurement
/// nobody kept decays into folklore, and that is precisely what happened to the
/// original default-model bake-off. This is the screen that makes the kept
/// evidence readable, so a decision can cite something.
struct JudgeRunHistoryView: View {
    @EnvironmentObject private var model: AppModel

    @State private var runs: [JudgeRun] = []
    @State private var summary: JudgeRunSummary?

    private var accountID: String { model.currentUser?.id ?? "" }

    var body: some View {
        Screen {
            header

            if let summary {
                summaryCard(summary)
                if !summary.answerRates.isEmpty {
                    perModelCard(summary)
                }
            }

            if runs.isEmpty {
                Notice(
                    text: """
                        Nothing recorded yet. Run a comparison under Compare models and \
                        it will be kept here.
                        """
                )
            } else {
                SectionLabel("Comparisons")
                ForEach(runs) { run in
                    runCard(run)
                }
                TextButton(title: "Clear history", role: .destructive) {
                    Task { await clear() }
                }
            }

            footnote
        }
        .navigationTitle("Comparison history")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Comparison history")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Kept so a decision about which model to use can cite something. \
                No photographs are stored — only what was asked and what came back.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summaryCard(_ summary: JudgeRunSummary) -> some View {
        Card(style: summary.isReportable ? .tint : .plain) {
            VStack(alignment: .leading, spacing: 8) {
                Text(summary.headline)
                    .font(AxisFont.text(16, .semibold))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if summary.isReportable {
                    Text(
                        """
                        Agreement is not accuracy. Two models trained on similar data can \
                        agree and both be wrong — read this as a ceiling on how much one \
                        model's answer is worth, not as evidence it is right.
                        """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func perModelCard(_ summary: JudgeRunSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("By model")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(summary.answerRates.keys.sorted(), id: \.self) { judgeId in
                        HStack(alignment: .firstTextBaseline) {
                            Text(judgeId)
                                .font(AxisFont.text(13, .semibold))
                                .foregroundStyle(Tokens.ink)
                            Spacer(minLength: 8)
                            Text(detail(for: judgeId, in: summary))
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            Text("Typical response is a median, so one timeout does not define a provider.")
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
        }
    }

    private func detail(for judgeId: String, in summary: JudgeRunSummary) -> String {
        let rate = Int(((summary.answerRates[judgeId] ?? 0) * 100).rounded())
        guard let median = summary.medianDurations[judgeId] else {
            return "answered \(rate)%"
        }
        let time = median < 1
            ? "\(Int(median * 1000)) ms"
            : String(format: "%.1f s", median)
        return "answered \(rate)% · \(time)"
    }

    private func runCard(_ run: JudgeRun) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(run.target)
                        .font(AxisFont.text(14, .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer(minLength: 8)
                    Text(run.at.formatted(date: .abbreviated, time: .shortened))
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                }

                Text(run.summary)
                    .font(AxisFont.text(15, .semibold))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(run.answers) { answer in
                    HStack(alignment: .firstTextBaseline) {
                        Text(answer.judgeId)
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                        Spacer(minLength: 8)
                        Text(
                            answer.direction?.shortLabel
                                ?? (answer.failure == nil ? "—" : "no answer")
                        )
                        .font(AxisFont.text(12, .semibold))
                        .foregroundStyle(
                            answer.answered ? Tokens.textMuted2 : Module.face.accent.accent
                        )
                    }
                }

                if let reading = run.operatorReading {
                    Text("You said: \(reading.shortLabel)")
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                }

                // Only shown when it differs, so an ordinary run stays quiet.
                if run.promptVersion != JudgePrompt.version {
                    Text(
                        """
                        Prompt version \(run.promptVersion) — measured with a different \
                        instrument, so it is excluded from the rate above.
                        """
                    )
                    .font(AxisFont.text(11, .regular))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var footnote: some View {
        Text(
            """
            Only the most recent \(JudgeRunLog.capacity) are kept. Comparisons made under \
            an older prompt version are shown but excluded from the rate, because verdicts \
            measured with different instruments are not on one scale.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Data

    @MainActor
    private func reload() async {
        let log = await JudgeRunLog.shared(for: accountID)
        runs = await log.recent(limit: 20)
        summary = await log.summary()
    }

    @MainActor
    private func clear() async {
        await JudgeRunLog.shared(for: accountID).clear()
        await reload()
    }
}
