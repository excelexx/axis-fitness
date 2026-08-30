import SwiftUI
import UIKit

// MARK: - Body flow

/// Body owns its complete navigation state and protected capture library so
/// changes here do not affect the Today, Face, or You tabs.
struct BodyRootView: View {
    @State private var route: BodyRoute = .dashboard
    @State private var showingScanChooser = false
    @State private var captureHeightCentimeters: Double?
    @State private var pendingCapture: BodyCaptureDraft?
    @State private var latestSavedSession: BodyScanSession?
    @StateObject private var library: BodyLibrary
    @Binding private var usesDarkSurface: Bool

    init(accountID: String, usesDarkSurface: Binding<Bool>) {
        _library = StateObject(wrappedValue: BodyLibrary(accountID: accountID))
        _usesDarkSurface = usesDarkSurface
    }

    private var showFirstScanTutorial: Bool {
        false
    }

    private var screenUsesDarkSurface: Bool {
        switch route {
        case .capture, .processing:
            return true
        case .dashboard:
            // The first-scan coach mark dims the entire Body screen.
            return showFirstScanTutorial
        case .preparation, .readout, .bodyChanges, .timeline:
            return false
        }
    }

    var body: some View {
        Group {
            switch route {
            case .dashboard:
                BodyDashboardView(
                    sessions: library.sessions,
                    thumbnails: library.thumbnails,
                    isLoaded: library.isLoaded,
                    showFirstScanTutorial: showFirstScanTutorial,
                    onNewScan: {
                        showingScanChooser = true
                    },
                    onTimeline: { route = .timeline },
                    loadThumbnail: { frame in
                        await library.loadThumbnail(for: frame)
                    }
                )
            case let .preparation(kind):
                BodyPreparationView(
                    kind: kind,
                    onBack: {
                        route = .dashboard
                    },
                    onStart: { height in
                        captureHeightCentimeters = height
                        route = .capture(kind)
                    }
                )
            case let .capture(kind):
                BodyCaptureView(
                    kind: kind,
                    onCancel: { route = .preparation(kind) },
                    onComplete: { frames in
                        let route = BodyCaptureCapabilities.intendedRoute(for: kind)
                        pendingCapture = BodyCaptureDraft(
                            kind: kind,
                            route: route,
                            heightCentimeters: captureHeightCentimeters,
                            frames: frames
                        )
                        self.route = .processing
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
                BodyChangesView(onBack: { route = .dashboard })
            case .timeline:
                BodyTimelineView(
                    sessions: library.sessions,
                    thumbnails: library.thumbnails,
                    onBack: { route = .dashboard },
                    loadThumbnail: { frame in
                        await library.loadThumbnail(for: frame)
                    }
                )
            }
        }
        // Body uses fixed light surfaces from the handoff. Pinning the default
        // foreground here prevents adaptive Dark Mode text from becoming white
        // on those white cards; dark/camera surfaces set white explicitly.
        .foregroundStyle(Tokens.ink)
        .animation(.easeInOut(duration: 0.22), value: route)
        .module(.body)
        .onChange(of: screenUsesDarkSurface, initial: true) { _, isDark in
            usesDarkSurface = isDark
        }
        .task {
            await library.load()
        }
        .alert(
            "Body needs attention",
            isPresented: Binding(
                get: { library.errorMessage != nil },
                set: { if !$0 { library.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { library.errorMessage = nil }
        } message: {
            Text(library.errorMessage ?? "Please try again.")
        }
        .sheet(isPresented: $showingScanChooser) {
            BodyScanChooserView { kind in
                showingScanChooser = false
                route = .preparation(kind)
            }
            .module(.body)
            .presentationDetents([.height(390)])
            .presentationDragIndicator(.visible)
            .presentationBackground(Tokens.bg)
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
            async let minimumDisplay: Void = Task.sleep(for: .milliseconds(1_250))
            let saved = try await library.save(pendingCapture)
            try? await minimumDisplay
            guard !Task.isCancelled else { return }
            latestSavedSession = saved
            self.pendingCapture = nil
            route = .readout
        } catch is CancellationError {
            return
        } catch {
            library.errorMessage = error.localizedDescription
            route = .dashboard
        }
    }
}

private enum BodyRoute: Hashable {
    case dashboard
    case preparation(BodyCaptureKind)
    case capture(BodyCaptureKind)
    case processing, readout, bodyChanges, timeline
}

// MARK: - Add scan chooser

private struct BodyScanChooserView: View {
    let onSelect: (BodyCaptureKind) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add to Body")
                .font(AxisFont.display(28, .heavy))
                .foregroundStyle(Tokens.ink)

            Text("Choose a quick visual check-in or a more detailed scan.")
                .font(AxisFont.text(13.5, .medium))
                .foregroundStyle(Tokens.textMuted2)

            VStack(spacing: 10) {
                ForEach(BodyCaptureKind.allCases) { kind in
                    Button {
                        onSelect(kind)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: kind.icon)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(Module.body.accent.accent)
                                .frame(width: 46, height: 46)
                                .background(Module.body.accent.tint, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(kind.title)
                                    .font(AxisFont.display(17, .heavy))
                                    .foregroundStyle(Tokens.ink)
                                Text(kind.detail)
                                    .font(AxisFont.text(12.5, .medium))
                                    .foregroundStyle(Tokens.textMuted2)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer(minLength: 8)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Tokens.textMuted)
                        }
                        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            Button("Cancel") { dismiss() }
                .font(AxisFont.text(14, .bold))
                .foregroundStyle(Tokens.textMuted2)
                .frame(maxWidth: .infinity, minHeight: 44)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, Tokens.screenPad)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(Tokens.bg)
    }
}

// MARK: - Preparation

private struct BodyPreparationView: View {
    let kind: BodyCaptureKind
    let onBack: () -> Void
    let onStart: (Double?) -> Void
    @State private var height = ""
    @FocusState private var heightIsFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            BodyTopBar(title: kind.preparationTitle, onBack: onBack)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Card(style: .tint) {
                        VStack(alignment: .leading, spacing: 7) {
                            Overline(kind == .photos ? "Two guided photos" : "Three held views", tint: Module.body.accent.deep)
                            Text(kind == .photos ? "Front. Back." : "Front. Side. Back.")
                                .font(AxisFont.display(24, .heavy))
                                .foregroundStyle(Module.body.accent.deep)
                            Text(preparationCopy)
                                .font(AxisFont.text(13.5, .medium))
                                .foregroundStyle(Module.body.accent.deep)
                                .lineSpacing(5)
                        }
                    }

                    SectionLabel("Before you start")
                    BodyChecklistRow(icon: "tshirt", title: "Fitted clothing", detail: "Tie back long hair. Keep arms clear of your torso.")
                    BodyChecklistRow(icon: "lightbulb", title: "Even light", detail: "Use a plain background without hard shadows.")
                    BodyChecklistRow(icon: "figure.stand", title: "Same routine", detail: "Bare feet, normal exhale, ideally before eating.")

                    compactHeightField

                    Notice(text: privacyAndCapabilityCopy)
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            BodyCircularStartButton {
                heightIsFocused = false
                let normalizedHeight = height.replacingOccurrences(of: ",", with: ".")
                onStart(Double(normalizedHeight))
            }
            .padding(.top, 10)
            .padding(.bottom, 92)
        }
        .background(Tokens.bg)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    heightIsFocused = false
                }
                .font(AxisFont.text(15, .bold))
            }
        }
    }

    private var compactHeightField: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Overline("Height · optional", muted: true)
                Text("Helps scale camera-only scans")
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textMuted)
            }

            Spacer(minLength: 4)

            HStack(spacing: 5) {
                TextField("175", text: $height)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(AxisFont.text(17, .semibold))
                    .foregroundStyle(Tokens.ink)
                    .focused($heightIsFocused)
                    .frame(width: 54)

                Text("cm")
                    .font(AxisFont.text(12, .semibold))
                    .foregroundStyle(Tokens.textMuted)
            }
            .padding(.horizontal, 12)
            .frame(width: 112, height: 48)
            .background(Tokens.bg, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 70)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .onTapGesture {
            heightIsFocused = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityHint("Enter height in centimeters")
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
                return "LiDAR is available. Axis will save synchronized RGB, depth, confidence, and camera calibration for each held view on this device."
            }
            return "This iPhone will use calibrated camera views without fabricated depth. Shape ratios can be explored later, but this route does not claim exact metric 3D."
        }
    }
}

private struct BodyCircularStartButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Start")
                .font(AxisFont.display(15, .heavy))
                .foregroundStyle(.white)
                .frame(width: 76, height: 76)
                .background(Module.body.accent.accent, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start capture")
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
                .foregroundStyle(Module.body.accent.accent)
                .frame(width: 42, height: 42)
                .background(Module.body.accent.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AxisFont.text(14, .bold))
                    .foregroundStyle(Tokens.ink)
                Text(detail).font(AxisFont.text(12.5, .medium)).foregroundStyle(Tokens.textMuted)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
    }
}

// MARK: - Guided capture

private struct BodyCaptureView: View {
    let kind: BodyCaptureKind
    let onCancel: () -> Void
    let onComplete: ([BodyCapturedFrame]) -> Void

    @StateObject private var photoCamera = BodyPhotoCameraController()
    @StateObject private var scanCamera = BodyARCaptureController()
    @State private var viewIndex = 0
    @State private var ghostOn = true
    @State private var acceptedFrames: [BodyCapturedFrame] = []
    @State private var reviewFrame: BodyCapturedFrame?
    @State private var countdown: Int?
    @State private var captureError: String?
    @State private var showingDiscardConfirmation = false
    @State private var captureTask: Task<Void, Never>?
    @State private var captureOperationInFlight = false

    private var orientations: [BodyOrientation] { kind.orientations }
    private var orientation: BodyOrientation { orientations[viewIndex] }

    private var cameraState: BodyCameraState {
        kind == .photos ? photoCamera.state : scanCamera.state
    }

    private var isCaptureReady: Bool {
        guard cameraState.isReady,
              !captureOperationInFlight,
              !photoCamera.isCapturing,
              !scanCamera.isCapturing else { return false }
        if kind == .fullScan && scanCamera.supportsDepth {
            return scanCamera.hasDepthFrame
        }
        return true
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0x313136), Tokens.cameraChip],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                liveOrReviewPreview
                cameraGrid

                VStack {
                    HStack {
                        Button(action: requestClose) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(.black.opacity(0.55), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close capture")

                        Text("\(kind == .photos ? "Photo" : "View") \(viewIndex + 1) of \(orientations.count) · \(orientation.label)")
                            .font(AxisFont.text(12, .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(.black.opacity(0.55), in: Capsule())

                        Spacer()

                        Text(statusLabel)
                            .font(AxisFont.text(12, .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(isCaptureReady ? Module.body.accent.accent : .black.opacity(0.55), in: Capsule())
                    }
                    .padding(14)

                    Spacer()

                    if reviewFrame == nil {
                        ViewThatFits(in: .vertical) {
                            captureGuide(height: 360, figureSize: 180)
                            captureGuide(height: 300, figureSize: 148)
                            captureGuide(height: 240, figureSize: 116)
                        }
                        .id(orientation)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }

                    Text(reviewFrame == nil ? cue : "Review your \(orientation.label) view")
                        .font(AxisFont.display(20, .heavy))
                        .foregroundStyle(.white)
                        .padding(.top, 12)

                    if let quality = reviewFrame?.quality {
                        Label(
                            quality.statusText,
                            systemImage: quality.blocksAcceptance
                                ? "exclamationmark.triangle.fill"
                                : (quality.issues.isEmpty ? "checkmark.circle.fill" : "info.circle.fill")
                        )
                        .font(AxisFont.text(12.5, .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            quality.blocksAcceptance
                                ? Color.red.opacity(0.82)
                                : Color.black.opacity(0.64),
                            in: Capsule()
                        )
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                    }

                    Spacer()

                    HStack(spacing: 7) {
                        CaptureChip(text: "rear camera")
                        CaptureChip(text: "3s timer")
                        CaptureChip(text: captureModeLabel, accent: true)
                    }
                    .padding(14)
                }

                if let countdown {
                    Circle()
                        .fill(.black.opacity(0.72))
                        .frame(width: 118, height: 118)
                        .overlay {
                            Text("\(countdown)")
                                .font(AxisFont.display(54, .heavy))
                                .foregroundStyle(.white)
                        }
                        .transition(.scale.combined(with: .opacity))
                }

                cameraUnavailableOverlay
            }
            .clipShape(RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 10)
            .padding(.top, 8)

            if reviewFrame == nil {
                HStack {
                    Button { ghostOn.toggle() } label: {
                        Text(ghostOn ? "Guide\non" : "Guide\noff")
                            .font(AxisFont.text(11, .bold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(Tokens.cameraChip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: startCountdown) {
                        Circle()
                            .fill(isCaptureReady ? Module.body.accent.accent : Tokens.textMuted)
                            .frame(width: 68, height: 68)
                            .overlay(Circle().stroke(.white, lineWidth: 5))
                    }
                    .buttonStyle(.plain)
                    .disabled(!isCaptureReady || countdown != nil)
                    .accessibilityLabel("Capture \(orientation.label) view after three seconds")

                    Spacer()

                    progressIndicator
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 14)
            } else {
                HStack(spacing: 12) {
                    Button("Retake") {
                        withAnimation(.easeInOut(duration: 0.2)) { reviewFrame = nil }
                    }
                    .font(AxisFont.text(15, .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Tokens.cameraChip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    Button(qualityBlocksAcceptance ? "Retake required" : (viewIndex == orientations.count - 1 ? "Save set" : "Use photo")) {
                        acceptReview()
                    }
                    .font(AxisFont.text(15, .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(
                        qualityBlocksAcceptance ? Tokens.textMuted : Module.body.accent.accent,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .disabled(qualityBlocksAcceptance)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
        }
        // iOS 26's floating tab bar and edge-to-edge TabView intentionally
        // overlay content. Keep capture controls inside the unobstructed area
        // instead of letting the Dynamic Island or tab glass cover them.
        .safeAreaPadding(.top, 8)
        .safeAreaPadding(.bottom, 88)
        .background(Tokens.cameraBg)
        .onAppear(perform: startCamera)
        .onDisappear(perform: stopCamera)
        .alert("Capture failed", isPresented: Binding(
            get: { captureError != nil },
            set: { if !$0 { captureError = nil } }
        )) {
            Button("Try again", role: .cancel) { captureError = nil }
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

    @ViewBuilder
    private var liveOrReviewPreview: some View {
        if let reviewFrame, let image = UIImage(data: reviewFrame.jpegData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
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
                .font(AxisFont.display(20, .heavy))
            Text(detail)
                .font(AxisFont.text(13, .medium))
                .foregroundStyle(Tokens.textFaint)
                .multilineTextAlignment(.center)
            Button(buttonTitle, action: action)
                .font(AxisFont.text(14, .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(minHeight: 46)
                .background(Module.body.accent.accent, in: Capsule())
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: 290)
        .background(.black.opacity(0.84), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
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
                .font(AxisFont.text(11, .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 52, height: 52)
        .background(Tokens.cameraChip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
        case .front: return "Face forward · arms relaxed"
        case .side: return "Turn left · look ahead"
        case .back: return "Face away · hold still"
        }
    }

    private var statusLabel: String {
        if kind == .fullScan && scanCamera.supportsDepth && cameraState.isReady && !scanCamera.hasDepthFrame {
            return "DEPTH…"
        }
        return cameraState.statusLabel
    }

    private var captureModeLabel: String {
        switch kind {
        case .photos: "photo"
        case .fullScan: scanCamera.supportsDepth ? "LiDAR" : "calibrated RGB"
        }
    }

    private var qualityBlocksAcceptance: Bool {
        reviewFrame?.quality?.blocksAcceptance == true
    }

    private func captureGuide(height: CGFloat, figureSize: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: height * 0.24, style: .continuous)
                .stroke(
                    Module.body.accent.accent.opacity(0.8),
                    style: StrokeStyle(lineWidth: 3, dash: [9, 8])
                )
                .frame(width: orientation == .side ? height * 0.31 : height * 0.42, height: height)

            Image(systemName: orientation == .side ? "figure.stand" : "figure.arms.open")
                .font(.system(size: figureSize, weight: .ultraLight))
                .foregroundStyle(Module.body.accent.light.opacity(0.72))
                .accessibilityHidden(true)
        }
        .frame(height: height)
        .opacity(ghostOn ? 1 : 0)
    }

    private func startCamera() {
        if kind == .photos {
            photoCamera.start()
        } else {
            scanCamera.start()
        }
    }

    private func stopCamera() {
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
        captureTask?.cancel()
        captureOperationInFlight = true
        captureTask = Task { @MainActor in
            defer {
                captureOperationInFlight = false
                captureTask = nil
            }
            do {
                for value in stride(from: 3, through: 1, by: -1) {
                    withAnimation(.easeInOut(duration: 0.15)) { countdown = value }
                    try await Task.sleep(for: .seconds(1))
                }
                countdown = nil

                var frame: BodyCapturedFrame
                if kind == .photos {
                    frame = try await photoCamera.capture(orientation: orientation)
                } else {
                    frame = try scanCamera.capture(orientation: orientation)
                }
                frame.quality = await BodyCaptureQualityAnalyzer.analyze(
                    jpegData: frame.jpegData,
                    orientation: orientation
                )
                try Task.checkCancellation()
                withAnimation(.easeInOut(duration: 0.2)) { reviewFrame = frame }
            } catch is CancellationError {
                countdown = nil
            } catch {
                countdown = nil
                captureError = error.localizedDescription
            }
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
        } else {
            onComplete(completedFrames)
        }
    }
}

private struct CaptureChip: View {
    let text: String
    var accent = false

    var body: some View {
        Text(text)
            .font(AxisFont.text(12, .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(accent ? Module.body.accent.accent : .black.opacity(0.6), in: Capsule())
    }
}

// MARK: - Processing

private struct BodyProcessingView: View {
    let kind: BodyCaptureKind
    let onProcess: () async -> Void
    @State private var stage = 0

    private var stages: [String] {
        switch kind {
        case .photos:
            ["Protecting originals", "Making dashboard previews", "Updating your timeline"]
        case .fullScan:
            ["Protecting captured views", "Saving sensor metadata", "Updating your timeline"]
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            ZStack {
                Circle().stroke(.white.opacity(0.12), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: CGFloat(stage + 1) / 3)
                    .stroke(Module.body.accent.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "figure.arms.open")
                    .font(.system(size: 58, weight: .light))
                    .foregroundStyle(.white)
            }
            .frame(width: 138, height: 138)

            Text("Saving your Body check-in")
                .font(AxisFont.display(26, .heavy))
                .foregroundStyle(.white)
                .padding(.top, 28)

            Text(stages[stage])
                .font(AxisFont.text(14, .semibold))
                .foregroundStyle(Tokens.textFaint)
                .padding(.top, 8)

            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(index <= stage ? Module.body.accent.accent : .white.opacity(0.14))
                        .frame(width: 54, height: 6)
                }
            }
            .padding(.top, 24)

            Spacer()

            Text("Keep Axis open for a moment")
                .font(AxisFont.text(13.5, .bold))
                .foregroundStyle(Tokens.textFaint)
                .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tokens.cameraBg)
        .task {
            async let persistence: Void = onProcess()
            for next in 1..<3 {
                do {
                    try await Task.sleep(for: .milliseconds(400))
                } catch {
                    return
                }
                stage = next
            }
            await persistence
        }
    }
}

// MARK: - Readout

private struct BodyReadoutView: View {
    let session: BodyScanSession?
    let onTrend: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Overline("Saved on this iPhone", tint: Module.body.accent.accent)

                    Text(session?.kind == .fullScan ? "Body capture\nsaved" : "Progress photos\nsaved")
                        .font(AxisFont.display(32, .heavy))
                        .tracking(-0.7)
                        .lineSpacing(-1)

                    Card(style: .tint) {
                        HStack(spacing: 14) {
                            Image(systemName: session?.kind == .fullScan ? "viewfinder" : "camera.fill")
                                .font(.system(size: 23, weight: .semibold))
                                .foregroundStyle(Module.body.accent.deep)
                                .frame(width: 52, height: 52)
                                .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 17, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(session?.route.title ?? "Body check-in")
                                    .font(AxisFont.display(18, .heavy))
                                    .foregroundStyle(Module.body.accent.deep)
                                Text(session?.route.detail ?? "Stored locally")
                                    .font(AxisFont.text(12.5, .medium))
                                    .foregroundStyle(Module.body.accent.deep)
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

                    Notice(text: measurementNotice)
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 20)
                .padding(.bottom, 20)
            }

            HStack(spacing: 10) {
                PrimaryButton(title: "View photos", action: onTrend)
                QuietButton(title: "Done", action: onDone)
                    .frame(width: 112)
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.bottom, 14)
        }
        .background(Tokens.bg)
    }

    private func readoutRow(label: String, value: String) -> some View {
        HStack {
            Text(label).font(AxisFont.text(14, .bold))
            Spacer()
            Text(value)
                .font(AxisFont.display(18, .heavy))
                .foregroundStyle(Tokens.ink)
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
            return "Depth and calibrated views are safely stored. Measurement extraction and repeatability validation are the next analysis phase; no unvalidated numbers are shown yet."
        }
        return "Calibrated RGB views are safely stored. This camera-only route does not create metric depth, so no exact 3D measurements are claimed."
    }
}

// MARK: - Dashboard

private struct BodyDashboardView: View {
    let sessions: [BodyScanSession]
    let thumbnails: [UUID: UIImage]
    let isLoaded: Bool
    let showFirstScanTutorial: Bool
    let onNewScan: () -> Void
    let onTimeline: () -> Void
    let loadThumbnail: (BodyStoredFrame) async -> Void

    private var hasCaptures: Bool { !sessions.isEmpty }
    private var latestSession: BodyScanSession? { sessions.first }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    dashboardHeader

                    if !hasCaptures {
                        Text("Your progress photos and body metrics will appear here after your first check-in.")
                            .font(AxisFont.text(13.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                            .lineSpacing(5)
                    } else {
                        Text("\(sessions.count) saved \(sessions.count == 1 ? "check-in" : "check-ins") · measurement analysis is not shown until it is validated.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                            .lineSpacing(5)
                    }

                    SectionLabel("Progress")

                    BodyHeroSkeleton()

                    SectionLabel("Measurements")

                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                        spacing: 8
                    ) {
                        ForEach(0..<4, id: \.self) { _ in
                            BodyMetricSkeleton()
                        }
                    }

                    SectionLabel("Photos")

                    HStack(spacing: 10) {
                        ForEach(0..<2, id: \.self) { index in
                            if photoItems.indices.contains(index) {
                                let item = photoItems[index]
                                BodyPhotoPreviewCard(
                                    image: thumbnails[item.frame.id],
                                    title: item.title,
                                    detail: item.detail,
                                    highlighted: item.highlighted
                                )
                                .task(id: item.frame.id) {
                                    await loadThumbnail(item.frame)
                                }
                            } else {
                                BodyPhotoSkeleton()
                            }
                        }
                    }

                    if hasCaptures {
                        BodyDashboardLink(
                            title: "Photo timeline",
                            subtitle: "Compare your saved views",
                            icon: "photo.stack",
                            action: onTimeline
                        )

                        Notice(text: "Your captures are real and stored locally. The measurement cards stay empty until the segmentation and repeatability pipeline is implemented and validated.")
                    }
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            if showFirstScanTutorial {
                BodyFirstScanTutorial(onStart: onNewScan)
                    .transition(.opacity)
            }
        }
        .background(Tokens.bg)
        .animation(.easeInOut(duration: 0.2), value: showFirstScanTutorial)
    }

    private struct PhotoItem {
        let frame: BodyStoredFrame
        let title: String
        let detail: String
        let highlighted: Bool
    }

    private var photoItems: [PhotoItem] {
        guard let latestSession else { return [] }
        let date = latestSession.createdAt.formatted(date: .abbreviated, time: .omitted)

        if sessions.count > 1,
           let latestFront = latestSession.frame(for: .front),
           let baseline = sessions.last,
           let baselineFront = baseline.frame(for: .front) {
            return [
                PhotoItem(
                    frame: baselineFront,
                    title: "Baseline",
                    detail: baseline.createdAt.formatted(date: .abbreviated, time: .omitted),
                    highlighted: false
                ),
                PhotoItem(frame: latestFront, title: "Latest", detail: date, highlighted: true)
            ]
        }

        return [.front, .back]
            .compactMap { latestSession.frame(for: $0) }
            .prefix(2)
            .enumerated()
            .map { index, frame in
                PhotoItem(
                    frame: frame,
                    title: frame.orientation.label.capitalized,
                    detail: date,
                    highlighted: index == 0
                )
            }
    }

    private var dashboardHeader: some View {
        HStack(spacing: 10) {
            Text("Body")
                .font(AxisFont.display(30, .heavy))
                .tracking(-0.6)
                .foregroundStyle(Tokens.ink)

            Spacer(minLength: 0)

            BodyAddButton(action: onNewScan)
        }
        .frame(minHeight: 48)
    }
}

private struct BodyAddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Module.body.accent.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add Body check-in")
        .accessibilityHint("Choose progress photos or a full body scan")
    }
}

private struct BodyFirstScanTutorial: View {
    let onStart: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrowRaised = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            VStack(alignment: .trailing, spacing: 7) {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.trailing, 14)
                    .offset(y: reduceMotion ? 0 : (arrowRaised ? -3 : 3))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Do your first scan")
                        .font(AxisFont.display(20, .heavy))
                        .foregroundStyle(.white)
                    Text("Tap + to add progress photos or make a full body scan.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.onInk)
                        .lineSpacing(4)
                }
                .frame(width: 240, alignment: .leading)
                .padding(16)
                .background(Tokens.ink, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            }
            .padding(.top, 72)
            .padding(.trailing, Tokens.screenPad)
            .accessibilityHidden(true)

            BodyAddButton(action: onStart)
                .padding(.top, 18)
                .padding(.trailing, Tokens.screenPad)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Start your first Body check-in")
        .accessibilityHint("Double tap to choose progress photos or a full body scan")
        .accessibilityAction(named: Text("Open scan options"), onStart)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                arrowRaised = true
            }
        }
    }
}

private struct BodyHeroSkeleton: View {
    private let barHeights: [CGFloat] = [0.32, 0.44, 0.38, 0.56, 0.49, 0.65, 0.58, 0.74, 0.68, 0.82, 0.76, 0.92]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule()
                .fill(.white.opacity(0.46))
                .frame(width: 126, height: 11)

            HStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.white.opacity(0.74))
                    .frame(width: 112, height: 48)
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Capsule().fill(.white.opacity(0.5)).frame(width: 58, height: 13)
                    Capsule().fill(.white.opacity(0.32)).frame(width: 42, height: 9)
                }
            }

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(barHeights.enumerated()), id: \.offset) { _, height in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(.white.opacity(0.34))
                        .frame(maxWidth: .infinity)
                        .frame(height: height * 58)
                }
            }
            .frame(height: 58, alignment: .bottom)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 174, alignment: .leading)
        .background(Module.body.accent.accent, in: RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress chart, no scans yet")
    }
}

private struct BodyMetricSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Capsule().fill(Tokens.textMuted.opacity(0.22)).frame(width: 72, height: 9)
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Tokens.textMuted.opacity(0.18))
                .frame(width: 86, height: 27)
            Capsule().fill(Tokens.textMuted.opacity(0.16)).frame(width: 54, height: 9)
        }
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
        .padding(15)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct BodyPhotoSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Tokens.textMuted.opacity(0.12))
                .frame(maxWidth: .infinity)
                .frame(height: 148)
            Capsule().fill(Tokens.textMuted.opacity(0.18)).frame(width: 72, height: 9)
            Capsule().fill(Tokens.textMuted.opacity(0.12)).frame(width: 44, height: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct BodyPhotoPreviewCard: View {
    let image: UIImage?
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
                } else {
                    ZStack {
                        Tokens.bg
                        ProgressView()
                            .tint(Module.body.accent.accent)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 148)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))

            Text(title)
                .font(AxisFont.text(12.5, .bold))
                .foregroundStyle(highlighted ? Module.body.accent.accent : Tokens.ink)
            Text(detail)
                .font(AxisFont.text(11.5, .medium))
                .foregroundStyle(Tokens.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct BodyHeroCard: View {
    private let bars: [CGFloat] = [0.34, 0.40, 0.37, 0.48, 0.45, 0.56, 0.54, 0.66, 0.72, 0.78, 0.88, 1]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Overline("Calf : waist index", tint: .white.opacity(0.82))
            HStack(alignment: .bottom) {
                Text(".486")
                    .font(AxisFont.display(56, .heavy))
                    .tracking(-2.2)
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("Baseline").font(AxisFont.display(18, .heavy))
                    Text("first scan").font(AxisFont.text(11, .semibold)).opacity(0.8)
                }
                .padding(.bottom, 7)
            }

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(bars.enumerated()), id: \.offset) { index, height in
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(.white.opacity(index < 6 ? 0.35 : index < 9 ? 0.5 : index < 11 ? 0.78 : 1))
                        .frame(height: max(8, height * 64))
                }
            }
            .frame(height: 64, alignment: .bottom)
            .padding(.top, 8)

            HStack {
                Text("first scan")
                Spacer()
                Text("target .500")
                Spacer()
                Text("today")
            }
            .font(AxisFont.text(11, .semibold))
            .opacity(0.76)
            .padding(.top, 8)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .foregroundStyle(.white)
        .background(Module.body.accent.accent, in: RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous))
    }
}

private struct BodyMetricTile: View {
    let label: String
    let value: String
    let delta: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(AxisFont.text(12, .semibold)).foregroundStyle(Tokens.textMuted)
            Text(value)
                .font(AxisFont.display(26, .heavy))
                .foregroundStyle(Tokens.ink)
            Text(delta)
                .font(AxisFont.text(12.5, .bold))
                .foregroundStyle(delta == "too early" ? Tokens.textMuted2 : Module.body.accent.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct BodyDashboardLink: View {
    let title: String
    let subtitle: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Module.body.accent.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AxisFont.display(16, .heavy)).foregroundStyle(.white)
                    Text(subtitle).font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textFaint)
                }
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Module.body.accent.accent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(Tokens.ink, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Body changes

private struct BodyChangesView: View {
    let onBack: () -> Void
    @State private var orientation: BodyOrientation = .front

    var body: some View {
        VStack(spacing: 0) {
            BodyTopBar(title: "Body changes", onBack: onBack)

            ScrollView {
                VStack(spacing: 14) {
                    Picker("View", selection: $orientation) {
                        ForEach(BodyOrientation.allCases) { item in
                            Text(item.label.capitalized).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .environment(\.colorScheme, .light)

                    ZStack {
                        RoundedRectangle(cornerRadius: Tokens.rHero, style: .continuous)
                            .fill(Tokens.surface)
                        VStack(spacing: 14) {
                            ZStack {
                                Image(systemName: orientation == .side ? "figure.stand" : "figure.arms.open")
                                    .font(.system(size: 215, weight: .ultraLight))
                                    .foregroundStyle(Tokens.textMuted.opacity(0.5))
                                Image(systemName: orientation == .side ? "figure.stand" : "figure.arms.open")
                                    .font(.system(size: 207, weight: .ultraLight))
                                    .foregroundStyle(Module.body.accent.accent.opacity(0.34))
                            }
                            Text("Observed silhouette · inferred depth muted")
                                .font(AxisFont.text(12, .semibold))
                                .foregroundStyle(Tokens.textMuted)
                        }
                    }
                    .frame(height: 390)

                    SectionLabel("Measurement locations")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                        Chip("waist")
                        Chip("hips")
                        Chip("calves")
                        Chip("upper arms")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Notice(text: "Axis needs a repeat scan before it can distinguish body change from capture variation.")
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Tokens.bg)
    }
}

// MARK: - Timeline

private struct BodyTimelineView: View {
    let sessions: [BodyScanSession]
    let thumbnails: [UUID: UIImage]
    let onBack: () -> Void
    let loadThumbnail: (BodyStoredFrame) async -> Void
    @State private var orientation: BodyOrientation = .front

    private struct TimelineItem: Identifiable {
        let session: BodyScanSession
        let frame: BodyStoredFrame
        var id: UUID { frame.id }
    }

    private var availableOrientations: [BodyOrientation] {
        BodyOrientation.allCases.filter { angle in
            sessions.contains { $0.frame(for: angle) != nil }
        }
    }

    private var items: [TimelineItem] {
        sessions.compactMap { session in
            guard let frame = session.frame(for: orientation) else { return nil }
            return TimelineItem(session: session, frame: frame)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            BodyTopBar(title: "Compare", onBack: onBack)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("View", selection: $orientation) {
                        ForEach(availableOrientations) { item in
                            Text(item.label.capitalized).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .environment(\.colorScheme, .light)

                    if let latest = items.first {
                        HStack(spacing: 10) {
                            if let baseline = items.last, baseline.id != latest.id {
                                BodyFrameCard(
                                    image: thumbnails[baseline.frame.id],
                                    title: "Baseline",
                                    value: baseline.session.createdAt.formatted(date: .abbreviated, time: .omitted),
                                    selected: false
                                )
                                .task(id: baseline.frame.id) {
                                    await loadThumbnail(baseline.frame)
                                }
                            }
                            BodyFrameCard(
                                image: thumbnails[latest.frame.id],
                                title: items.count > 1 ? "Latest" : orientation.label.capitalized,
                                value: latest.session.createdAt.formatted(date: .abbreviated, time: .omitted),
                                selected: true
                            )
                            .task(id: latest.frame.id) {
                                await loadThumbnail(latest.frame)
                            }
                        }
                    }

                    if items.count < 2 {
                        Notice(text: "Add another check-in in the same pose and lighting to unlock a baseline-versus-latest comparison.")
                    }

                    SectionLabel("All check-ins")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                        ForEach(items) { item in
                            VStack(spacing: 5) {
                                Group {
                                    if let image = thumbnails[item.frame.id] {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        Tokens.surface
                                            .overlay { ProgressView().tint(Module.body.accent.accent) }
                                    }
                                }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 92)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: Tokens.rThumb, style: .continuous))
                                Text(item.session.createdAt.formatted(date: .numeric, time: .omitted))
                                    .font(AxisFont.text(10.5, .semibold))
                                    .foregroundStyle(Tokens.textMuted)
                            }
                            .task(id: item.frame.id) {
                                await loadThumbnail(item.frame)
                            }
                        }
                    }
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Tokens.bg)
        .onChange(of: availableOrientations, initial: true) { _, available in
            if !available.contains(orientation), let first = available.first {
                orientation = first
            }
        }
    }
}

private struct BodyFrameCard: View {
    let image: UIImage?
    let title: String
    let value: String
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Tokens.surface
                        .overlay { ProgressView().tint(Module.body.accent.accent) }
                }
            }
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Module.body.accent.accent, lineWidth: 3)
                            .padding(2)
                    }
                }
            Text(title).font(AxisFont.text(12, .bold)).foregroundStyle(selected ? Module.body.accent.accent : Tokens.textMuted)
            Text(value).font(AxisFont.text(11.5, .medium)).foregroundStyle(Tokens.textMuted)
        }
        .frame(maxWidth: .infinity)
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
                    .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            Text(title)
                .font(AxisFont.display(26, .heavy))
                .foregroundStyle(Tokens.ink)
            Spacer()
        }
        .padding(.horizontal, Tokens.screenPad)
        .padding(.vertical, 12)
        .background(Tokens.bg)
    }
}
