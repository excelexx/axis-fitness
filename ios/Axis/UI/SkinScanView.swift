import AVFoundation
import PhotosUI
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Capturing a skin scan.
///
/// Three angles rather than one, because the analysis merges across them and a
/// single front frame sees both cheeks poorly. Each feature is averaged over the
/// frames that could actually measure it, so a three-quarter view earns its
/// place rather than being a second copy of the first.
///
/// The instructions are short and specific for a reason. Bare skin, the same
/// light, and the same distance are not politeness — they are the three things
/// that decide whether the next scan is comparable with this one, and the
/// analysis refuses frames that break the first of them outright.
struct SkinScanView: View {

    /// The angles, in the order they are asked for.
    enum Pose: String, CaseIterable, Identifiable {
        case front, left, right

        var id: String { rawValue }

        var title: String {
            switch self {
            case .front: return "Face the camera"
            case .left: return "Turn your face left"
            case .right: return "Turn your face right"
            }
        }

        var hint: String {
            switch self {
            case .front: return "Straight on, eyes level with the lens."
            case .left: return "Keep the phone still. Turn toward your left shoulder."
            case .right: return "Keep the phone still. Turn toward your right shoulder."
            }
        }

        var label: String {
            switch self {
            case .front: return "front"
            case .left: return "left side"
            case .right: return "right side"
            }
        }

        var capturePose: FaceCapturePose {
            switch self {
            case .front: return .front
            case .left: return .left
            case .right: return .right
            }
        }
    }

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var camera = CameraController()
    @State private var captured: [Pose: UIImage] = [:]
    @State private var frontSource: CaptureSource = .camera
    @State private var pose: Pose = .front
    @State private var failure: String?
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showingPhotoPicker = false
    @State private var importTask: Task<Void, Never>?
    @State private var importToken: UUID?
    @State private var importingPose: Pose?
    @State private var feedback = FaceGuidanceFeedback()
    @State private var readyFeedbackID = 0
    @State private var hasGivenReadyFeedback = false
    @State private var lastAnnouncedInstruction: FaceCaptureInstruction?
    @State private var capturedYaw: [Pose: Double] = [:]
    @State private var capturedFaceHeights: [Pose: Double] = [:]
    @State private var autoCaptureGate = FaceAutoCaptureGate()
    @State private var captureBeingStaged = false
    @State private var isViewActive = false
    @State private var savedSetup: SkinCaptureSetup?
    @State private var setupLoaded = false
    @State private var setupLoadFailed = false
    @State private var setupMode: SetupMode = .matchSaved
    @State private var showingSetupOptions = false
    @State private var capturedSetupAngles: [Pose: SkinCaptureSetup.Angle] = [:]

    private enum SetupMode { case matchSaved, learnNew, standard }

    private var deviceModel: String {
        CaptureProvenance.current(source: .camera, cameraPosition: camera.positionName).deviceModel
    }

    private var compatibleSetup: SkinCaptureSetup? {
        guard let savedSetup,
              savedSetup.isCompatible(deviceModel: deviceModel, cameraPosition: camera.positionName) else { return nil }
        return savedSetup
    }

    private var rememberedAngle: SkinCaptureSetup.Angle? {
        setupMode == .matchSaved ? compatibleSetup?.angles[pose.rawValue] : nil
    }

    private var setupMessage: String {
        if setupLoadFailed { return "Saved setup unavailable. Using the standard guide; nothing will be replaced." }
        if !setupLoaded { return "Loading your capture setup…" }
        if let target = rememberedAngle, let setup = compatibleSetup {
            return FaceRememberedSetup.lightingReminder(current: camera.liveFaceCaptureSample?.faceBrightness,
                                                        target: target)
                ?? "Matching your setup from \(setup.createdAt.formatted(date: .abbreviated, time: .omitted)). Keep the phone upright, at eye level."
        }
        if setupMode == .standard { return "Standard guide · setup learning is off for this scan." }
        return "Learning your setup. Keep the phone upright, at eye level. We'll remember a successful three-angle camera scan."
    }

    struct CaptureLayoutMetrics: Equatable {
        let minimumPreviewHeight: CGFloat
        let panelHeight: CGFloat
    }

    private static let minimumSideYawDegrees = FaceCaptureGuidance.minimumSideYaw
    private static let maximumSideYawDegrees = FaceCaptureGuidance.maximumSideYaw
    private var isImporting: Bool { importToken != nil }

    private var liveGuidance: FaceCaptureInstruction {
        FaceCaptureGuidance.instruction(
            for: camera.liveFaceCaptureSample,
            pose: pose.capturePose,
            firstSideYaw: capturedYaw[.left],
            frontFaceHeight: capturedFaceHeights[.front],
            rememberedAngle: rememberedAngle
        )
    }

    private var liveTrackingIsStable: Bool { liveGuidance == .ready }

    private var captureStatus: String? {
        if !setupLoaded { return "Loading your setup…" }
        if captureBeingStaged { return "Taking photo…" }
        if let importingPose { return "Checking the \(importingPose.label) photo…" }
        if !camera.isRunning { return camera.isUnavailable ? "Camera unavailable" : "Starting camera…" }
        return nil
    }

    var body: some View {
        NavigationStack {
            capture
            .navigationTitle("Skin scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        camera.stop()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        autoCaptureGate.reset()
                        showingSetupOptions = true
                    } label: {
                        Label("Capture setup", systemImage: "slider.horizontal.3")
                    }
                    .disabled(!setupLoaded || captureBeingStaged || isImporting)
                    .accessibilityHint("Match your saved setup, learn a new one, or use the standard guide")
                }
            }
        }
        .confirmationDialog("Capture setup", isPresented: $showingSetupOptions, titleVisibility: .visible) {
            if compatibleSetup != nil {
                Button("Match saved setup") { changeSetupMode(.matchSaved) }
            }
            if !setupLoadFailed {
                Button("Learn a new setup") { changeSetupMode(.learnNew) }
            }
            Button("Use standard guide this time") { changeSetupMode(.standard) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Changing the guide restarts these three photos. A new setup replaces the old one only after a successful scan. Imported photos never change it.")
        }
        .module(.face)
        .task(id: model.currentUser?.id) { await loadCaptureSetup() }
        .sensoryFeedback(.alignment, trigger: readyFeedbackID)
        .onAppear {
            isViewActive = true
            autoCaptureGate.reset()
            if scenePhase == .active {
                camera.start()
            }
        }
        .onDisappear {
            isViewActive = false
            cancelImport()
            autoCaptureGate.reset()
            camera.stop()
        }
        .onReceive(camera.$liveFaceCaptureSample) { sample in
            handleLiveCaptureSample(sample)
        }
        .onChange(of: showingPhotoPicker) { _, _ in
            // Opening or dismissing the picker invalidates any readiness streak
            // accumulated before that modal transition.
            autoCaptureGate.reset()
        }
        .onChange(of: showingSetupOptions) { _, _ in autoCaptureGate.reset() }
        .onChange(of: scenePhase) { _, phase in
            autoCaptureGate.reset()
            if phase == .active, isViewActive {
                camera.start()
            } else {
                camera.stop()
            }
        }
    }

    // MARK: - Capture

    private var capture: some View {
        GeometryReader { geometry in
            let metrics = Self.captureLayoutMetrics(
                availableHeight: geometry.size.height,
                accessibilitySize: dynamicTypeSize.isAccessibilitySize
            )

            VStack(spacing: 0) {
                cameraStage
                    .frame(minHeight: metrics.minimumPreviewHeight, maxHeight: .infinity)

                VStack(spacing: 0) {
                    ScrollView {
                        captureControls
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    captureAction
                        .padding(.horizontal, Tokens.screenPad)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                }
                .frame(height: metrics.panelHeight)
                .background(Tokens.bg)
            }
        }
        .background(Tokens.bg)
        .onChange(of: photoPickerItem) { _, item in
            guard let item else { return }
            beginImport(item)
        }
    }

    private var cameraStage: some View {
        GeometryReader { geometry in
            let height = min(geometry.size.height, geometry.size.width / 0.75)
            ZStack {
                Tokens.cameraBg
                if camera.isUnavailable {
                    VStack(spacing: 10) {
                        Text(camera.authorizationDenied ? "Camera access is off" : "Camera unavailable")
                            .font(AxisFont.display(18, .heavy))
                        Text(camera.authorizationDenied
                             ? "Turn it on in Settings, or import a photograph instead."
                             : "Import a photograph to continue.")
                            .font(AxisFont.text(13, .medium))
                    }
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(24)
                } else {
                    CameraPreviewView(session: camera.session)
                    FaceCaptureGuideOverlay(instruction: feedback.instruction, progress: autoCaptureGate.progress, pose: pose.capturePose)
                }
            }
            .frame(width: height * 0.75, height: height)
            .clipped()
            .overlay(alignment: .top) {
                Text("\(pose.label.capitalized) · \((Pose.allCases.firstIndex(of: pose) ?? 0) + 1) of 3")
                    .font(AxisFont.text(12, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(.top, 10)
            }
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .background(Tokens.cameraBg)
    }

    private var captureControls: some View {
        VStack(alignment: .leading, spacing: 12) {
                FaceCaptureCoachPanel(instruction: feedback.instruction,
                                      pose: pose.capturePose, status: captureStatus,
                                      setupMessage: setupMessage)

                Button {
                    autoCaptureGate.reset()
                    showingPhotoPicker = true
                } label: {
                    Group {
                        if let importingPose {
                            ProgressView("Checking \(importingPose.label) photo…")
                        } else {
                            Text("Import a photograph instead")
                        }
                    }
                    .font(AxisFont.text(13, .bold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Module.face.accent.accent)
                .disabled(isImporting || captureBeingStaged)
                .photosPicker(
                    isPresented: $showingPhotoPicker,
                    selection: $photoPickerItem,
                    matching: .images
                )

                Text("Use bare skin and even light. One scan updates your skin readings and every active goal.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)

                if let previousPose = previousCapturedPose {
                    Button {
                        retake(previousPose)
                    } label: {
                        Label("Retake \(previousPose.label)", systemImage: "arrow.counterclockwise")
                            .font(AxisFont.text(12.5, .bold))
                            .frame(minHeight: 40)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Module.face.accent.deep)
                    .fixedSize(horizontal: true, vertical: false)
                    .disabled(isImporting)
                    .accessibilityHint("Removes that angle and returns to its camera guide")
                }

                if let failure {
                    Text(failure)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.vertical, 16)
            .frame(maxWidth: Tokens.readableMaxWidth)
            .frame(maxWidth: .infinity)
            .background(Tokens.bg)
    }

    // Keep the shutter reachable even when a setup reminder wraps, or the
    // instruction panel needs to scroll at accessibility text sizes.
    private var captureAction: some View {
        PrimaryButton(title: "Take now", busy: captureBeingStaged) { take() }
            .disabled(camera.isUnavailable || !setupLoaded || showingSetupOptions
                      || !camera.isRunning || !liveTrackingIsStable || isImporting || captureBeingStaged)
            .frame(maxWidth: 210)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private func take() {
        let capturedPose = pose
        guard let sample = camera.liveFaceCaptureSample else {
            failure = "That frame could not be read. Try again."
            return
        }
        guard stageCameraCapture(sample, for: capturedPose, automatic: false) else {
            if failure == nil {
                failure = "That frame could not be read. Try again."
            }
            return
        }
    }

    private func handleLiveCaptureSample(_ sample: FaceCaptureFrameSample?) {
        guard isViewActive,
              setupLoaded,
              scenePhase == .active,
              camera.isRunning,
              !isImporting,
              !showingPhotoPicker,
              !showingSetupOptions,
              !captureBeingStaged,
              let sample else {
            autoCaptureGate.reset()
            if sample == nil { feedback.update(.findFace) }
            return
        }

        let requestedPose = pose
        guard captured[requestedPose] == nil else {
            autoCaptureGate.reset()
            return
        }
        let instruction = FaceCaptureGuidance.instruction(
            for: sample, pose: requestedPose.capturePose, firstSideYaw: capturedYaw[.left],
            frontFaceHeight: capturedFaceHeights[.front], rememberedAngle: rememberedAngle
        )
        feedback.update(instruction)
        if instruction == .ready, !hasGivenReadyFeedback {
            hasGivenReadyFeedback = true
            readyFeedbackID += 1
        }
        if feedback.instruction != lastAnnouncedInstruction {
            lastAnnouncedInstruction = feedback.instruction
#if canImport(UIKit)
            UIAccessibility.post(notification: .announcement,
                                 argument: feedback.instruction.title + ". " + feedback.instruction.detail)
#endif
        }
        let hint = instruction.framingHint
        guard autoCaptureGate.sample(
            hint,
            at: ProcessInfo.processInfo.systemUptime
        ) == .capture else { return }

        if !stageCameraCapture(sample, for: requestedPose, automatic: true) {
            autoCaptureGate.reset()
        }
    }

    @discardableResult
    private func stageCameraCapture(
        _ sample: FaceCaptureFrameSample,
        for requestedPose: Pose,
        automatic: Bool
    ) -> Bool {
        guard isViewActive,
              setupLoaded,
              scenePhase == .active,
              requestedPose == pose,
              !isImporting,
              !showingPhotoPicker,
              !showingSetupOptions,
              !captureBeingStaged,
              camera.isRunning,
              Self.captureHint(
                for: sample,
                pose: requestedPose,
                firstSideYaw: capturedYaw[.left],
                frontFaceHeight: capturedFaceHeights[.front],
                rememberedAngle: rememberedAngle
              ) == .good else { return false }

        captureBeingStaged = true
        guard let image = camera.capture(analysedSampleID: sample.id) else {
            captureBeingStaged = false
            failure = "The camera moved before the photo was taken. Hold still and try again."
            return false
        }

        captureBeingStaged = false
        capturedSetupAngles[requestedPose] = FaceRememberedSetup.angle(from: sample)
        record(
            image,
            for: requestedPose,
            yawDegrees: sample.position?.yawDegrees,
            faceHeight: sample.position?.boundingBox.map { Double($0.height) },
            automatic: automatic
        )
        return true
    }

    static func captureHint(
        for sample: FaceCaptureFrameSample,
        pose: Pose,
        firstSideYaw: Double?,
        frontFaceHeight: Double? = nil,
        rememberedAngle: SkinCaptureSetup.Angle? = nil
    ) -> FaceCaptureFramingHint {
        FaceCaptureGuidance.instruction(
            for: sample, pose: pose.capturePose, firstSideYaw: firstSideYaw,
            frontFaceHeight: frontFaceHeight, rememberedAngle: rememberedAngle
        ).framingHint
    }

    static func poseIsReady(
        _ position: FacePositionObservation?,
        for pose: Pose,
        firstSideYaw: Double?
    ) -> Bool {
        FaceCaptureGuidance.angle(position, pose: pose.capturePose,
                                  firstSideYaw: firstSideYaw) == .ready
    }

    static func importValidationError(
        _ position: FacePositionObservation?,
        for pose: Pose,
        firstSideYaw: Double?
    ) -> String? {
        guard let position, position.faceCount > 0 else {
            return "No face was found in that photograph. Choose a clear photo with your full face visible."
        }
        guard position.faceCount == 1 else {
            return "Choose a photograph with only one face."
        }
        guard let yaw = position.yawDegrees,
              let roll = position.rollDegrees,
              yaw.isFinite,
              roll.isFinite else {
            return "Axis could not read the head angle in that photograph. Choose a clearer photo."
        }
        guard abs(roll) <= 8 else {
            return "Choose a photograph with your eyes level and the phone upright."
        }
        guard poseIsReady(position, for: pose, firstSideYaw: firstSideYaw) else {
            switch pose {
            case .front:
                return "Choose a straight-on photograph for the front angle."
            case .left:
                return "Choose a quarter-turn photograph with your face turned left."
            case .right:
                guard let firstSideYaw,
                      firstSideYaw.isFinite,
                      firstSideYaw >= minimumSideYawDegrees,
                      firstSideYaw <= maximumSideYawDegrees else {
                    return "Retake the left-side photo before adding the right side."
                }
                if yaw > -minimumSideYawDegrees || yaw < -maximumSideYawDegrees {
                    return "Choose a similar quarter turn for the right side."
                }
                return "Match the right-side turn to the angle of your left-side photo."
            }
        }
        return nil
    }

    static func captureLayoutMetrics(
        availableHeight: CGFloat,
        accessibilitySize: Bool
    ) -> CaptureLayoutMetrics {
        let height = max(0, availableHeight)
        guard height > 0 else {
            return CaptureLayoutMetrics(minimumPreviewHeight: 0, panelHeight: 0)
        }

        // On short screens the preview keeps nearly half the available height.
        // Larger accessibility text gets a taller, independently scrolling
        // instruction panel without ever resizing the live camera while it
        // scrolls.
        let minimumPreview = min(accessibilitySize ? 180 : 220, height * 0.48)
        let preferredPanel = min(
            height * (accessibilitySize ? 0.56 : 0.40),
            accessibilitySize ? 520 : 420
        )
        let maximumPanel = max(0, height - minimumPreview)
        let minimumPanel = min(220, height * 0.52)
        let panel = min(max(preferredPanel, minimumPanel), maximumPanel)
        return CaptureLayoutMetrics(
            minimumPreviewHeight: minimumPreview,
            panelHeight: panel
        )
    }

    private var previousCapturedPose: Pose? {
        guard let currentIndex = Pose.allCases.firstIndex(of: pose),
              currentIndex > 0 else { return nil }
        return Pose.allCases.prefix(currentIndex).reversed().first {
            captured[$0] != nil
        }
    }

    private func beginImport(_ item: PhotosPickerItem) {
        guard importTask == nil, importToken == nil else {
            photoPickerItem = nil
            return
        }

        autoCaptureGate.reset()
        let requestedPose = pose
        let token = UUID()
        failure = nil
        importingPose = requestedPose
        importToken = token
        importTask = Task { @MainActor in
            await importPhoto(item, for: requestedPose, token: token)
        }
    }

    @MainActor
    private func importPhoto(
        _ item: PhotosPickerItem,
        for requestedPose: Pose,
        token: UUID
    ) async {
        defer { finishImport(token: token) }

        let data: Data
        do {
            guard let loaded = try await item.loadTransferable(type: Data.self) else {
                guard importToken == token else { return }
                failure = "That photograph could not be read."
                return
            }
            data = loaded
        } catch is CancellationError {
            return
        } catch {
            guard importToken == token else { return }
            failure = "That photograph could not be read."
            return
        }

        guard !Task.isCancelled,
              importToken == token,
              importingPose == requestedPose,
              pose == requestedPose else { return }
        guard let image = UIImage(data: data) else {
            failure = "That photograph could not be read."
            return
        }

        let position = FacePositionDetector.observe(in: image)
        if let validationError = Self.importValidationError(
            position,
            for: requestedPose,
            firstSideYaw: capturedYaw[.left]
        ) {
            failure = validationError
            return
        }

        if requestedPose == .front { frontSource = .photoLibrary }
        capturedSetupAngles.removeValue(forKey: requestedPose)
        // A library photo may have a different crop or aspect ratio; its
        // normalized height cannot calibrate the live camera's distance.
        record(image, for: requestedPose, yawDegrees: position?.yawDegrees)
    }

    @MainActor
    private func finishImport(token: UUID) {
        guard importToken == token else { return }
        importToken = nil
        importingPose = nil
        importTask = nil
        photoPickerItem = nil
        autoCaptureGate.reset()
    }

    private func cancelImport() {
        importTask?.cancel()
        importTask = nil
        importToken = nil
        importingPose = nil
        photoPickerItem = nil
        showingPhotoPicker = false
        autoCaptureGate.reset()
    }

    private func retake(_ retakePose: Pose) {
        guard !isImporting,
              let index = Pose.allCases.firstIndex(of: retakePose) else { return }
        for affectedPose in Pose.allCases.dropFirst(index) {
            captured.removeValue(forKey: affectedPose)
            capturedYaw.removeValue(forKey: affectedPose)
            capturedFaceHeights.removeValue(forKey: affectedPose)
            capturedSetupAngles.removeValue(forKey: affectedPose)
        }
        if retakePose == .front { frontSource = .camera }
        failure = nil
        autoCaptureGate.reset()
        pose = retakePose
        feedback = FaceGuidanceFeedback()
        hasGivenReadyFeedback = false
        lastAnnouncedInstruction = nil
    }

    private func record(
        _ image: UIImage,
        for recordedPose: Pose,
        yawDegrees: Double?,
        faceHeight: Double? = nil,
        automatic: Bool = false
    ) {
        guard recordedPose == pose, captured[recordedPose] == nil else {
            failure = "That angle changed before the photograph finished loading. Try again."
            return
        }
        failure = nil
        autoCaptureGate.reset()
        if recordedPose == .front, automatic { frontSource = .camera }
        captured[recordedPose] = image
        if let faceHeight, faceHeight.isFinite, faceHeight > 0 {
            capturedFaceHeights[recordedPose] = faceHeight
        }
        if let yawDegrees, yawDegrees.isFinite {
            capturedYaw[recordedPose] = yawDegrees
        }

        if let next = Pose.allCases.first(where: { captured[$0] == nil }) {
            pose = next
            feedback = FaceGuidanceFeedback()
            hasGivenReadyFeedback = false
            lastAnnouncedInstruction = nil
#if canImport(UIKit)
            UIAccessibility.post(
                notification: .announcement,
                argument: "\(recordedPose.label.capitalized) photo captured\(automatic ? " automatically" : ""). Next, \(next.title). \(next.hint)"
            )
#endif
        } else {
#if canImport(UIKit)
            UIAccessibility.post(
                notification: .announcement,
                argument: "\(recordedPose.label.capitalized) photo captured\(automatic ? " automatically" : ""). Measuring your skin."
            )
#endif
            submitForBackgroundAnalysis()
        }
    }

    /// Transfers ownership of the images to the app-scoped coordinator. The
    /// sheet can close immediately; switching screens no longer cancels the
    /// CPU-heavy measurement or leaves someone staring at a loading view.
    private func submitForBackgroundAnalysis() {
        guard let vault = model.store else {
            failure = "This account's local record is unavailable."
            return
        }

        let images = Pose.allCases.compactMap { pose -> (pose: String, image: UIImage)? in
            guard let image = captured[pose] else { return nil }
            return (pose.label, image)
        }

        guard let front = captured[.front], let accountID = model.currentUser?.id else { return }
        let provenance = CaptureProvenance.current(
            source: frontSource,
            cameraPosition: frontSource == .camera ? camera.positionName : nil
        )
        guard model.skinAnalysis.start(images: images, in: vault, captureSetup: pendingSetupUpdate, evaluateGoals: {
            try await FaceStore.recordScanGoals(image: front, provenance: provenance,
                                               accountID: accountID, in: vault)
        }) else {
            failure = "A skin scan is already being measured."
            return
        }
        camera.stop()
        dismiss()
    }

    private var pendingSetupUpdate: SkinCaptureSetupUpdate? {
        let angles = Dictionary(uniqueKeysWithValues: capturedSetupAngles.map { ($0.key.rawValue, $0.value) })
        return SkinCaptureSetupUpdate.proposal(existing: savedSetup, deviceModel: deviceModel,
            cameraPosition: camera.positionName, cameraAngles: angles, relearn: setupMode == .learnNew,
            enabled: setupLoaded && !setupLoadFailed && setupMode != .standard)
    }

    @MainActor
    private func loadCaptureSetup() async {
        setupLoaded = false
        setupLoadFailed = false
        savedSetup = nil
        autoCaptureGate.reset()
        guard let vault = model.store else {
            setupLoadFailed = true
            setupLoaded = true
            return
        }
        do {
            let setup = try await vault.loadData().skinCaptureSetup
            guard !Task.isCancelled else { return }
            savedSetup = setup
        } catch {
            guard !Task.isCancelled else { return }
            setupLoadFailed = true
        }
        setupLoaded = true
    }

    private func changeSetupMode(_ mode: SetupMode) {
        guard mode != setupMode else { return }
        setupMode = mode
        captured.removeAll()
        capturedYaw.removeAll()
        capturedFaceHeights.removeAll()
        capturedSetupAngles.removeAll()
        frontSource = .camera
        pose = .front
        failure = nil
        feedback = FaceGuidanceFeedback()
        hasGivenReadyFeedback = false
        lastAnnouncedInstruction = nil
        autoCaptureGate.reset()
    }
}
