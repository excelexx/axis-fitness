import SwiftUI

private struct TrackerRow: Identifiable {
    var target: FaceTarget
    var checkIns: [FaceCheckIn]
    var headlineText: String
    var cadenceInfo: CadenceInfo
    var id: String { target.id }

    var latest: FaceCheckIn? { checkIns.last }
}

private struct LocalHistoryFailure: View {
    let message: String
    let retry: () -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Local history unavailable")
                    .font(AxisFont.display(18, .heavy))
                Text(message)
                    .font(AxisFont.text(13, .medium))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again", action: retry)
                    .font(AxisFont.text(13.5, .bold))
                    .foregroundStyle(accent.deep)
                    .frame(minWidth: 96, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
            }
        }
    }
}

/// Which slice of the trackers a list is showing.
///
/// Today answers "what should I do now"; the module tab answers "what am I
/// watching". Same rows, different question, so the same list serves both
/// rather than two screens drifting apart.
enum TrackerScope {
    case due, all

    var title: String { self == .due ? "Today" : "Face" }
    var module: Module { self == .due ? .body : .face }
}

struct TrackerListView: View {
    let scope: TrackerScope
    @Binding var goalCreationRequested: Bool

    @EnvironmentObject private var model: AppModel
    @State private var rows: [TrackerRow] = []
    @State private var loaded = false
    @State private var loadError: String?
    @State private var showingCreateGoal = false
    @State private var scanTargetId: String?
    @State private var showingScanTargetPicker = false
    @State private var showingNoGoalAlert = false
    @State private var latestSkinCode: String?

    private var visible: [TrackerRow] {
        scope == .all ? rows : rows.filter { $0.cadenceInfo.state != .waiting }
    }

    var body: some View {
        NavigationStack {
            Screen {
                Overline("Axis", tint: scope.module.accent.deep)
                ScreenTitle(scope.title)

                // Skin analysis answers a different question from a tracker:
                // what the skin is like, rather than whether one goal changed.
                if scope == .all {
                    faceActions

                    NavigationLink {
                        SkinView()
                    } label: {
                        skinCard
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens your skin type, readings and routine")
                }

                if !loaded {
                    ProgressView("Opening Face history…")
                        .font(AxisFont.text(13, .medium))
                        .frame(maxWidth: .infinity, minHeight: 96)
                } else if let loadError {
                    LocalHistoryFailure(message: loadError) {
                        Task { await reload() }
                    }
                } else if rows.isEmpty {
                    emptyState
                } else if visible.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Nothing due")
                                .font(AxisFont.display(18, .heavy))
                            Text("Everything you are watching has been checked in recently. Coming back too soon mostly produces \u{201c}no change\u{201d}.")
                                .font(AxisFont.text(13, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                } else {
                    ForEach(visible) { row in
                        NavigationLink {
                            FaceCheckView(targetId: row.target.id, onChanged: reload)
                        } label: {
                            trackerCard(row)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(row.target.label), \(row.cadenceInfo.label)")
                        .accessibilityHint("Opens the scan history and check-in camera")
                    }
                }
            }
            .navigationBarHidden(true)
            .fullScreenCover(isPresented: $showingCreateGoal) {
                CreateFaceGoalView { _ in
                    reload()
                }
            }
            .navigationDestination(item: $scanTargetId) { targetId in
                FaceCheckView(targetId: targetId, onChanged: reload)
            }
            .confirmationDialog(
                "Choose a goal to scan",
                isPresented: $showingScanTargetPicker,
                titleVisibility: .visible
            ) {
                ForEach(rows) { row in
                    Button(row.target.label) {
                        scanTargetId = row.target.id
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your new photo will be added to the goal you choose.")
            }
            .alert("Set a goal first", isPresented: $showingNoGoalAlert) {
                Button("Set a goal") { showingCreateGoal = true }
                Button("Not now", role: .cancel) {}
            } message: {
                Text("A scan needs a goal so Axis knows which progress history it belongs to.")
            }
            .task { await reload() }
            .refreshable { await reload() }
        }
        .module(scope.module)
        .onChange(of: goalCreationRequested, initial: true) { _, requested in
            if requested { consumeGoalCreationRequest() }
        }
    }

    private var skinCard: some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Skin analysis")
                    .font(AxisFont.display(20, .heavy))
                Text(skinSubtitle)
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
        }
    }

    private var skinSubtitle: String {
        guard let code = latestSkinCode else {
            return "No reading yet — scan on bare skin to build one"
        }
        return "\(code) · type, fourteen readings and a plan"
    }

    private var faceActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 11) {
                scanAction
                goalAction
            }

            VStack(spacing: 10) {
                scanAction
                goalAction
            }
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .contain)
    }

    private var scanAction: some View {
        Button(action: startScan) {
            HStack(spacing: 9) {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .heavy))
                    .frame(width: 34, height: 34)
                Text("New scan")
                    .font(AxisFont.text(14, .bold))
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 11)
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .tint(Module.face.accent.accent)
        .disabled(!loaded || loadError != nil)
        .accessibilityLabel("New Face scan")
        .accessibilityHint("Choose the goal this scan should update")
    }

    private var goalAction: some View {
        Button {
            showingCreateGoal = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "scope")
                    .font(.system(size: 15, weight: .bold))
                Text("Set a goal")
                    .font(AxisFont.text(14, .bold))
            }
            .foregroundStyle(Module.face.accent.deep)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 11)
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .disabled(!loaded || loadError != nil)
        .accessibilityHint("Creates something new to track without opening the camera")
    }

    private func startScan() {
        switch rows.count {
        case 0:
            showingNoGoalAlert = true
        case 1:
            scanTargetId = rows[0].target.id
        default:
            showingScanTargetPicker = true
        }
    }

    private func consumeGoalCreationRequest() {
        guard goalCreationRequested else { return }
        goalCreationRequested = false
        showingCreateGoal = true
    }

    private func trackerCard(_ row: TrackerRow) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.target.label)
                        .font(AxisFont.display(20, .heavy))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if row.cadenceInfo.state != .waiting {
                        Chip(row.cadenceInfo.state == .noBaseline ? "Start" : "Due")
                    }
                }
                Text(row.headlineText)
                    .font(AxisFont.text(13.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if row.cadenceInfo.state == .waiting {
                    Text(row.cadenceInfo.label)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textFaint)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Set a goal, then add your first scan")
                        .font(AxisFont.display(20, .heavy))
                    Text("Choose something specific, such as acne or under-eye puffiness. Your first scan becomes the reference, and every later one is compared against it.")
                        .font(AxisFont.text(13.5, .medium))
                }
            }
        }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.store else {
            loadError = "This account's local record is unavailable."
            loaded = true
            return
        }
        loaded = false
        loadError = nil
        do {
            let targets = try await FaceStore.listTargets(in: vault)
            var built: [TrackerRow] = []
            for target in targets {
                let checkIns = try await FaceStore.listCheckIns(targetId: target.id, in: vault)
                built.append(TrackerRow(
                    target: target,
                    checkIns: checkIns,
                    headlineText: headline(for: checkIns, label: target.label),
                    cadenceInfo: cadence(for: target, checkIns: checkIns, now: Date())
                ))
            }
            rows = built.sorted { byUrgency($0.cadenceInfo, $1.cadenceInfo) }
            latestSkinCode = try await SkinStore.latest(in: vault)?.code
            loadError = nil
            loaded = true
        } catch {
            loadError = error.localizedDescription
            loaded = true
        }
    }

    private func reload() {
        Task { await reload() }
    }
}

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

    init(onCreated: @escaping (String) -> Void) {
        self.onCreated = onCreated
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.bg.ignoresSafeArea()

                Screen {
                    HStack {
                        GlassIconButton(
                            systemName: "chevron.left",
                            accessibilityLabel: "Close new goal"
                        ) {
                            dismiss()
                        }
                        .disabled(isSaving)

                        Spacer()
                    }

                    Overline("Face goal", tint: Module.face.accent.deep)
                    ScreenTitle("Track something new")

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
            .accessibilityLabel("Type of Face goal")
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
                .accessibilityLabel("Face goal")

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
                    .accessibilityLabel("Finish editing Face goal")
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
                let target = FaceStore.createTarget(
                    label: label,
                    goal: .decrease,
                    cadenceDays: daysForChoice(cadence),
                    category: category
                )
                try await FaceStore.saveTarget(target, in: store)
                onCreated(target.id)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
