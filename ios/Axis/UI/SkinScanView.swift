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
    @State private var failure: String?
    @State private var photoPickerItem: PhotosPickerItem?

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
