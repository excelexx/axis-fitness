import AVFoundation
import PhotosUI
import SwiftUI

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
            case .left: return "Turn slightly left"
            case .right: return "Turn slightly right"
            }
        }

        var hint: String {
            switch self {
            case .front: return "Straight on, eyes level with the lens."
            case .left: return "About a quarter turn. This is the frame that sees your right cheek."
            case .right: return "The same the other way, for the left cheek."
            }
        }

        var label: String {
            switch self {
            case .front: return "front"
            case .left: return "left 45°"
            case .right: return "right 45°"
            }
        }
    }

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @StateObject private var camera = CameraController()
    @State private var captured: [Pose: UIImage] = [:]
    @State private var pose: Pose = .front
    @State private var analysing = false
    @State private var result: SkinAnalysisResult?
    @State private var failure: String?
    @State private var photoPickerItem: PhotosPickerItem?

    /// Called when the scan is done, with what it produced.
    ///
    /// The result is passed rather than left for the caller to read back out of
    /// the vault, because the vault cannot answer the question the enrolment
    /// flow has to ask. A `SkinProfile` is stored whenever the analysis was
    /// `measured`, but `blocked` is a separate flag — a measured-and-blocked
    /// scan stores a profile too. Reconstructing "was this capture clean" from
    /// stored profiles alone would therefore mark blocked captures clean, and
    /// feed them into a noise floor that everything downstream trusts.
    ///
    /// Nil when the scan was abandoned rather than completed.
    let onFinished: (SkinAnalysisResult?) -> Void

    /// Written out rather than left to the memberwise initialiser.
    ///
    /// Swift makes the memberwise initialiser `private` when any stored
    /// property is, and every `@State` here is — so `SkinScanView { … }` from
    /// another file does not compile without this. The diagnostic points at the
    /// call site rather than at the cause, which is a poor way to find out.
    init(onFinished: @escaping (SkinAnalysisResult?) -> Void) {
        self.onFinished = onFinished
    }

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    outcome(result)
                } else if analysing {
                    ProgressView("Measuring…")
                        .font(AxisFont.text(14, .medium))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Tokens.bg)
                } else {
                    capture
                }
            }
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
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
    }

    // MARK: - Capture

    private var capture: some View {
        VStack(spacing: 0) {
            ZStack {
                Tokens.cameraBg.ignoresSafeArea(edges: .top)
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
                        .ignoresSafeArea(edges: .top)
                }
            }
            .frame(maxHeight: .infinity)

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

                Text("Bare skin, no makeup, and the same light every time. Anything on the surface is measured instead of your skin, and the scan will say so rather than guess.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textFaint)

                PrimaryButton(title: captured.count == Pose.allCases.count - 1 ? "Capture and measure" : "Capture") {
                    take()
                }
                .disabled(camera.isUnavailable || !camera.isRunning)

                PhotosPicker(selection: $photoPickerItem, matching: .images) {
                    Text("Import a photograph instead")
                        .font(AxisFont.text(13, .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Module.face.accent.accent)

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
        .background(Tokens.bg)
        .onChange(of: photoPickerItem) { _, item in
            guard let item else { return }
            Task { await importPhoto(item) }
        }
    }

    private func take() {
        guard let image = camera.capture() else {
            failure = "That frame could not be read. Try again."
            return
        }
        record(image)
    }

    private func importPhoto(_ item: PhotosPickerItem) async {
        defer { photoPickerItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            failure = "That photograph could not be read."
            return
        }
        record(image)
    }

    private func record(_ image: UIImage) {
        failure = nil
        captured[pose] = image

        if let next = Pose.allCases.first(where: { captured[$0] == nil }) {
            pose = next
        } else {
            Task { await measure() }
        }
    }

    private func measure() async {
        guard let vault = model.store else {
            failure = "This account's local record is unavailable."
            return
        }
        analysing = true
        camera.stop()
        defer { analysing = false }

        let images = Pose.allCases.compactMap { pose -> (pose: String, image: UIImage)? in
            guard let image = captured[pose] else { return nil }
            return (pose.label, image)
        }

        do {
            result = try await SkinStore.analyse(images: images, in: vault)
        } catch {
            failure = error.localizedDescription
        }
    }

    // MARK: - Harvesting

    /// The duplicate-capture ask.
    ///
    /// Shown after a good reading, rarely, and never twice in a row — the
    /// rationing is `NoiseHarvest.Policy`'s and is decided before this renders.
    ///
    /// The wording is `NoiseHarvest.askTitle` and `askBody` verbatim, and the
    /// reason for the ask is stated in it rather than left out. A second photo
    /// requested with no explanation reads as a malfunction, and someone who
    /// thinks the app failed will change how they are posing — which destroys
    /// the very comparison the second capture exists to make.
    ///
    /// "Don't ask again" is offered at the same weight as "Not now" rather than
    /// buried. This costs the person friction for the app's benefit, and an
    /// opt-out that is hard to find turns a fair trade into an unfair one.
    private var harvestAsk: some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 10) {
                Text(NoiseHarvest.askTitle)
                    .font(AxisFont.display(19, .heavy))
                Text(NoiseHarvest.askBody)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)

                PrimaryButton(title: "Take a second photo") {
                    captured.removeAll()
                    pose = .front
                    result = nil
                    camera.start()
                }
                HStack(spacing: 12) {
                    TextButton(title: NoiseHarvest.askDecline) {
                        Task { await declineHarvest(forever: false) }
                    }
                    TextButton(title: NoiseHarvest.askDeclineForever) {
                        Task { await declineHarvest(forever: true) }
                    }
                }
            }
        }
    }

    @MainActor
    private func declineHarvest(forever: Bool) async {
        guard let vault = model.store else { return }
        // Failing to record a decline is not worth an error in front of
        // someone who has just declined; the pending ask expires on the next
        // scan either way. Opting out is different -- it is a standing
        // instruction, and it is the one the person will notice being ignored.
        if forever {
            try? await NoiseStore.optOut(in: vault)
        } else {
            try? await NoiseStore.declineAsk(in: vault)
        }
        result = nil
        // Declining the harvest ask is not the end of a measurement, so there
        // is nothing to hand back.
        onFinished(nil)
        dismiss()
    }

    // MARK: - Outcome

    @ViewBuilder
    private func outcome(_ result: SkinAnalysisResult) -> some View {
        Screen {
            if result.measured {
                Overline("Measured")
                ScreenTitle(result.headline)
                Paragraph(result.summary)

                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(Int((result.confidence * 100).rounded()))% confidence")
                            .font(AxisFont.display(22, .heavy))
                        Text("From how sharp the frames were, how cleanly the landmarks were found, and how much of the face they covered.")
                            .font(AxisFont.text(12.5, .medium))
                    }
                }

                if !result.reliability.isEmpty {
                    SectionLabel("Worth knowing")
                    ForEach(result.reliability) { finding in
                        Text(finding.message)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }

                if result.harvestAsk {
                    harvestAsk
                }

                PrimaryButton(title: "See the reading") {
                    onFinished(result)
                    dismiss()
                }
            } else {
                // A refused scan says why and what to change, rather than
                // reporting a flattering number from a frame it could not read.
                Overline("Not usable")
                ScreenTitle("This scan cannot be measured")
                Paragraph(result.summary)

                ForEach(result.reliability.filter(\.blocking)) { finding in
                    Text(finding.message)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }

                PrimaryButton(title: "Try again") {
                    captured.removeAll()
                    pose = .front
                    self.result = nil
                    camera.start()
                }
            }

            SectionLabel("What each frame gave")
            ForEach(result.frames) { frame in
                Card {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(frame.pose).font(AxisFont.text(13, .bold))
                        Text(
                            frame.found
                                ? "\(frame.regionsUsed) regions · \(Int((frame.sharpness * 100).rounded()))% sharp · landmarks \(Int((frame.landmarkConfidence * 100).rounded()))%"
                                : "No face found in this frame."
                        )
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }
        }
    }
}
