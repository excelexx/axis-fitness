import SwiftUI

struct CreateFaceGoalView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var category: FaceTrackingCategory = .acne
    @State private var cadence: CadenceChoice = .everyThreeDays
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var labelIsFocused: Bool
    /// The edit button scales in, which is what Reduce Motion asks not to
    /// happen.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let onCreated: (String) -> Void
    private let existingTarget: FaceTarget?

    init(target: FaceTarget? = nil, onCreated: @escaping (String) -> Void) {
        existingTarget = target
        self.onCreated = onCreated
        _label = State(initialValue: target?.label ?? "")
        _category = State(initialValue: target?.category ?? .acne)
        _cadence = State(initialValue: choiceForDays(target?.cadenceDays))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.bg.ignoresSafeArea()

                Screen {
                    HStack {
                        GlassIconButton(
                            systemName: "chevron.left",
                            accessibilityLabel: existingTarget == nil ? "Close new goal" : "Close goal editor"
                        ) {
                            dismiss()
                        }
                        .disabled(isSaving)

                        Spacer()
                    }

                    Overline("Skin goal", tint: Module.face.accent.deep)
                    ScreenTitle(existingTarget == nil ? "Track something new" : "Edit your goal")

                    categoryPicker
                    goalField
                    cadencePicker

                    if let errorMessage {
                        Text(errorMessage)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(.red)
                            .accessibilityLabel("Could not create goal. \(errorMessage)")
                    }

                    PrimaryButton(title: "Save goal", busy: isSaving, action: create)
                        .frame(maxWidth: 220)
                        .disabled(isSaving || trimmedLabel.isEmpty)
                        .padding(.top, 4)
                }
                .scrollDismissesKeyboard(.interactively)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            finishLabelEditing()
                        }
                        .font(AxisFont.text(14, .bold))
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .presentationBackground(Tokens.bg)
        .interactiveDismissDisabled(isSaving)
        .module(.face)
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            fieldLabel("What type of change?")

            Menu {
                ForEach(FaceTrackingCategory.allCases) { option in
                    Button {
                        category = option
                    } label: {
                        if option == category {
                            Label(option.displayName, systemImage: "checkmark")
                        } else {
                            Text(option.displayName)
                        }
                    }
                }
            } label: {
                dropdownLabel(category.displayName)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
            .accessibilityLabel("Type of Skin goal")
            .accessibilityValue(category.displayName)
        }
    }

    private var goalField: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("What do you want to watch?")

            HStack(alignment: .bottom, spacing: 10) {
                TextField(
                    "",
                    text: $label,
                    prompt: Text(examplePrompt).foregroundStyle(Tokens.textFaint),
                    axis: .vertical
                )
                .font(AxisFont.text(16, .medium))
                .foregroundStyle(Tokens.ink)
                .textInputAutocapitalization(.sentences)
                .lineLimit(2...4)
                .submitLabel(.done)
                .focused($labelIsFocused)
                .onSubmit { finishLabelEditing() }
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .topLeading)
                .accessibilityLabel("Skin goal")

                if !trimmedLabel.isEmpty {
                    Button {
                        finishLabelEditing()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .heavy))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.roundedRectangle(radius: 14))
                    .tint(Module.face.accent.accent)
                    .accessibilityLabel("Finish editing Skin goal")
                    .transition(.axis(.scale.combined(with: .opacity), reduceMotion: reduceMotion))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            labelIsFocused = true
        }
        .axisAnimation(.easeOut(duration: 0.18), value: trimmedLabel.isEmpty)
    }

    private var cadencePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("How often")
            GlassSegmented(
                options: CadenceChoice.allCases,
                label: { $0.rawValue },
                selection: $cadence,
                accessibilityLabel: "Face check-in cadence"
            )
            Text(cadence == .daily
                 ? "Skin rarely changes overnight, so expect a lot of \u{201c}no change\u{201d}."
                 : "You can change your mind later.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(AxisFont.text(12, .bold))
            .tracking(0.35)
            .foregroundStyle(Tokens.textMuted)
    }

    private func dropdownLabel(_ title: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AxisFont.text(15, .bold))
                .foregroundStyle(Tokens.ink)
            Spacer()
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Module.face.accent.deep)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(Rectangle())
    }

    /// The whole card has a tap gesture to focus the field. Repeating the
    /// dismissal on the next main-loop turn ensures a tap on the trailing
    /// checkmark wins even if the parent card also receives that same tap.
    private func finishLabelEditing() {
        labelIsFocused = false
        DispatchQueue.main.async {
            labelIsFocused = false
        }
    }

    private var trimmedLabel: String {
        return label.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var examplePrompt: String {
        switch category {
        case .acne: return "Example: acne around my jawline"
        case .inflammation: return "Example: puffiness after waking up"
        case .redness: return "Example: redness around my cheeks"
        case .texture: return "Example: skin texture on my forehead"
        case .underEye: return "Example: under-eye puffiness"
        case .custom: return "Example: a change I want to notice"
        }
    }

    private func create() {
        guard !isSaving, !trimmedLabel.isEmpty else { return }
        guard let store = model.store else {
            errorMessage = "This account's local record is unavailable."
            return
        }

        let label = trimmedLabel
        isSaving = true
        errorMessage = nil

        Task { @MainActor in
            defer { isSaving = false }
            do {
                var target = existingTarget ?? FaceStore.createTarget(
                    label: label,
                    goal: .decrease,
                    cadenceDays: daysForChoice(cadence),
                    category: category
                )
                target.label = label
                target.category = category
                target.cadenceDays = daysForChoice(cadence)
                if existingTarget != nil {
                    let edited = target
                    try await store.updateData { data in
                        guard let index = data.targets.firstIndex(where: { $0.id == edited.id }) else {
                            throw FaceStoreError.targetMissing
                        }
                        data.targets[index] = edited
                    }
                } else {
                    try await FaceStore.saveTarget(target, in: store)
                }
                onCreated(target.id)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
