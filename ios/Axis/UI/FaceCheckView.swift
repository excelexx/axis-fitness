import PhotosUI
import SwiftUI
import UIKit

/// The whole check-in loop on one screen: baseline, comparability gate, judge
/// call, verdict, trend, history, cadence — mirroring `FaceCheck.tsx`.
///
/// This is also the first time the CAMERA half of that flow can run at all.
/// The web build was verified end-to-end through the photo-import path only;
/// neither a browser preview pane nor the iOS Simulator has camera hardware.
/// On a real device this finally exercises `getUserMedia`'s native analogue —
/// live preview, ghost overlay, and the live framing hint — for real.
struct FaceCheckView: View {
    let targetId: String
    var onChanged: () -> Void

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var camera = CameraController()

    @State private var target: FaceTarget?
    @State private var checkIns: [FaceCheckIn] = []
    @State private var referenceImage: UIImage?
    @State private var busy = false
    @State private var deleting = false
    @State private var errorText: String?
    @State private var noticeText: String?
    @State private var confirmRemove = false
    @State private var showingKeySheet = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showingPhotoPicker = false
    @State private var judgeConfigured = false
    @State private var lastAnnouncedHint: String?
    @State private var reviewCandidate: FaceCaptureCandidate?
    @State private var autoCaptureGate = FaceAutoCaptureGate()
    @State private var automaticCaptureEnabled = true
    @State private var captureBeingStaged = false
    @State private var reviewFlow = FaceCaptureReviewFlow()
    @State private var isViewActive = false
    @State private var shouldAnnounceCameraReady = false
    @State private var submitTask: Task<Void, Never>?
    @State private var savedFeedbackAwaitingDismiss = false

    private var baseline: FaceCheckIn? { checkIns.first }
    private var latest: FaceCheckIn? { checkIns.count > 1 ? checkIns.last : nil }
    /// What the next check-in will be judged against. See `Template.swift` —
    /// this is not always the first photograph, and deliberately so.
    private var reference: FaceCheckIn? { Template.choose(from: checkIns)?.reference }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let target {
                    viewfinder
                    captureCopy(target: target)
                    actionButtons(target: target)

                    if errorText != nil || noticeText != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            if let errorText { Text(errorText).foregroundStyle(.red) }
                            if let noticeText { Text(noticeText).foregroundStyle(.orange) }
                        }
                        .font(.footnote)
                    }

                    if !judgeConfigured {
                        noKeyNotice
                    }

                    if let latestVerdict = latest?.verdict {
                        verdictCard(verdict: latestVerdict, target: target)
                    }

                    trendCard

                    if let epochNote = Template.describeEpochChange(in: checkIns) {
                        Notice(text: epochNote)
                    }

                    if checkIns.count > 0 {
                        Text(historySummary)
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if checkIns.count > 1 {
                        historyStrip
                    }

                    cadenceEditor(target: target)
                    deleteControl(target: target)
                } else if let errorText {
                    Card(style: .tint) {
                        VStack(alignment: .leading, spacing: 9) {
                            Text("Face history unavailable")
                                .font(AxisFont.display(18, .heavy))
                            Text(errorText)
                                .font(AxisFont.text(13, .medium))
                            Button("Try again") {
                                Task { await loadAndStartCamera() }
                            }
                            .font(AxisFont.text(13.5, .bold))
                            .foregroundStyle(Module.face.accent.deep)
                            .frame(minWidth: 96, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                    }
                } else {
                    ProgressView("Opening Face history…")
                        .font(AxisFont.text(13, .medium))
                        .frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .frame(maxWidth: Tokens.readableMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(Tokens.bg)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(target?.label ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .module(.face)
        .onAppear { isViewActive = true }
        .task { await loadAndStartCamera() }
        .onDisappear {
            isViewActive = false
            submitTask?.cancel()
            submitTask = nil
            reviewFlow.cancelSubmit()
            camera.stop()
        }
        // `onReceive` observes every analysed frame. The sample identifier also
        // lets the automatic shutter retrieve these exact approved pixels.
        .onReceive(camera.$liveFaceCaptureSample) { sample in
            handleLiveFramingSample(sample)
        }
        .onChange(of: camera.isRunning) { _, running in
            guard running, shouldAnnounceCameraReady else { return }
            shouldAnnounceCameraReady = false
            UIAccessibility.post(notification: .screenChanged, argument: "Camera ready")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                resumeCaptureIfAppropriate()
            } else {
                camera.stop()
            }
        }
        .onChange(of: showingPhotoPicker) { _, presented in
            handlePhotoPickerPresentation(presented)
        }
        .sheet(isPresented: $showingKeySheet, onDismiss: {
            Task { @MainActor in
                await loadKey()
                resumeCaptureIfAppropriate()
            }
        }) {
            NavigationStack { ComparisonSettingsView(showsDismissButton: true) }
        }
    }

    // MARK: - Viewfinder

    @ViewBuilder private var viewfinder: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 8).fill(Color.black)
            if let reviewCandidate {
                Image(uiImage: reviewCandidate.image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(x: reviewCandidate.source == .camera ? -1 : 1, y: 1)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
            } else if camera.isUnavailable {
                Text("No camera available here — either this device has none, or permission was refused.")
                    .foregroundStyle(.white).padding().multilineTextAlignment(.center)
            } else {
                CameraPreviewView(session: camera.session)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                if let referenceImage {
                    Image(uiImage: referenceImage)
                        .resizable().scaledToFill()
                        // The live selfie preview is a mirror. Flip the saved,
                        // unmirrored pixels for display only so asymmetrical
                        // features line up without changing stored evidence.
                        .scaleEffect(x: -1, y: 1)
                        .opacity(0.4)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .allowsHitTesting(false)
                }
                if let landmarkOverlay = camera.liveFaceCaptureSample?.landmarkOverlay {
                    FaceLandmarkScanOverlay(
                        landmarks: landmarkOverlay,
                        isReady: isFramingReady,
                        readyColor: faceReadyGreen
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
                }
                if let hintText = liveHintText {
                    Text(hintText)
                        .font(.caption.bold())
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(.black.opacity(0.55), in: Capsule())
                        .foregroundStyle(.white)
                        .padding(.bottom, 14)
                        .accessibilityHidden(true)
                }
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isFramingReady ? faceReadyGreen : .clear, lineWidth: 4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .topTrailing) {
            if isFramingReady {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .axisGlass(
                        .regular.tint(faceReadyGreen.opacity(0.72)),
                        in: Circle(),
                        fallback: faceReadyGreen
                    )
                    .padding(12)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .frame(maxWidth: 300)
        .frame(maxWidth: .infinity, alignment: .center)
        .axisAnimation(.easeInOut(duration: 0.18), value: isFramingReady)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Face scan camera")
        .accessibilityValue(viewfinderAccessibilityValue)
    }

    private var faceReadyGreen: Color { Color(hex: 0x34C759) }

    private var liveFramingHint: FaceCaptureFramingHint? {
        guard reviewCandidate == nil,
              camera.isRunning else { return nil }

        let sample = camera.liveFaceCaptureSample
        let position = sample?.position ?? camera.liveFacePosition
        let match = referenceDistanceMatch(position: position)
        let framing = FaceCaptureFraming.hint(
            position: position,
            referenceHint: match.hint,
            referenceMatchRequired: match.required
        )
        return FaceCaptureFraming.readinessHint(
            framing: framing,
            quality: sample?.quality
        )
    }

    private var isFramingReady: Bool {
        guard reviewCandidate == nil,
              case .some(.good) = liveFramingHint else { return false }
        return true
    }

    private var liveHintText: String? {
        guard let hint = liveFramingHint else { return nil }
        // A confirmed frame is communicated by the green outline and check.
        // Keeping the old “hold it” pill at the same time made the moment of
        // automatic capture feel ambiguous.
        if case .good = hint { return nil }
        return hint.instruction
    }

    private var viewfinderAccessibilityValue: String {
        if savedFeedbackAwaitingDismiss {
            return "Submitted photo saved. Review the comparison note below"
        }
        if let reviewCandidate {
            let captureMethod = reviewCandidate.capturedAutomatically
                ? "Automatically captured photo"
                : "Captured photo"
            return reviewCandidate.confidence == .confirmed
                ? "\(captureMethod) ready for review. Framing confirmed"
                : "\(captureMethod) ready for review. Framing was not confirmed"
        }
        if camera.isUnavailable {
            return "Camera unavailable or permission denied"
        }
        if isFramingReady {
            return "Framing confirmed. Hold still for automatic capture"
        }
        if let liveHintText {
            return referenceImage == nil
                ? "Framing guidance: \(liveHintText)"
                : "Reference photo overlay active. Framing guidance: \(liveHintText)"
        }
        if referenceImage != nil {
            return "Live preview with reference photo overlay"
        }
        return "Live camera preview"
    }

    private func announceFramingHint(_ hint: String) {
        guard lastAnnouncedHint != hint else { return }
        lastAnnouncedHint = hint
        UIAccessibility.post(
            notification: .announcement,
            argument: "Framing guidance: \(hint)"
        )
    }

    @State private var referenceFacePosition: FacePositionObservation?

    @ViewBuilder
    private func captureCopy(target: FaceTarget) -> some View {
        if savedFeedbackAwaitingDismiss {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(faceReadyGreen)
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Photo saved")
                        .font(AxisFont.text(14, .bold))
                        .foregroundStyle(Tokens.ink)
                    Text("Review the note below, then choose Done.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                faceReadyGreen.opacity(0.12),
                in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
            )
            .accessibilityElement(children: .combine)
        } else if let reviewCandidate {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: reviewCandidate.confidence == .confirmed
                      ? "checkmark.circle.fill"
                      : "exclamationmark.triangle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(reviewCandidate.confidence == .confirmed ? faceReadyGreen : Tokens.ink)
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(reviewCandidate.confidence == .confirmed
                         ? "Photo confirmed"
                         : "Photo quality wasn’t confirmed")
                        .font(AxisFont.text(14, .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(reviewCandidate.confidence.warningText
                         ?? "Check the photo, then choose Retry or Submit.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                reviewCandidate.confidence == .confirmed
                    ? faceReadyGreen.opacity(0.12)
                    : Tokens.warn.opacity(0.28),
                in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
            )
            .accessibilityElement(children: .combine)
        } else {
            Text(baseline == nil
                 ? "Keep the phone upright and aim straight ahead—not up or down. Position your face inside the frame. When the outline turns green, hold still; Axis will take your baseline automatically, then ask you to review it."
                 : "Keep the phone upright and aim straight ahead—not up or down. Line up with the faded reference. When the outline turns green, hold still; Axis will take the photo automatically.")
                .font(AxisFont.text(13.5, .medium))
                .foregroundStyle(Tokens.textMuted2)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func actionButtons(target: FaceTarget) -> some View {
        if savedFeedbackAwaitingDismiss {
            FaceCaptureReviewButton(
                title: "Done",
                systemImage: "checkmark",
                tint: Module.face.accent.accent.opacity(0.12),
                busy: false,
                action: { dismiss() }
            )
            .frame(maxWidth: 210)
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityHint("Closes this saved Face check-in")
        } else if let reviewCandidate {
            FaceCaptureReviewControls(
                busy: busy || reviewFlow.isSubmitting,
                onRetry: retryCapture,
                onSubmit: { submitReview(reviewCandidate, target: target) }
            )
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity, alignment: .center)
        } else {
            PrimaryButton(
                title: baseline == nil ? "Set baseline" : "Check in",
                busy: captureBeingStaged
            ) {
                _ = stageCameraCapture(automatic: false)
            }
            .disabled(busy || reviewFlow.isSubmitting || captureBeingStaged || !camera.isRunning)
            .frame(maxWidth: Tokens.actionMaxWidth)
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityLabel(baseline == nil ? "Set baseline" : "Check in")
            .accessibilityHint("Takes a photo, then opens Retry and Submit review controls")
            .accessibilityValue(captureBeingStaged ? "Taking photo" : "")

            Button {
                pauseCaptureForModal()
                showingPhotoPicker = true
            } label: {
                Text(baseline == nil ? "Start from an existing photo" : "Use a photo from your library")
                    .font(AxisFont.display(16, .heavy))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .foregroundStyle(Tokens.textMuted2)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
            .frame(maxWidth: Tokens.actionMaxWidth)
            .frame(maxWidth: .infinity, alignment: .center)
            .disabled(busy || reviewFlow.isSubmitting || captureBeingStaged)
            .accessibilityLabel(baseline == nil ? "Start from an existing photo" : "Use a photo from your library")
            .accessibilityHint("Opens your photo library, then asks you to review the selected photo")
            .photosPicker(
                isPresented: $showingPhotoPicker,
                selection: $photoPickerItem,
                matching: .images
            )
            .onChange(of: photoPickerItem) { _, item in
                guard let item else { return }
                captureBeingStaged = true
                automaticCaptureEnabled = false
                camera.stop()
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        stagePhotoForReview(
                            image,
                            source: .photoLibrary,
                            automatic: false,
                            readinessWasVisible: false
                        )
                    } else {
                        captureBeingStaged = false
                        errorText = "That photo could not be opened."
                        resumeCaptureIfAppropriate()
                    }
                    photoPickerItem = nil
                }
            }
        }
    }

    private func pauseCaptureForModal() {
        automaticCaptureEnabled = false
        autoCaptureGate.reset()
        lastAnnouncedHint = nil
        camera.stop()
    }

    private func resumeCaptureIfAppropriate() {
        guard isViewActive,
              scenePhase == .active,
              target != nil,
              reviewCandidate == nil,
              !busy,
              !reviewFlow.isSubmitting,
              !savedFeedbackAwaitingDismiss,
              !captureBeingStaged,
              !showingPhotoPicker,
              !showingKeySheet else { return }

        automaticCaptureEnabled = true
        autoCaptureGate.reset()
        lastAnnouncedHint = nil
        camera.start()
    }

    private func handlePhotoPickerPresentation(_ presented: Bool) {
        if presented {
            pauseCaptureForModal()
            return
        }

        // PhotosPicker normally publishes the selection as it dismisses. One
        // main-actor yield lets that update arrive before deciding this was a
        // cancellation and resuming auto-capture.
        Task { @MainActor in
            await Task.yield()
            guard photoPickerItem == nil, !captureBeingStaged else { return }
            resumeCaptureIfAppropriate()
        }
    }

    private func handleLiveFramingSample(_ sample: FaceCaptureFrameSample?) {
        guard reviewCandidate == nil else { return }

        guard camera.isRunning else {
            autoCaptureGate.reset()
            lastAnnouncedHint = nil
            return
        }

        guard let sample else {
            autoCaptureGate.reset()
            return
        }

        let match = referenceDistanceMatch(position: sample.position)
        let framing = FaceCaptureFraming.hint(
            position: sample.position,
            referenceHint: match.hint,
            referenceMatchRequired: match.required
        )
        let hint = FaceCaptureFraming.readinessHint(
            framing: framing,
            quality: sample.quality
        )

        let announcement = hint == .good
            ? "Position confirmed. Hold still for automatic capture"
            : hint.instruction
        announceFramingHint(announcement)

        guard isViewActive,
              scenePhase == .active,
              camera.isRunning,
              automaticCaptureEnabled,
              !busy,
              !reviewFlow.isSubmitting,
              !captureBeingStaged else { return }
        if autoCaptureGate.sample(
            hint,
            at: ProcessInfo.processInfo.systemUptime
        ) == .capture {
            if !stageCameraCapture(automatic: true, analysedSampleID: sample.id) {
                autoCaptureGate.reset()
            }
        }
    }

    @discardableResult
    private func stageCameraCapture(
        automatic: Bool,
        analysedSampleID: Int? = nil
    ) -> Bool {
        guard reviewCandidate == nil,
              !busy,
              !reviewFlow.isSubmitting,
              !captureBeingStaged,
              camera.isRunning else { return false }

        let readinessWasVisible = isFramingReady
        captureBeingStaged = true
        let image: UIImage?
        if let analysedSampleID {
            image = camera.capture(analysedSampleID: analysedSampleID)
        } else {
            image = camera.capture()
        }
        guard let image else {
            captureBeingStaged = false
            if automatic {
                autoCaptureGate.reset()
                automaticCaptureEnabled = true
            }
            errorText = "The camera was not ready. Hold still and try again."
            return false
        }
        stagePhotoForReview(
            image,
            source: .camera,
            automatic: automatic,
            readinessWasVisible: readinessWasVisible
        )
        return reviewCandidate != nil
    }

    private func stagePhotoForReview(
        _ image: UIImage,
        source: CaptureSource,
        automatic: Bool,
        readinessWasVisible: Bool
    ) {
        guard reviewCandidate == nil, !busy, reviewFlow.stage() else {
            captureBeingStaged = false
            return
        }

        let capturedPosition = FacePositionDetector.observe(in: image)
        let match = referenceDistanceMatch(
            position: capturedPosition
        )
        let capturedHint = FaceCaptureFraming.hint(
            position: capturedPosition,
            referenceHint: match.hint,
            referenceMatchRequired: match.required
        )
        let capturedSharpness = FaceImageSharpness.laplacianVariance(
            in: image,
            faceBox: capturedPosition?.boundingBox
        )

        automaticCaptureEnabled = false
        reviewCandidate = FaceCaptureCandidate(
            image: image,
            source: source,
            confidence: FaceCaptureReviewConfidence(
                capturedFrameHint: capturedHint,
                readinessWasVisible: readinessWasVisible,
                capturedFrameWasSharp: capturedSharpness
                    >= FaceCaptureFrameQuality.minimumLaplacianVariance
            ),
            capturedAutomatically: automatic
        )
        captureBeingStaged = false
        errorText = nil
        noticeText = nil
        camera.stop()

        UIAccessibility.post(
            notification: .screenChanged,
            argument: automatic
                ? "Photo captured automatically. Review the photo, then choose Retry or Submit."
                : "Photo ready for review. Choose Retry or Submit."
        )
    }

    /// Prefer Vision's complete face geometry for repeat positioning. A saved
    /// photo can be deliberately accepted outside the ready zone, so relative
    /// matching is enforced only when that reference has valid geometry.
    private func referenceDistanceMatch(
        position: FacePositionObservation?
    ) -> (hint: FaceCaptureFramingHint?, required: Bool) {
        if let referenceFacePosition,
           let position,
           let hint = FaceCaptureFraming.referenceHint(
               reference: referenceFacePosition,
               current: position
           ) {
            return (hint, true)
        }

        // An old, unusually lit, or deliberately accepted off-position
        // reference may not contain usable geometry. Vision's ideal-position
        // check still gives a safe baseline rather than enforcing a relative
        // range that can never intersect the absolute ready range.
        return (nil, false)
    }

    private func detectedFacePosition(in image: UIImage?) -> FacePositionObservation? {
        guard let image else { return nil }
        return FacePositionDetector.observe(in: image)
    }

    private func retryCapture() {
        guard !busy, reviewFlow.retry() else { return }
        reviewCandidate = nil
        captureBeingStaged = false
        shouldAnnounceCameraReady = true
        errorText = nil
        noticeText = nil
        resumeCaptureIfAppropriate()
        UIAccessibility.post(
            notification: .screenChanged,
            argument: "Returning to the camera"
        )
    }

    private func submitReview(_ candidate: FaceCaptureCandidate, target: FaceTarget) {
        guard !busy, reviewFlow.requestSubmit() else { return }
        submitTask = Task { @MainActor in
            let saved = await submit(
                target: target,
                image: candidate.image,
                source: candidate.source
            )
            reviewFlow.completeSubmit(succeeded: saved)
            submitTask = nil
            let hasFeedback = errorText != nil || noticeText != nil
            if saved, hasFeedback {
                savedFeedbackAwaitingDismiss = true
            } else if saved {
                reviewCandidate = nil
            }
            guard saved, !Task.isCancelled, isViewActive else { return }

            if hasFeedback {
                UIAccessibility.post(
                    notification: .screenChanged,
                    argument: "Photo saved. Review the comparison note, then choose Done."
                )
                return
            }

            UIAccessibility.post(
                notification: .screenChanged,
                argument: "Photo submitted"
            )
            dismiss()
        }
    }

    private var noKeyNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No model key yet, so check-ins are saved but not compared. The key stays with this account on this device.")
                .font(.footnote).foregroundStyle(.secondary)
            Button("Add a model key") {
                pauseCaptureForModal()
                showingKeySheet = true
            }
                .font(.footnote)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .padding(12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }

    private func verdictCard(verdict: Verdict, target: FaceTarget) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(describeVerdict(verdict, label: target.label)).font(AxisFont.display(18, .heavy))

            if weight(of: checkIns) == .single {
                Text(singleReadingCaveat).font(.footnote).foregroundStyle(.secondary)
            }
            if let latest, let against = checkIns.first(where: { $0.id == latest.referenceId }) ?? baseline,
               tooSoonToTell(against.at, latest.at) {
                Text("That was less than a day after the photo it was compared with, which is too soon for a real change.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if !verdict.evidence.isEmpty {
                ForEach(verdict.evidence, id: \.self) { Text("• \($0)").font(.footnote) }
            }
            if !verdict.confounds.isEmpty {
                Text("WORTH KNOWING").font(.caption2.bold()).foregroundStyle(.tertiary).padding(.top, 4)
                ForEach(verdict.confounds, id: \.self) { Text("• \($0)").font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }

    @ViewBuilder private var trendCard: some View {
        let trend = summarise(checkIns)
        let trendLine = describeTrend(trend)
        let standingLine = describeStanding(trend)
        if trendLine != nil || standingLine != nil {
            VStack(alignment: .leading, spacing: 4) {
                if let trendLine { Text(trendLine).font(AxisFont.display(16, .heavy)) }
                if let standingLine { Text(standingLine).font(.footnote).foregroundStyle(.secondary) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
    }

    private var historySummary: String {
        guard let first = checkIns.first, let last = checkIns.last else { return "" }
        return checkIns.count == 1
            ? "Baseline saved. Your next photo is the first one it can compare against."
            : "\(checkIns.count) check-ins over \(daysBetween(first.at, last.at)) days."
    }

    private var historyStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(checkIns.reversed().enumerated()), id: \.element.id) { index, checkIn in
                    HistoryThumbnail(
                        checkIn: checkIn, vault: model.store,
                        isBaseline: index == checkIns.count - 1
                    )
                }
            }
        }
    }

    private func cadenceEditor(target: FaceTarget) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CHECKING IN").font(.caption2.bold()).foregroundStyle(.tertiary)
            if dynamicTypeSize.isAccessibilitySize {
                Picker("Cadence", selection: cadenceBinding(for: target)) {
                    ForEach(CadenceChoice.allCases) { choice in Text(choice.rawValue).tag(choice) }
                }
                .pickerStyle(.menu)
                .frame(minHeight: 44)
                .disabled(busy || deleting)
            } else {
                Picker("Cadence", selection: cadenceBinding(for: target)) {
                    ForEach(CadenceChoice.allCases) { choice in Text(choice.rawValue).tag(choice) }
                }
                .pickerStyle(.segmented)
                .disabled(busy || deleting)
            }
        }
    }

    private func cadenceBinding(for target: FaceTarget) -> Binding<CadenceChoice> {
        Binding(
            get: { choiceForDays(target.cadenceDays) },
            set: { newChoice in changeCadence(newChoice) }
        )
    }

    private func deleteControl(target: FaceTarget) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(role: .destructive) {
                if confirmRemove { removeTarget() } else { confirmRemove = true }
            } label: {
                Text(deleting
                     ? "Deleting…"
                     : confirmRemove
                     ? "Tap again to permanently delete \u{201c}\(target.label)\u{201d}"
                     : "Stop tracking \u{201c}\(target.label)\u{201d} and delete its photos")
                    .font(.footnote)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .disabled(busy || deleting)
            if confirmRemove {
                Button("Cancel") { confirmRemove = false }
                    .font(.footnote)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                    .disabled(deleting)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Data

    @MainActor
    private func load() async {
        // A persisted-but-unjudgeable check-in deliberately stays on screen
        // until the person reads the reason and taps Done. SwiftUI can restart
        // this task after a tab switch; do not turn that retained candidate
        // back into dead Retry/Submit controls while the flow is already back
        // in its post-save camera state.
        let shouldPreserveSavedFeedback = savedFeedbackAwaitingDismiss
            && reviewCandidate != nil
        guard let vault = model.store else {
            errorText = "This account's local record is unavailable."
            return
        }
        do {
            let targets = try await FaceStore.listTargets(in: vault)
            target = targets.first { $0.id == targetId }
            guard target != nil else {
                checkIns = []
                errorText = "This tracker is no longer available."
                await loadKey()
                return
            }
            checkIns = try await FaceStore.listCheckIns(targetId: targetId, in: vault)
            if !shouldPreserveSavedFeedback {
                errorText = nil
                noticeText = nil
                savedFeedbackAwaitingDismiss = false
            }
            confirmRemove = false
            if let reference = Template.choose(from: checkIns)?.reference,
               let jpeg = try? await vault.getBlob(id: reference.blobId) {
                referenceImage = UIImage(data: jpeg)
                referenceFacePosition = detectedFacePosition(in: referenceImage)
            } else {
                referenceImage = nil
                referenceFacePosition = nil
            }
        } catch {
            errorText = "Could not load this tracker."
        }
        await loadKey()
    }

    @MainActor
    private func loadAndStartCamera() async {
        await load()
        guard !Task.isCancelled,
              isViewActive,
              scenePhase == .active,
              target != nil,
              reviewCandidate == nil else { return }
        camera.start()
    }

    @MainActor
    private func loadKey() async {
        guard let accountID = model.currentUser?.id else {
            judgeConfigured = false
            return
        }
        if case .success = JudgeFactory.make(accountID: accountID) {
            judgeConfigured = true
        } else {
            judgeConfigured = false
        }
    }

    @MainActor
    private func submit(target: FaceTarget, image: UIImage, source: CaptureSource) async -> Bool {
        guard let vault = model.store, !busy else { return false }
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else {
            errorText = "That photo could not be prepared for saving."
            return false
        }
        busy = true
        errorText = nil
        noticeText = nil
        defer { busy = false }

        // Measured once, here, and stored. `Template` ranks captures by it and
        // must not decrypt every photograph to do so.
        let skinFraction = Comparability.liveSkinFraction(of: image)
        let provenance = CaptureProvenance.current(
            source: source,
            cameraPosition: source == .camera ? camera.positionName : nil
        )

        do {
            guard let choice = Template.choose(from: checkIns) else {
                try Task.checkCancellation()
                let created = try await FaceStore.recordCheckIn(
                    .init(
                        targetId: target.id, jpegData: jpeg, verdict: nil, judgeId: nil,
                        error: nil, metrics: nil, seq: 0,
                        provenance: provenance, referenceId: nil, referenceEpoch: 0,
                        skinFraction: skinFraction
                    ),
                    in: vault
                )
                checkIns = [created]
                referenceImage = image
                referenceFacePosition = detectedFacePosition(in: image)
                onChanged()
                return true
            }

            let reference = choice.reference
            guard let referenceData = try await vault.getBlob(id: reference.blobId),
                  let referenceUIImage = UIImage(data: referenceData) else {
                errorText = "The photo this would be compared against could not be read."
                return false
            }

            // Gate the PAIR before spending a call on it. Measured on real
            // photos: a framing gap alone makes the judge report a confident
            // direction on skin that has not changed. See Comparability.swift.
            let gate = Comparability.compare(baseline: referenceUIImage, current: image)
            if let warning = gate.warning { noticeText = warning }

            // The pair is gated before a call is spent on it; everything past
            // that gate is the judge's business and lives behind the runner.
            let outcome: FaceJudgeOutcome
            if gate.ok {
                outcome = await FaceJudgeRunner.run(
                    baselineJPEG: referenceData,
                    currentJPEG: jpeg,
                    target: target,
                    daysApart: daysBetween(reference.at, Date()),
                    accountID: model.currentUser?.id ?? "",
                    referenceProvenance: reference.provenance,
                    currentProvenance: provenance
                )
            } else {
                outcome = FaceJudgeOutcome(verdict: nil, judgeId: nil, errorText: gate.reason)
            }
            let verdict = outcome.verdict
            let judgeId = outcome.judgeId
            let judgeError = outcome.errorText
            if let advisory = outcome.advisory {
                noticeText = [noticeText, advisory]
                    .compactMap { $0 }
                    .joined(separator: " ")
            }

            try Task.checkCancellation()
            let created = try await FaceStore.recordCheckIn(
                .init(
                    targetId: target.id, jpegData: jpeg, verdict: verdict, judgeId: judgeId,
                    error: judgeError,
                    metrics: .init(framingRatio: gate.framingRatio, brightnessDelta: gate.brightnessDelta, blocked: !gate.ok, warned: gate.warning != nil),
                    seq: checkIns.count,
                    provenance: provenance,
                    referenceId: reference.id, referenceEpoch: choice.epoch,
                    skinFraction: skinFraction
                ),
                in: vault
            )
            checkIns.append(created)
            if let judgeError { errorText = judgeError }
            // The reference can move as the series fills out; keep the ghost
            // showing whatever the next check-in will actually be judged on.
            await refreshReference(in: vault)
            onChanged()
            return true
        } catch is CancellationError {
            return false
        } catch {
            errorText = "That photo could not be saved."
            return false
        }
    }

    @MainActor
    private func refreshReference(in vault: AccountStore) async {
        guard let next = Template.choose(from: checkIns)?.reference else { return }
        guard let jpeg = try? await vault.getBlob(id: next.blobId) else { return }
        referenceImage = UIImage(data: jpeg)
        referenceFacePosition = detectedFacePosition(in: referenceImage)
    }

    private func changeCadence(_ choice: CadenceChoice) {
        guard let vault = model.store, var target, !busy, !deleting else { return }
        Task {
            do {
                target = try await FaceStore.setCadence(target, days: daysForChoice(choice), in: vault)
                self.target = target
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    private func removeTarget() {
        guard let vault = model.store, !busy, !deleting else { return }
        deleting = true
        errorText = nil
        Task {
            do {
                try await FaceStore.deleteTarget(targetId, in: vault)
                onChanged()
                dismiss()
            } catch {
                errorText = "This tracker could not be deleted. Try again."
                confirmRemove = false
                deleting = false
            }
        }
    }
}

/// Draws Vision's current feature geometry over the mirrored selfie preview.
/// The moving sweep is deliberately contained to the detected face, while the
/// lines themselves move only when a fresh analysed camera sample arrives.
/// That makes it feel alive without pretending to infer points between frames.
/// Shared by quick Face check-ins and the three-angle Skin scan so every live
/// face-capture route shows the same on-device landmark tracking.
struct FaceLandmarkScanOverlay: View {
    let landmarks: FaceLandmarkOverlay
    let isReady: Bool
    let readyColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(
            minimumInterval: 1.0 / 24.0,
            paused: reduceMotion
        )) { timeline in
            Canvas { context, size in
                let tint = isReady ? readyColor : Color.white.opacity(0.88)

                for line in landmarks.meshLines {
                    let path = displayPath(for: line, in: size)
                    context.stroke(
                        path,
                        with: .color(tint.opacity(0.34)),
                        style: StrokeStyle(
                            lineWidth: 0.8,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
                }

                for line in landmarks.featureLines {
                    let path = displayPath(for: line, in: size)
                    context.stroke(
                        path,
                        with: .color(tint),
                        style: StrokeStyle(
                            lineWidth: isReady ? 1.55 : 1.25,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
                }

                for point in landmarks.keyPoints {
                    let centre = landmarks.previewPoint(for: point, in: size)
                    let diameter = isReady ? 4.6 : 3.6
                    context.fill(
                        Path(ellipseIn: CGRect(
                            x: centre.x - diameter / 2,
                            y: centre.y - diameter / 2,
                            width: diameter,
                            height: diameter
                        )),
                        with: .color(tint)
                    )
                }

                drawSweep(
                    in: &context,
                    size: size,
                    tint: tint,
                    date: reduceMotion ? nil : timeline.date
                )
            }
        }
    }

    private func displayPath(
        for line: FaceLandmarkOverlay.Polyline,
        in size: CGSize
    ) -> Path {
        var path = Path()
        guard let first = line.points.first else { return path }
        path.move(to: landmarks.previewPoint(for: first, in: size))
        for point in line.points.dropFirst() {
            path.addLine(to: landmarks.previewPoint(for: point, in: size))
        }
        if line.closesPath { path.closeSubpath() }
        return path
    }

    private func drawSweep(
        in context: inout GraphicsContext,
        size: CGSize,
        tint: Color,
        date: Date?
    ) {
        let box = landmarks.boundingBox
        let firstCorner = landmarks.previewPoint(
            for: CGPoint(x: box.minX, y: box.maxY),
            in: size
        )
        let secondCorner = landmarks.previewPoint(
            for: CGPoint(x: box.maxX, y: box.minY),
            in: size
        )
        let minX = min(firstCorner.x, secondCorner.x)
        let maxX = max(firstCorner.x, secondCorner.x)
        let minY = min(firstCorner.y, secondCorner.y)
        let maxY = max(firstCorner.y, secondCorner.y)
        guard maxX > minX, maxY > minY else { return }

        let phase: Double
        if let date {
            let seconds = date.timeIntervalSinceReferenceDate
            phase = seconds.truncatingRemainder(dividingBy: 1.7) / 1.7
        } else {
            phase = 0.5
        }
        let y = minY + (maxY - minY) * CGFloat(phase)
        var sweep = Path()
        sweep.move(to: CGPoint(x: minX, y: y))
        sweep.addLine(to: CGPoint(x: maxX, y: y))
        context.stroke(
            sweep,
            with: .linearGradient(
                Gradient(colors: [.clear, tint.opacity(0.78), .clear]),
                startPoint: CGPoint(x: minX, y: y),
                endPoint: CGPoint(x: maxX, y: y)
            ),
            lineWidth: isReady ? 1.4 : 1
        )
    }
}

private struct FaceCaptureCandidate {
    let image: UIImage
    let source: CaptureSource
    let confidence: FaceCaptureReviewConfidence
    let capturedAutomatically: Bool
}

private struct FaceCaptureReviewControls: View {
    let busy: Bool
    let onRetry: () -> Void
    let onSubmit: () -> Void

    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 12) {
                controls
            }
        } else {
            controls
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            FaceCaptureReviewButton(
                title: "Retry",
                systemImage: "arrow.counterclockwise",
                tint: nil,
                busy: false,
                action: onRetry
            )
            .disabled(busy)
            .accessibilityHint("Discards this photo and returns to the camera")

            FaceCaptureReviewButton(
                title: busy ? "Submitting…" : "Submit",
                systemImage: "checkmark",
                tint: Module.face.accent.accent.opacity(0.12),
                busy: busy,
                action: onSubmit
            )
            .disabled(busy)
            .accessibilityHint("Saves this photo to the selected Face goal")
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

private struct FaceCaptureReviewButton: View {
    let title: String
    let systemImage: String
    let tint: Color?
    let busy: Bool
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, *) {
            button
                .axisGlass(
                    .clear.tint(tint).interactive(isEnabled),
                    in: Capsule(),
                    fallback: tint == nil ? Tokens.surface : Module.face.accent.tint
                )
        } else {
            button.background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var button: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView()
                        .tint(Tokens.ink)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Module.face.accent.deep)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(AxisFont.text(14.5, .bold))
                    .foregroundStyle(Tokens.ink)
            }
            .opacity(isEnabled ? 1 : 0.46)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 12)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, minHeight: 52)
    }
}

private struct HistoryThumbnail: View {
    let checkIn: FaceCheckIn
    let vault: AccountStore?
    let isBaseline: Bool
    @State private var image: UIImage?

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color(.tertiarySystemFill)
                }
            }
            .frame(width: 84, height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 5))

            Text(caption).font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .task {
            guard let vault, let data = try? await vault.getBlob(id: checkIn.blobId) else { return }
            image = UIImage(data: data)
        }
    }

    private var caption: String {
        let mark: String
        if isBaseline { mark = "base" }
        else if let verdict = checkIn.verdict {
            switch verdict.direction {
            case .improved: mark = "↑"
            case .worse: mark = "↓"
            case .unchanged: mark = "="
            case .unclear: mark = "?"
            }
        } else { mark = "—" }
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return "\(mark) \(formatter.string(from: checkIn.at))"
    }

    private var accessibilityDescription: String {
        let result: String
        if isBaseline {
            result = "Baseline photo"
        } else if let verdict = checkIn.verdict {
            switch verdict.direction {
            case .improved: result = "Improved"
            case .worse: result = "Worse"
            case .unchanged: result = "No visible change"
            case .unclear: result = "Unclear comparison"
            }
        } else {
            result = "Photo without a comparison"
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return "\(result), \(formatter.string(from: checkIn.at))"
    }
}
