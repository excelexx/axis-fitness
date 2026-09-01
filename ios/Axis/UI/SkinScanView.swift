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
            case .left: return "Turn to either side"
            case .right: return "Turn the other way"
            }
        }

        var hint: String {
            switch self {
            case .front: return "Straight on, eyes level with the lens."
            case .left: return "About a quarter turn. Hold that side when the dots appear."
            case .right: return "Cross center and make the same quarter turn on the opposite side."
            }
        }

        var label: String {
            switch self {
            case .front: return "front"
            case .left: return "side one"
            case .right: return "opposite side"
            }
        }
    }

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var camera = CameraController()
    @State private var captured: [Pose: UIImage] = [:]
    @State private var pose: Pose = .front
    @State private var failure: String?
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showingPhotoPicker = false
    @State private var importTask: Task<Void, Never>?
    @State private var importToken: UUID?
    @State private var importingPose: Pose?
    @State private var dotTargets: [Pose: FaceDotTarget] = [:]
    @State private var capturedYaw: [Pose: Double] = [:]
    @State private var autoCaptureGate = FaceAutoCaptureGate()
    @State private var captureBeingStaged = false
    @State private var isViewActive = false

    struct CaptureLayoutMetrics: Equatable {
        let minimumPreviewHeight: CGFloat
        let panelHeight: CGFloat
    }

    private var liveLandmarks: FaceLandmarkOverlay? {
        camera.liveFaceCaptureSample?.landmarkOverlay
    }

    private var liveDotTarget: FaceDotTarget? { dotTargets[pose] }

    /// Keep hollow targets visible while the person turns. The provisional
    /// target follows their facial proportions until the requested angle is
    /// stable, then `dotTargets` freezes it and the automatic shutter can use
    /// it as a real alignment reference.
    private var displayedDotTarget: FaceDotTarget? {
        Self.displayDotTarget(saved: liveDotTarget, live: liveLandmarks)
    }

    private var isImporting: Bool { importToken != nil }

    /// The shutter waits for a stable, sharp frame. Green is kept separate so
    /// it means only that the four dots and camera distance are aligned.
    private var liveTrackingIsStable: Bool {
        liveTrackingHint == .good
    }

    private var liveOverlayIsAligned: Bool {
        FaceOverlayReadiness.isGreen(alignmentHint: liveAlignmentHint)
    }

    private var liveAlignmentHint: FaceCaptureFramingHint {
        guard let sample = camera.liveFaceCaptureSample else { return .noFace }
        return Self.alignmentHint(
            for: sample,
            target: liveDotTarget,
            pose: pose,
            firstSideYaw: capturedYaw[.left]
        )
    }

    private var liveTrackingHint: FaceCaptureFramingHint {
        guard let sample = camera.liveFaceCaptureSample else { return .noFace }
        return Self.captureHint(
            for: sample,
            target: liveDotTarget,
            pose: pose,
            firstSideYaw: capturedYaw[.left]
        )
    }

    private var liveTrackingInstruction: String {
        if captureBeingStaged {
            return "Taking photo…"
        }
        if let importingPose {
            return "Checking the \(importingPose.label) photo…"
        }
        guard camera.isRunning else { return "Starting camera…" }
        guard let sample = camera.liveFaceCaptureSample else {
            return "Finding your face…"
        }
        let distance = FaceCaptureFraming.distanceHint(position: sample.position)
        guard distance == .good else { return distance.instruction }
        guard poseIsReady(sample.position) else { return pose.hint }
        guard sample.landmarkOverlay != nil else {
            return FaceCaptureFramingHint.improveLighting.instruction
        }
        if liveDotTarget == nil {
            guard sample.quality.isStable else {
                return FaceCaptureFramingHint.holdStill.instruction
            }
            guard sample.quality.isSharp else {
                return FaceCaptureFramingHint.focus.instruction
            }
            return "Locking the four target rings…"
        }
        return liveTrackingHint == .good
            ? "Aligned — hold still for automatic photo"
            : liveTrackingHint.instruction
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
            }
        }
        .module(.face)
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

                ScrollView {
                    captureControls
                }
                .scrollBounceBehavior(.basedOnSize)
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
        ZStack(alignment: .bottom) {
                Tokens.cameraBg
                if camera.isUnavailable {
                    VStack(spacing: 10) {
                        Text(camera.authorizationDenied ? "Camera access is off" : "Camera unavailable")
                            .font(AxisFont.display(18, .heavy))
                            .foregroundStyle(Tokens.onInk)
                        Text(camera.authorizationDenied
                             ? "Turn it on in Settings, or import a photograph instead."
                             : "This camera could not start. You can import a photograph instead.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.onInk.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    CameraPreviewView(session: camera.session)

                    if liveLandmarks != nil || liveDotTarget != nil {
                        FaceLandmarkScanOverlay(
                            landmarks: liveLandmarks,
                            target: displayedDotTarget,
                            isReady: liveOverlayIsAligned,
                            readyColor: Color(hex: 0x34C759)
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    }

                    Text(liveTrackingInstruction)
                        .font(AxisFont.text(12.5, .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.62), in: Capsule())
                        .padding(.bottom, 16)
                        .accessibilityLabel("Face tracking")
                        .accessibilityValue(liveTrackingInstruction)
                }
            }
        // Apply the same safe-area expansion to preview and landmarks so their
        // coordinate systems stay locked behind the navigation bar. Its height
        // is owned by the outer layout, so scrolling instructions cannot resize
        // the camera.
        .ignoresSafeArea(edges: .top)
    }

    private var captureControls: some View {
        VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    ForEach(Pose.allCases) { step in
                        Capsule()
                            .fill(captured[step] != nil ? Module.face.accent.accent : Tokens.hairline)
                            .frame(height: 4)
                    }
                }
                .accessibilityLabel("\(captured.count) of \(Pose.allCases.count) angles captured")

                Text(pose.title).font(AxisFont.display(20, .heavy))
                Text(pose.hint)
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)

                Text("Match each solid dot to its ring. Green confirms the dots and distance; Axis takes the photo automatically when you hold still.")
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Bare skin, no makeup, and the same light every time. Anything on the surface is measured instead of your skin, and the scan will say so rather than guess.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textFaint)

                PrimaryButton(
                    title: captured.count == Pose.allCases.count - 1
                        ? "Take and measure now"
                        : "Take now",
                    busy: captureBeingStaged
                ) {
                    take()
                }
                .disabled(
                    camera.isUnavailable
                        || !camera.isRunning
                        || !liveTrackingIsStable
                        || isImporting
                        || captureBeingStaged
                )
                .frame(maxWidth: Tokens.actionMaxWidth)
                .frame(maxWidth: .infinity, alignment: .center)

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
              scenePhase == .active,
              camera.isRunning,
              !isImporting,
              !showingPhotoPicker,
              !captureBeingStaged,
              let sample else {
            autoCaptureGate.reset()
            return
        }

        let requestedPose = pose
        guard captured[requestedPose] == nil else {
            autoCaptureGate.reset()
            return
        }
        let target = dotTargets[requestedPose]
        if target == nil,
           Self.poseIsReady(
            sample.position,
            for: requestedPose,
            firstSideYaw: capturedYaw[.left]
           ),
           FaceCaptureFraming.distanceHint(position: sample.position) == .good,
           sample.quality.isStable,
           sample.quality.isSharp,
           let landmarks = sample.landmarkOverlay,
           let candidate = FaceDotTarget.baseline(from: landmarks) {
            dotTargets[requestedPose] = candidate
            autoCaptureGate.reset()
            return
        }

        let hint = Self.captureHint(
            for: sample,
            target: target,
            pose: requestedPose,
            firstSideYaw: capturedYaw[.left]
        )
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
              scenePhase == .active,
              requestedPose == pose,
              !isImporting,
              !captureBeingStaged,
              camera.isRunning,
              Self.captureHint(
                for: sample,
                target: dotTargets[requestedPose],
                pose: requestedPose,
                firstSideYaw: capturedYaw[.left]
              ) == .good else { return false }

        captureBeingStaged = true
        guard let image = camera.capture(analysedSampleID: sample.id) else {
            captureBeingStaged = false
            failure = "The camera moved before the photo was taken. Hold still and try again."
            return false
        }

        captureBeingStaged = false
        record(image, for: requestedPose, yawDegrees: sample.position?.yawDegrees)
#if canImport(UIKit)
        if automatic {
            UIAccessibility.post(
                notification: .announcement,
                argument: "\(requestedPose.label.capitalized) photo captured automatically."
            )
        }
#endif
        return true
    }

    static func alignmentHint(
        for sample: FaceCaptureFrameSample,
        target: FaceDotTarget?,
        pose: Pose,
        firstSideYaw: Double?
    ) -> FaceCaptureFramingHint {
        let distance = FaceCaptureFraming.distanceHint(position: sample.position)
        guard distance == .good else { return distance }
        guard poseIsReady(
            sample.position,
            for: pose,
            firstSideYaw: firstSideYaw
        ) else { return .faceForward }
        let dots = FaceDotAlignmentAssessment.assess(
            live: sample.landmarkOverlay,
            target: target
        )
        return FaceOverlayReadiness.alignmentHint(framing: .good, dots: dots)
    }

    static func captureHint(
        for sample: FaceCaptureFrameSample,
        target: FaceDotTarget?,
        pose: Pose,
        firstSideYaw: Double?
    ) -> FaceCaptureFramingHint {
        FaceCaptureFraming.readinessHint(
            framing: alignmentHint(
                for: sample,
                target: target,
                pose: pose,
                firstSideYaw: firstSideYaw
            ),
            quality: sample.quality
        )
    }

    static func displayDotTarget(
        saved: FaceDotTarget?,
        live: FaceLandmarkOverlay?
    ) -> FaceDotTarget? {
        saved ?? live.flatMap { FaceDotTarget.baseline(from: $0) }
    }

    private func poseIsReady(_ position: FacePositionObservation?) -> Bool {
        Self.poseIsReady(
            position,
            for: pose,
            firstSideYaw: capturedYaw[.left]
        )
    }

    static func poseIsReady(
        _ position: FacePositionObservation?,
        for pose: Pose,
        firstSideYaw: Double?
    ) -> Bool {
        guard let position,
              position.faceCount == 1 else { return false }
        guard let yaw = position.yawDegrees,
              let roll = position.rollDegrees else { return false }
        guard yaw.isFinite, roll.isFinite, abs(roll) <= 8 else { return false }
        switch pose {
        case .front:
            return abs(yaw) <= 10
        case .left:
            return abs(yaw) >= 10 && abs(yaw) <= 32
        case .right:
            guard abs(yaw) >= 10, abs(yaw) <= 32,
                  let firstSideYaw,
                  firstSideYaw.isFinite,
                  abs(firstSideYaw) >= 10 else { return false }
            return yaw * firstSideYaw < 0
        }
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
                return "Choose a quarter-turn photograph from either side."
            case .right:
                guard let firstSideYaw,
                      firstSideYaw.isFinite,
                      abs(firstSideYaw) >= 10 else {
                    return "Retake side one before adding the opposite side."
                }
                if abs(yaw) < 10 || abs(yaw) > 32 {
                    return "Choose a similar quarter turn for the opposite side."
                }
                return "Choose the opposite side from side one."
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
            height * (accessibilitySize ? 0.56 : 0.44),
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
            dotTargets.removeValue(forKey: affectedPose)
        }
        failure = nil
        autoCaptureGate.reset()
        pose = retakePose
    }

    private func record(
        _ image: UIImage,
        for recordedPose: Pose,
        yawDegrees: Double?
    ) {
        guard recordedPose == pose, captured[recordedPose] == nil else {
            failure = "That angle changed before the photograph finished loading. Try again."
            return
        }
        failure = nil
        autoCaptureGate.reset()
        captured[recordedPose] = image
        if let yawDegrees, yawDegrees.isFinite {
            capturedYaw[recordedPose] = yawDegrees
        }

        if let next = Pose.allCases.first(where: { captured[$0] == nil }) {
            pose = next
        } else {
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

        guard model.skinAnalysis.start(images: images, in: vault) else {
            failure = "A skin scan is already being measured."
            return
        }
        camera.stop()
        dismiss()
    }
}
