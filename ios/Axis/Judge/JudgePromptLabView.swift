import PhotosUI
import SwiftUI

/// Ask one model the same pair under five phrasings.
///
/// The mirror of **Compare models**, which holds the question fixed and varies
/// the model. Together they separate the two variables a naive bake-off
/// conflates — and until both exist, a difference between two models cannot be
/// distinguished from a difference the wording would have produced anyway.
///
/// Every variant is measurement-only. `JudgeFactory` never consults them, so a
/// verdict a person sees is always produced under `JudgePrompt.text`.
struct JudgePromptLabView: View {
    @EnvironmentObject private var model: AppModel

    @State private var baselineItem: PhotosPickerItem?
    @State private var currentItem: PhotosPickerItem?
    @State private var baseline: UIImage?
    @State private var current: UIImage?

    @State private var target = "skin texture"
    @State private var running = false
    @State private var result: JudgePromptEvaluation.Comparison?
    @State private var problem: String?

    private var accountID: String { model.currentUser?.id ?? "" }

    private var selectedModel: JudgeModel { JudgeSettings.selectedModel }

    private var hasKey: Bool {
        JudgeCredentials.key(for: selectedModel.provider, accountID: accountID) != nil
    }

    private var canRun: Bool {
        baseline != nil && current != nil && hasKey && !running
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
            }

            if let problem {
                Notice(text: problem)
            }

            footnote
        }
        .navigationTitle("Prompt lab")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: baselineItem) { _, item in Task { baseline = await load(item) } }
        .onChange(of: currentItem) { _, item in Task { current = await load(item) } }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Prompt lab")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Ask \(selectedModel.displayName) the same pair five ways, and see whether \
                the wording changes the answer.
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
                slot(image: baseline, caption: "Earlier", selection: $baselineItem)
                slot(image: current, caption: "Newer", selection: $currentItem)
            }
        }
    }

    private func slot(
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
                .frame(height: 150)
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
            SectionLabel("What to judge")
            Card {
                FieldCard(label: "Target") {
                    TextField("skin texture", text: $target)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
        }
    }

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !hasKey {
                Notice(
                    text: """
                        \(selectedModel.provider.displayName) has no key. Add one under \
                        Model comparisons to use the prompt lab.
                        """
                )
            } else {
                PrimaryButton(
                    title: running ? "Asking five ways…" : "Ask five ways",
                    busy: running
                ) {
                    Task { await run() }
                }
                .disabled(!canRun)

                Text(
                    """
                    Five comparisons against \(selectedModel.displayName), run one after \
                    another rather than at once — five simultaneous calls to one provider \
                    is the fastest way to be rate limited into failures that look like \
                    findings.
                    """
                )
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func summaryCard(_ result: JudgePromptEvaluation.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Result")
            Card(style: result.stable ? .tint : .plain) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(result.headline)
                        .font(AxisFont.text(16, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(
                        result.stable
                            ? """
                            The wording did not move the answer on this pair. That is what \
                            makes a model comparison meaningful — a difference between two \
                            models is a difference in the models.
                            """
                            : """
                            The wording moved the answer. A comparison between two models \
                            that also differ in phrasing would be measuring both at once.
                            """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func attemptCard(_ attempt: JudgePromptEvaluation.Attempt) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(attempt.variant.displayName)
                        .font(AxisFont.text(14, .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer(minLength: 8)
                    if attempt.variant == .shipping {
                        Text("control")
                            .font(AxisFont.text(11, .semibold))
                            .foregroundStyle(Tokens.textFaint)
                    }
                }

                if let verdict = attempt.verdict {
                    Text(
                        "\(verdict.direction.shortLabel) · "
                            + VerdictNarrator.band(for: verdict.confidence).label.lowercased()
                    )
                    .font(AxisFont.text(15, .semibold))
                    .foregroundStyle(Tokens.ink)
                } else {
                    Text(attempt.failure ?? "No answer.")
                        .font(AxisFont.text(14, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // The hypothesis is shown with the result, so a difference is
                // interpreted rather than merely observed.
                Text(attempt.variant.hypothesis)
                    .font(AxisFont.text(12, .regular))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var footnote: some View {
        Text(
            """
            These phrasings are never used for a real check-in. Every verdict you see \
            elsewhere in Axis is produced under the shipping prompt, at version \
            \(JudgePrompt.version).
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
        guard
            let makeJudge = JudgePromptEvaluation.judgeFactory(
                model: selectedModel, accountID: accountID
            )
        else {
            problem = "No key for \(selectedModel.provider.displayName)."
            return
        }

        running = true
        problem = nil
        result = nil
        defer { running = false }

        result = await JudgePromptEvaluation.compare(
            CompareRequest(
                baselineJPEG: baselineJPEG,
                currentJPEG: currentJPEG,
                target: target.isEmpty ? "the thing being tracked" : target,
                goal: .decrease,
                daysApart: 14
            ),
            makeJudge: makeJudge
        )
    }

    private func load(_ item: PhotosPickerItem?) async -> UIImage? {
        guard
            let item,
            let data = try? await item.loadTransferable(type: Data.self)
        else { return nil }
        return UIImage(data: data)
    }
}
