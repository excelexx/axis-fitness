import ImageIO
import SwiftUI
import UIKit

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
    @Binding var skinAnalysisRequested: Bool

    @EnvironmentObject private var model: AppModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var rows: [TrackerRow] = []
    @State private var loaded = false
    @State private var loadError: String?
    @State private var showingCreateGoal = false
    @State private var scanTargetId: String?
    @State private var showingScanTargetPicker = false
    @State private var showingSkinScan = false
    @State private var showingHarvestAsk = false
    @State private var showingHarvestWriteError = false
    @State private var harvestWriteError: String?
    @State private var harvestRetryForever: Bool?
    @State private var faceScreenVisible = false
    @State private var pendingSkinScroll = false
    @State private var dashboardPanel: FaceDashboardPanel = .stats
    @State private var skinReading: SkinAnalysisResult?
    @State private var latestSkinProfile: SkinProfile?
    @State private var skinHistory: [SkinProfile] = []
    @State private var skinLoaded = false
    @State private var skinLoadError: String?
    @State private var photoThumbnails: [String: UIImage] = [:]
    @State private var photoThumbnailFailures: Set<String> = []
    @State private var loadingPhotoThumbnailIDs: Set<String> = []

    private var visible: [TrackerRow] {
        scope == .all ? rows : rows.filter { $0.cadenceInfo.state != .waiting }
    }

    private var photoColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 10),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    private var photoItems: [FaceDashboardPhotoItem] {
        let items = rows.flatMap { row in
            row.checkIns.map { checkIn in
                FaceDashboardPhotoItem(
                    targetID: row.target.id,
                    targetLabel: row.target.label,
                    checkIn: checkIn
                )
            }
        }
        return Array(
            items.sorted {
                if $0.checkIn.at != $1.checkIn.at {
                    return $0.checkIn.at > $1.checkIn.at
                }
                return $0.checkIn.id > $1.checkIn.id
            }
            .prefix(2)
        )
    }

    // Laid out to match the Body dashboard rather than wrapped in `Screen`:
    // same 18/112 gutters so the minimizing tab bar clears the last card, and
    // the same title → actions → sections order, so crossing between the two
    // module tabs does not read as crossing between two apps.
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(scope.title)
                        .font(AxisFont.display(31, .heavy))
                        .tracking(-0.5)
                        .foregroundStyle(Tokens.ink)
                        .accessibilityAddTraits(.isHeader)

                    if scope == .all {
                        FaceDashboardActions(
                            enabled: loaded && loadError == nil,
                            onNewScan: startScan,
                            onSetGoal: { showingCreateGoal = true }
                        )
                    }

                    dashboardContent
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 18)
                .padding(.bottom, 112)
                .frame(maxWidth: Tokens.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .background(Tokens.bg)
                .scrollDismissesKeyboard(.interactively)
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
                    "Start a new scan",
                    isPresented: $showingScanTargetPicker,
                    titleVisibility: .visible
                ) {
                    Button("Skin analysis · 3 angles") {
                        showingSkinScan = true
                    }
                    .disabled(model.skinAnalysis.phase.isRunning)
                    ForEach(rows) { row in
                        Button("Face · \(row.target.label)") {
                            scanTargetId = row.target.id
                        }
                    }
                    if rows.isEmpty {
                        Button("Set a Face goal") {
                            showingCreateGoal = true
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Choose a three-angle skin reading or add a photo to one Face goal.")
                }
                .fullScreenCover(isPresented: $showingSkinScan) {
                    SkinScanView()
                }
                .confirmationDialog(
                    NoiseHarvest.askTitle,
                    isPresented: $showingHarvestAsk,
                    titleVisibility: .visible
                ) {
                    Button("Take a second photo") {
                        guard !model.skinAnalysis.phase.isRunning else { return }
                        showingSkinScan = true
                    }
                    Button(NoiseHarvest.askDecline) {
                        Task { await declineHarvest(forever: false) }
                    }
                    Button(NoiseHarvest.askDeclineForever) {
                        Task { await declineHarvest(forever: true) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text(NoiseHarvest.askBody)
                }
                .alert("Couldn’t save that choice", isPresented: $showingHarvestWriteError) {
                    Button("Try again") {
                        guard let forever = harvestRetryForever else { return }
                        Task { await declineHarvest(forever: forever) }
                    }
                    Button("Not now", role: .cancel) {}
                } message: {
                    Text(harvestWriteError ?? "Your local record could not be updated. Try again.")
                }
                .task {
                    await reload()
                    presentPendingHarvestAsk()
                }
                .refreshable { await reload() }
                .onReceive(model.skinAnalysis.$completionRevision.dropFirst()) { _ in
                    if faceScreenVisible { presentPendingHarvestAsk() }
                    Task { await reloadSkin() }
                }
                .onAppear {
                    faceScreenVisible = true
                    presentPendingHarvestAsk()
                }
                .onDisappear { faceScreenVisible = false }
                .onChange(of: skinAnalysisRequested, initial: true) { _, requested in
                    guard requested else { return }
                    consumeSkinAnalysisRequest()
                    scrollToSkinDashboard(using: proxy)
                }
                .onChange(of: loaded) { _, nowLoaded in
                    guard nowLoaded, pendingSkinScroll else { return }
                    scrollToSkinDashboard(using: proxy)
                }
            }
        }
        .module(scope.module)
        .onChange(of: goalCreationRequested, initial: true) { _, requested in
            if requested { consumeGoalCreationRequest() }
        }
    }

    @ViewBuilder
    private var dashboardContent: some View {
        if scope == .all {
            faceDashboardContent
        } else {
            todayContent
        }
    }

    @ViewBuilder
    private var faceDashboardContent: some View {
        if !loaded {
            loadingContent
        } else {
            if let loadError {
                LocalHistoryFailure(message: loadError) {
                    Task { await reload() }
                }
            } else if rows.isEmpty {
                SectionLabel("Active goals")
                FaceDashboardNoDataCard(
                    title: "No goals yet",
                    detail: "Set a specific Face goal to start a photo progress history.",
                    systemImage: "scope"
                )
            } else {
                goalSummary
            }

            FaceSkinDashboard(
                panel: $dashboardPanel,
                reading: skinReading,
                latestScanResult: model.skinAnalysis.lastResult,
                profile: latestSkinProfile,
                history: skinHistory,
                loaded: skinLoaded,
                loadError: skinLoadError,
                photoCollections: photoCollections,
                vault: model.store,
                skinScanEnabled: !model.skinAnalysis.phase.isRunning,
                onSkinScan: {
                    guard !model.skinAnalysis.phase.isRunning else { return }
                    showingSkinScan = true
                },
                onSkinDataChanged: reload
            )
            .id("face-skin-dashboard")
        }
    }

    @ViewBuilder
    private var todayContent: some View {
        if !loaded {
            loadingContent
        } else if let loadError {
            LocalHistoryFailure(message: loadError) {
                Task { await reload() }
            }
        } else if rows.isEmpty {
            emptyState
        } else if visible.isEmpty {
            FaceDashboardNoDataCard(
                title: "Nothing due",
                detail: "Everything you are watching has been checked in recently. Coming back too soon mostly produces \u{201c}no change\u{201d}.",
                systemImage: "checkmark.circle"
            )
        } else {
            goalSummary
            SectionLabel("Photos")
            photoSummary
        }
    }

    private var photoCollections: [FacePhotoCollection] {
        rows.map {
            FacePhotoCollection(target: $0.target, checkIns: $0.checkIns)
        }
    }

    private func startScan() {
        showingScanTargetPicker = true
    }

    private func consumeGoalCreationRequest() {
        guard goalCreationRequested else { return }
        goalCreationRequested = false
        showingCreateGoal = true
    }

    private func consumeSkinAnalysisRequest() {
        guard skinAnalysisRequested else { return }
        skinAnalysisRequested = false
        dashboardPanel = .stats
        pendingSkinScroll = true
        presentPendingHarvestAsk()
    }

    private func scrollToSkinDashboard(using proxy: ScrollViewProxy) {
        guard scope == .all, loaded else {
            pendingSkinScroll = true
            return
        }
        pendingSkinScroll = false
        Task { @MainActor in
            await Task.yield()
            withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo("face-skin-dashboard", anchor: .top)
            }
        }
    }

    private func presentPendingHarvestAsk() {
        guard faceScreenVisible,
              model.skinAnalysis.lastResult?.harvestAsk == true else { return }
        showingHarvestAsk = true
    }

    private func declineHarvest(forever: Bool) async {
        guard let vault = model.store else {
            harvestRetryForever = forever
            harvestWriteError = "This account’s local record is unavailable right now."
            showingHarvestWriteError = true
            return
        }
        do {
            if forever {
                try await NoiseStore.optOut(in: vault)
            } else {
                try await NoiseStore.declineAsk(in: vault)
            }
            harvestRetryForever = nil
            harvestWriteError = nil
            model.skinAnalysis.clearHarvestAsk()
        } catch {
            harvestRetryForever = forever
            harvestWriteError = "Axis could not save that choice to your local record."
            showingHarvestWriteError = true
        }
    }

    private var loadingContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Loading your protected Face history…")
                .font(AxisFont.text(13.5, .medium))
                .foregroundStyle(Tokens.textMuted2)
            FaceDashboardLoadingCard()
            SectionLabel("Active goals")
            FaceDashboardLoadingCard(compact: true)
            SectionLabel("Photos")
            FaceDashboardLoadingCard(compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading your protected Face history")
    }

    private var goalSummary: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(visible.count == 1 ? "Active goal" : "Active goals")

            ForEach(visible) { row in
                NavigationLink {
                    FaceCheckView(targetId: row.target.id, onChanged: reload)
                } label: {
                    FaceDashboardGoalCard(row: row)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Active goal, \(row.target.label)")
                .accessibilityValue(row.headlineText)
                .accessibilityHint("Opens the scan history and check-in camera")
            }
        }
    }

    @ViewBuilder
    private var photoSummary: some View {
        if photoItems.isEmpty {
            FaceDashboardNoDataCard(
                title: "No photos yet",
                detail: "Open an active goal and take its first scan to create a reference photo.",
                systemImage: "photo"
            )
        } else {
            LazyVGrid(columns: photoColumns, spacing: 10) {
                ForEach(Array(photoItems.enumerated()), id: \.element.id) { index, item in
                    Button {
                        scanTargetId = item.targetID
                    } label: {
                        FaceDashboardPhotoCard(
                            image: photoThumbnails[item.checkIn.blobId],
                            loadFailed: photoThumbnailFailures.contains(item.checkIn.blobId),
                            title: item.targetLabel,
                            detail: photoDetail(for: item.checkIn),
                            highlighted: index == 0
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        "\(item.targetLabel), \(photoDetail(for: item.checkIn))"
                    )
                    .accessibilityHint("Opens this goal's Face history and photo timeline")
                    .task(id: item.checkIn.blobId) {
                        await loadPhotoThumbnail(for: item.checkIn)
                    }
                }
            }
        }
    }

    private func photoDetail(for checkIn: FaceCheckIn) -> String {
        let kind = checkIn.seq == 0 ? "Baseline" : "Check-in \(checkIn.seq + 1)"
        return "\(kind) · \(checkIn.at.formatted(date: .abbreviated, time: .omitted))"
    }

    @ViewBuilder
    private var emptyState: some View {
        FaceDashboardNoDataCard(
            title: "No tracking data yet",
            detail: "Set a goal, then add your first progress scan. The first photo becomes your reference for later comparisons.",
            systemImage: "face.smiling"
        )
        SectionLabel("Active goals")
        FaceDashboardNoDataCard(
            title: "No goals yet",
            detail: "Choose something specific, such as acne or under-eye puffiness, to start tracking.",
            systemImage: "scope"
        )
        SectionLabel("Photos")
        FaceDashboardNoDataCard(
            title: "No photos yet",
            detail: "Your saved Face progress photos will appear here after your first scan.",
            systemImage: "photo"
        )
    }

    @MainActor
    private func loadPhotoThumbnail(for checkIn: FaceCheckIn) async {
        let blobID = checkIn.blobId
        if photoThumbnails[blobID] != nil {
            photoThumbnailFailures.remove(blobID)
            return
        }
        guard loadingPhotoThumbnailIDs.insert(blobID).inserted else { return }
        defer { loadingPhotoThumbnailIDs.remove(blobID) }

        photoThumbnailFailures.remove(blobID)
        guard let vault = model.store else {
            photoThumbnailFailures.insert(blobID)
            return
        }

        do {
            guard let data = try await vault.getBlob(id: blobID),
                  !Task.isCancelled,
                  let image = faceDashboardThumbnail(from: data),
                  rows.contains(where: { row in
                      row.checkIns.contains { $0.blobId == blobID }
                  }) else {
                if !Task.isCancelled {
                    photoThumbnailFailures.insert(blobID)
                }
                return
            }
            photoThumbnails[blobID] = image
        } catch {
            if !Task.isCancelled {
                photoThumbnailFailures.insert(blobID)
            }
        }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.store else {
            loadError = "This account's local record is unavailable."
            loaded = true
            skinLoadError = "This account's local skin history is unavailable."
            skinLoaded = true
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
            // Only the cards still on screen are worth holding decoded selfies
            // for; anything that fell out of the top two is dropped rather than
            // kept in memory.
            let recentBlobIDs = Set(photoItems.map { $0.checkIn.blobId })
            photoThumbnails = photoThumbnails.filter { recentBlobIDs.contains($0.key) }
            photoThumbnailFailures.formIntersection(recentBlobIDs)
            loadError = nil
            loaded = true
        } catch {
            loadError = error.localizedDescription
            loaded = true
        }
        await reloadSkin()
    }

    @MainActor
    private func reloadSkin() async {
        guard let vault = model.store else {
            skinLoadError = "This account's local skin history is unavailable."
            skinLoaded = true
            return
        }

        skinLoaded = false
        skinLoadError = nil
        do {
            let history = try await SkinStore.history(in: vault)
            let preferences = try await SkinStore.preferences(in: vault)
            let tunedModel = try await SkinStore.model(in: vault)
            skinHistory = history
            latestSkinProfile = history.last
            skinReading = history.last.map {
                SkinAnalysis.rebuild(
                    from: $0,
                    preferences: preferences,
                    model: tunedModel
                )
            }
        } catch {
            skinLoadError = error.localizedDescription
        }
        skinLoaded = true
    }

    private func reload() {
        Task { await reload() }
    }
}

// MARK: - Face dashboard

/// Face keeps its dashboard controls local so matching Body does not couple
/// the two modules or change Today/You while those screens evolve separately.
private struct FaceDashboardActions: View {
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
            FaceDashboardActionButton(
                title: "New scan",
                systemImage: "plus",
                action: onNewScan
            )
            .accessibilityLabel("Start a new scan")
            .accessibilityHint("Choose a three-angle skin scan or a Face goal")
            .accessibilityIdentifier("face.new-scan")

            FaceDashboardActionButton(
                title: "Set a goal",
                systemImage: "scope",
                action: onSetGoal
            )
            .accessibilityLabel("Set a Face goal")
            .accessibilityHint("Creates something new to track without opening the camera")
            .accessibilityIdentifier("face.set-goal")
        }
        .frame(maxWidth: .infinity)
        .disabled(!enabled)
        .accessibilityElement(children: .contain)
    }
}

private struct FaceDashboardActionButton: View {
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
            button
                .axisGlass(
                    .clear
                        .tint(Module.face.accent.accent.opacity(0.08))
                        .interactive(isEnabled),
                    in: Capsule(),
                    fallback: Module.face.accent.tint
                )
        } else {
            button
                .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var button: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Module.face.accent.deep)
                    .accessibilityHidden(true)
                Text(title)
                    .font(AxisFont.text(14, .bold))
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

private struct FaceDashboardGoalCard: View {
    let row: TrackerRow

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(row.target.label)
                    .font(AxisFont.display(18, .heavy))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.headlineText)
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Module.face.accent.deep)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Module.face.accent.tint,
            in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
        )
    }
}

private struct FaceDashboardPhotoItem: Identifiable {
    let targetID: String
    let targetLabel: String
    let checkIn: FaceCheckIn

    var id: String { checkIn.id }
}

private struct FaceDashboardPhotoCard: View {
    let image: UIImage?
    let loadFailed: Bool
    let title: String
    let detail: String
    let highlighted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else if loadFailed {
                    FacePhotoUnavailablePlaceholder()
                } else {
                    Tokens.bg.overlay {
                        ProgressView().tint(Module.face.accent.accent)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 148)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))

            Text(title)
                .font(AxisFont.text(12.5, .bold))
                .foregroundStyle(highlighted ? Module.face.accent.deep : Tokens.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(detail)
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Module.face.accent.deep)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            Tokens.surface,
            in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct FacePhotoUnavailablePlaceholder: View {
    var body: some View {
        ZStack {
            Tokens.bg
            VStack(spacing: 7) {
                Image(systemName: "photo.badge.exclamationmark")
                    .font(.system(size: 24, weight: .semibold))
                Text("Preview unavailable")
                    .font(AxisFont.text(11.5, .bold))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Tokens.textMuted2)
            .padding(10)
        }
        .accessibilityHidden(true)
    }
}

/// Face check-ins predate the dedicated thumbnail files used by Body. Decode a
/// small dashboard image from the protected original rather than retaining a
/// full-resolution selfie just to draw a 148-point card.
func faceDashboardThumbnail(from data: Data) -> UIImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
        return nil
    }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 720,
        kCGImageSourceShouldCacheImmediately: true
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(
        source,
        0,
        options as CFDictionary
    ) else {
        return nil
    }
    return UIImage(cgImage: image)
}

private struct FaceDashboardNoDataCard: View {
    let title: String
    let detail: String
    let systemImage: String

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Module.face.accent.deep)
                .frame(width: 42, height: 42)
                .background(Module.face.accent.tint, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(AxisFont.text(15, .bold))
                    .foregroundStyle(Tokens.ink)
                Text(detail)
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Tokens.surface,
            in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

private struct FaceDashboardLoadingCard: View {
    var compact = false

    var body: some View {
        HStack(spacing: 13) {
            Circle()
                .fill(Tokens.surfaceRaised)
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Tokens.surfaceRaised)
                    .frame(width: compact ? 116 : 156, height: 13)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Tokens.surfaceRaised)
                    .frame(maxWidth: compact ? 190 : 250)
                    .frame(height: 10)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: compact ? 76 : 94, alignment: .leading)
        .background(
            Tokens.surface,
            in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
        )
        .accessibilityHidden(true)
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
