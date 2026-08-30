import SwiftUI
import UniformTypeIdentifiers

// MARK: - You domain

/// Stable domain identifiers. The UI-only `Module` type intentionally stays
/// out of persisted profile data.
enum AxisModuleID: String, Codable {
    case body
    case face
}

enum AxisFocusID: String, Codable, CaseIterable, Identifiable {
    case skinClarity
    case toneAndTexture
    case facialDefinition
    case strengthAndDefinition
    case posture
    case consistency

    var id: String { rawValue }

    var title: String {
        switch self {
        case .skinClarity: return "Skin clarity"
        case .toneAndTexture: return "Tone and texture"
        case .facialDefinition: return "Facial definition"
        case .strengthAndDefinition: return "Strength and definition"
        case .posture: return "Posture"
        case .consistency: return "Build consistency"
        }
    }

    var detail: String {
        switch self {
        case .skinClarity: return "Watch blemishes, redness, and recovery"
        case .toneAndTexture: return "Notice changes in evenness and texture"
        case .facialDefinition: return "Follow visible shape and definition"
        case .strengthAndDefinition: return "Track changes in body composition"
        case .posture: return "Build a more consistent posture baseline"
        case .consistency: return "Make regular check-ins the priority"
        }
    }

    var symbol: String {
        switch self {
        case .skinClarity: return "sparkles"
        case .toneAndTexture: return "circle.lefthalf.filled"
        case .facialDefinition: return "face.smiling"
        case .strengthAndDefinition: return "figure.strengthtraining.traditional"
        case .posture: return "figure.stand"
        case .consistency: return "calendar.badge.checkmark"
        }
    }

    var module: AxisModuleID? {
        switch self {
        case .skinClarity, .toneAndTexture, .facialDefinition: return .face
        case .strengthAndDefinition, .posture: return .body
        case .consistency: return nil
        }
    }
}

enum AxisUnitSystem: String, Codable, CaseIterable, Identifiable {
    case metric
    case imperial

    var id: String { rawValue }
    var title: String { self == .metric ? "Metric" : "Imperial" }
    var detail: String { self == .metric ? "Kilograms and centimetres" : "Pounds, feet, and inches" }
}

private enum AxisHeightDisplay {
    static func summary(centimeters: Double?, units: AxisUnitSystem) -> String {
        guard let centimeters else { return "Height not set" }
        switch units {
        case .metric:
            return "\(centimeters.formatted(.number.precision(.fractionLength(0...1)))) cm"
        case .imperial:
            let totalInches = max(0, Int((centimeters / 2.54).rounded()))
            return "\(totalInches / 12) ft \(totalInches % 12) in"
        }
    }

    static func imperialParts(centimeters: Double?) -> (feet: String, inches: String) {
        guard let centimeters else { return ("", "") }
        let totalInches = max(0, Int((centimeters / 2.54).rounded()))
        return (String(totalInches / 12), String(totalInches % 12))
    }
}

struct AxisRoutine: Codable, Equatable {
    /// Body does not yet expose a durable scan model, so this is an explicit
    /// preference boundary rather than a dependency on Body-owned code.
    var bodyCadenceDays: Int = 14

    private enum CodingKeys: String, CodingKey { case bodyCadenceDays }

    init(bodyCadenceDays: Int = 14) {
        self.bodyCadenceDays = bodyCadenceDays
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        bodyCadenceDays = try values.decodeIfPresent(Int.self, forKey: .bodyCadenceDays) ?? 14
    }
}

struct AxisProfile: Codable, Equatable {
    static let currentVersion = 2

    var version: Int = currentVersion
    var displayName: String = ""
    var primaryFocus: AxisFocusID?
    var secondaryFocuses: [AxisFocusID] = []
    var unitSystem: AxisUnitSystem = .metric
    /// Canonical account-level height. Display units are a You preference;
    /// Body snapshots this value when a new capture begins.
    var heightCentimeters: Double?
    var routine = AxisRoutine()

    private enum CodingKeys: String, CodingKey {
        case version, displayName, primaryFocus, secondaryFocuses, unitSystem, heightCentimeters, routine
    }

    init(
        version: Int = currentVersion,
        displayName: String = "",
        primaryFocus: AxisFocusID? = nil,
        secondaryFocuses: [AxisFocusID] = [],
        unitSystem: AxisUnitSystem = .metric,
        heightCentimeters: Double? = nil,
        routine: AxisRoutine = AxisRoutine()
    ) {
        self.version = version
        self.displayName = displayName
        self.primaryFocus = primaryFocus
        self.secondaryFocuses = secondaryFocuses
        self.unitSystem = unitSystem
        self.heightCentimeters = heightCentimeters
        self.routine = routine
    }

    /// Profile preferences must never make the scan history unreadable. Decode
    /// missing or retired preference values to safe defaults rather than
    /// failing the entire account document.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? values.decodeIfPresent(Int.self, forKey: .version)) ?? 1
        displayName = (try? values.decodeIfPresent(String.self, forKey: .displayName)) ?? ""

        let primaryRaw = try? values.decodeIfPresent(String.self, forKey: .primaryFocus)
        primaryFocus = primaryRaw.flatMap(AxisFocusID.init(rawValue:))

        let secondaryRaw = (try? values.decodeIfPresent([String].self, forKey: .secondaryFocuses)) ?? []
        secondaryFocuses = secondaryRaw.compactMap(AxisFocusID.init(rawValue:))

        let unitsRaw = try? values.decodeIfPresent(String.self, forKey: .unitSystem)
        unitSystem = unitsRaw.flatMap(AxisUnitSystem.init(rawValue:)) ?? .metric
        heightCentimeters = try? values.decodeIfPresent(Double.self, forKey: .heightCentimeters)
        routine = (try? values.decodeIfPresent(AxisRoutine.self, forKey: .routine)) ?? AxisRoutine()
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(version, forKey: .version)
        try values.encode(displayName, forKey: .displayName)
        try values.encodeIfPresent(primaryFocus?.rawValue, forKey: .primaryFocus)
        try values.encode(secondaryFocuses.map(\.rawValue), forKey: .secondaryFocuses)
        try values.encode(unitSystem.rawValue, forKey: .unitSystem)
        try values.encodeIfPresent(heightCentimeters, forKey: .heightCentimeters)
        try values.encode(routine, forKey: .routine)
    }

    func normalized() -> AxisProfile {
        var copy = self
        copy.version = Self.currentVersion
        copy.displayName = String(
            displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60)
        )
        if let height = copy.heightCentimeters,
           (!height.isFinite || !(80 ... 250).contains(height)) {
            copy.heightCentimeters = nil
        }

        if copy.primaryFocus == nil, let promoted = copy.secondaryFocuses.first {
            copy.primaryFocus = promoted
            copy.secondaryFocuses.removeFirst()
        }

        var seen = Set<AxisFocusID>()
        copy.secondaryFocuses = secondaryFocuses.filter { focus in
            guard focus != copy.primaryFocus, !seen.contains(focus) else { return false }
            seen.insert(focus)
            return true
        }
        return copy
    }
}

enum AxisProfileStore {
    static func load(from vault: AccountStore) async throws -> AxisProfile {
        (try await vault.loadData().profile ?? AxisProfile()).normalized()
    }

    static func save(_ profile: AxisProfile, in vault: AccountStore) async throws {
        let normalized = profile.normalized()
        try await vault.updateData { data in
            data.setProfile(normalized)
        }
    }

    /// Routine edits affect the real per-tracker Face cadence and the stored
    /// Body preference in one account-store transaction.
    static func saveRoutine(
        _ profile: AxisProfile,
        faceCadences: [String: Int],
        in vault: AccountStore
    ) async throws {
        let normalized = profile.normalized()
        try await vault.updateData { data in
            data.setProfile(normalized)
            for index in data.targets.indices {
                if let days = faceCadences[data.targets[index].id] {
                    data.targets[index].cadenceDays = days
                }
            }
        }
    }
}

enum YouDestination: Hashable {
    case editProfile
    case editFocus
    case manageRoutine
    case units
    case comparison
    case storedData
    case backup
    case settings
    case security
}

// MARK: - You root

struct ProfileView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var path: [YouDestination] = []
    @State private var profile = AxisProfile()
    @State private var faceTargets: [FaceTarget] = []
    @State private var modelKeyConfigured = false
    @State private var diskUsage: Int64 = 0
    @State private var loaded = false
    @State private var loadError: String?

    var body: some View {
        NavigationStack(path: $path) {
            Screen {
                header

                if let loadError {
                    YouInlineMessage(
                        symbol: "exclamationmark.triangle.fill",
                        text: loadError,
                        actionTitle: "Try again"
                    ) {
                        Task { await reload() }
                    }
                }

                if loaded {
                    profileHeader
                    focusSection
                    routineSection
                    personalizationSection
                    dataSection
                } else {
                    Card {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Loading your preferences…")
                                .font(YouFont.body())
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: YouDestination.self, destination: destination)
            .task { await reload() }
            .onAppear {
                guard loaded else { return }
                Task { await refreshMetadata() }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Overline("Axis", tint: Tokens.ink)
                Text("You")
                    .font(YouFont.display(34, relativeTo: .largeTitle))
                    .tracking(-0.7)
                    .foregroundStyle(Tokens.ink)
            }
            Spacer()
            Button { path.append(.settings) } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 44, height: 44)
                    .background(Tokens.surface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
    }

    private var profileHeader: some View {
        Button { path.append(.editProfile) } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            profileAvatar
                            Spacer()
                            disclosureIndicator
                        }
                        profileHeaderText
                    }
                } else {
                    HStack(spacing: 15) {
                        profileAvatar
                        profileHeaderText
                        Spacer(minLength: 8)
                        disclosureIndicator
                    }
                }
            }
            .padding(18)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(effectiveDisplayName.isEmpty ? "Set up your profile" : "Edit profile for \(effectiveDisplayName)")
    }

    private var focusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Your focus")
            Button { path.append(.editFocus) } label: {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                focusIcon
                                Spacer()
                                disclosureIndicator
                            }
                            focusText
                        }
                    } else {
                        HStack(spacing: 14) {
                            focusIcon
                            focusText
                            Spacer(minLength: 8)
                            disclosureIndicator
                        }
                    }
                }
                .padding(16)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your focus")
            .accessibilityValue("\(profile.primaryFocus?.title ?? "Not set"). \(focusSupportingText)")
        }
    }

    private var profileAvatar: some View {
        Text(initials)
            .font(YouFont.display(20, relativeTo: .title2))
            .foregroundStyle(.white)
            .frame(width: 58, height: 58)
            .background(Tokens.ink, in: Circle())
            .accessibilityHidden(true)
    }

    private var profileHeaderText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(effectiveDisplayName.isEmpty ? "Make Axis yours" : effectiveDisplayName)
                .font(YouFont.title())
                .foregroundStyle(Tokens.ink)
            Text(effectiveDisplayName.isEmpty
                 ? "Add your name and choose what matters most."
                 : "Profile details")
                .font(YouFont.caption())
                .foregroundStyle(Tokens.textMuted2)
                .multilineTextAlignment(.leading)
        }
    }

    private var focusIcon: some View {
        Image(systemName: profile.primaryFocus?.symbol ?? "scope")
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(Tokens.ink)
            .frame(width: 42, height: 42)
            .background(Tokens.bg, in: Circle())
            .accessibilityHidden(true)
    }

    private var focusText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(profile.primaryFocus?.title ?? "Choose your main focus")
                .font(YouFont.rowTitle())
                .foregroundStyle(Tokens.ink)
            Text(focusSupportingText)
                .font(YouFont.caption())
                .foregroundStyle(Tokens.textMuted2)
                .multilineTextAlignment(.leading)
        }
    }

    private var disclosureIndicator: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Tokens.textFaint)
            .accessibilityHidden(true)
    }

    private var routineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Your routine")
            YouGroup {
                YouRowButton(
                    symbol: "face.smiling",
                    title: "Face check-ins",
                    subtitle: faceRoutineDetail,
                    action: { path.append(.manageRoutine) }
                )
                YouDivider()
                YouRowButton(
                    symbol: "figure.stand",
                    title: "Body scans",
                    subtitle: "Preferred: \(intervalLabel(profile.routine.bodyCadenceDays))",
                    action: { path.append(.manageRoutine) }
                )
            }
        }
    }

    private var personalizationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Personalization")
            YouGroup {
                YouRowButton(
                    symbol: "ruler",
                    title: "Units and measurements",
                    value: "\(profile.unitSystem.title) · \(AxisHeightDisplay.summary(centimeters: profile.heightCentimeters, units: profile.unitSystem))",
                    action: { path.append(.units) }
                )
                YouDivider()
                YouRowButton(
                    symbol: "wand.and.stars",
                    title: "Model comparisons",
                    value: modelKeyConfigured ? "Configured" : "Set up",
                    action: { path.append(.comparison) }
                )
            }
        }
    }

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Data & privacy")
            YouGroup {
                YouRowButton(
                    symbol: "internaldrive",
                    title: "Photos and stored data",
                    value: formatBytes(diskUsage),
                    action: { path.append(.storedData) }
                )
                YouDivider()
                YouRowButton(
                    symbol: "arrow.up.doc",
                    title: "Backup and restore",
                    subtitle: "Export or restore Face history",
                    action: { path.append(.backup) }
                )
            }
        }
    }

    @ViewBuilder
    private func destination(_ destination: YouDestination) -> some View {
        switch destination {
        case .editProfile:
            EditProfileView(profile: editProfileDraft, onSave: saveProfile)
        case .editFocus:
            EditFocusView(profile: profile, onSave: saveProfile)
        case .manageRoutine:
            ManageRoutineView(
                profile: profile,
                targets: faceTargets,
                onSave: saveRoutine
            )
        case .units:
            UnitsSettingsView(profile: profile, onSave: saveProfile)
        case .comparison:
            ComparisonSettingsView()
        case .storedData:
            StoredDataView()
        case .backup:
            BackupSettingsView()
        case .settings:
            YouSettingsView(path: $path)
        case .security:
            AccountSettingsView()
        }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.store else {
            loaded = true
            loadError = "Your private record is not available right now."
            return
        }
        do {
            profile = try await AxisProfileStore.load(from: vault)
            faceTargets = try await FaceStore.listTargets(in: vault)
            modelKeyConfigured = !(try await FaceStore.apiKey(in: vault)).isEmpty
            diskUsage = await vault.diskUsage()
            loadError = nil
        } catch {
            loadError = "Your preferences could not be loaded."
        }
        loaded = true
    }

    @MainActor
    private func refreshMetadata() async {
        guard let vault = model.store else { return }
        modelKeyConfigured = !((try? await FaceStore.apiKey(in: vault)) ?? "").isEmpty
        faceTargets = (try? await FaceStore.listTargets(in: vault)) ?? faceTargets
        diskUsage = await vault.diskUsage()
    }

    @MainActor
    private func saveProfile(_ updated: AxisProfile) async -> Bool {
        guard let vault = model.store else { return false }
        do {
            try await AxisProfileStore.save(updated, in: vault)
            profile = updated.normalized()
            loadError = nil
            return true
        } catch {
            loadError = "Your changes could not be saved."
            return false
        }
    }

    @MainActor
    private func saveRoutine(_ updated: AxisProfile, _ cadences: [String: Int]) async -> Bool {
        guard let vault = model.store else { return false }
        do {
            try await AxisProfileStore.saveRoutine(updated, faceCadences: cadences, in: vault)
            profile = updated.normalized()
            faceTargets = try await FaceStore.listTargets(in: vault)
            loadError = nil
            return true
        } catch {
            loadError = "Your routine could not be saved."
            return false
        }
    }

    private var initials: String {
        let words = effectiveDisplayName.split(separator: " ")
        let letters = words.prefix(2).compactMap(\.first)
        return letters.isEmpty ? "Y" : String(letters).uppercased()
    }

    private var effectiveDisplayName: String {
        profile.displayName
    }

    private var editProfileDraft: AxisProfile {
        profile
    }

    private var focusSupportingText: String {
        guard profile.primaryFocus != nil else {
            return "Tell Axis what it should prioritize for you."
        }
        guard !profile.secondaryFocuses.isEmpty else {
            return "Your primary priority"
        }
        return "Also: " + profile.secondaryFocuses.map(\.title).joined(separator: ", ")
    }

    private var faceRoutineDetail: String {
        guard !faceTargets.isEmpty else { return "Set when you create a Face tracker" }
        let intervals = Set(faceTargets.map { ($0.cadenceDays ?? defaultCadenceDays) })
        guard intervals.count == 1, let days = intervals.first else { return "Varies by tracker" }
        return intervalLabel(days)
    }
}

// MARK: - Profile editors

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AxisProfile
    @State private var saving = false
    @State private var errorText: String?
    let onSave: (AxisProfile) async -> Bool

    init(profile: AxisProfile, onSave: @escaping (AxisProfile) async -> Bool) {
        _draft = State(initialValue: profile)
        self.onSave = onSave
    }

    var body: some View {
        Screen {
            Text("The basics")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Only add details that make Axis feel more personal. You can leave your name blank.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            FieldCard(label: "What should Axis call you?", footnote: "Stored in this account’s protected record on this device.") {
                TextField(
                    "Your name",
                    text: Binding(
                        get: { draft.displayName },
                        set: { draft.displayName = String($0.prefix(60)) }
                    )
                )
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
            }

            DarkButton(title: saving ? "Saving…" : "Save profile") {
                Task { await save() }
            }
            .disabled(saving)

            if let errorText {
                Text(errorText)
                    .font(YouFont.caption())
                    .foregroundStyle(.red)
            }
        }
        .youNavigationTitle("Edit profile")
    }

    @MainActor
    private func save() async {
        saving = true
        if await onSave(draft) {
            dismiss()
        } else {
            errorText = "Your profile could not be saved. Try again."
        }
        saving = false
    }
}

struct EditFocusView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AxisProfile
    @State private var saving = false
    @State private var errorText: String?
    let onSave: (AxisProfile) async -> Bool

    init(profile: AxisProfile, onSave: @escaping (AxisProfile) async -> Bool) {
        _draft = State(initialValue: profile)
        self.onSave = onSave
    }

    var body: some View {
        Screen {
            Text("Choose your focus")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Your primary focus tells Axis what matters most. Add up to two supporting priorities.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            SectionLabel("Primary")
            YouGroup {
                ForEach(Array(AxisFocusID.allCases.enumerated()), id: \.element.id) { index, focus in
                    FocusChoiceRow(
                        focus: focus,
                        selected: draft.primaryFocus == focus,
                        accessory: .radio
                    ) {
                        if draft.primaryFocus != focus {
                            draft.primaryFocus = focus
                            draft.secondaryFocuses.removeAll { $0 == focus }
                        }
                    }
                    if index < AxisFocusID.allCases.count - 1 { YouDivider() }
                }
            }

            SectionLabel("Also important")
            YouGroup {
                let available = AxisFocusID.allCases.filter { $0 != draft.primaryFocus }
                ForEach(Array(available.enumerated()), id: \.element.id) { index, focus in
                    FocusChoiceRow(
                        focus: focus,
                        selected: draft.secondaryFocuses.contains(focus),
                        accessory: .check
                    ) {
                        toggleSecondary(focus)
                    }
                    if index < available.count - 1 { YouDivider() }
                }
            }

            if draft.secondaryFocuses.count >= 2 {
                Text("Two supporting priorities selected. Remove one to choose another.")
                    .font(YouFont.caption())
                    .foregroundStyle(Tokens.textMuted2)
            }

            DarkButton(title: saving ? "Saving…" : "Save priorities") {
                Task { await save() }
            }
            .disabled(saving)

            if let errorText {
                Text(errorText).font(YouFont.caption()).foregroundStyle(.red)
            }
        }
        .youNavigationTitle("Your focus")
    }

    private func toggleSecondary(_ focus: AxisFocusID) {
        if let index = draft.secondaryFocuses.firstIndex(of: focus) {
            draft.secondaryFocuses.remove(at: index)
        } else if draft.secondaryFocuses.count < 2 {
            draft.secondaryFocuses.append(focus)
        }
    }

    @MainActor
    private func save() async {
        saving = true
        if await onSave(draft) {
            dismiss()
        } else {
            errorText = "Your priorities could not be saved. Try again."
        }
        saving = false
    }
}

private enum FocusAccessory { case radio, check }

private struct FocusChoiceRow: View {
    let focus: AxisFocusID
    let selected: Bool
    let accessory: FocusAccessory
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: focus.symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 34)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(focus.title)
                        .font(YouFont.rowTitle())
                        .foregroundStyle(Tokens.ink)
                    Text(focus.detail)
                        .font(YouFont.caption())
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: selectionSymbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(selected ? Tokens.ink : Tokens.textFaint)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(focus.title)
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var accessibilityValue: String {
        let state: String
        switch (accessory, selected) {
        case (.radio, true): state = "Selected as primary focus"
        case (.radio, false): state = "Not selected as primary focus"
        case (.check, true): state = "Selected as a supporting focus"
        case (.check, false): state = "Not selected as a supporting focus"
        }
        return "\(focus.detail). \(state)"
    }

    private var selectionSymbol: String {
        switch (accessory, selected) {
        case (.radio, true): return "largecircle.fill.circle"
        case (.radio, false): return "circle"
        case (.check, true): return "checkmark.circle.fill"
        case (.check, false): return "circle"
        }
    }
}

struct ManageRoutineView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var draft: AxisProfile
    @State private var faceChoices: [String: CadenceChoice]
    @State private var saving = false
    @State private var errorText: String?
    let targets: [FaceTarget]
    let onSave: (AxisProfile, [String: Int]) async -> Bool

    init(
        profile: AxisProfile,
        targets: [FaceTarget],
        onSave: @escaping (AxisProfile, [String: Int]) async -> Bool
    ) {
        _draft = State(initialValue: profile)
        _faceChoices = State(initialValue: Dictionary(uniqueKeysWithValues: targets.map {
            ($0.id, choiceForDays($0.cadenceDays))
        }))
        self.targets = targets
        self.onSave = onSave
    }

    var body: some View {
        Screen {
            Text("Set your rhythm")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Routine is the schedule you intend to follow. Today will tell you when something actually needs attention.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            SectionLabel("Face check-ins")
            if targets.isEmpty {
                Card {
                    Text("You’ll choose a cadence when you create your first Face tracker.")
                        .font(YouFont.body())
                        .foregroundStyle(Tokens.textMuted2)
                }
            } else {
                YouGroup {
                    ForEach(Array(targets.enumerated()), id: \.element.id) { index, target in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(target.label)
                                .font(YouFont.rowTitle())
                                .foregroundStyle(Tokens.ink)
                            if dynamicTypeSize.isAccessibilitySize {
                                Picker("Cadence for \(target.label)", selection: choiceBinding(for: target)) {
                                    ForEach(CadenceChoice.allCases) { choice in
                                        Text(choice.rawValue).tag(choice)
                                    }
                                }
                                .pickerStyle(.menu)
                            } else {
                                Picker("Cadence for \(target.label)", selection: choiceBinding(for: target)) {
                                    ForEach(CadenceChoice.allCases) { choice in
                                        Text(choice.rawValue).tag(choice)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        if index < targets.count - 1 { YouDivider() }
                    }
                }
            }

            SectionLabel("Body scans")
            YouGroup {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Preferred scan cadence")
                        .font(YouFont.rowTitle())
                        .foregroundStyle(Tokens.ink)
                    if dynamicTypeSize.isAccessibilitySize {
                        Picker("Body scan cadence", selection: $draft.routine.bodyCadenceDays) {
                            Text("Weekly").tag(7)
                            Text("Every 2 weeks").tag(14)
                            Text("Monthly").tag(30)
                        }
                        .pickerStyle(.menu)
                    } else {
                        Picker("Body scan cadence", selection: $draft.routine.bodyCadenceDays) {
                            Text("Weekly").tag(7)
                            Text("2 weeks").tag(14)
                            Text("Monthly").tag(30)
                        }
                        .pickerStyle(.segmented)
                    }
                    Text("This saves your preferred rhythm; it doesn’t schedule Body reminders yet.")
                        .font(YouFont.caption())
                        .foregroundStyle(Tokens.textMuted2)
                }
                .padding(16)
            }

            DarkButton(title: saving ? "Saving…" : "Save routine") {
                Task { await save() }
            }
            .disabled(saving)

            if let errorText {
                Text(errorText).font(YouFont.caption()).foregroundStyle(.red)
            }
        }
        .youNavigationTitle("Your routine")
    }

    private func choiceBinding(for target: FaceTarget) -> Binding<CadenceChoice> {
        Binding(
            get: { faceChoices[target.id] ?? choiceForDays(target.cadenceDays) },
            set: { faceChoices[target.id] = $0 }
        )
    }

    @MainActor
    private func save() async {
        saving = true
        let days = faceChoices.mapValues(daysForChoice)
        if await onSave(draft, days) {
            dismiss()
        } else {
            errorText = "Your routine could not be saved. Try again."
        }
        saving = false
    }
}

struct UnitsSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AxisProfile
    @State private var centimetersText: String
    @State private var feetText: String
    @State private var inchesText: String
    @State private var saving = false
    @State private var errorText: String?
    @FocusState private var focusedHeightField: HeightField?
    let onSave: (AxisProfile) async -> Bool

    init(profile: AxisProfile, onSave: @escaping (AxisProfile) async -> Bool) {
        let normalized = profile.normalized()
        let imperial = AxisHeightDisplay.imperialParts(centimeters: normalized.heightCentimeters)
        _draft = State(initialValue: normalized)
        _centimetersText = State(initialValue: normalized.heightCentimeters?.formatted(
            .number.precision(.fractionLength(0...1))
        ) ?? "")
        _feetText = State(initialValue: imperial.feet)
        _inchesText = State(initialValue: imperial.inches)
        self.onSave = onSave
    }

    var body: some View {
        Screen {
            Text("Measurements that feel familiar")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Save your preferred units and optional height once. New Body captures will use the height stored here.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            YouGroup {
                ForEach(Array(AxisUnitSystem.allCases.enumerated()), id: \.element.id) { index, units in
                    Button {
                        selectUnitSystem(units)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(units.title).font(YouFont.rowTitle()).foregroundStyle(Tokens.ink)
                                Text(units.detail).font(YouFont.caption()).foregroundStyle(Tokens.textMuted2)
                            }
                            Spacer()
                            Image(systemName: draft.unitSystem == units ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(draft.unitSystem == units ? Tokens.ink : Tokens.textFaint)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(units.title)
                    .accessibilityValue("\(units.detail). \(draft.unitSystem == units ? "Selected" : "Not selected")")
                    .accessibilityAddTraits(draft.unitSystem == units ? .isSelected : [])
                    if index < AxisUnitSystem.allCases.count - 1 { YouDivider() }
                }
            }

            SectionLabel("Height")
            FieldCard(
                label: "Your height · optional",
                footnote: "Stored in this account’s protected profile. Each new Body capture keeps its own snapshot."
            ) {
                heightEditor
            }

            if hasHeightInput {
                TextButton(title: "Clear height") {
                    clearHeight()
                }
            }

            DarkButton(title: saving ? "Saving…" : "Save measurements") {
                Task { await save() }
            }
            .disabled(saving)

            if let errorText {
                Text(errorText).font(YouFont.caption()).foregroundStyle(.red)
            }
        }
        .youNavigationTitle("Measurements")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedHeightField = nil }
                    .font(YouFont.rowTitle())
            }
        }
    }

    @ViewBuilder
    private var heightEditor: some View {
        if draft.unitSystem == .metric {
            HStack(spacing: 10) {
                TextField("175", text: $centimetersText)
                    .keyboardType(.decimalPad)
                    .focused($focusedHeightField, equals: .centimeters)
                    .accessibilityLabel("Height in centimeters")
                Text("cm")
                    .font(YouFont.body())
                    .foregroundStyle(Tokens.textMuted2)
                    .accessibilityHidden(true)
            }
        } else {
            HStack(spacing: 14) {
                HStack(spacing: 7) {
                    TextField("5", text: $feetText)
                        .keyboardType(.numberPad)
                        .focused($focusedHeightField, equals: .feet)
                        .accessibilityLabel("Height in feet")
                    Text("ft")
                        .font(YouFont.body())
                        .foregroundStyle(Tokens.textMuted2)
                        .accessibilityHidden(true)
                }
                HStack(spacing: 7) {
                    TextField("9", text: $inchesText)
                        .keyboardType(.decimalPad)
                        .focused($focusedHeightField, equals: .inches)
                        .accessibilityLabel("Remaining height in inches")
                    Text("in")
                        .font(YouFont.body())
                        .foregroundStyle(Tokens.textMuted2)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var hasHeightInput: Bool {
        !centimetersText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !feetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !inchesText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private enum HeightField: Hashable {
        case centimeters, feet, inches
    }

    private enum ParsedHeight {
        case value(Double?)
        case invalid
    }

    private func parsedHeight(for units: AxisUnitSystem) -> ParsedHeight {
        switch units {
        case .metric:
            let value = centimetersText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return .value(nil) }
            let normalized = value.replacingOccurrences(of: ",", with: ".")
            guard let centimeters = Double(normalized),
                  centimeters.isFinite,
                  (80 ... 250).contains(centimeters) else { return .invalid }
            return .value(centimeters)
        case .imperial:
            let feet = feetText.trimmingCharacters(in: .whitespacesAndNewlines)
            let inches = inchesText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !feet.isEmpty || !inches.isEmpty else { return .value(nil) }
            let feetValue = feet.isEmpty ? 0 : Int(feet)
            let inchesValue = inches.isEmpty
                ? 0
                : Double(inches.replacingOccurrences(of: ",", with: "."))
            guard let feetValue,
                  let inchesValue,
                  feetValue >= 0,
                  inchesValue.isFinite,
                  (0 ..< 12).contains(inchesValue) else { return .invalid }
            let centimeters = (Double(feetValue) * 12 + inchesValue) * 2.54
            guard (80 ... 250).contains(centimeters) else { return .invalid }
            return .value(centimeters)
        }
    }

    private func selectUnitSystem(_ units: AxisUnitSystem) {
        guard units != draft.unitSystem else { return }
        switch parsedHeight(for: draft.unitSystem) {
        case let .value(height):
            draft.heightCentimeters = height
            draft.unitSystem = units
            synchronizeHeightFields()
            errorText = nil
        case .invalid:
            errorText = "Fix or clear your height before changing units."
        }
    }

    private func synchronizeHeightFields() {
        centimetersText = draft.heightCentimeters?.formatted(
            .number.precision(.fractionLength(0...1))
        ) ?? ""
        let imperial = AxisHeightDisplay.imperialParts(centimeters: draft.heightCentimeters)
        feetText = imperial.feet
        inchesText = imperial.inches
    }

    private func clearHeight() {
        draft.heightCentimeters = nil
        centimetersText = ""
        feetText = ""
        inchesText = ""
        errorText = nil
        focusedHeightField = nil
    }

    @MainActor
    private func save() async {
        switch parsedHeight(for: draft.unitSystem) {
        case let .value(height):
            draft.heightCentimeters = height
        case .invalid:
            errorText = draft.unitSystem == .metric
                ? "Enter a height from 80 to 250 centimeters, or leave it blank."
                : "Enter a height from about 2 ft 8 in to 8 ft 2 in, or leave it blank."
            return
        }

        saving = true
        if await onSave(draft) {
            dismiss()
        } else {
            errorText = "Your measurements could not be saved. Try again."
        }
        saving = false
    }
}

// MARK: - Settings and data

struct YouSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var path: [YouDestination]

    var body: some View {
        Screen {
            Text("Settings")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)

            SectionLabel("Account")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(model.currentUser?.displayName ?? "Axis account")
                        .font(YouFont.rowTitle())
                        .foregroundStyle(Tokens.ink)
                    if let email = model.currentUser?.email {
                        Text(email)
                            .font(YouFont.caption())
                            .foregroundStyle(Tokens.textMuted2)
                    }
                    TextButton(title: "Sign out") { model.signOut() }
                }
            }

            SectionLabel("Personalization")
            YouGroup {
                YouRowButton(symbol: "wand.and.stars", title: "Model comparisons") {
                    path.append(.comparison)
                }
            }

            SectionLabel("Your data")
            YouGroup {
                YouRowButton(symbol: "internaldrive", title: "Photos and stored data") {
                    path.append(.storedData)
                }
                YouDivider()
                YouRowButton(symbol: "arrow.up.doc", title: "Backup and restore") {
                    path.append(.backup)
                }
            }

            SectionLabel("Account management")
            YouGroup {
                YouRowButton(symbol: "person.crop.circle", title: "Manage account") {
                    path.append(.security)
                }
            }

            Text(appVersionText)
                .font(YouFont.caption())
                .foregroundStyle(Tokens.textFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 8)
        }
        .youNavigationTitle("Settings")
    }

    private var appVersionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Axis \(version) (\(build))"
    }
}

struct ComparisonSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var storedKey = ""
    @State private var keyDraft = ""
    @State private var keyNote: String?
    var showsDismissButton = false

    var body: some View {
        Screen {
            Text("Model comparisons")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Axis can send the two photos needed for a Face comparison to Google’s Gemini model. Your key stays in this account’s protected record on this device.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    if storedKey.isEmpty {
                        FieldCard(label: "Gemini API key") {
                            SecureField("Paste your key", text: $keyDraft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                        DarkButton(title: "Save key") { Task { await commitKey() } }
                            .disabled(keyDraft.isEmpty)
                    } else {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Gemini API key").font(YouFont.rowTitle())
                                Text(maskKey(storedKey)).font(YouFont.caption()).foregroundStyle(Tokens.textMuted2)
                            }
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Tokens.ink)
                                .accessibilityHidden(true)
                        }
                        TextButton(title: "Remove key", role: .destructive) {
                            Task { await removeKey() }
                        }
                    }

                    if let keyNote {
                        Text(keyNote)
                            .font(YouFont.caption())
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }

            Text("Create a key in Google AI Studio. Face check-ins are still saved when no key is configured, but Axis cannot compare them.")
                .font(YouFont.caption())
                .foregroundStyle(Tokens.textFaint)
        }
        .youNavigationTitle("Model comparisons")
        .toolbar {
            if showsDismissButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task { await reload() }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.store else { return }
        storedKey = (try? await FaceStore.apiKey(in: vault)) ?? ""
    }

    @MainActor
    private func commitKey() async {
        guard let vault = model.store else { return }
        guard looksLikeApiKey(keyDraft) else {
            keyNote = "That does not look like a key. Paste the whole thing, with no spaces."
            return
        }
        do {
            try await FaceStore.saveApiKey(keyDraft, in: vault)
            storedKey = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            keyDraft = ""
            keyNote = "Key saved in this account’s protected record."
        } catch {
            keyNote = "The key could not be saved. Try again."
        }
    }

    @MainActor
    private func removeKey() async {
        guard let vault = model.store else { return }
        do {
            try await FaceStore.saveApiKey("", in: vault)
            storedKey = ""
            keyNote = "Key removed. New check-ins will be saved but not compared."
        } catch {
            keyNote = "The key could not be removed. Try again."
        }
    }
}

struct StoredDataView: View {
    @EnvironmentObject private var model: AppModel
    @State private var diskUsage: Int64 = 0

    var body: some View {
        Screen {
            Text("Your data stays close")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)

            Card(style: .ink) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(formatBytes(diskUsage))
                        .font(YouFont.display(30, relativeTo: .largeTitle))
                    Text("stored on this device")
                        .font(YouFont.caption())
                        .foregroundStyle(Tokens.onInk.opacity(0.75))
                }
            }

            SectionLabel("What is stored")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    DataFact(symbol: "photo.on.rectangle", text: "Your saved check-in photographs")
                    DataFact(symbol: "chart.line.uptrend.xyaxis", text: "Check-in results and history")
                    DataFact(symbol: "person.text.rectangle", text: "Your profile and preferences")
                }
            }

            SectionLabel("Where it goes")
            Card {
                Text("Your record and saved photos live in this account’s protected storage on this device. During a model comparison, only the photos needed for that comparison are sent to Google’s Gemini service. Axis does not upload your local history to its own server.")
                    .font(YouFont.body())
                    .foregroundStyle(Tokens.textMuted2)
            }
        }
        .youNavigationTitle("Stored data")
        .task {
            guard let store = model.store else { return }
            diskUsage = await store.diskUsage()
        }
    }
}

private struct DataFact: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tokens.textMuted2)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text).font(YouFont.body()).foregroundStyle(Tokens.ink)
        }
    }
}

/// Wraps raw JSON `Data` so SwiftUI's `.fileExporter` can hand it to the
/// system share sheet. `BackupManager` already produced the bytes.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct BackupSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var exportDocument: BackupDocument?
    @State private var showingExporter = false
    @State private var showingImporter = false
    @State private var backupNote: String?

    var body: some View {
        Screen {
            Text("Keep a portable copy")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Export Face trackers, check-ins, and photographs as readable JSON, or add history from an earlier backup.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            DarkButton(title: "Export Face history") {
                Task { await exportBackup() }
            }
            QuietButton(title: "Restore from a backup") {
                showingImporter = true
            }

            if let backupNote {
                Card {
                    Text(backupNote)
                        .font(YouFont.caption())
                        .foregroundStyle(Tokens.textMuted2)
                }
            }

            Text("Exported backup files are not encrypted. Keep them somewhere you trust. Profile preferences and your model key are not included.")
                .font(YouFont.caption())
                .foregroundStyle(Tokens.textFaint)
        }
        .youNavigationTitle("Backup and restore")
        .fileExporter(
            isPresented: $showingExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: BackupManager.filename()
        ) { result in
            if case .failure = result {
                backupNote = "The backup was prepared, but it was not saved."
            }
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
            Task { await handleImport(result) }
        }
    }

    @MainActor
    private func exportBackup() async {
        guard let vault = model.store else { return }
        do {
            let backup = try await BackupManager.build(from: vault)
            let data = try Json.encoder.encode(backup)
            exportDocument = BackupDocument(data: data)
            showingExporter = true
            backupNote = "Prepared \(backup.checkIns.count) check-ins and \(backup.photos.count) photos."
        } catch {
            backupNote = "The backup could not be created."
        }
    }

    @MainActor
    private func handleImport(_ result: Result<URL, Error>) async {
        guard let vault = model.store else { return }
        do {
            let url = try result.get()
            let backup = try await Task.detached(priority: .userInitiated) {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                return try BackupManager.parse(Data(contentsOf: url))
            }.value
            let outcome = try await BackupManager.restore(backup, into: vault)
            backupNote = outcome.checkIns == 0 && outcome.targets == 0
                ? "Everything in that backup was already here. Nothing changed."
                : "Restored \(outcome.targets) trackers and \(outcome.checkIns) check-ins."
        } catch {
            backupNote = (error as? LocalizedError)?.errorDescription ?? "That backup could not be read."
        }
    }
}

struct AccountSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirmDeletion = false
    @State private var deleting = false
    @State private var errorText: String?

    var body: some View {
        Screen {
            Text("Control your account")
                .font(YouFont.display(28, relativeTo: .title))
                .foregroundStyle(Tokens.ink)
            Text("Signing out leaves this account’s local record on the device. Deleting the account permanently removes both the account and its local Axis data.")
                .font(YouFont.body())
                .foregroundStyle(Tokens.textMuted2)

            DarkButton(title: "Sign out") { model.signOut() }
                .disabled(deleting || model.accountOperationInProgress)

            SectionLabel("Danger zone")
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    if confirmDeletion {
                        Text("This permanently deletes your Axis account and all of its local data. The current export preserves Face history only; Body scans, profile preferences, and the model key cannot be restored.")
                            .font(YouFont.caption())
                            .foregroundStyle(.red)
                        TextButton(
                            title: deleting ? "Deleting…" : "Delete my Axis account",
                            role: .destructive
                        ) {
                            Task { await deleteAccount() }
                        }
                        .disabled(deleting || model.accountOperationInProgress)
                        TextButton(title: "Keep my account") { confirmDeletion = false }
                            .disabled(deleting || model.accountOperationInProgress)
                    } else {
                        TextButton(title: "Delete account", role: .destructive) {
                            confirmDeletion = true
                        }
                        .disabled(model.accountOperationInProgress)
                    }

                    if let errorText {
                        Text(errorText)
                            .font(YouFont.caption())
                            .foregroundStyle(.red)
                    }
                }
            }
        }
        .youNavigationTitle("Account")
    }

    @MainActor
    private func deleteAccount() async {
        deleting = true
        errorText = nil
        if !(await model.deleteAccount()), let deletionError = model.lastError {
            errorText = deletionError
        }
        deleting = false
    }
}

// MARK: - You components

private enum YouFont {
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom(AxisFont.displayFamily, size: size, relativeTo: style)
    }

    static func title() -> Font {
        .custom("InstrumentSans-SemiBold", size: 19, relativeTo: .title3)
    }

    static func rowTitle() -> Font {
        .custom("InstrumentSans-SemiBold", size: 16, relativeTo: .body)
    }

    static func body() -> Font {
        .custom(AxisFont.textFamily, size: 15, relativeTo: .body)
    }

    static func caption() -> Font {
        .custom(AxisFont.textFamily, size: 13, relativeTo: .caption)
    }
}

private struct YouGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct YouDivider: View {
    var body: some View {
        Rectangle()
            .fill(Tokens.hairline)
            .frame(height: 1)
            .padding(.leading, 62)
            .accessibilityHidden(true)
    }
}

private struct YouRowButton: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let symbol: String
    let title: String
    var subtitle: String?
    var value: String?
    let action: () -> Void

    init(
        symbol: String,
        title: String,
        subtitle: String? = nil,
        value: String? = nil,
        action: @escaping () -> Void
    ) {
        self.symbol = symbol
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textMuted2)
                    .frame(width: 32, height: 32)
                    .background(Tokens.bg, in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(YouFont.rowTitle())
                        .foregroundStyle(Tokens.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(YouFont.caption())
                            .foregroundStyle(Tokens.textMuted2)
                            .multilineTextAlignment(.leading)
                    }
                    if dynamicTypeSize.isAccessibilitySize, let value {
                        Text(value)
                            .font(YouFont.caption())
                            .foregroundStyle(Tokens.textMuted2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                if !dynamicTypeSize.isAccessibilitySize, let value {
                    Text(value)
                        .font(YouFont.caption())
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.trailing)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Tokens.textFaint)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        [subtitle, value]
            .compactMap { $0 }
            .joined(separator: ". ")
    }
}

private struct YouInlineMessage: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let symbol: String
    let text: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    message
                    retryButton
                }
            } else {
                HStack(spacing: 10) {
                    message
                    Spacer()
                    retryButton
                }
            }
        }
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
    }

    private var message: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            Text(text)
                .font(YouFont.caption())
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var retryButton: some View {
        Button(actionTitle, action: action)
            .font(YouFont.caption())
            .foregroundStyle(Tokens.ink)
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }
}

private extension View {
    func youNavigationTitle(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
    }
}

func intervalLabel(_ days: Int) -> String {
    switch days {
    case 1: return "Daily"
    case 7: return "Every week"
    case 14: return "Every 2 weeks"
    case 30: return "Every month"
    default: return "Every \(days) days"
    }
}

func formatBytes(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    return formatter.string(fromByteCount: bytes)
}
