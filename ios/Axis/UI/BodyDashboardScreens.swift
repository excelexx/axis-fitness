import SwiftUI
import UIKit

enum BodyLayout {
    static let readableMaxWidth: CGFloat = 680
}

enum BodyTutorialTarget: Hashable {
    case newScan
    case setGoal
}

struct BodyTutorialTargetPreferenceKey: PreferenceKey {
    static var defaultValue: [BodyTutorialTarget: Anchor<CGRect>] = [:]

    static func reduce(
        value: inout [BodyTutorialTarget: Anchor<CGRect>],
        nextValue: () -> [BodyTutorialTarget: Anchor<CGRect>]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, newest in newest })
    }
}

// Body screens use scalable semantic text styles without changing typography
// in the other tabs that are being developed independently.
enum BodyFont {
    static func display(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        if UIFont(name: AxisFont.displayFamily, size: size) != nil {
            return .custom(AxisFont.displayFamily, size: size, relativeTo: style(for: size))
        }
        return .system(style(for: size), design: .default, weight: weight)
    }

    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name = textFace(for: weight)
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size, relativeTo: style(for: size))
        }
        return .system(style(for: size), design: .default, weight: weight)
    }

    private static func style(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case 32...: .largeTitle
        case 26..<32: .title
        case 21..<26: .title2
        case 18..<21: .title3
        case 16..<18: .headline
        case 14..<16: .body
        case 12.5..<14: .subheadline
        case 11..<12.5: .caption
        default: .caption2
        }
    }

    private static func textFace(for weight: Font.Weight) -> String {
        if weight == .bold || weight == .heavy || weight == .black {
            return "InstrumentSans-Bold"
        }
        if weight == .semibold { return "InstrumentSans-SemiBold" }
        if weight == .medium { return "InstrumentSans-Medium" }
        return AxisFont.textFamily
    }
}

// Body-local primitives keep the handoff's shape language while scaling with
// Dynamic Type. The shared components are intentionally left untouched because
// Today, Face, and You are being developed independently.
struct BodySectionLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(BodyFont.text(12, .bold))
            .tracking(0.72)
            .foregroundStyle(Tokens.textMuted2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct BodyOverline: View {
    let text: String
    var muted = false
    var tint: Color?

    init(_ text: String, muted: Bool = false, tint: Color? = nil) {
        self.text = text
        self.muted = muted
        self.tint = tint
    }

    var body: some View {
        Text(text.uppercased())
            .font(BodyFont.text(muted ? 12 : 11.5, .bold))
            .tracking(0.8)
            .foregroundStyle(tint ?? Tokens.textMuted2)
    }
}

struct BodyPrimaryButton: View {
    let title: String
    var busy = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if busy {
                    ProgressView()
                        .accessibilityHidden(true)
                } else {
                    Text(title)
                        .font(BodyFont.display(18, .heavy))
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .padding(.horizontal, 16)
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous))
            .opacity(isEnabled ? 1 : 0.46)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rTile))
        .tint(Module.body.accent.accent)
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(title)
        .accessibilityValue(busy ? "In progress" : "")
    }
}

struct BodyQuietButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(BodyFont.display(16, .heavy))
                .foregroundStyle(Tokens.ink)
                .frame(maxWidth: .infinity, minHeight: 56)
                .padding(.horizontal, 14)
                .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                .opacity(isEnabled ? 1 : 0.46)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(title)
    }
}

struct BodyNotice: View {
    let text: String

    var body: some View {
        Text(text)
            .font(BodyFont.text(13, .medium))
            .foregroundStyle(Tokens.ink)
            .lineSpacing(4)
            .padding(.vertical, 16)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .axisAccentSurface(Module.body.accent.accent)
    }
}

// MARK: - Capture chooser

struct BodyScanChooser: View {
    let onChoose: (BodyCaptureKind) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("New Body check-in")
                        .font(BodyFont.display(27, .heavy))
                        .foregroundStyle(Tokens.ink)
                    Text("Choose a quick visual record or the most complete capture this iPhone supports.")
                        .font(BodyFont.text(14, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .lineSpacing(4)
                }

                ForEach(BodyCaptureKind.allCases) { kind in
                    Button {
                        onChoose(kind)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: kind.icon)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(Module.body.accent.deep)
                                .frame(width: 52, height: 52)
                                .background(Module.body.accent.tint, in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(kind.title)
                                    .font(BodyFont.display(18, .heavy))
                                    .foregroundStyle(Tokens.ink)
                                Text(kind.detail)
                                    .font(BodyFont.text(13, .medium))
                                    .foregroundStyle(Tokens.textMuted2)
                                    .multilineTextAlignment(.leading)
                                    .lineSpacing(3)
                            }

                            Spacer(minLength: 4)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Module.body.accent.deep)
                        }
                        .padding(15)
                        .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
                        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(kind == .photos ? "Captures front and back photos" : "Captures front, side, and back views")
                }

                Text("Axis never invents depth on a non-LiDAR iPhone. It can show clearly labelled wellness estimates from height and silhouettes; exact or validated claims stay locked until the capture route and algorithm pass a documented study.")
                    .font(BodyFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .lineSpacing(4)
                    .padding(.top, 2)
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.top, 22)
            .padding(.bottom, 34)
            .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(Tokens.bg)
        .module(.body)
    }
}

// MARK: - Body goals

struct CreateBodyGoalView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var category: BodyGoalCategory = .bodyComposition
    @State private var cadence: BodyGoalCadence = .everyTwoWeeks
    @State private var categoryPickerIsExpanded = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var labelIsFocused: Bool
    /// The edit button scales in, which is what Reduce Motion asks not to
    /// happen.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onCreated: (BodyGoal) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.bg.ignoresSafeArea()

                Screen {
                    HStack {
                        GlassIconButton(
                            systemName: "chevron.left",
                            accessibilityLabel: "Close new Body goal"
                        ) {
                            dismiss()
                        }
                        .disabled(isSaving)

                        Spacer()
                    }

                    Overline("Body goal", tint: Module.body.accent.deep)
                    ScreenTitle("Track something new")

                    categoryPicker
                    goalField

                    SectionLabel("How often")
                    BodyCadenceGlassSelector(selection: $cadence)
                    Text("This is a reminder rhythm, not a promise that every scan will show a measurable change.")
                        .font(BodyFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    if let errorMessage {
                        Text(errorMessage)
                            .font(BodyFont.text(12.5, .medium))
                            .foregroundStyle(.red)
                            .accessibilityLabel("Could not create Body goal. \(errorMessage)")
                    }

                    BodyPrimaryButton(title: "Save goal", busy: isSaving, action: create)
                        .disabled(isSaving || trimmedLabel.isEmpty)
                        .padding(.top, 4)
                }
                .scrollDismissesKeyboard(.interactively)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { finishLabelEditing() }
                            .font(BodyFont.text(14, .bold))
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .presentationBackground(Tokens.bg)
        .interactiveDismissDisabled(isSaving)
        .module(.body)
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("What type of change?")
                .font(BodyFont.text(12, .bold))
                .tracking(0.35)
                .foregroundStyle(Tokens.textMuted)

            categoryPickerSurface
                .overlay(alignment: .topLeading) {
                    if categoryPickerIsExpanded {
                        categoryOptionsSurface
                            .offset(y: 54)
                            .transition(.opacity)
                            .zIndex(1)
                    }
                }
        }
        .zIndex(categoryPickerIsExpanded ? 20 : 0)
    }

    @ViewBuilder
    private var categoryPickerSurface: some View {
        if #available(iOS 26.0, *) {
            categoryPickerTrigger
                .axisGlass(
                    .clear
                        .tint(Module.body.accent.accent.opacity(0.07))
                        .interactive(),
                    in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous),
                    // The tint is what marks this as the body module's control,
                    // so an opaque fallback keeps it rather than going neutral.
                    fallback: Module.body.accent.tint
                )
        } else {
            categoryPickerTrigger
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
                )
        }
    }

    private var categoryPickerTrigger: some View {
        Button {
            finishLabelEditing()
            withAnimation(.easeOut(duration: 0.14)) {
                categoryPickerIsExpanded.toggle()
            }
        } label: {
            HStack(spacing: 10) {
                Text(category.displayName)
                    .font(BodyFont.text(15, .bold))
                    .foregroundStyle(Tokens.ink)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Module.body.accent.deep)
                    .rotationEffect(.degrees(categoryPickerIsExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Type of Body goal")
        .accessibilityValue(category.displayName)
        .accessibilityHint(categoryPickerIsExpanded ? "Collapses the choices" : "Shows the choices")
    }

    @ViewBuilder
    private var categoryOptionsSurface: some View {
        if #available(iOS 26.0, *) {
            categoryOptions
                // A floating menu needs a real surface beneath its glass. Clear
                // glass alone lets the goal field and cadence labels remain
                // legible through the choices, which turns the menu into a
                // blur rather than a distinct layer. The semantic fill keeps
                // this opaque in both appearances while Liquid Glass still
                // supplies the native edge, highlight, and interaction.
                .background(
                    Tokens.surface,
                    in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
                )
                .axisGlass(
                    .clear.tint(Module.body.accent.accent.opacity(0.06)),
                    in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous),
                    fallback: Tokens.surface
                )
        } else {
            categoryOptions
                .background(
                    Tokens.surface,
                    in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
                )
        }
    }

    private var categoryOptions: some View {
        VStack(spacing: 2) {
            ForEach(BodyGoalCategory.allCases) { option in
                Button {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        category = option
                        categoryPickerIsExpanded = false
                    }
                } label: {
                    HStack(spacing: 10) {
                        Text(option.displayName)
                            .font(BodyFont.text(14, .semibold))
                        Spacer()
                        if option == category {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Module.body.accent.deep)
                                .accessibilityHidden(true)
                        }
                    }
                    .foregroundStyle(Tokens.ink)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        option == category ? Module.body.accent.tint.opacity(0.78) : .clear,
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == category ? .isSelected : [])
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity)
    }

    private var goalField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What do you want to watch?")
                .font(BodyFont.text(12, .bold))
                .tracking(0.35)
                .foregroundStyle(Tokens.textMuted)

            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 0) {
                    TextField(
                        "",
                        text: $label,
                        prompt: Text(category.examplePrompt)
                            .foregroundStyle(Tokens.textFaint.opacity(0.72)),
                        axis: .vertical
                    )
                    .font(BodyFont.text(16, .medium))
                    .foregroundStyle(Tokens.ink)
                    .textInputAutocapitalization(.sentences)
                    .lineLimit(1...4)
                    .submitLabel(.done)
                    .focused($labelIsFocused)
                    .onSubmit { finishLabelEditing() }
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .topLeading)

                if !trimmedLabel.isEmpty {
                    BodyGoalEditButton(isEditing: labelIsFocused) {
                        if labelIsFocused {
                            finishLabelEditing()
                        } else {
                            labelIsFocused = true
                        }
                    }
                    .transition(.axis(.scale.combined(with: .opacity), reduceMotion: reduceMotion))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { labelIsFocused = true }
        .axisAnimation(.easeOut(duration: 0.18), value: trimmedLabel.isEmpty)
        .axisAnimation(.easeOut(duration: 0.18), value: labelIsFocused)
    }

    private var trimmedLabel: String {
        label.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func finishLabelEditing() {
        labelIsFocused = false
        DispatchQueue.main.async { labelIsFocused = false }
    }

    private func create() {
        guard !isSaving else { return }
        guard !trimmedLabel.isEmpty else { return }
        guard let store = model.store else {
            errorMessage = "This account's local record is unavailable."
            return
        }

        let goal = BodyGoalStore.create(
            label: trimmedLabel,
            category: category,
            cadence: cadence
        )
        isSaving = true
        errorMessage = nil

        Task { @MainActor in
            defer { isSaving = false }
            do {
                try await BodyGoalStore.save(goal, in: store)
                onCreated(goal)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct BodyGoalEditButton: View {
    let isEditing: Bool
    let action: () -> Void

    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            control
                .axisGlass(.clear.interactive(), in: Circle(), fallback: Tokens.surface)
        } else {
            control
                .background(.ultraThinMaterial, in: Circle())
        }
    }

    private var control: some View {
        Button(action: action) {
            Image(systemName: isEditing ? "checkmark" : "pencil")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(Module.body.accent.deep)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(isEditing ? "Finish editing Body goal" : "Edit Body goal")
    }
}

private struct BodyCadenceGlassSelector: View {
    @Binding var selection: BodyGoalCadence
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Namespace private var selectionTransition

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                verticalSelector
            } else {
                horizontalSelector
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Body check-in cadence")
    }

    @ViewBuilder
    private var horizontalSelector: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 0) {
                    cadenceButtons
                }
            }
            .padding(4)
            .background(Tokens.surface, in: Capsule())
            .axisGlass(
                .regular.interactive(),
                in: Capsule(),
                fallback: Tokens.surface
            )
        } else {
            HStack(spacing: 0) {
                cadenceButtons
            }
            .padding(4)
            .background(Tokens.surface, in: Capsule())
        }
    }

    @ViewBuilder
    private var verticalSelector: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 4) {
                VStack(spacing: 2) {
                    cadenceButtons
                }
            }
            .padding(4)
            .background(
                Tokens.surface,
                in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous)
            )
            .axisGlass(
                .regular.interactive(),
                in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous),
                fallback: Tokens.surface
            )
        } else {
            VStack(spacing: 2) {
                cadenceButtons
            }
            .padding(4)
            .background(
                Tokens.surface,
                in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous)
            )
        }
    }

    @ViewBuilder
    private var cadenceButtons: some View {
        ForEach(BodyGoalCadence.allCases) { option in
            Button {
                withAnimation(.snappy(duration: 0.28, extraBounce: 0.04)) {
                    selection = option
                }
            } label: {
                ZStack {
                    if selection == option {
                        BodyCadenceSelectionIndicator()
                            .matchedGeometryEffect(
                                id: "body-cadence-selection",
                                in: selectionTransition
                            )
                    }

                    Text(option.displayName)
                        .font(BodyFont.text(12, .bold))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(
                            selection == option
                                ? Module.body.accent.deep
                                : Tokens.textMuted2
                        )
                        .padding(.horizontal, 9)
                        .zIndex(1)
                }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityAddTraits(selection == option ? .isSelected : [])
        }
    }
}

private struct BodyCadenceSelectionIndicator: View {
    var body: some View {
        // The surrounding selector owns the Liquid Glass treatment. Keeping
        // the selection fill in the same compositing layer as its label avoids
        // iOS 26 drawing the nested glass above (and obscuring) the text.
        Capsule().fill(Module.body.accent.tint)
    }
}

// MARK: - Dashboard

struct BodyDashboardScreen: View {
    let sessions: [BodyScanSession]
    let thumbnails: [UUID: UIImage]
    let thumbnailLoadFailures: Set<UUID>
    let isLoaded: Bool
    let loadFailed: Bool
    let recoveryWarning: String?
    let goals: [BodyGoal]
    let onNewScan: () -> Void
    let onSetGoal: () -> Void
    let onRetryLoad: () -> Void
    let onDismissRecoveryWarning: () -> Void
    let onTimeline: () -> Void
    let onChanges: () -> Void
    let onDataManagement: () -> Void
    let onMeasurement: (BodyDashboardMetric) -> Void
    let loadThumbnail: (BodyStoredFrame) async -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var hasCaptures: Bool { !sessions.isEmpty }
    private var dashboardColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 8),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Body")
                    .font(BodyFont.display(31, .heavy))
                    .tracking(-0.5)
                    .foregroundStyle(Tokens.ink)
                    .accessibilityAddTraits(.isHeader)

                BodyDashboardActions(
                    enabled: isLoaded && !loadFailed,
                    onNewScan: onNewScan,
                    onSetGoal: onSetGoal
                )

                if !goals.isEmpty, isLoaded, !loadFailed {
                    BodyGoalSummary(goals: goals)
                }

                if let recoveryWarning, isLoaded, !loadFailed {
                    BodyRecoveryNotice(
                        message: recoveryWarning,
                        onDismiss: onDismissRecoveryWarning
                    )
                }

                if !isLoaded {
                    loadingContent
                } else if loadFailed {
                    loadFailureContent
                } else if !hasCaptures {
                    emptyContent
                } else {
                    populatedContent
                }
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.top, 18)
            .padding(.bottom, 112)
            .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(Tokens.bg)
    }

    private var loadFailureContent: some View {
        VStack(spacing: 13) {
            Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Module.body.accent.deep)
                .frame(width: 62, height: 62)
                .background(Module.body.accent.tint, in: Circle())
            Text("Body history didn’t load")
                .font(BodyFont.display(20, .heavy))
                .foregroundStyle(Tokens.ink)
                .multilineTextAlignment(.center)
            Text("Your saved check-ins have not been replaced or treated as an empty account. Try loading them again before creating a new check-in.")
                .font(BodyFont.text(13.5, .medium))
                .foregroundStyle(Tokens.textMuted2)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
            Button("Retry") {
                onRetryLoad()
            }
            .font(BodyFont.text(14, .bold))
            .foregroundStyle(Module.body.accent.deep)
            .frame(minWidth: 132, minHeight: 50)
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 300)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var loadingContent: some View {
        Text("Loading your protected Body history…")
            .font(BodyFont.text(13.5, .medium))
            .foregroundStyle(Tokens.textMuted2)
        BodyDashboardHeroSkeleton()
        BodySectionLabel("Measurements")
        metricSkeletonGrid
        BodySectionLabel("Photos")
        LazyVGrid(columns: dashboardColumns, spacing: 10) {
            ForEach(0..<2, id: \.self) { _ in
                BodyDashboardPhotoSkeleton()
            }
        }
    }

    @ViewBuilder
    private var emptyContent: some View {
        BodyDashboardNoDataCard(
            title: "No data yet",
            detail: recoveryWarning == nil
                ? "Start a scan to create your first Body check-in."
                : "No recoverable Body check-ins remain. Start a new scan when you are ready.",
            systemImage: "figure.stand"
        )
        BodySectionLabel("Measurements")
        BodyDashboardNoDataCard(
            title: "No measurement data yet",
            detail: "Approximate measurements will appear after a full front-and-side scan with your height.",
            systemImage: "ruler"
        )
        BodySectionLabel("Posture")
        BodyDashboardNoDataCard(
            title: "No posture data yet",
            detail: "A full scan uses the front and side poses to describe visible alignment.",
            systemImage: "figure.stand.line.dotted.figure.stand"
        )
        BodySectionLabel("Photos")
        BodyDashboardNoDataCard(
            title: "No photos yet",
            detail: "Your saved progress photos will appear here.",
            systemImage: "photo"
        )
    }

    private var metricSkeletonGrid: some View {
        LazyVGrid(
            columns: dashboardColumns,
            spacing: 8
        ) {
            ForEach(0..<4, id: \.self) { _ in BodyDashboardMetricSkeleton() }
        }
    }

    @ViewBuilder
    private var populatedContent: some View {
        Text("\(sessions.count) saved \(sessions.count == 1 ? "check-in" : "check-ins") · stats are labelled estimates unless a validation study says otherwise.")
            .font(BodyFont.text(13, .medium))
            .foregroundStyle(Tokens.textMuted2)
            .lineSpacing(5)

        BodySectionLabel("Progress")
        BodyCheckInHistoryCard(sessions: sessions)

        BodySectionLabel("Measurements")
        LazyVGrid(
            columns: dashboardColumns,
            spacing: 8
        ) {
            ForEach(BodyDashboardMetric.measurementCases) { metric in
                BodyDashboardMetricCard(
                    metric: metric,
                    latestSession: metric.sourceSession(in: sessions)
                ) {
                    onMeasurement(metric)
                }
            }
        }

        BodySectionLabel("Posture")
        LazyVGrid(
            columns: dashboardColumns,
            spacing: 8
        ) {
            ForEach(BodyDashboardMetric.postureCases) { metric in
                BodyDashboardMetricCard(
                    metric: metric,
                    latestSession: metric.sourceSession(in: sessions)
                ) {
                    onMeasurement(metric)
                }
            }
        }

        BodySectionLabel("Photos")
        LazyVGrid(columns: dashboardColumns, spacing: 10) {
            ForEach(Array(photoItems.prefix(2))) { item in
                Button(action: onTimeline) {
                    BodyDashboardPhotoCard(
                        image: thumbnails[item.selection.frame.id],
                        loadFailed: thumbnailLoadFailures.contains(item.selection.frame.id),
                        title: item.title,
                        detail: item.selection.createdAt.formatted(date: .abbreviated, time: .omitted),
                        highlighted: item.highlighted
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.title), \(item.selection.frame.orientation.label) photo, \(item.selection.createdAt.formatted(date: .abbreviated, time: .omitted))")
                .accessibilityHint("Opens photo timeline")
                .task(id: item.selection.frame.id) {
                    await loadThumbnail(item.selection.frame)
                }
            }
        }

        BodyDashboardLinkButton(
            title: "Body changes",
            subtitle: "Compare route-compatible saved views",
            icon: "rectangle.split.2x1",
            action: onChanges
        )
        BodyDashboardLinkButton(
            title: "Photo timeline",
            subtitle: "Inspect every saved angle",
            icon: "photo.stack",
            action: onTimeline
        )
        BodyDashboardLinkButton(
            title: "Body data & privacy",
            subtitle: "Export or permanently delete check-ins",
            icon: "lock.shield",
            action: onDataManagement
        )

        Text("Approximate measurements use your entered height and saved silhouettes. Posture values describe the visible 2D pose; neither is a diagnosis or a substitute for a tape or clinician.")
            .font(BodyFont.text(12.5, .medium))
            .foregroundStyle(Tokens.textMuted2)
            .lineSpacing(4)
            .padding(.top, 2)
    }

    private struct PhotoItem: Identifiable {
        let selection: BodyPhotoSelection
        let title: String
        let highlighted: Bool
        var id: UUID { selection.frame.id }
    }

    private var photoItems: [PhotoItem] {
        guard let latest = sessions.first,
              let latestFrame = latest.frame(for: .front) ?? latest.frames.first else { return [] }
        let summary = BodyComparisonEngine.summary(sessions: sessions, orientation: latestFrame.orientation)
        var items: [PhotoItem] = []
        if let baselineID = summary.baselineSessionID,
           let baseline = sessions.first(where: { $0.id == baselineID }),
           let frame = baseline.frame(for: latestFrame.orientation) {
            items.append(PhotoItem(selection: selection(for: baseline, frame: frame), title: "Baseline", highlighted: false))
        }
        items.append(PhotoItem(
            selection: selection(for: latest, frame: latestFrame),
            title: items.isEmpty ? latestFrame.orientation.label.capitalized : "Latest",
            highlighted: true
        ))
        if items.count == 1,
           let secondFrame = latest.frames.first(where: { $0.id != latestFrame.id }) {
            items.append(PhotoItem(
                selection: selection(for: latest, frame: secondFrame),
                title: secondFrame.orientation.label.capitalized,
                highlighted: false
            ))
        }
        return items
    }
}

private struct BodyDashboardActions: View {
    let enabled: Bool
    let onNewScan: () -> Void
    let onSetGoal: () -> Void

    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 11) {
                actions
            }
            .frame(maxWidth: .infinity)
        } else {
            actions
        }
    }

    private var actions: some View {
        HStack(spacing: 11) {
            BodyDashboardActionButton(
                title: "New scan",
                systemImage: "plus",
                action: onNewScan
            )
            .accessibilityLabel("New Body scan")
            .accessibilityHint("Choose progress photos or a full body scan")
            .accessibilityIdentifier("body.new-scan")
            .anchorPreference(
                key: BodyTutorialTargetPreferenceKey.self,
                value: .bounds,
                transform: { [.newScan: $0] }
            )

            BodyDashboardActionButton(
                title: "Set a goal",
                systemImage: "scope",
                action: onSetGoal
            )
            .accessibilityLabel("Set a Body goal")
            .accessibilityHint("Creates a Body goal without opening the camera")
            .accessibilityIdentifier("body.set-goal")
            .anchorPreference(
                key: BodyTutorialTargetPreferenceKey.self,
                value: .bounds,
                transform: { [.setGoal: $0] }
            )
        }
        .frame(maxWidth: .infinity)
        .disabled(!enabled)
        .accessibilityElement(children: .contain)
    }
}

private struct BodyDashboardActionButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.isEnabled) private var isEnabled

    private var controlHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 54 : 46
    }

    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            buttonLabel
                .axisGlass(
                    .clear
                        .tint(Module.body.accent.accent.opacity(0.08))
                        .interactive(isEnabled),
                    in: Capsule(),
                    // The tint is the button's identity, so the opaque fallback
                    // keeps it rather than reverting to a neutral surface.
                    fallback: Module.body.accent.tint
                )
        } else {
            buttonLabel
                .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var buttonLabel: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Module.body.accent.deep)
                    .accessibilityHidden(true)
                Text(title)
                    .font(BodyFont.text(14, .bold))
                    .foregroundStyle(Tokens.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(isEnabled ? 1 : 0.42)
            .frame(maxWidth: .infinity)
            .frame(minHeight: controlHeight)
            .padding(.horizontal, 10)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 44)
    }
}

private struct BodyDashboardNoDataCard: View {
    let title: String
    let detail: String
    let systemImage: String

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Module.body.accent.deep)
                .frame(width: 42, height: 42)
                .background(Module.body.accent.tint, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(BodyFont.text(15, .bold))
                    .foregroundStyle(Tokens.ink)
                Text(detail)
                    .font(BodyFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct BodyGoalSummary: View {
    let goals: [BodyGoal]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            BodySectionLabel(goals.count == 1 ? "Active goal" : "Active goals")

            ForEach(goals) { goal in
                VStack(alignment: .leading, spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 10) {
                            activeGoalBadge
                            Spacer(minLength: 8)
                            cadenceChip(goal.cadence)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            activeGoalBadge
                            cadenceChip(goal.cadence)
                        }
                    }

                    Text(goal.label)
                        .font(BodyFont.display(18, .heavy))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(goal.category.displayName)
                        .font(BodyFont.text(12.5, .semibold))
                        .foregroundStyle(Tokens.textMuted2)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Module.body.accent.tint, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Active goal, \(goal.label)")
                .accessibilityValue("\(goal.category.displayName), \(goal.cadence.displayName)")
            }
        }
    }

    private var activeGoalBadge: some View {
        Label {
            Text("ACTIVE GOAL")
                .foregroundStyle(Tokens.ink)
        } icon: {
            Image(systemName: "scope")
                .foregroundStyle(Module.body.accent.deep)
        }
        .font(BodyFont.text(11, .bold))
        .tracking(0.65)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func cadenceChip(_ cadence: BodyGoalCadence) -> some View {
        Text(cadence.displayName)
            .font(BodyFont.text(11.5, .bold))
            .foregroundStyle(Tokens.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .background(.white.opacity(0.74), in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
    }
}

private struct BodyRecoveryNotice: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 28, height: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Body history recovered with omissions")
                    .font(BodyFont.text(13.5, .bold))
                    .foregroundStyle(Tokens.ink)
                Text(message)
                    .font(BodyFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.ink)
                    .lineSpacing(4)
            }
            Spacer(minLength: 2)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss recovery notice")
        }
        .padding(14)
        .axisAccentSurface(Module.body.accent.accent)
        .accessibilityElement(children: .contain)
    }
}

struct BodyFirstScanCoachOverlay: View {
    let scanFrame: CGRect?
    let goalFrame: CGRect?
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var fallbackControlHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 54 : 46
    }

    var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width - (Tokens.screenPad * 2) - 11
            let fallbackButtonWidth = max(120, availableWidth / 2)
            let fallbackY = geometry.safeAreaInsets.top + 72
            let resolvedScanFrame = scanFrame ?? CGRect(
                x: Tokens.screenPad,
                y: fallbackY,
                width: fallbackButtonWidth,
                height: fallbackControlHeight
            )
            let resolvedGoalFrame = goalFrame ?? CGRect(
                x: Tokens.screenPad + fallbackButtonWidth + 11,
                y: fallbackY,
                width: fallbackButtonWidth,
                height: fallbackControlHeight
            )

            ZStack(alignment: .topLeading) {
                // Keep this scrim inside Body's content bounds. MainTab paints
                // the same dimmed surface in any exposed status/tab-bar area,
                // avoiding both white gaps and compounded translucent bands.
                coachScrim(
                    size: geometry.size,
                    scanFrame: resolvedScanFrame,
                    goalFrame: resolvedGoalFrame
                )
                .allowsHitTesting(false)

                Button(action: onDismiss) {
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss first Body scan guide")
                .accessibilityHint("Shows the empty Body dashboard")
                .accessibilityIdentifier("body.first-scan-coach.dismiss")

                coachCallout(
                    title: "Start your first scan",
                    targetFrame: resolvedScanFrame
                )
                coachCallout(
                    title: "Set your first goal",
                    targetFrame: resolvedGoalFrame
                )
            }
        }
    }

    private func coachCallout(title: String, targetFrame: CGRect) -> some View {
        let calloutWidth = max(118, targetFrame.width)

        return VStack(spacing: 7) {
            BodyCoachArrow()
            Text(title)
                .font(BodyFont.text(14, .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: calloutWidth)
        .offset(
            x: targetFrame.midX - (calloutWidth / 2),
            y: targetFrame.maxY + 8
        )
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func coachScrim(
        size: CGSize,
        scanFrame: CGRect,
        goalFrame: CGRect
    ) -> some View {
        var path = Path()
        path.addRect(CGRect(origin: .zero, size: size))
        for target in [scanFrame, goalFrame] {
            path.addRoundedRect(
                in: target.insetBy(dx: -4, dy: -4),
                cornerSize: CGSize(width: 28, height: 28)
            )
        }
        return path.fill(
            Color.black.opacity(0.62),
            style: FillStyle(eoFill: true)
        )
    }
}

private struct BodyCoachArrow: View {
    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            arrow
                .axisGlass(.regular, in: Circle(), fallback: Tokens.surface)
        } else {
            arrow
                .background(.ultraThinMaterial, in: Circle())
        }
    }

    private var arrow: some View {
        Image(systemName: "arrow.up")
            .font(.system(size: 19, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 46, height: 46)
            .accessibilityHidden(true)
    }
}

private struct BodyCheckInHistoryCard: View {
    let sessions: [BodyScanSession]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Saved check-ins")
                        .font(BodyFont.text(13, .bold))
                        .foregroundStyle(Tokens.textMuted2)
                    // The count is the one thing on this card worth the accent.
                    Text("\(sessions.count)")
                        .font(BodyFont.display(44, .heavy))
                        .foregroundStyle(Module.body.accent.deep)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Latest")
                        .font(BodyFont.text(12, .bold))
                        .foregroundStyle(Tokens.textMuted2)
                    Text(sessions.first?.createdAt.formatted(date: .abbreviated, time: .omitted) ?? "—")
                        .font(BodyFont.text(13, .bold))
                        .foregroundStyle(Tokens.ink)
                }
            }

            HStack(spacing: 7) {
                ForEach(Array(sessions.prefix(12).reversed())) { session in
                    Circle()
                        .fill(
                            session.id == sessions.first?.id
                                ? Module.body.accent.accent
                                : Module.body.accent.track
                        )
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            Text(sessions.count > 12 ? "Most recent 12 check-ins" : "Each dot is one saved check-in")
                .font(BodyFont.text(11.5, .semibold))
                .foregroundStyle(Tokens.textFaint)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .leading)
        // Was a full-bleed accent panel. The accent now marks the figures
        // rather than the surround -- the numbers are the content, and a solid
        // field of colour behind them competes with them for the same
        // attention.
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sessions.count) saved Body check-ins. Latest \(sessions.first?.createdAt.formatted(date: .long, time: .omitted) ?? "unknown")")
    }
}

private struct BodyDashboardMetricCard: View {
    let metric: BodyDashboardMetric
    let latestSession: BodyScanSession?
    let action: () -> Void

    private var analyzedMetric: BodyAnalyzedMetric? {
        latestSession?.analysis?.metrics.first { $0.metricID == metric.analysisID }
    }

    private var statusLabel: String {
        if analyzedMetric?.isEligibleForPresentation == true {
            return "Validated estimate"
        }
        guard analyzedMetric?.isWellnessEstimatePresentable == true else {
            return metric.isPosture ? "Needs full scan" : "Needs height + full scan"
        }
        return metric.isPosture ? "2D posture observation" : "Approximate estimate"
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(metric.label)
                    .font(BodyFont.text(12.5, .bold))
                    .foregroundStyle(Tokens.textMuted2)
                    .lineLimit(2)
                Text(metric.presentableValue(in: latestSession) ?? "—")
                    .font(BodyFont.display(27, .heavy))
                    .foregroundStyle(Tokens.ink)
                HStack(spacing: 4) {
                    Text(statusLabel)
                        .font(BodyFont.text(11.5, .semibold))
                        .foregroundStyle(metric.presentableValue(in: latestSession) == nil ? Tokens.textMuted2 : Module.body.accent.deep)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(metric.label), \(metric.presentableValue(in: latestSession) ?? "no estimate"), \(statusLabel)")
        .accessibilityHint("Shows measurement status and location")
    }
}

private struct BodyDashboardLinkButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Module.body.accent.deep)
                    .frame(width: 38, height: 38)
                    .background(Module.body.accent.tint, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(BodyFont.display(16, .heavy))
                        .foregroundStyle(Tokens.ink)
                    Text(subtitle)
                        .font(BodyFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Module.body.accent.deep)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct BodyDashboardPhotoCard: View {
    let image: UIImage?
    let loadFailed: Bool
    let title: String
    let detail: String
    let highlighted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if loadFailed {
                    BodyPhotoUnavailablePlaceholder()
                } else {
                    Tokens.bg.overlay { ProgressView().tint(Module.body.accent.accent) }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 148)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))

            Text(title)
                .font(BodyFont.text(12.5, .bold))
                .foregroundStyle(highlighted ? Module.body.accent.deep : Tokens.ink)
            Text(detail)
                .font(BodyFont.text(11.5, .medium))
                .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct BodyPhotoUnavailablePlaceholder: View {
    var body: some View {
        ZStack {
            Tokens.bg
            VStack(spacing: 7) {
                Image(systemName: "photo.badge.exclamationmark")
                    .font(.system(size: 24, weight: .semibold))
                Text("Preview unavailable")
                    .font(BodyFont.text(11.5, .bold))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Tokens.textMuted2)
            .padding(10)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Photo preview unavailable")
    }
}

private struct BodyDashboardHeroSkeleton: View {
    var body: some View {
        // A skeleton stands in for content that has not arrived. Rendering it
        // as a full-bleed accent panel makes the emptiest state on the screen
        // also the loudest -- and it is the first thing a new person sees.
        VStack(alignment: .leading, spacing: 16) {
            Capsule().fill(Tokens.textMuted2.opacity(0.16)).frame(width: 130, height: 11)
            RoundedRectangle(cornerRadius: 5).fill(Tokens.textMuted2.opacity(0.22)).frame(width: 92, height: 44)
            HStack(spacing: 7) {
                ForEach(0..<8, id: \.self) { _ in
                    Circle().fill(Module.body.accent.accent.opacity(0.24)).frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct BodyDashboardMetricSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(Tokens.textMuted2.opacity(0.18)).frame(width: 72, height: 9)
            RoundedRectangle(cornerRadius: 3.5).fill(Tokens.textMuted2.opacity(0.14)).frame(width: 74, height: 28)
            Capsule().fill(Tokens.textMuted2.opacity(0.14)).frame(width: 96, height: 9)
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct BodyDashboardPhotoSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 7.5).fill(Tokens.textMuted2.opacity(0.12)).frame(height: 148)
            Capsule().fill(Tokens.textMuted2.opacity(0.16)).frame(width: 68, height: 9)
            Capsule().fill(Tokens.textMuted2.opacity(0.12)).frame(width: 48, height: 8)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Measurement status

struct BodyMeasurementDetailScreen: View {
    let metric: BodyDashboardMetric
    let latestSession: BodyScanSession?
    let onBack: () -> Void
    let onAdd: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var analyzedMetric: BodyAnalyzedMetric? {
        latestSession?.analysis?.metrics.first { $0.metricID == metric.analysisID }
    }

    var body: some View {
        VStack(spacing: 0) {
            BodyScreenHeader(title: metric.label, onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    measurementGuide

                    VStack(alignment: .leading, spacing: 7) {
                        Text("Latest value")
                            .font(BodyFont.text(12.5, .bold))
                            .foregroundStyle(Tokens.textMuted2)
                        Text(metric.presentableValue(in: latestSession) ?? "No estimate")
                            .font(BodyFont.display(31, .heavy))
                            .foregroundStyle(Tokens.ink)
                        Text(statusCopy)
                            .font(BodyFont.text(13.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                            .lineSpacing(4)
                    }
                    .padding(17)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))

                    BodySectionLabel("Source & validation")
                    detailRow(label: "Latest check-in", value: latestSession?.createdAt.formatted(date: .abbreviated, time: .omitted) ?? "None")
                    detailRow(label: "Capture route", value: latestSession?.route.title ?? "No capture")
                    detailRow(label: "Analysis", value: analysisStateLabel)
                    detailRow(
                        label: "Evidence",
                        value: analyzedMetric?.validationGate.evidenceReference
                            ?? "Wellness estimate · formal validation pending"
                    )

                    Text(metric.isPosture
                        ? "This is a 2D observation of the pose visible in the saved front or side photo. It can change with stance and camera placement and does not diagnose a posture condition."
                        : "This approximate circumference combines your entered height with front and side person silhouettes. Clothing, stance, camera placement, and segmentation can change it; use the same setup and confirm important values with a tape.")
                        .font(BodyFont.text(13, .medium))
                        .foregroundStyle(Tokens.ink)
                        .lineSpacing(5)
                        .padding(17)
                        .axisAccentSurface(Module.body.accent.accent)

                    BodyPrimaryButton(title: "New body scan", action: onAdd)
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Tokens.bg)
    }

    private var measurementGuide: some View {
        VStack(spacing: 10) {
            Text("Measurement location guide")
                .font(BodyFont.display(18, .heavy))
                .foregroundStyle(Tokens.ink)
            GeometryReader { proxy in
                ZStack {
                    Image(systemName: "figure.arms.open")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Tokens.textMuted2.opacity(0.42))
                        .padding(.horizontal, 60)
                    Capsule()
                        .fill(Module.body.accent.deep)
                        .frame(width: proxy.size.width * 0.54, height: 5)
                        .position(x: proxy.size.width / 2, y: proxy.size.height * metric.locationFraction)
                }
            }
            .frame(height: 285)
            Text("Guide only · this is not a model of your body")
                .font(BodyFont.text(11.5, .semibold))
                .foregroundStyle(Tokens.textMuted2)
        }
        .padding(17)
        .frame(maxWidth: .infinity)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(metric.label) measurement location guide. This is not a model of your body.")
    }

    private func detailRow(label: String, value: String) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 5) {
                    Text(label)
                        .font(BodyFont.text(13.5, .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(value)
                        .font(BodyFont.text(13, .semibold))
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.leading)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(label)
                        .font(BodyFont.text(13.5, .bold))
                        .foregroundStyle(Tokens.ink)
                    Spacer(minLength: 10)
                    Text(value)
                        .font(BodyFont.text(13, .semibold))
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var analysisStateLabel: String {
        guard latestSession != nil else { return "No source capture" }
        guard let analyzedMetric else { return "Pending or unavailable" }
        if analyzedMetric.isEligibleForPresentation { return "Validated for display" }
        if analyzedMetric.isWellnessEstimatePresentable {
            return metric.isPosture ? "2D wellness observation" : "Approximate wellness estimate"
        }
        return "Unavailable from this capture"
    }

    private var statusCopy: String {
        guard latestSession != nil else {
            return "Make a Body check-in to create a source record. No value is estimated from an empty dashboard."
        }
        guard let analyzedMetric else {
            return "Analysis is still pending or unavailable for this saved capture."
        }
        if analyzedMetric.isEligibleForPresentation {
            return "This estimate passed the exact route and algorithm validation gate recorded below."
        }
        if analyzedMetric.isWellnessEstimatePresentable {
            return metric.isPosture
                ? "A Vision pose observation from the saved view. Compare only scans made in the same stance and camera setup."
                : "An approximate height-scaled silhouette estimate. It is useful for personal tracking but has not been proven equivalent to a tape measurement."
        }
        return analyzedMetric.withheldReasons.first?.bodyUserCopy
            ?? "The current algorithm has not passed route-specific validation, so its candidate stays private."
    }
}

// MARK: - Compatible comparison

struct BodyChangesScreen: View {
    let sessions: [BodyScanSession]
    let thumbnails: [UUID: UIImage]
    let thumbnailLoadFailures: Set<UUID>
    let onBack: () -> Void
    let onAdd: () -> Void
    let onOpenPhoto: (BodyPhotoSelection) -> Void
    let loadThumbnail: (BodyStoredFrame) async -> Void
    @State private var orientation: BodyOrientation = .front
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var availableOrientations: [BodyOrientation] {
        BodyOrientation.allCases.filter { angle in sessions.contains { $0.frame(for: angle) != nil } }
    }

    private var summary: BodyComparisonSummary {
        BodyComparisonEngine.summary(sessions: sessions, orientation: orientation)
    }

    var body: some View {
        VStack(spacing: 0) {
            BodyScreenHeader(title: "Body changes", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    if availableOrientations.isEmpty {
                        emptyComparison
                    } else {
                        BodyOrientationPicker(
                            orientations: availableOrientations,
                            selection: $orientation
                        )

                        comparisonPhotos

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Comparison status")
                                .font(BodyFont.display(17, .heavy))
                            Text(comparisonGuidance)
                                .font(BodyFont.text(13, .medium))
                                .foregroundStyle(Tokens.ink)
                                .lineSpacing(4)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .axisAccentSurface(Module.body.accent.accent)

                        Text("Axis can show same-angle photos even when routes differ. It will not label numeric change until compatible analysis versions and a route-specific minimum detectable change are established.")
                            .font(BodyFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                            .lineSpacing(4)
                    }
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Tokens.bg)
        .onChange(of: availableOrientations, initial: true) { _, available in
            if !available.contains(orientation), let first = available.first { orientation = first }
        }
    }

    @ViewBuilder
    private var comparisonPhotos: some View {
        let latest = session(id: summary.latestSessionID)
        let baseline = session(id: summary.baselineSessionID)
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                if let baseline, let frame = baseline.frame(for: orientation) {
                    comparisonButton(session: baseline, frame: frame, title: "Baseline", highlighted: false)
                }
                if let latest, let frame = latest.frame(for: orientation) {
                    comparisonButton(session: latest, frame: frame, title: baseline == nil ? orientation.label.capitalized : "Latest", highlighted: true)
                }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    if let baseline, let frame = baseline.frame(for: orientation) {
                        comparisonButton(session: baseline, frame: frame, title: "Baseline", highlighted: false)
                    }
                    if let latest, let frame = latest.frame(for: orientation) {
                        comparisonButton(session: latest, frame: frame, title: baseline == nil ? orientation.label.capitalized : "Latest", highlighted: true)
                    }
                }
                VStack(spacing: 12) {
                    if let baseline, let frame = baseline.frame(for: orientation) {
                        comparisonButton(session: baseline, frame: frame, title: "Baseline", highlighted: false)
                    }
                    if let latest, let frame = latest.frame(for: orientation) {
                        comparisonButton(session: latest, frame: frame, title: baseline == nil ? orientation.label.capitalized : "Latest", highlighted: true)
                    }
                }
            }
        }
    }

    private func comparisonButton(
        session: BodyScanSession,
        frame: BodyStoredFrame,
        title: String,
        highlighted: Bool
    ) -> some View {
        Button {
            onOpenPhoto(selection(for: session, frame: frame))
        } label: {
            BodyComparePhotoCard(
                image: thumbnails[frame.id],
                loadFailed: thumbnailLoadFailures.contains(frame.id),
                title: title,
                date: session.createdAt,
                route: session.route,
                highlighted: highlighted
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .task(id: frame.id) { await loadThumbnail(frame) }
        .accessibilityHint("Opens the full-resolution \(orientation.label) photo")
    }

    private var emptyComparison: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Module.body.accent.deep)
                .accessibilityHidden(true)
            Text("No photos to compare")
                .font(BodyFont.display(21, .heavy))
            Text("Save a guided photo set or full scan first.")
                .font(BodyFont.text(14, .medium))
                .foregroundStyle(Tokens.textMuted2)
            BodyPrimaryButton(title: "New body scan", action: onAdd)
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
    }

    private var comparisonGuidance: String {
        let messages = summary.reasons.prefix(2).map(\.guidance)
        return messages.isEmpty ? "Same-angle photo comparison is ready." : messages.joined(separator: " ")
    }

    private func session(id: UUID?) -> BodyScanSession? {
        guard let id else { return nil }
        return sessions.first { $0.id == id }
    }
}

// MARK: - Timeline

struct BodyTimelineScreen: View {
    let sessions: [BodyScanSession]
    let thumbnails: [UUID: UIImage]
    let thumbnailLoadFailures: Set<UUID>
    let onBack: () -> Void
    let onDataManagement: () -> Void
    let onOpenPhoto: (BodyPhotoSelection) -> Void
    let loadThumbnail: (BodyStoredFrame) async -> Void
    @State private var orientation: BodyOrientation = .front
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Item: Identifiable {
        let session: BodyScanSession
        let frame: BodyStoredFrame
        var id: UUID { frame.id }
    }

    private var availableOrientations: [BodyOrientation] {
        BodyOrientation.allCases.filter { angle in sessions.contains { $0.frame(for: angle) != nil } }
    }

    private var items: [Item] {
        sessions.compactMap { session in
            guard let frame = session.frame(for: orientation) else { return nil }
            return Item(session: session, frame: frame)
        }
    }

    private var summary: BodyComparisonSummary {
        BodyComparisonEngine.summary(sessions: sessions, orientation: orientation)
    }

    private var timelineColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 8),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                BodyBackButton(action: onBack)
                Text("Photo timeline")
                    .font(BodyFont.display(24, .heavy))
                    .foregroundStyle(Tokens.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Button(action: onDataManagement) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                        .frame(width: 48, height: 48)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 7.5))
                .accessibilityLabel("Body data and privacy")
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.vertical, 10)
            .frame(maxWidth: BodyLayout.readableMaxWidth)
            .frame(maxWidth: .infinity)

            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    if availableOrientations.isEmpty {
                        Text("Your saved Body photos will appear here after your first check-in.")
                            .font(BodyFont.text(14, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                            .lineSpacing(4)
                            .padding(20)
                            .frame(maxWidth: .infinity)
                            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
                    } else {
                        BodyOrientationPicker(
                            orientations: availableOrientations,
                            selection: $orientation
                        )

                        comparisonStrip

                        Text(summary.primaryGuidance)
                            .font(BodyFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.ink)
                            .lineSpacing(4)
                            .padding(15)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .axisAccentSurface(Module.body.accent.accent, radius: Tokens.rRow)

                        BodySectionLabel("All check-ins")
                        LazyVGrid(
                            columns: timelineColumns,
                            spacing: 10
                        ) {
                            ForEach(items) { item in
                                Button {
                                    onOpenPhoto(selection(for: item.session, frame: item.frame))
                                } label: {
                                    BodyTimelineThumbnail(
                                        image: thumbnails[item.frame.id],
                                        loadFailed: thumbnailLoadFailures.contains(item.frame.id),
                                        date: item.session.createdAt,
                                        route: item.session.route
                                    )
                                }
                                .buttonStyle(.plain)
                                .task(id: item.frame.id) { await loadThumbnail(item.frame) }
                                .accessibilityLabel("\(orientation.label.capitalized) photo, \(item.session.createdAt.formatted(date: .abbreviated, time: .omitted)), \(item.session.route.title)")
                                .accessibilityHint("Opens full-resolution photo")
                            }
                        }
                    }
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 4)
                .padding(.bottom, 28)
                .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Tokens.bg)
        .onChange(of: availableOrientations, initial: true) { _, available in
            if !available.contains(orientation), let first = available.first { orientation = first }
        }
    }

    @ViewBuilder
    private var comparisonStrip: some View {
        let baseline = item(sessionID: summary.baselineSessionID)
        let latest = item(sessionID: summary.latestSessionID)
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                if let baseline {
                    timelineComparisonButton(baseline, title: "Baseline", highlighted: false)
                }
                if let latest {
                    timelineComparisonButton(latest, title: baseline == nil ? orientation.label.capitalized : "Latest", highlighted: true)
                }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    if let baseline {
                        timelineComparisonButton(baseline, title: "Baseline", highlighted: false)
                    }
                    if let latest {
                        timelineComparisonButton(latest, title: baseline == nil ? orientation.label.capitalized : "Latest", highlighted: true)
                    }
                }
                VStack(spacing: 12) {
                    if let baseline {
                        timelineComparisonButton(baseline, title: "Baseline", highlighted: false)
                    }
                    if let latest {
                        timelineComparisonButton(latest, title: baseline == nil ? orientation.label.capitalized : "Latest", highlighted: true)
                    }
                }
            }
        }
    }

    private func timelineComparisonButton(_ item: Item, title: String, highlighted: Bool) -> some View {
        Button {
            onOpenPhoto(selection(for: item.session, frame: item.frame))
        } label: {
            BodyComparePhotoCard(
                image: thumbnails[item.frame.id],
                loadFailed: thumbnailLoadFailures.contains(item.frame.id),
                title: title,
                date: item.session.createdAt,
                route: item.session.route,
                highlighted: highlighted
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .task(id: item.frame.id) { await loadThumbnail(item.frame) }
        .accessibilityLabel("\(title), \(orientation.label) photo, \(item.session.createdAt.formatted(date: .abbreviated, time: .omitted)), \(item.session.route.title)")
        .accessibilityHint("Opens full-resolution photo")
    }

    private func item(sessionID: UUID?) -> Item? {
        guard let sessionID else { return nil }
        return items.first { $0.session.id == sessionID }
    }
}

private struct BodyComparePhotoCard: View {
    let image: UIImage?
    let loadFailed: Bool
    let title: String
    let date: Date
    let route: BodyCaptureRoute
    let highlighted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if loadFailed {
                    BodyPhotoUnavailablePlaceholder()
                } else {
                    Tokens.surface.overlay { ProgressView().tint(Module.body.accent.accent) }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 218)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text(title)
                .font(BodyFont.text(12.5, .bold))
                .foregroundStyle(highlighted ? Module.body.accent.deep : Tokens.ink)
            Text(date.formatted(date: .abbreviated, time: .omitted))
                .font(BodyFont.text(11.5, .semibold))
                .foregroundStyle(Tokens.textMuted2)
            Text(route.title)
                .font(BodyFont.text(10.5, .bold))
                .foregroundStyle(highlighted ? Tokens.ink : Tokens.textMuted2)
                .padding(.horizontal, 9)
                .frame(minHeight: 28)
                .background(highlighted ? Module.body.accent.tint : Tokens.surface, in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct BodyTimelineThumbnail: View {
    let image: UIImage?
    let loadFailed: Bool
    let date: Date
    let route: BodyCaptureRoute

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if loadFailed {
                    BodyPhotoUnavailablePlaceholder()
                } else {
                    Tokens.bg.overlay { ProgressView().tint(Module.body.accent.accent) }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 160)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
            Text(date.formatted(date: .abbreviated, time: .omitted))
                .font(BodyFont.text(11.5, .bold))
                .foregroundStyle(Tokens.ink)
            Text(route.title)
                .font(BodyFont.text(10.5, .semibold))
                .foregroundStyle(Tokens.textMuted2)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

// MARK: - Full-resolution photo viewer

struct BodyFullPhotoScreen: View {
    let selection: BodyPhotoSelection
    let image: UIImage?
    let isFullResolution: Bool
    let loadFailed: Bool
    let onBack: () -> Void
    let loadImage: () async -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 7.5))
                .accessibilityLabel("Back")
                VStack(alignment: .leading, spacing: 2) {
                    Text(selection.frame.orientation.label.capitalized)
                        .font(BodyFont.display(20, .heavy))
                        .foregroundStyle(.white)
                    Text(selection.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(BodyFont.text(11.5, .semibold))
                        .foregroundStyle(Tokens.onInk)
                }
                Spacer()
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.vertical, 8)

            ZStack {
                Tokens.cameraBg
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel(
                            "\(isFullResolution ? "Full-resolution" : "Preview") \(selection.frame.orientation.label) Body photo"
                        )

                    if !isFullResolution {
                        VStack {
                            Spacer()
                            photoLoadStatus
                                .padding(.bottom, 18)
                        }
                    }
                } else if loadFailed {
                    photoLoadFailure
                } else {
                    ProgressView("Loading protected photo…")
                        .font(BodyFont.text(13.5, .semibold))
                        .foregroundStyle(.white)
                        .tint(Module.body.accent.accent)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text("\(selection.route.title) · \(isFullResolution ? "original pixels" : "protected preview") · stored on this iPhone")
                .font(BodyFont.text(11.5, .semibold))
                .foregroundStyle(Tokens.onInk)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
        }
        .safeAreaPadding(.top, 4)
        .safeAreaPadding(.bottom, 8)
        .background(Tokens.cameraBg)
        .toolbar(.hidden, for: .tabBar)
        .task(id: selection.frame.id) { await loadImage() }
    }

    @ViewBuilder
    private var photoLoadStatus: some View {
        if loadFailed {
            Button {
                Task { await loadImage() }
            } label: {
                Label("Original unavailable · Retry", systemImage: "arrow.clockwise")
                    .font(BodyFont.text(12.5, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
        } else {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text("Loading original…")
                    .font(BodyFont.text(12.5, .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 46)
            .background(.black.opacity(0.84), in: Capsule())
            .accessibilityElement(children: .combine)
        }
    }

    private var photoLoadFailure: some View {
        VStack(spacing: 13) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 32, weight: .semibold))
            Text("Photo unavailable")
                .font(BodyFont.display(20, .heavy))
            Text("The protected original could not be opened. Your timeline record has not been changed.")
                .font(BodyFont.text(13, .medium))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
            Button("Retry") {
                Task { await loadImage() }
            }
            .font(BodyFont.text(14, .bold))
            .frame(minWidth: 128, minHeight: 48)
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .tint(Module.body.accent.accent)
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: 330)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Shared helpers

private struct BodyScreenHeader: View {
    let title: String
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            BodyBackButton(action: onBack)
            Text(title)
                .font(BodyFont.display(24, .heavy))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Tokens.screenPad)
        .padding(.vertical, 10)
        .frame(maxWidth: BodyLayout.readableMaxWidth)
        .frame(maxWidth: .infinity)
        .background(Tokens.bg)
    }
}

private struct BodyOrientationPicker: View {
    let orientations: [BodyOrientation]
    @Binding var selection: BodyOrientation
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                Picker("Photo angle", selection: $selection) {
                    ForEach(orientations) { angle in
                        Text(angle.label.capitalized).tag(angle)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            } else {
                Picker("Photo angle", selection: $selection) {
                    ForEach(orientations) { angle in
                        Text(angle.label.capitalized).tag(angle)
                    }
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 44)
            }
        }
    }
}

private struct BodyBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 48, height: 48)
                .contentShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: 7.5))
        .accessibilityLabel("Back")
    }
}

private func selection(for session: BodyScanSession, frame: BodyStoredFrame) -> BodyPhotoSelection {
    BodyPhotoSelection(
        sessionID: session.id,
        createdAt: session.createdAt,
        route: session.route,
        frame: frame
    )
}

private extension BodyDashboardMetric {
    func analyzedMetric(in session: BodyScanSession?) -> BodyAnalyzedMetric? {
        session?.analysis?.metrics.first { $0.metricID == analysisID }
    }

    func presentableValue(in session: BodyScanSession?) -> String? {
        guard let result = analyzedMetric(in: session),
              result.isEligibleForPresentation || result.isWellnessEstimatePresentable,
              let candidate = result.candidate,
              candidate.value.isFinite else { return nil }
        switch candidate.unit {
        case .centimeters:
            return "\(candidate.value.formatted(.number.precision(.fractionLength(1)))) cm"
        case .ratio:
            return candidate.value.formatted(.number.precision(.fractionLength(3)))
        case .degrees:
            return "\(candidate.value.formatted(.number.precision(.fractionLength(1))))°"
        case .percentBodyHeight:
            return "\(candidate.value.formatted(.number.precision(.fractionLength(1))))% height"
        }
    }
}

private extension BodyMetricWithheldReason {
    var bodyUserCopy: String {
        switch self {
        case .sourcePayloadIncomplete:
            "Part of the saved capture is unavailable, so analysis was withheld."
        case .captureQualityRejected:
            "At least one saved view did not pass the capture-quality gate."
        case .captureQualityUnavailable:
            "This capture predates the current quality evidence format."
        case .missingRequiredView:
            "A required angle is missing from this capture set."
        case .missingRequiredLandmarks:
            "The required anatomical landmarks were not confidently visible."
        case .missingHeightPrior:
            "Enter your height before a full scan so Axis can scale silhouette measurements."
        case .analysisNotImplemented:
            "A circumference extractor is not implemented for this measurement."
        case .algorithmNotValidated:
            "The algorithm has not completed its documented validation study."
        case .algorithmFailedValidation:
            "The algorithm did not pass its validation threshold."
        case .sourceRouteNotValidated:
            "The algorithm was not validated for this camera or depth route."
        case .belowValidatedInputConfidence:
            "The input confidence is below the validated operating range."
        }
    }
}
