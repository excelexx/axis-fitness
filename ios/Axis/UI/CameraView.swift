import AVFoundation
import SwiftUI

/// Drives the front camera and hands back plain, unmirrored `UIImage`s.
///
/// The preview layer mirrors automatically (a selfie preview should behave
/// like a mirror), but the frames this delivers to `capture()` are the raw
/// sensor output — matching the web app's rule exactly: the viewfinder and its
/// ghost are mirrored, what gets stored never is.
@MainActor
final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()
    @Published var isRunning = false
    @Published var authorizationDenied = false

    /// Refreshed at most twice a second from the live frame stream, for the
    /// framing-hint pill. Same statistic and same downsample `Comparability`
    /// uses for the actual gate, so the live hint and the eventual verdict
    /// can never quietly disagree with each other.
    @Published var liveSkinFraction: Double?

    /// Which physical camera produced the frames, recorded with every capture.
    ///
    /// Deliberately one fixed wide-angle device rather than a virtual
    /// multi-camera: Apple documents that configuration locks break when a
    /// virtual device hands off between its constituent lenses, and a silent
    /// hand-off mid-series changes the photometric output with no signal in
    /// the image. Naming it here means a future change is visible in the data
    /// rather than invisible.
    @Published private(set) var positionName: String = "front-wide" 

    private let output = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "axis.camera.frames")
    private var latestPixelBuffer: CVPixelBuffer?
    private var lastHintSampleAt: Date = .distantPast
    private let ciContext = CIContext()

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            Task { @MainActor in
                guard let self else { return }
                guard granted else {
                    self.authorizationDenied = true
                    return
                }
                self.configureAndRun()
            }
        }
    }

    private func configureAndRun() {
        guard !session.isRunning else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo

        if let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
           let input = try? AVCaptureDeviceInput(device: camera),
           session.canAddInput(input) {
            session.addInput(input)
            let name = camera.uniqueID.isEmpty ? "front-wide" : "front-wide:\(camera.localizedName)"
            Task { @MainActor in self.positionName = name }
        }

        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(output) {
            session.addOutput(output)
        }
        if let connection = output.connection(with: .video) {
            connection.videoOrientation = .portrait
            // The preview mirrors for display; the delivered buffer stays
            // un-mirrored so what gets stored matches reality, not the mirror.
            connection.isVideoMirrored = false
        }
        session.commitConfiguration()

        queue.async { [session] in
            session.startRunning()
            Task { @MainActor [weak self] in self?.isRunning = true }
        }
    }

    func stop() {
        queue.async { [session] in session.stopRunning() }
        isRunning = false
    }

    /// Snapshots the most recent frame as JPEG-ready `UIImage`. Good enough
    /// for a comparison photo; this is not a camera app chasing print quality.
    func capture() -> UIImage? {
        guard let buffer = latestPixelBuffer else { return nil }
        return Self.image(from: buffer, context: ciContext)
    }

    private static func image(from buffer: CVPixelBuffer, context: CIContext) -> UIImage? {
        let ciImage = CIImage(cvPixelBuffer: buffer)
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.latestPixelBuffer = pixelBuffer

            let now = Date()
            guard now.timeIntervalSince(self.lastHintSampleAt) >= 0.5 else { return }
            self.lastHintSampleAt = now
            if let image = Self.image(from: pixelBuffer, context: self.ciContext) {
                self.liveSkinFraction = Comparability.liveSkinFraction(of: image)
            }
        }
    }
}

/// Thin UIKit bridge for the live preview layer — SwiftUI has no native camera
/// preview, so this is the standard `UIViewRepresentable` pattern for one.
struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {}

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
