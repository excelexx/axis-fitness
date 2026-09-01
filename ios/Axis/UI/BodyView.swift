import SwiftUI
import UIKit

// MARK: - Body flow

/// Body owns its complete navigation state. Its protected capture library is
/// shared with Today so both screens always describe the same loaded record.
struct BodyRootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var route: BodyRoute = .dashboard
    @State private var photoViewerReturnRoute: BodyRoute = .timeline
    @State private var showingScanChooser = false
    @State private var activeCaptureKind: BodyCaptureKind?
    @State private var captureHeightCentimeters: Double?
    @State private var pendingCapture: BodyCaptureDraft?
    @State private var latestSavedSession: BodyScanSession?
    @State private var goals: [BodyGoal] = []
    @State private var showingCreateGoal = false
    @ObservedObject private var library: BodyLibrary
    private let dashboardRequest: Int
    @Binding private var goalCreationRequested: Bool
    @Binding private var usesDarkSurface: Bool
    @Binding private var firstScanCoachVisible: Bool
    @AppStorage private var hasDismissedFirstScanCoach: Bool

    init(
        accountID: String,
        library: BodyLibrary,
        dashboardRequest: Int,
        goalCreationRequested: Binding<Bool>,
        usesDarkSurface: Binding<Bool>,
        firstScanCoachVisible: Binding<Bool>
    ) {
        _library = ObservedObject(wrappedValue: library)
        self.dashboardRequest = dashboardRequest
        _goalCreationRequested = goalCreationRequested
        _usesDarkSurface = usesDarkSurface
        _firstScanCoachVisible = firstScanCoachVisible
        _hasDismissedFirstScanCoach = AppStorage(
            wrappedValue: false,
            "axis.body.firstScanCoach.v2.\(AccountStore.accountKey(for: accountID))"
        )
    }

    private var screenUsesDarkSurface: Bool {
        if activeCaptureKind != nil { return true }
        switch route {
        case .processing:
            return true
        case .dashboard, .measurement, .dataManagement:
            return false
        case .preparation, .readout, .bodyChanges, .timeline:
            return false
        case .photoViewer:
            return true
        }
    }

    private var shouldShowFirstScanTutorial: Bool {
        route == .dashboard
            && library.isLoaded
            && !library.loadFailed
            && library.sessions.isEmpty
            && library.recoveryWarning == nil
            && !hasDismissedFirstScanCoach
    }

    var body: some View {
        Group {
            switch route {
            case .dashboard:
                BodyDashboardScreen(
                    sessions: library.sessions,
                    thumbnails: library.thumbnails,
                    thumbnailLoadFailures: library.thumbnailLoadFailures,
                    isLoaded: library.isLoaded,
                    loadFailed: library.loadFailed,
                    recoveryWarning: library.recoveryWarning,
                    goals: goals,
                    onNewScan: showScanChooser,
                    onSetGoal: {
                        showingCreateGoal = true
                    },
                    onRetryLoad: {
                        Task { await library.load(force: true) }
                    },
                    onDismissRecoveryWarning: {
                        hasDismissedFirstScanCoach = true
                        Task { await library.acknowledgeRecoveryWarning() }
                    },
                    onTimeline: { route = .timeline },
                    onChanges: { route = .bodyChanges },
                    onDataManagement: { route = .dataManagement },
                    onMeasurement: { route = .measurement($0) },
                    loadThumbnail: { frame in
                        await library.loadThumbnail(for: frame)
                    }
                )
            case let .preparation(kind):
                BodyPreparationView(
                    kind: kind,
                    heightCentimeters: $captureHeightCentimeters,
                    onBack: {
                        route = .dashboard
                    },
                    loadSavedHeight: loadCaptureHeight,
                    onStart: { heightCentimeters in
                        await beginCapture(kind, heightCentimeters: heightCentimeters)
                    }
                )
            case .processing:
                BodyProcessingView(
                    kind: pendingCapture?.kind ?? .photos,
                    onProcess: persistPendingCapture
                )
            case .readout:
                BodyReadoutView(
                    session: latestSavedSession,
                    onTrend: { route = .timeline },
                    onDone: { route = .dashboard }
                )
            case .bodyChanges:
                BodyChangesScreen(
                    sessions: library.sessions,
                    thumbnails: library.thumbnails,
                    thumbnailLoadFailures: library.thumbnailLoadFailures,
                    onBack: { route = .dashboard },
                    onAdd: showScanChooser,
                    onOpenPhoto: {
                        photoViewerReturnRoute = .bodyChanges
                        route = .photoViewer($0)
                    },
                    loadThumbnail: { await library.loadThumbnail(for: $0) }
                )
            case .timeline:
                BodyTimelineScreen(
                    sessions: library.sessions,
                    thumbnails: library.thumbnails,
                    thumbnailLoadFailures: library.thumbnailLoadFailures,
                    onBack: { route = .dashboard },
                    onDataManagement: { route = .dataManagement },
                    onOpenPhoto: {
                        photoViewerReturnRoute = .timeline
                        route = .photoViewer($0)
                    },
                    loadThumbnail: { frame in
                        await library.loadThumbnail(for: frame)
                    }
                )
            case let .measurement(metric):
                BodyMeasurementDetailScreen(
                    metric: metric,
                    latestSession: metric.sourceSession(in: library.sessions),
                    onBack: { route = .dashboard },
                    onAdd: showScanChooser
                )
            case .dataManagement:
                BodyDataManagementView(onBack: { route = .dashboard })
            case let .photoViewer(selection):
                BodyFullPhotoScreen(
                    selection: selection,
                    image: library.fullImages[selection.frame.id]
                        ?? library.thumbnails[selection.frame.id],
                    isFullResolution: library.fullImages[selection.frame.id] != nil,
                    loadFailed: library.fullImageLoadFailures.contains(selection.frame.id),
                    onBack: { route = photoViewerReturnRoute },
                    loadImage: { await library.loadFullImage(for: selection.frame) }
                )
            }
        }
        // Body uses fixed light surfaces from the handoff. Pinning the default
        // foreground here prevents adaptive Dark Mode text from becoming white
        // on those white cards; dark/camera surfaces set white explicitly.
        .foregroundStyle(Tokens.ink)
        .allowsHitTesting(!shouldShowFirstScanTutorial)
        .accessibilityHidden(shouldShowFirstScanTutorial)
        .axisAnimation(.easeInOut(duration: 0.22), value: route)
        .module(.body)
        .environmentObject(library)
        .onChange(of: screenUsesDarkSurface, initial: true) { _, isDark in
            usesDarkSurface = isDark
        }
        .onChange(of: shouldShowFirstScanTutorial, initial: true) { _, isVisible in
            firstScanCoachVisible = isVisible
        }
        .onChange(of: dashboardRequest) { _, _ in
            returnToDashboardIfSafe()
        }
        .onChange(of: goalCreationRequested, initial: true) { _, requested in
            if requested { consumeGoalCreationRequest() }
        }
        .task {
            await library.load()
        }
        .onAppear {
            Task { await loadGoals() }
        }
        .overlayPreferenceValue(BodyTutorialTargetPreferenceKey.self) { targets in
            GeometryReader { geometry in
                if shouldShowFirstScanTutorial {
                    BodyFirstScanCoachOverlay(
                        scanFrame: targets[.newScan].map { geometry[$0] },
                        goalFrame: targets[.setGoal].map { geometry[$0] }
                    ) {
                        hasDismissedFirstScanCoach = true
                    }
                    .transition(.opacity)
                }
            }
        }
        .axisAnimation(.easeInOut(duration: 0.22), value: shouldShowFirstScanTutorial)
        .sheet(isPresented: $showingScanChooser) {
            BodyScanChooser { kind in
                showingScanChooser = false
                route = .preparation(kind)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Tokens.bg)
        }
        .fullScreenCover(isPresented: $showingCreateGoal) {
            CreateBodyGoalView { goal in
                goals.removeAll { $0.id == goal.id }
                goals.insert(goal, at: 0)
            }
        }
        .fullScreenCover(item: $activeCaptureKind) { kind in
            BodyCaptureView(
                kind: kind,
                onCancel: {
                    activeCaptureKind = nil
                },
                onComplete: { frames in
                    let captureRoute = BodyCaptureCapabilities.intendedRoute(for: kind)
                    pendingCapture = BodyCaptureDraft(
                        kind: kind,
                        route: captureRoute,
                        heightCentimeters: captureHeightCentimeters,
                        frames: frames
                    )
                    activeCaptureKind = nil
                    route = .processing
                }
            )
            .interactiveDismissDisabled()
        }
        .alert(
            "Body needs attention",
            isPresented: Binding(
                get: {
                    library.errorMessage != nil
                        && !library.loadFailed
                        && route != .dataManagement
                },
                set: { if !$0 { library.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { library.errorMessage = nil }
        } message: {
            Text(library.errorMessage ?? "Please try again.")
        }
    }

    @MainActor
    private func persistPendingCapture() async {
        guard let pendingCapture else {
            library.errorMessage = "The captured views were unavailable. Please try again."
            route = .dashboard
            return
        }

        do {
            let saved = try await library.save(pendingCapture)
            // Once the durable save returns, consume this draft even if the
            // view task was cancelled during a root teardown. Leaving it here
            // would run the processing task again and duplicate the check-in.
            latestSavedSession = saved
            hasDismissedFirstScanCoach = true
            self.pendingCapture = nil
            route = .readout
        } catch is CancellationError {
            return
        } catch {
            library.errorMessage = error.localizedDescription
            route = .dashboard
        }
    }

    private func showScanChooser() {
        showingScanChooser = true
    }

    private func returnToDashboardIfSafe() {
        // A half-finished capture is user data. Preserve it instead of
        // discarding it merely because Today asked to open the module.
        guard activeCaptureKind == nil, pendingCapture == nil else { return }
        showingScanChooser = false
        route = .dashboard
    }

    private func consumeGoalCreationRequest() {
        guard goalCreationRequested else { return }
        goalCreationRequested = false

        // Goal setup belongs to Body, but it must never discard an in-flight
        // capture just because Today deep-linked back into this module.
        guard activeCaptureKind == nil, pendingCapture == nil else { return }
        returnToDashboardIfSafe()
        showingCreateGoal = true
    }

    @MainActor
    private func loadGoals() async {
        guard let store = model.store else { return }
        do {
            goals = try await BodyGoalStore.list(in: store)
        } catch {
            library.errorMessage = "Your Body goals could not be loaded. \(error.localizedDescription)"
        }
    }

    @MainActor
    private func loadCaptureHeight() async -> Double? {
        if let store = model.store {
            return (try? await AxisProfileStore.load(from: store))?.heightCentimeters
        }
        return nil
    }

    @MainActor
    private func beginCapture(
        _ kind: BodyCaptureKind,
        heightCentimeters: Double?
    ) async {
        captureHeightCentimeters = heightCentimeters
        activeCaptureKind = kind
    }
}

private enum BodyRoute: Hashable {
    case dashboard
    case preparation(BodyCaptureKind)
    case processing, readout, bodyChanges, timeline, dataManagement
    case measurement(BodyDashboardMetric)
    case photoViewer(BodyPhotoSelection)
}

struct BodyPhotoSelection: Hashable {
    let sessionID: UUID
    let createdAt: Date
    let route: BodyCaptureRoute
    let frame: BodyStoredFrame
}

enum BodyDashboardMetric: String, CaseIterable, Hashable, Identifiable {
    case chest, waist, hips, leftCalf, rightCalf, leftUpperArm
    case shoulderTilt, hipTilt, frontalTrunkLean, headOffset, sideTrunkLean

    var id: String { rawValue }

    var label: String {
        switch self {
        case .chest: "Chest"
        case .waist: "Waist"
        case .hips: "Hips"
        case .leftCalf: "Left calf"
        case .rightCalf: "Right calf"
        case .leftUpperArm: "Left upper arm"
        case .shoulderTilt: "Shoulder tilt magnitude"
        case .hipTilt: "Hip tilt magnitude"
        case .frontalTrunkLean: "Front trunk lean magnitude"
        case .headOffset: "Head offset magnitude"
        case .sideTrunkLean: "Side trunk lean magnitude"
        }
    }

    var analysisID: BodyAnalysisMetricID {
        switch self {
        case .chest: .chestCircumference
        case .waist: .waistCircumference
        case .hips: .hipCircumference
        case .leftCalf: .leftCalfCircumference
        case .rightCalf: .rightCalfCircumference
        case .leftUpperArm: .leftUpperArmCircumference
        case .shoulderTilt: .shoulderTiltMagnitudeDegrees
        case .hipTilt: .hipTiltMagnitudeDegrees
        case .frontalTrunkLean: .frontalTrunkLeanMagnitudeDegrees
        case .headOffset: .headOffsetMagnitudePercent
        case .sideTrunkLean: .sideTrunkLeanMagnitudeDegrees
        }
    }

    var locationFraction: CGFloat {
        switch self {
        case .chest: 0.31
        case .leftUpperArm: 0.38
        case .waist: 0.47
        case .hips: 0.54
        case .leftCalf, .rightCalf: 0.82
        case .shoulderTilt: 0.29
        case .hipTilt: 0.53
        case .frontalTrunkLean, .sideTrunkLean: 0.43
        case .headOffset: 0.16
        }
    }

    var isPosture: Bool {
        switch self {
        case .shoulderTilt, .hipTilt, .frontalTrunkLean,
             .headOffset, .sideTrunkLean:
            return true
        default:
            return false
        }
    }

    static let measurementCases = allCases.filter { !$0.isPosture }
    static let postureCases = allCases.filter(\.isPosture)

    func sourceSession(in sessions: [BodyScanSession]) -> BodyScanSession? {
        sessions.first { session in
            guard let analyzed = session.analysis?.metrics.first(where: {
                $0.metricID == analysisID
            }) else { return false }
            return analyzed.isEligibleForPresentation
                || analyzed.isWellnessEstimatePresentable
        } ?? sessions.first
    }
}

// MARK: - Preparation

private struct BodyPreparationView: View {
    let kind: BodyCaptureKind
    @Binding var heightCentimeters: Double?
    let onBack: () -> Void
    let loadSavedHeight: () async -> Double?
    let onStart: (Double?) async -> Void
    @State private var isStarting = false
    @State private var heightText = ""
    @FocusState private var heightFieldFocused: Bool

    private var parsedHeight: Double? {
        guard let value = Double(heightText.replacingOccurrences(of: ",", with: ".")),
              value.isFinite,
              (80...250).contains(value) else { return nil }
        return value
    }

    var body: some View {
        VStack(spacing: 0) {
            BodyTopBar(title: kind.preparationTitle, onBack: onBack)

            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Card(style: .tint) {
                            VStack(alignment: .leading, spacing: 7) {
                                BodyOverline(kind == .photos ? "Two guided photos" : "Three held views", tint: Tokens.ink)
                                Text(kind == .photos ? "Front. Back." : "Front. Side. Back.")
                                    .font(BodyFont.display(24, .heavy))
                                    .foregroundStyle(Tokens.ink)
                                Text(preparationCopy)
                                    .font(BodyFont.text(13.5, .medium))
                                    .foregroundStyle(Tokens.ink)
                                    .lineSpacing(5)
                            }
                        }

                        BodySectionLabel("Before you start")
                        BodyChecklistRow(icon: "tshirt", title: "Fitted clothing", detail: "Tie back long hair. Keep arms clear of your torso.")
                        BodyChecklistRow(icon: "lightbulb", title: "Even light", detail: "Use a plain background without hard shadows.")
                        BodyChecklistRow(icon: "iphone", title: "Phone upright and straight", detail: "Keep it around waist height and aim straight ahead—not up or down.")
                        BodyChecklistRow(icon: "figure.stand", title: "Same routine", detail: "Bare feet, normal exhale, ideally before eating.")

                        if kind == .fullScan {
                            BodySectionLabel("Scale your estimates")
                            VStack(alignment: .leading, spacing: 9) {
                                Text("Your height")
                                    .font(BodyFont.text(14, .bold))
                                    .foregroundStyle(Tokens.ink)
                                HStack(spacing: 8) {
                                    TextField("Example: 175", text: $heightText)
                                        .font(BodyFont.display(19, .heavy))
                                        .foregroundStyle(Tokens.ink)
                                        .keyboardType(.decimalPad)
                                        .focused($heightFieldFocused)
                                        .padding(.horizontal, 14)
                                        .frame(maxWidth: .infinity, minHeight: 52)
                                        .background(
                                            Tokens.bg,
                                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        )
                                    Text("cm")
                                        .font(BodyFont.text(13, .bold))
                                        .foregroundStyle(Tokens.textMuted2)
                                        .frame(width: 42, height: 52)
                                        .background(
                                            Tokens.bg,
                                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        )
                                }
                                Text(
                                    parsedHeight == nil && !heightText.isEmpty
                                        ? "Enter a height from 80 to 250 cm."
                                        : "Axis uses height with front and side silhouettes to create approximate wellness measurements."
                                )
                                .font(BodyFont.text(12.5, .medium))
                                .foregroundStyle(
                                    parsedHeight == nil && !heightText.isEmpty
                                        ? Color.red
                                        : Tokens.textMuted2
                                )
                                .lineSpacing(3)
                            }
                            .padding(15)
                            .background(
                                Tokens.surface,
                                in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous)
                            )
                            .contentShape(Rectangle())
                            .onTapGesture { heightFieldFocused = true }
                        }

                        BodyNotice(text: privacyAndCapabilityCopy)
                    }
                    .padding(.horizontal, Tokens.screenPad)
                    .padding(.top, 8)
                    // The start control floats above this content instead of
                    // creating a separate opaque footer.
                    .padding(.bottom, 124)
                    .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)

                BodyCircularStartButton(isBusy: isStarting) {
                    guard !isStarting,
                          kind != .fullScan || parsedHeight != nil else {
                        heightFieldFocused = true
                        return
                    }
                    heightFieldFocused = false
                    heightCentimeters = kind == .fullScan ? parsedHeight : heightCentimeters
                    isStarting = true
                    Task { @MainActor in
                        await onStart(heightCentimeters)
                        isStarting = false
                    }
                }
                .disabled(isStarting)
                .opacity(kind == .fullScan && parsedHeight == nil ? 0.58 : 1)
                .padding(.bottom, 12)
            }
        }
        .background(Tokens.bg)
        .task {
            if let saved = heightCentimeters {
                heightCentimeters = saved
                heightText = saved.formatted(.number.precision(.fractionLength(0...1)))
            } else if let saved = await loadSavedHeight() {
                heightCentimeters = saved
                heightText = saved.formatted(.number.precision(.fractionLength(0...1)))
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { heightFieldFocused = false }
            }
        }
    }

    private var preparationCopy: String {
        switch kind {
        case .photos:
            return "Prop your phone vertically around waist height, then stand far enough back for your whole body and feet to fit."
        case .fullScan:
            return "Axis will guide multiple angles. LiDAR-capable phones can use depth; other phones follow the camera-guided route."
        }
    }

    private var privacyAndCapabilityCopy: String {
        switch kind {
        case .photos:
            return "Your original photos and smaller dashboard previews stay with this account on your device."
        case .fullScan:
            if BodyCaptureCapabilities.supportsSceneDepth {
                return "LiDAR is available. Axis will try to save synchronized RGB, depth, confidence, and camera calibration for each held view. If depth is unavailable, you can continue with calibrated camera views without fabricated depth."
            }
            return "This iPhone will use calibrated camera views without fabricated depth. Shape ratios can be explored later, but this route does not claim exact metric 3D."
        }
    }
}

private struct BodyCircularStartButton: View {
    var isBusy = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var diameter: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 96 : 76
    }

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                startButton
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    .tint(Module.body.accent.accent)
            } else {
                startButton
                    .buttonStyle(.plain)
                    .background {
                        Circle()
                            .fill(Module.body.accent.deep.opacity(0.78))
                            .padding(4)
                    }
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay {
                        Circle().stroke(.white.opacity(0.62), lineWidth: 1)
                }
            }
        }
        .accessibilityLabel("Start capture")
        .accessibilityValue(isBusy ? "Opening camera" : "")
    }

    private var startButton: some View {
        Button(action: action) {
            Group {
                if isBusy {
                    ProgressView()
                        .tint(.white)
                        .accessibilityHidden(true)
                } else {
                    Text("Start")
                        .font(BodyFont.display(15, .heavy))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .dynamicTypeSize(.xSmall ... .accessibility1)
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
        }
    }
}

private struct BodyChecklistRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Module.body.accent.deep)
                .frame(width: 42, height: 42)
                .background(Module.body.accent.tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BodyFont.text(14, .bold))
                    .foregroundStyle(Tokens.ink)
                Text(detail).font(BodyFont.text(12.5, .medium)).foregroundStyle(Tokens.textMuted2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Guided capture

private struct BodyCaptureView: View {
    let kind: BodyCaptureKind
    let onCancel: () -> Void
    let onComplete: ([BodyCapturedFrame]) -> Void

    @StateObject private var photoCamera = BodyPhotoCameraController()
    @StateObject private var scanCamera = BodyARCaptureController()
    @StateObject private var motionMonitor = BodyCaptureMotionMonitor()
    @Environment(\.scenePhase) private var scenePhase
    /// The capture screen's transitions scale content, which is exactly what
    /// Reduce Motion asks not to happen.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewIndex = 0
    @State private var ghostOn = true
    @State private var acceptedFrames: [BodyCapturedFrame] = []
    @State private var reviewFrame: BodyCapturedFrame?
    @State private var countdown: Int?
    @State private var captureError: String?
    @State private var showingDiscardConfirmation = false
    @State private var captureTask: Task<Void, Never>?
    @State private var autoCaptureTask: Task<Void, Never>?
    @State private var captureOperationInFlight = false
    @State private var depthWaitTimedOut = false

    private var orientations: [BodyOrientation] { kind.orientations }
    private var orientation: BodyOrientation { orientations[viewIndex] }

    private var cameraState: BodyCameraState {
        kind == .photos ? photoCamera.state : scanCamera.state
    }

    private var cameraIsUnavailable: Bool {
        switch cameraState {
        case .denied, .failed:
            return true
        case .idle, .requestingPermission, .starting, .ready:
            return false
        }
    }

    private var liveAssessment: BodyLiveFramingAssessment {
        kind == .photos ? photoCamera.liveAssessment : scanCamera.liveAssessment
    }

    private var framingAndSensorReady: Bool {
        let depthRequired = kind == .fullScan && scanCamera.usesDepth
        return BodyAutomaticShutterEligibility.isEligible(
            assessment: liveAssessment,
            cameraReady: cameraState.isReady,
            trackingIsNormal: kind != .fullScan || scanCamera.trackingIsNormal,
            deviceIsLevel: motionMonitor.isLevel,
            deviceIsStill: motionMonitor.isStill,
            depthIsRequired: depthRequired,
            depthIsReady: !depthRequired || scanCamera.depthIsCaptureReady
        )
    }

    private var isCaptureReady: Bool {
        framingAndSensorReady
            && !captureOperationInFlight
            && !photoCamera.isCapturing
            && !scanCamera.isCapturing
    }

    private var isReviewing: Bool { reviewFrame != nil }

    private var depthFallbackTaskID: String {
        "\(viewIndex)-\(scanCamera.usesDepth)-\(scanCamera.depthIsCaptureReady)"
    }

    var body: some View {
        GeometryReader { screen in
            VStack(spacing: 0) {
                GeometryReader { viewport in
                    cameraSurface(viewportSize: viewport.size)
                        .frame(width: viewport.size.width, height: viewport.size.height)
                }
                .layoutPriority(1)

                captureControls
                    // Live and review controls reserve the same space, so the
                    // camera never jumps or resizes when a still is captured.
                    .frame(height: 96)
            }
            .frame(width: screen.size.width, height: screen.size.height)
        }
        .background(Tokens.cameraBg.ignoresSafeArea())
        // Camera overlays must remain usable on compact screens. Larger text
        // continues to scale through the first accessibility size, while
        // VoiceOver still exposes the complete labels and instructions.
        .dynamicTypeSize(.xSmall ... .accessibility1)
        .onAppear {
            updateExpectedOrientation()
            startCamera()
            motionMonitor.start()
        }
        .onDisappear {
            motionMonitor.stop()
            stopCamera()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                startCamera()
                if !isReviewing { motionMonitor.start() }
            } else {
                motionMonitor.stop()
                stopCamera()
                countdown = nil
            }
        }
        .onChange(of: isReviewing) { _, reviewing in
            if reviewing {
                autoCaptureTask?.cancel()
                autoCaptureTask = nil
                motionMonitor.stop()
            } else if scenePhase == .active {
                motionMonitor.start()
            }
        }
        .onChange(of: liveAssessment) { _, _ in
            updateAutoCapture()
        }
        .onChange(of: framingAndSensorReady) { _, _ in
            updateAutoCapture()
        }
        .onChange(of: viewIndex) { _, _ in
            autoCaptureTask?.cancel()
            autoCaptureTask = nil
            updateExpectedOrientation()
        }
        .task(id: depthFallbackTaskID) {
            depthWaitTimedOut = false
            guard kind == .fullScan,
                  scanCamera.usesDepth,
                  !scanCamera.depthIsCaptureReady else { return }
            do {
                try await Task.sleep(for: .seconds(6))
                if !scanCamera.depthIsCaptureReady { depthWaitTimedOut = true }
            } catch {}
        }
        .alert("Capture failed", isPresented: Binding(
            get: { captureError != nil },
            set: { if !$0 { captureError = nil } }
        )) {
            Button("Try again", role: .cancel) {
                captureError = nil
                startCamera()
            }
        } message: {
            Text(captureError ?? "Please try again.")
        }
        .confirmationDialog(
            "Discard these captured views?",
            isPresented: $showingDiscardConfirmation,
            titleVisibility: .visible
        ) {
            Button("Discard capture", role: .destructive, action: onCancel)
            Button("Keep capturing", role: .cancel) {}
        }
    }

    private func cameraSurface(viewportSize: CGSize) -> some View {
        let projectionMode: BodyLivePoseProjectionMode = kind == .photos
            ? .aspectFit
            : .aspectFill
        // Size the target from the rendered camera image—not the surrounding
        // viewport. Progress Photos use aspect-fit and can be letterboxed on a
        // tall phone; using viewport height made a correctly framed person
        // look much shorter than the target they had already satisfied.
        let imageAspectRatio = liveAssessment.pose?.orientedImageAspectRatio ?? 0.75
        let renderedImage = BodyLivePoseProjection.renderedRect(
            imageAspectRatio: imageAspectRatio,
            viewportSize: viewportSize,
            mode: projectionMode
        ) ?? CGRect(origin: .zero, size: viewportSize)
        // The person outline occupies 96% of this guide, matching the gate's
        // 78% nose-to-ankle target within the visible sensor image.
        let guideHeight = renderedImage.height * 0.82
        let unavailable = cameraIsUnavailable && !isReviewing

        return ZStack {
            LinearGradient(
                colors: [Color(hex: 0x313136), Tokens.cameraChip],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            liveOrReviewPreview
                .accessibilityHidden(true)

            if !isReviewing {
                cameraGrid
                    .accessibilityHidden(true)

                captureGuide(height: guideHeight)
                    .id(orientation)
                    .transition(.axis(
                        .opacity.combined(with: .scale(scale: 0.96)),
                        reduceMotion: reduceMotion
                    ))

                BodyLiveSkeletonOverlay(
                    pose: liveAssessment.pose,
                    projectionMode: projectionMode,
                    confirmed: framingAndSensorReady
                )
                .axisAnimation(.linear(duration: 0.16), value: liveAssessment.pose)
            }

            VStack(spacing: 0) {
                captureHeader

                Spacer(minLength: 4)

                Text(primaryCaptureInstruction)
                    .font(BodyFont.display(20, .heavy))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                reviewQuality
                cameraOnlyFallback

                if isReviewing {
                    Spacer(minLength: 4)
                }

                if !isReviewing {
                    liveGuidance
                }
            }
            .accessibilityHidden(unavailable)
            .allowsHitTesting(!unavailable)

            if let countdown, !isReviewing {
                Circle()
                    .fill(.black.opacity(0.72))
                    .frame(width: 118, height: 118)
                    .overlay {
                        Text("\(countdown)")
                            .font(BodyFont.display(54, .heavy))
                            .foregroundStyle(.white)
                    }
                    .transition(.axis(.scale.combined(with: .opacity), reduceMotion: reduceMotion))
                    .accessibilityHidden(unavailable)
            }

            if !isReviewing {
                cameraUnavailableOverlay
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .clipped()
    }

    private var captureHeader: some View {
        HStack(spacing: 8) {
            Button(action: requestClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Close capture")

            ViewThatFits(in: .horizontal) {
                Text("\(kind == .photos ? "Photo" : "View") \(viewIndex + 1) of \(orientations.count) · \(orientation.label)")
                Text("\(viewIndex + 1)/\(orientations.count) · \(orientation.label)")
            }
            .font(BodyFont.text(12, .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.black.opacity(0.72), in: Capsule())

            Spacer(minLength: 0)

            Text(isReviewing ? "REVIEW" : statusLabel)
                .font(BodyFont.text(12, .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(!isReviewing && isCaptureReady ? Module.body.accent.deep : .black.opacity(0.72), in: Capsule())
                .accessibilityLabel(isReviewing ? "Photo review" : "Camera status")
                .accessibilityValue(isReviewing ? "Captured photo is frozen for review" : statusLabel)
        }
        .padding(14)
    }

    @ViewBuilder
    private var reviewQuality: some View {
        if let quality = reviewFrame?.quality {
            Label(
                quality.statusText,
                systemImage: quality.blocksAcceptance
                    ? "exclamationmark.triangle.fill"
                    : (quality.issues.isEmpty ? "checkmark.circle.fill" : "info.circle.fill")
            )
            .font(BodyFont.text(12.5, .bold))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                quality.blocksAcceptance ? Color(hex: 0x8E1B12) : Color.black.opacity(0.82),
                in: Capsule()
            )
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var cameraOnlyFallback: some View {
        if !isReviewing,
           kind == .fullScan,
           scanCamera.supportsDepth,
           scanCamera.usesDepth,
           depthWaitTimedOut,
           !scanCamera.depthIsCaptureReady {
            Button("Continue with camera only") {
                depthWaitTimedOut = false
                scanCamera.switchToCameraOnly()
            }
            .font(BodyFont.text(13, .bold))
            .foregroundStyle(.white)
            .frame(minHeight: 46)
            .padding(.horizontal, 16)
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .accessibilityHint("Saves calibrated views without claiming LiDAR depth")
        }
    }

    private var liveGuidance: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 7) {
                CaptureChip(text: liveAssessment.instruction, accent: liveAssessment.state == .ready)
                CaptureChip(text: motionMonitor.isLevel ? "horizon level ✓" : "level the horizon")
                if !motionMonitor.isStill {
                    CaptureChip(text: "hold still")
                }
                CaptureChip(text: captureModeLabel, accent: true)
            }
            VStack(spacing: 6) {
                HStack(spacing: 7) {
                    CaptureChip(text: liveAssessment.instruction, accent: liveAssessment.state == .ready)
                    CaptureChip(text: motionMonitor.isLevel ? "horizon level ✓" : "level the horizon")
                }
                CaptureChip(text: captureModeLabel, accent: true)
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private var captureControls: some View {
        if !isReviewing {
            HStack {
                Button { ghostOn.toggle() } label: {
                    Text(ghostOn ? "Guide\non" : "Guide\noff")
                        .font(BodyFont.text(11, .bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 9))
                .accessibilityLabel("Alignment guide")
                .accessibilityValue(ghostOn ? "On" : "Off")
                .accessibilityHint("Double-tap to toggle the on-screen body guide")

                Spacer()

                Button(action: startCountdown) {
                    Circle()
                        .fill(isCaptureReady ? Color(hex: 0x32D074) : Tokens.textMuted)
                        .frame(width: 68, height: 68)
                        .overlay(Circle().stroke(.white, lineWidth: 5))
                }
                .buttonStyle(.plain)
                .disabled(!isCaptureReady || countdown != nil)
                .accessibilityLabel(
                    isCaptureReady
                        ? "\(orientation.label) view aligned; Axis will capture automatically"
                        : "Capture unavailable until the body matches the outline"
                )

                Spacer()

                progressIndicator
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: 520)
            .accessibilityHidden(cameraIsUnavailable)
            .allowsHitTesting(!cameraIsUnavailable)
        } else {
            HStack(spacing: 12) {
                Button("Retake") {
                    withAnimation(.easeInOut(duration: 0.2)) { reviewFrame = nil }
                }
                .font(BodyFont.text(15, .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 9))

                Button(qualityBlocksAcceptance ? "Retake required" : (viewIndex == orientations.count - 1 ? "Save set" : "Use photo")) {
                    acceptReview()
                }
                .font(BodyFont.text(15, .bold))
                .frame(maxWidth: .infinity, minHeight: 52)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.roundedRectangle(radius: 9))
                .tint(Module.body.accent.accent)
                .disabled(qualityBlocksAcceptance)
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: 520)
        }
    }

    @ViewBuilder
    private var liveOrReviewPreview: some View {
        if let reviewFrame, let image = UIImage(data: reviewFrame.jpegData) {
            GeometryReader { preview in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: preview.size.width, height: preview.size.height)
            }
            .transition(.opacity)
        } else if kind == .photos {
            BodyPhotoCameraPreview(session: photoCamera.session)
        } else {
            BodyARCameraPreview(session: scanCamera.session)
        }
    }

    @ViewBuilder
    private var cameraUnavailableOverlay: some View {
        switch cameraState {
        case .denied:
            cameraMessage(
                icon: "camera.fill",
                title: "Camera access is off",
                detail: "Allow camera access in Settings to take Body photos and scans.",
                buttonTitle: "Open Settings"
            ) {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
        case let .failed(message):
            cameraMessage(
                icon: "exclamationmark.triangle.fill",
                title: "Camera unavailable",
                detail: message,
                buttonTitle: "Try again",
                action: startCamera
            )
        case .idle, .requestingPermission, .starting, .ready:
            EmptyView()
        }
    }

    private func cameraMessage(
        icon: String,
        title: String,
        detail: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .semibold))
            Text(title)
                .font(BodyFont.display(20, .heavy))
            Text(detail)
                .font(BodyFont.text(13, .medium))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Button(buttonTitle, action: action)
                .font(BodyFont.text(14, .bold))
                .padding(.horizontal, 18)
                .frame(minHeight: 46)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .tint(Module.body.accent.accent)
            Button("Go back", action: requestClose)
                .font(BodyFont.text(14, .bold))
                .foregroundStyle(.white)
                .frame(minHeight: 46)
                .padding(.horizontal, 18)
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: 290)
        .background(.black.opacity(0.84), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var progressIndicator: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                ForEach(Array(orientations.enumerated()), id: \.element) { index, _ in
                    Circle()
                        .fill(index <= viewIndex ? Module.body.accent.accent : Tokens.textMuted)
                        .frame(width: 7, height: 7)
                }
            }
            Text(kind == .photos ? "\(orientations.count) photos" : "\(orientations.count) views")
                .font(BodyFont.text(11, .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 52, height: 52)
        .background(Tokens.cameraChip, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Capture progress")
        .accessibilityValue("\(kind == .photos ? "Photo" : "View") \(viewIndex + 1) of \(orientations.count)")
    }

    private var cameraGrid: some View {
        Canvas { context, size in
            let color = Color.white.opacity(0.055)
            for fraction in [CGFloat(1.0 / 3.0), CGFloat(2.0 / 3.0)] {
                var vertical = Path()
                vertical.move(to: CGPoint(x: size.width * fraction, y: 0))
                vertical.addLine(to: CGPoint(x: size.width * fraction, y: size.height))
                context.stroke(vertical, with: .color(color), lineWidth: 1)

                var horizontal = Path()
                horizontal.move(to: CGPoint(x: 0, y: size.height * fraction))
                horizontal.addLine(to: CGPoint(x: size.width, y: size.height * fraction))
                context.stroke(horizontal, with: .color(color), lineWidth: 1)
            }
        }
    }

    private var cue: String {
        switch orientation {
        case .front:
            return "Face forward · arms relaxed\nPhone upright · aim straight ahead"
        case .side:
            return "Turn sideways · look ahead\nPhone upright · aim straight ahead"
        case .back:
            return "Face away · hold still\nPhone upright · aim straight ahead"
        }
    }

    private var primaryCaptureInstruction: String {
        if isReviewing {
            return "Review your \(orientation.label) view"
        }
        if !motionMonitor.isLevel {
            return "Hold phone upright · level the horizon"
        }
        if framingAndSensorReady {
            return "Aligned · hold still"
        }
        return cue
    }

    private var statusLabel: String {
        if kind == .fullScan && cameraState.isReady && !scanCamera.trackingIsNormal {
            return "TRACKING…"
        }
        if kind == .fullScan && scanCamera.usesDepth && cameraState.isReady && !scanCamera.depthIsCaptureReady {
            return "DEPTH…"
        }
        return cameraState.statusLabel
    }

    private var captureModeLabel: String {
        switch kind {
        case .photos: "photo"
        case .fullScan: scanCamera.usesDepth ? "LiDAR" : "calibrated RGB"
        }
    }

    private var qualityBlocksAcceptance: Bool {
        reviewFrame?.quality?.blocksAcceptance == true
    }

    private func captureGuide(height: CGFloat) -> some View {
        let confirmed = framingAndSensorReady
        let guideColor = confirmed ? Color(hex: 0x32D074) : Color.white.opacity(0.84)
        return ZStack {
            RoundedRectangle(cornerRadius: height * 0.24, style: .continuous)
                .stroke(
                    guideColor,
                    style: StrokeStyle(lineWidth: confirmed ? 4 : 2.5, dash: [9, 8])
                )
                .frame(width: orientation == .side ? height * 0.32 : height * 0.46, height: height)

            BodyPersonOutlineShape(isSide: orientation == .side)
                .stroke(
                    guideColor,
                    style: StrokeStyle(
                        lineWidth: confirmed ? 6 : 4,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .frame(
                    width: orientation == .side ? height * 0.22 : height * 0.38,
                    height: height * 0.96
                )
                // Once Vision has found the person, the live skeleton becomes
                // the primary visual while this outline remains a quiet target.
                .opacity(
                    liveAssessment.pose?.hasCompleteDisplayPose(for: orientation) == true
                        ? 0.28
                        : 1
                )
                .accessibilityHidden(true)

            if confirmed {
                Image(systemName: "checkmark")
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Color(hex: 0x20A95B), in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 3))
                    .offset(
                        x: (orientation == .side ? height * 0.16 : height * 0.23),
                        y: -height * 0.42
                    )
                    .transition(.axis(
                        .scale.combined(with: .opacity),
                        reduceMotion: reduceMotion
                    ))
            }
        }
        .frame(height: height)
        .opacity(ghostOn ? 1 : 0)
        .axisAnimation(.easeInOut(duration: 0.18), value: confirmed)
    }

    private func startCamera() {
        if kind == .photos {
            photoCamera.start()
        } else {
            scanCamera.start()
        }
    }

    private func stopCamera() {
        autoCaptureTask?.cancel()
        autoCaptureTask = nil
        captureTask?.cancel()
        captureTask = nil
        if kind == .photos {
            photoCamera.stop()
        } else {
            scanCamera.stop()
        }
    }

    private func requestClose() {
        if acceptedFrames.isEmpty && reviewFrame == nil {
            onCancel()
        } else {
            showingDiscardConfirmation = true
        }
    }

    private func startCountdown() {
        guard isCaptureReady, countdown == nil, !captureOperationInFlight else { return }
        autoCaptureTask?.cancel()
        autoCaptureTask = nil
        startCapture(showsCountdown: true)
    }

    private func startCapture(showsCountdown: Bool) {
        guard isCaptureReady, countdown == nil, !captureOperationInFlight else { return }
        captureTask?.cancel()
        captureOperationInFlight = true
        captureTask = Task { @MainActor in
            defer {
                captureOperationInFlight = false
                captureTask = nil
            }
            do {
                if showsCountdown {
                    for value in stride(from: 3, through: 1, by: -1) {
                        withAnimation(.easeInOut(duration: 0.15)) { countdown = value }
                        UIAccessibility.post(notification: .announcement, argument: "\(value)")
                        try await Task.sleep(for: .seconds(1))
                    }
                }
                countdown = nil
                guard framingAndSensorReady else {
                    UIAccessibility.post(
                        notification: .announcement,
                        argument: "Hold still and match the outline before capturing"
                    )
                    return
                }

                var frame: BodyCapturedFrame
                if kind == .photos {
                    frame = try await photoCamera.capture(orientation: orientation)
                } else {
                    frame = try scanCamera.capture(orientation: orientation)
                }
                let sensorEvidence = BodyCaptureSensorEvidence(
                    deviceRollDegrees: motionMonitor.deviceRollDegrees,
                    deviceMotionScore: motionMonitor.motionScore,
                    depthFiniteFraction: frame.depthFiniteFraction,
                    depthMediumOrHighConfidenceFraction:
                        frame.depthMediumOrHighConfidenceFraction,
                    trackingState: frame.trackingState,
                    liveFramingState: liveAssessment.state
                )
                frame.quality = await BodyCaptureQualityAnalyzer.analyze(
                    jpegData: frame.jpegData,
                    orientation: orientation,
                    sensorEvidence: sensorEvidence
                )
                try Task.checkCancellation()
                withAnimation(.easeInOut(duration: 0.2)) { reviewFrame = frame }
                UIAccessibility.post(
                    notification: .announcement,
                    argument: frame.quality?.statusText ?? "Review captured view"
                )
            } catch is CancellationError {
                countdown = nil
            } catch {
                countdown = nil
                captureError = error.localizedDescription
            }
        }
    }

    private func updateExpectedOrientation() {
        if kind == .photos {
            photoCamera.setExpectedOrientation(orientation)
        } else {
            scanCamera.setExpectedOrientation(orientation)
        }
    }

    private func updateAutoCapture() {
        guard !isReviewing,
              countdown == nil,
              captureTask == nil,
              isCaptureReady else {
            if !framingAndSensorReady {
                autoCaptureTask?.cancel()
                autoCaptureTask = nil
            }
            return
        }
        guard autoCaptureTask == nil else { return }
        autoCaptureTask = Task { @MainActor in
            defer { autoCaptureTask = nil }
            do {
                // Keep the green confirmation visible long enough to be
                // understood before the automatic shutter fires.
                try await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled, isCaptureReady, !isReviewing else { return }
                startCapture(showsCountdown: false)
            } catch {}
        }
    }

    private func acceptReview() {
        guard let reviewFrame else { return }
        let completedFrames = acceptedFrames + [reviewFrame]

        if viewIndex < orientations.count - 1 {
            acceptedFrames = completedFrames
            withAnimation(.snappy(duration: 0.28)) {
                self.reviewFrame = nil
                viewIndex += 1
            }
            UIAccessibility.post(
                notification: .screenChanged,
                argument: "Next: \(orientations[viewIndex].label) view"
            )
        } else {
            onComplete(completedFrames)
        }
    }
}

/// A live visualization of the same Vision pose used by framing, motion, and
/// automatic-capture eligibility. It intentionally performs no extra model
/// inference; every segment is omitted unless both endpoint joints clear the
/// confidence floor.
private struct BodyLiveSkeletonOverlay: View {
    let pose: BodyLivePoseSnapshot?
    let projectionMode: BodyLivePoseProjectionMode
    let confirmed: Bool

    private static let bones: [(BodyPoseLandmarkID, BodyPoseLandmarkID)] = [
        (.nose, .neck),
        (.neck, .leftShoulder), (.neck, .rightShoulder),
        (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.neck, .root),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.root, .leftHip), (.root, .rightHip),
        (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle)
    ]

    var body: some View {
        GeometryReader { _ in
            Canvas { context, size in
                guard let pose else { return }
                let projectedPairs: [(BodyPoseLandmarkID, CGPoint)] = pose.points.compactMap {
                    point -> (BodyPoseLandmarkID, CGPoint)? in
                        guard point.confidence >= BodyLivePoseSnapshot.minimumDisplayConfidence,
                              let location = BodyLivePoseProjection.point(
                                point,
                                imageAspectRatio: pose.orientedImageAspectRatio,
                                viewportSize: size,
                                mode: projectionMode
                              ) else { return nil }
                        return (point.landmark, location)
                    }
                let projected = Dictionary(uniqueKeysWithValues: projectedPairs)
                guard projected.count >= 2 else { return }

                let skeletonColor = confirmed
                    ? Color(hex: 0x32D074)
                    : Module.body.accent.accent
                let shadowColor = Color.black.opacity(0.62)

                for (startJoint, endJoint) in Self.bones {
                    guard let start = projected[startJoint],
                          let end = projected[endJoint] else { continue }
                    var bone = Path()
                    bone.move(to: start)
                    bone.addLine(to: end)
                    context.stroke(
                        bone,
                        with: .color(shadowColor),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    context.stroke(
                        bone,
                        with: .color(skeletonColor),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                }

                for location in projected.values {
                    let halo = CGRect(
                        x: location.x - 6,
                        y: location.y - 6,
                        width: 12,
                        height: 12
                    )
                    let joint = CGRect(
                        x: location.x - 4,
                        y: location.y - 4,
                        width: 8,
                        height: 8
                    )
                    context.fill(Path(ellipseIn: halo), with: .color(shadowColor))
                    context.fill(Path(ellipseIn: joint), with: .color(skeletonColor))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct BodyPersonOutlineShape: Shape {
    let isSide: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let x = rect.minX
        let y = rect.minY
        let w = rect.width
        let h = rect.height

        path.addEllipse(in: CGRect(
            x: x + w * (isSide ? 0.37 : 0.34),
            y: y,
            width: w * (isSide ? 0.27 : 0.32),
            height: h * 0.12
        ))

        if isSide {
            path.move(to: CGPoint(x: x + w * 0.49, y: y + h * 0.12))
            path.addCurve(
                to: CGPoint(x: x + w * 0.57, y: y + h * 0.52),
                control1: CGPoint(x: x + w * 0.40, y: y + h * 0.24),
                control2: CGPoint(x: x + w * 0.62, y: y + h * 0.38)
            )
            path.addLine(to: CGPoint(x: x + w * 0.45, y: y + h * 0.64))
            path.move(to: CGPoint(x: x + w * 0.48, y: y + h * 0.24))
            path.addLine(to: CGPoint(x: x + w * 0.58, y: y + h * 0.50))
            path.addLine(to: CGPoint(x: x + w * 0.54, y: y + h * 0.66))
            path.move(to: CGPoint(x: x + w * 0.46, y: y + h * 0.63))
            path.addLine(to: CGPoint(x: x + w * 0.40, y: y + h * 0.82))
            path.addLine(to: CGPoint(x: x + w * 0.39, y: y + h * 0.99))
            path.move(to: CGPoint(x: x + w * 0.55, y: y + h * 0.63))
            path.addLine(to: CGPoint(x: x + w * 0.61, y: y + h * 0.82))
            path.addLine(to: CGPoint(x: x + w * 0.64, y: y + h * 0.99))
        } else {
            path.move(to: CGPoint(x: x + w * 0.50, y: y + h * 0.12))
            path.addLine(to: CGPoint(x: x + w * 0.50, y: y + h * 0.57))
            path.move(to: CGPoint(x: x + w * 0.31, y: y + h * 0.22))
            path.addLine(to: CGPoint(x: x + w * 0.69, y: y + h * 0.22))
            path.move(to: CGPoint(x: x + w * 0.31, y: y + h * 0.22))
            path.addLine(to: CGPoint(x: x + w * 0.17, y: y + h * 0.48))
            path.addLine(to: CGPoint(x: x + w * 0.12, y: y + h * 0.67))
            path.move(to: CGPoint(x: x + w * 0.69, y: y + h * 0.22))
            path.addLine(to: CGPoint(x: x + w * 0.83, y: y + h * 0.48))
            path.addLine(to: CGPoint(x: x + w * 0.88, y: y + h * 0.67))
            path.move(to: CGPoint(x: x + w * 0.36, y: y + h * 0.23))
            path.addCurve(
                to: CGPoint(x: x + w * 0.36, y: y + h * 0.58),
                control1: CGPoint(x: x + w * 0.33, y: y + h * 0.34),
                control2: CGPoint(x: x + w * 0.34, y: y + h * 0.48)
            )
            path.move(to: CGPoint(x: x + w * 0.64, y: y + h * 0.23))
            path.addCurve(
                to: CGPoint(x: x + w * 0.64, y: y + h * 0.58),
                control1: CGPoint(x: x + w * 0.67, y: y + h * 0.34),
                control2: CGPoint(x: x + w * 0.66, y: y + h * 0.48)
            )
            path.move(to: CGPoint(x: x + w * 0.44, y: y + h * 0.57))
            path.addLine(to: CGPoint(x: x + w * 0.38, y: y + h * 0.78))
            path.addLine(to: CGPoint(x: x + w * 0.36, y: y + h))
            path.move(to: CGPoint(x: x + w * 0.56, y: y + h * 0.57))
            path.addLine(to: CGPoint(x: x + w * 0.62, y: y + h * 0.78))
            path.addLine(to: CGPoint(x: x + w * 0.64, y: y + h))
        }
        return path
    }
}

private struct CaptureChip: View {
    let text: String
    var accent = false

    var body: some View {
        Text(text)
            .font(BodyFont.text(12, .semibold))
            .foregroundStyle(accent ? Tokens.ink : .white)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(accent ? Module.body.accent.tint : .black.opacity(0.78), in: Capsule())
    }
}

// MARK: - Processing

private struct BodyProcessingView: View {
    let kind: BodyCaptureKind
    let onProcess: () async -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            ZStack {
                Circle().stroke(.white.opacity(0.12), lineWidth: 12)
                Image(systemName: "figure.arms.open")
                    .font(.system(size: 58, weight: .light))
                    .foregroundStyle(.white)
                ProgressView()
                    .controlSize(.large)
                    .tint(Module.body.accent.accent)
                    .offset(y: 94)
            }
            .frame(width: 138, height: 138)
            .accessibilityHidden(true)

            Text("Saving your Body check-in")
                .font(BodyFont.display(26, .heavy))
                .foregroundStyle(.white)
                .padding(.top, 42)

            Text(processingDetail)
                .font(BodyFont.text(14, .semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 28)
                .padding(.top, 8)

            Spacer()

            Text("Keep Axis open for a moment")
                .font(BodyFont.text(13.5, .bold))
                .foregroundStyle(.white)
                .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tokens.cameraBg)
        .toolbar(.hidden, for: .tabBar)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Saving your Body check-in")
        .accessibilityValue(processingDetail)
        .task { await onProcess() }
    }

    private var processingDetail: String {
        switch kind {
        case .photos:
            return "Protecting your photos and preparing dashboard previews."
        case .fullScan:
            return "Protecting captured views, available sensor data, and provenance."
        }
    }
}

// MARK: - Readout

private struct BodyReadoutView: View {
    let session: BodyScanSession?
    let onTrend: () -> Void
    let onDone: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BodyOverline("Saved on this iPhone", tint: Module.body.accent.deep)

                    Text(session?.kind == .fullScan ? "Body capture\nsaved" : "Progress photos\nsaved")
                        .font(BodyFont.display(32, .heavy))
                        .tracking(-0.7)
                        .lineSpacing(-1)

                    Card(style: .tint) {
                        HStack(spacing: 14) {
                            Image(systemName: session?.kind == .fullScan ? "viewfinder" : "camera.fill")
                                .font(.system(size: 23, weight: .semibold))
                                .foregroundStyle(Module.body.accent.deep)
                                .frame(width: 52, height: 52)
                                .background(Module.body.accent.tint, in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(session?.route.title ?? "Body check-in")
                                    .font(BodyFont.display(18, .heavy))
                                    .foregroundStyle(Module.body.accent.deep)
                                Text(session?.route.detail ?? "Stored locally")
                                    .font(BodyFont.text(12.5, .medium))
                                    .foregroundStyle(Tokens.ink)
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    VStack(spacing: 8) {
                        readoutRow(
                            label: "Views saved",
                            value: "\(session?.frames.count ?? 0)"
                        )
                        readoutRow(
                            label: "Depth captured",
                            value: session?.hasDepth == true ? "Yes" : "No"
                        )
                        if let height = session?.heightCentimeters {
                            readoutRow(label: "Height prior", value: "\(height.formatted(.number.precision(.fractionLength(0...1)))) cm")
                        }
                    }

                    BodyNotice(text: measurementNotice)
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 20)
                .padding(.bottom, 20)
                .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }

            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: 8) {
                        BodyPrimaryButton(title: "View photos", action: onTrend)
                        BodyQuietButton(title: "Done", action: onDone)
                    }
                } else {
                    HStack(spacing: 10) {
                        BodyPrimaryButton(title: "View photos", action: onTrend)
                        BodyQuietButton(title: "Done", action: onDone)
                            .frame(width: 112)
                    }
                }
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.bottom, 14)
        }
        .background(Tokens.bg)
    }

    private func readoutRow(label: String, value: String) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 5) {
                    Text(label).font(BodyFont.text(14, .bold))
                    Text(value)
                        .font(BodyFont.display(18, .heavy))
                        .foregroundStyle(Tokens.ink)
                }
            } else {
                HStack {
                    Text(label).font(BodyFont.text(14, .bold))
                    Spacer()
                    Text(value)
                        .font(BodyFont.display(18, .heavy))
                        .foregroundStyle(Tokens.ink)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .foregroundStyle(Tokens.ink)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }

    private var measurementNotice: String {
        if session?.kind == .photos {
            return "These are visual progress photos. Axis has not generated body measurements from them."
        }
        if session?.hasDepth == true {
            return "Axis is creating height-scaled silhouette estimates and 2D posture observations on this iPhone. They are for repeatable wellness tracking, not diagnosis or tape-equivalent accuracy."
        }
        return "Axis is creating approximate measurements from your entered height plus the front and side silhouettes. Camera-only estimates are not exact 3D measurements or medical results."
    }
}

// MARK: - Shared Body chrome

private struct BodyTopBar: View {
    let title: String
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: 7))
            .accessibilityLabel("Back")
            Text(title)
                .font(BodyFont.display(26, .heavy))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
        }
        .padding(.horizontal, Tokens.screenPad)
        .padding(.vertical, 12)
        .frame(maxWidth: BodyLayout.readableMaxWidth)
        .frame(maxWidth: .infinity)
        .background(Tokens.bg)
    }
}
