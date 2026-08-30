import PhotosUI
import SwiftUI

/// Run one pair of photographs past every configured provider and see where
/// they disagree.
///
/// This exists because the default model is chosen on the strength of a
/// hand-run comparison whose sample was never preserved
/// (`brownfield/capabilities/judge/JUDGE.md` §7, gap 1). A claim nobody can
/// reproduce decays into folklore, and this one currently decides which model
/// measures every user.
///
/// Uses the photo picker rather than the Face history on purpose: the point is
/// to test the instrument, and the most useful pairs for that are deliberately
/// constructed — the same subject on the same day under different lighting,
/// where the correct answer is known to be `unchanged` and any confident
/// direction is a false positive you can see immediately.
struct JudgeEvaluationView: View {
    @EnvironmentObject private var model: AppModel

    @State private var baselineItem: PhotosPickerItem?
    @State private var currentItem: PhotosPickerItem?
    @State private var baseline: UIImage?
    @State private var current: UIImage?

    @State private var target = "skin texture"
    @State private var goal: TargetGoal = .decrease
    @State private var daysApart = 14

    @State private var running = false
    @State private var result: JudgeEvaluation.Comparison?
    @State private var problem: String?
    @State private var myReading: Direction?
    @State private var readingSaved = false
    @State private var recordedRun: JudgeRun?
    @State private var repeatsOfThisPair = 0

    private var accountID: String { model.currentUser?.id ?? "" }

    private var availableCount: Int {
        JudgeEvaluation.availableJudges(accountID: accountID).count
    }

    private var canRun: Bool {
        baseline != nil && current != nil && availableCount > 0 && !running
    }

    var body: some View {
        Screen {
            header
            photoPickers
            questionCard
            runCard

            if let result {
                summaryCard(result)
                ForEach(result.attempts) { attempt in
                    attemptCard(attempt)
                }
                readingCard(result)
            }

            if let problem {
                Notice(text: problem)
            }

            footnote
        }
        .navigationTitle("Compare models")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: baselineItem) { _, item in
            Task { baseline = await load(item) }
        }
        .onChange(of: currentItem) { _, item in
            Task { current = await load(item) }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Compare models")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Ask every provider you have a key for the same question about the same \
                two photos, and see whether they agree.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var photoPickers: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("The pair")
            HStack(spacing: 12) {
                photoSlot(
                    image: baseline,
                    caption: "Earlier",
                    selection: $baselineItem
                )
                photoSlot(
                    image: current,
                    caption: "Newer",
                    selection: $currentItem
                )
            }
        }
    }

    private func photoSlot(
        image: UIImage?,
        caption: String,
        selection: Binding<PhotosPickerItem?>
    ) -> some View {
        PhotosPicker(selection: selection, matching: .images) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous)
                        .fill(Tokens.surface)
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .clipShape(
                                RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous)
                            )
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(Tokens.textFaint)
                    }
                }
                .frame(height: 160)
                .clipped()

                Text(caption)
                    .font(AxisFont.text(13, .semibold))
                    .foregroundStyle(Tokens.textMuted2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(caption) photo, \(image == nil ? "not chosen" : "chosen")")
    }

    private var questionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("The question")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    FieldCard(label: "What to judge") {
                        TextField("skin texture", text: $target)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }

                    Segmented(
                        options: [TargetGoal.decrease, .increase, .unspecified],
                        label: \.pickerLabel,
                        selection: $goal,
                        accessibilityLabel: "Goal"
                    )

                    Stepper(value: $daysApart, in: 0...365) {
                        HStack {
                            Text("Days apart")
                                .font(AxisFont.text(14, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                            Spacer(minLength: 8)
                            Text("\(daysApart)")
                                .font(AxisFont.text(14, .semibold))
                                .foregroundStyle(Tokens.ink)
                        }
                    }
                }
            }
        }
    }

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if availableCount == 0 {
                Notice(
                    text: """
                        No provider has a key yet. Add at least one under Model \
                        comparisons — two or more makes this useful.
                        """
                )
            } else {
                PrimaryButton(
                    title: running
                        ? "Asking \(availableCount)…"
                        : "Ask \(availableCount) model\(availableCount == 1 ? "" : "s")",
                    busy: running
                ) {
                    Task { await run() }
                }
                .disabled(!canRun)

                // Stated before the button is pressed, not after. This spends
                // one call per provider against the person's own key.
                Text(
                    "This spends one comparison per provider — \(availableCount) in total — against your keys."
                )
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func summaryCard(_ result: JudgeEvaluation.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Result")
            Card(style: result.unanimous ? .tint : .plain) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(result.headline)
                        .font(AxisFont.text(16, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if let spread = result.confidenceSpread {
                        Text(
                            """
                            Confidence ranged \(Int(spread * 100)) points across the models. \
                            A wide spread on an agreed direction is still a reason to trust \
                            it less.
                            """
                        )
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    if let fastest = result.fastest {
                        Text(
                            "Fastest to answer: \(fastest.judgeId) at \(format(fastest.duration))."
                        )
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }
        }
    }

    /// Recorded after the models have answered, deliberately.
    ///
    /// Asking first would be methodologically cleaner — seeing the verdicts
    /// first anchors the reading. But the alternative is a screen that demands
    /// an opinion before showing anything, which nobody would use, and an
    /// anchored second opinion still catches the failure that matters: a model
    /// confidently claiming a change on a pair where the person, looking
    /// straight at both photos, cannot find one.
    private func readingCard(_ result: JudgeEvaluation.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("What do you see?")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(
                        """
                        Looking at the two photos yourself — which way did it move? \
                        Recorded so Axis can check the model against you over time.
                        """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)

                    Segmented(
                        options: [Direction.improved, .unchanged, .worse, .unclear],
                        label: \.shortLabel,
                        selection: Binding(
                            get: { myReading ?? .unchanged },
                            set: { myReading = $0; readingSaved = false }
                        ),
                        accessibilityLabel: "Your reading"
                    )

                    if repeatsOfThisPair > 0 {
                        Text(
                            """
                            You have compared this exact pair \(repeatsOfThisPair) time\
                            \(repeatsOfThisPair == 1 ? "" : "s") before. If the answer \
                            differs, the model is not deterministic on it.
                            """
                        )
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    if readingSaved {
                        Text("Recorded.")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                    } else {
                        DarkButton(title: "Record my reading") {
                            Task { await record(result) }
                        }
                        .disabled(myReading == nil)
                    }
                }
            }
        }
    }

    private func attemptCard(_ attempt: JudgeEvaluation.Attempt) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(attempt.judgeId)
                        .font(AxisFont.text(14, .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer(minLength: 8)
                    Text(format(attempt.duration))
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                }

                if let verdict = attempt.verdict {
                    let narration = VerdictNarrator.narrate(verdict, target: target)
                    Text(narration.headline)
                        .font(AxisFont.text(15, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(narration.confidenceLabel)
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)

                    if !verdict.evidence.isEmpty {
                        bulletList("Saw", verdict.evidence)
                    }
                    if !verdict.confounds.isEmpty {
                        bulletList("Not change", verdict.confounds)
                    }
                } else {
                    Text(attempt.failure ?? "No answer.")
                        .font(AxisFont.text(14, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func bulletList(_ heading: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(heading.uppercased())
                .font(AxisFont.text(11, .semibold))
                .foregroundStyle(Tokens.textFaint)
            ForEach(items, id: \.self) { item in
                Text("— \(item)")
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footnote: some View {
        Text(
            """
            The most informative pair is two photos of the same thing on the same day \
            under different light. The right answer is "unchanged", so any confident \
            direction is a false positive you can see immediately — and that is the \
            error mode this app most needs to avoid.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Running

    @MainActor
    private func run() async {
        guard let baseline, let current else { return }
        guard
            let baselineJPEG = baseline.jpegData(compressionQuality: 0.9),
            let currentJPEG = current.jpegData(compressionQuality: 0.9)
        else {
            problem = "Those images could not be encoded."
            return
        }

        running = true
        problem = nil
        result = nil
        defer { running = false }

        let judges = JudgeEvaluation.availableJudges(accountID: accountID)
        guard !judges.isEmpty else {
            problem = "No provider has a key."
            return
        }

        myReading = nil
        readingSaved = false
        recordedRun = nil
        repeatsOfThisPair = 0
        let resolvedTarget = target.isEmpty ? "the thing being tracked" : target
        let comparison = await JudgeEvaluation.compare(
            CompareRequest(
                baselineJPEG: baselineJPEG,
                currentJPEG: currentJPEG,
                target: resolvedTarget,
                goal: goal,
                daysApart: daysApart
            ),
            judges: judges
        )
        result = comparison

        // Recorded immediately. The original bake-off's numbers exist nowhere
        // because nobody wrote them down while they were on screen.
        let run = JudgeRun.from(
            comparison,
            target: resolvedTarget,
            goal: goal,
            daysApart: daysApart,
            baseline: baselineJPEG,
            current: currentJPEG
        )
        let log = await JudgeRunLog.shared(for: accountID)
        // Counted before recording, so it reads as "times seen before".
        repeatsOfThisPair = await log.runs(matching: run.pairFingerprint).count
        await log.record(run)
        recordedRun = run
    }

    /// Attributed to the majority verdict, or to the only answer when there is
    /// one. A tie is recorded with no judged direction rather than picking a
    /// side — `JudgeAgreement` counts that as unjudged, which is correct: there
    /// is no single model answer to have agreed or disagreed with.
    @MainActor
    private func record(_ result: JudgeEvaluation.Comparison) async {
        guard let myReading else { return }

        let judged: Direction? = result.majority?.direction
            ?? (result.answered.count == 1 ? result.answered.first?.verdict?.direction : nil)
        let attributedTo = result.answered.count == 1
            ? result.answered.first?.judgeId
            : result.majority.map { _ in "panel:\(result.answered.count)" }

        if let recordedRun {
            await JudgeRunLog.shared(for: accountID).setReading(myReading, for: recordedRun.id)
        }

        await JudgeLabelStore.shared(for: accountID).record(
            JudgeLabel(
                // Not a Face check-in: these pairs come from the photo picker,
                // so the id is per-evaluation and cannot collide with one.
                checkInID: "eval-\(UUID().uuidString)",
                direction: myReading,
                judgedDirection: judged,
                judgeId: judged == nil ? nil : attributedTo,
                promptVersion: JudgePrompt.version,
                at: Date()
            )
        )
        readingSaved = true
    }

    private func load(_ item: PhotosPickerItem?) async -> UIImage? {
        guard
            let item,
            let data = try? await item.loadTransferable(type: Data.self)
        else { return nil }
        return UIImage(data: data)
    }

    private func format(_ duration: TimeInterval) -> String {
        duration < 1
            ? "\(Int(duration * 1000)) ms"
            : String(format: "%.1f s", duration)
    }
}

/// `Segmented` requires Identifiable. TargetGoal is a domain type owned by
/// Face, so the conformance is added here rather than there.
extension TargetGoal: Identifiable {
    public var id: String { rawValue }
}

private extension TargetGoal {
    var pickerLabel: String {
        switch self {
        case .decrease: "Less"
        case .increase: "More"
        case .unspecified: "Either"
        }
    }
}
