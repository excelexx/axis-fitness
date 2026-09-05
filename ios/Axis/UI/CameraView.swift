@preconcurrency import AVFoundation
import SwiftUI
@preconcurrency import Vision

/// Drives the front camera and hands back plain, unmirrored `UIImage`s.
///
/// The preview layer mirrors automatically (a selfie preview should behave
/// like a mirror), but the frames this delivers to `capture()` are the raw
/// sensor output — matching the web app's rule exactly: the viewfinder and its
/// guide are mirrored, what gets stored never is.
@MainActor
final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()
    @Published var isRunning = false
    @Published var authorizationDenied = false
    @Published private(set) var configurationFailed = false

    /// Refreshed at most four times a second from the live frame stream, for the
    /// framing-hint pill. Same statistic and same downsample `Comparability`
    /// uses for the actual gate, so the live hint and the eventual verdict
    /// can never quietly disagree with each other.
    @Published var liveSkinFraction: Double?
    @Published var liveFacePosition: FacePositionObservation?
    @Published private(set) var liveFaceCaptureSample: FaceCaptureFrameSample?

    var isUnavailable: Bool { authorizationDenied || configurationFailed }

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
    // These values are touched only by `queue`. Keeping frame traffic off the
    // MainActor prevents 30 camera callbacks per second from queuing behind UI
    // work and later being mistaken for current framing.
    nonisolated(unsafe) private var latestPixelBuffer: CVPixelBuffer?
    nonisolated(unsafe) private var analysedFrames: [(id: Int, buffer: CVPixelBuffer)] = []
    nonisolated(unsafe) private var nextSampleID = 0
    nonisolated(unsafe) private var previousFacePosition: FacePositionObservation?
    nonisolated(unsafe) private var lastHintSampleAt: TimeInterval = -.infinity
    nonisolated(unsafe) private var activeFrameGeneration = 0
    nonisolated private let hintContext = CIContext()
    private let captureContext = CIContext()
    private var isConfigured = false
    private var wantsToRun = false
    private var runGeneration = 0

    func start() {
        if wantsToRun, isRunning { return }
        wantsToRun = true
        runGeneration += 1
        let generation = runGeneration

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            authorizationDenied = false
            configurationFailed = false
            configureAndRun(generation: generation)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self,
                          self.wantsToRun,
                          self.runGeneration == generation else { return }
                    guard granted else {
                        self.authorizationDenied = true
                        self.wantsToRun = false
                        return
                    }
                    self.authorizationDenied = false
                    self.configurationFailed = false
                    self.configureAndRun(generation: generation)
                }
            }
        case .denied, .restricted:
            authorizationDenied = true
            wantsToRun = false
        @unknown default:
            authorizationDenied = true
            wantsToRun = false
        }
    }

    private func configureAndRun(generation: Int) {
        guard wantsToRun, generation == runGeneration else { return }
        if !isConfigured {
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.sessionPreset = .photo

            guard let camera = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .front
            ), let input = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(input) else {
                markConfigurationFailed()
                return
            }
            session.addInput(input)
            let name = camera.uniqueID.isEmpty ? "front-wide" : "front-wide:\(camera.localizedName)"
            positionName = name

            // Let supported cameras keep focus and exposure settled while the
            // user lines up. Some front cameras have fixed focus; all mode
            // checks are therefore conditional rather than assumptions.
            do {
                try camera.lockForConfiguration()
                if camera.isFocusPointOfInterestSupported {
                    camera.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)
                }
                if camera.isFocusModeSupported(.continuousAutoFocus) {
                    camera.focusMode = .continuousAutoFocus
                }
                if camera.isExposurePointOfInterestSupported {
                    camera.exposurePointOfInterest = CGPoint(x: 0.5, y: 0.5)
                }
                if camera.isExposureModeSupported(.continuousAutoExposure) {
                    camera.exposureMode = .continuousAutoExposure
                }
                camera.unlockForConfiguration()
            } catch {
                // Pixel sharpness still gates capture if device configuration
                // cannot be locked (for example during an interruption).
            }

            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            guard session.canAddOutput(output) else {
                session.removeInput(input)
                markConfigurationFailed()
                return
            }
            session.addOutput(output)
            if let connection = output.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(90) {
                    connection.videoRotationAngle = 90
                }
                // The preview mirrors for display; the delivered buffer stays
                // un-mirrored so what gets stored matches reality, not the mirror.
                connection.isVideoMirrored = false
            }
            isConfigured = true
        }

        queue.async { [session, weak self] in
            guard let self else { return }
            self.activeFrameGeneration = generation
            if !session.isRunning { session.startRunning() }
            let running = session.isRunning
            Task { @MainActor in
                guard self.wantsToRun,
                      self.runGeneration == generation else { return }
                self.isRunning = running
                self.configurationFailed = !running
            }
        }
    }

    private func markConfigurationFailed() {
        wantsToRun = false
        isRunning = false
        configurationFailed = true
    }

    func stop() {
        // A frame that has moved into review should be the only copy kept in
        // memory. Clearing the live buffer also prevents a stopped camera from
        // being captured again by a fast second tap.
        wantsToRun = false
        runGeneration += 1
        isRunning = false
        liveSkinFraction = nil
        liveFacePosition = nil
        liveFaceCaptureSample = nil
        queue.async { [session, weak self] in
            if session.isRunning { session.stopRunning() }
            self?.latestPixelBuffer = nil
            self?.analysedFrames.removeAll(keepingCapacity: true)
            self?.nextSampleID = 0
            self?.previousFacePosition = nil
            self?.lastHintSampleAt = -.infinity
            self?.activeFrameGeneration = 0
        }
    }

    /// Snapshots the most recent frame as JPEG-ready `UIImage`. Good enough
    /// for a comparison photo; this is not a camera app chasing print quality.
    func capture() -> UIImage? {
        guard isRunning else { return nil }
        let buffer = queue.sync { latestPixelBuffer }
        guard let buffer else { return nil }
        return Self.image(from: buffer, context: captureContext)
    }

    /// Returns the exact preview buffer whose quality and pose were approved.
    /// A generic `capture()` here would race the 30-fps video stream and could
    /// save a newer shaky frame after the green confirmation appeared.
    func capture(analysedSampleID: Int) -> UIImage? {
        guard isRunning else { return nil }
        let buffer = queue.sync {
            analysedFrames.last { $0.id == analysedSampleID }?.buffer
        }
        guard let buffer else { return nil }
        return Self.image(from: buffer, context: captureContext)
    }

    nonisolated private static func image(
        from buffer: CVPixelBuffer,
        context: CIContext
    ) -> UIImage? {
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
        latestPixelBuffer = pixelBuffer
        let sampleGeneration = activeFrameGeneration
        guard sampleGeneration != 0 else { return }

        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastHintSampleAt >= 0.25 else { return }
        lastHintSampleAt = now

        if let image = Self.image(from: pixelBuffer, context: hintContext) {
            let fraction = Comparability.liveSkinFraction(of: image)
            // One Vision landmarks request supplies both the geometry gate and
            // the live scan overlay. Running a second detector here would add
            // latency and could make the drawing disagree with auto-capture.
            let detection = FacePositionDetector.detect(in: image)
            let position = detection?.position
            let movement = FaceCaptureFrameQuality.movement(
                from: previousFacePosition,
                to: position
            )
            previousFacePosition = position
            let sharpness = FaceImageSharpness.laplacianVariance(
                in: image,
                faceBox: position?.boundingBox
            )
            nextSampleID += 1
            let sample = FaceCaptureFrameSample(
                id: nextSampleID,
                position: position,
                skinFraction: fraction,
                quality: FaceCaptureFrameQuality(
                    laplacianVariance: sharpness,
                    movementScore: movement
                ),
                landmarkOverlay: detection?.landmarkOverlay,
                faceBrightness: FaceImageLighting.brightness(in: image, faceBox: position?.boundingBox)
            )
            // Retaining a short rolling window of CVPixelBuffers keeps these
            // immutable camera-pool frames alive if the main thread is briefly
            // busy. The shutter still selects by exact analysis identifier.
            analysedFrames.append((sample.id, pixelBuffer))
            if analysedFrames.count > 4 { analysedFrames.removeFirst() }
            Task { @MainActor [weak self] in
                guard let self,
                      self.wantsToRun,
                      self.runGeneration == sampleGeneration else { return }
                self.liveFacePosition = position
                self.liveSkinFraction = fraction
                // Publish last: subscribers can synchronously request this
                // sample's exact retained buffer as soon as they receive it.
                self.liveFaceCaptureSample = sample
            }
        }
    }
}

/// A small face-region sample for remembered-lighting reminders. Not lux, skin
/// tone classification, or a capture gate; automatic exposure can mask changes.
enum FaceImageLighting {
    static func brightness(in image: UIImage, faceBox: CGRect?) -> Double? {
        guard let box = faceBox,
              [box.minX, box.minY, box.width, box.height].allSatisfy(\.isFinite),
              box.width > 0, box.height > 0,
              box.minX >= 0, box.minY >= 0, box.maxX <= 1, box.maxY <= 1,
              let raster = SkinRaster(image: image, maxEdge: 96) else { return nil }
        // Inset to reduce hair/background contamination; raster has top-left origin.
        let region = box.insetBy(dx: box.width * 0.2, dy: box.height * 0.2)
        let x0 = max(0, min(raster.width, Int(region.minX * Double(raster.width))))
        let x1 = max(0, min(raster.width, Int(region.maxX * Double(raster.width))))
        let y0 = max(0, min(raster.height, Int((1 - region.maxY) * Double(raster.height))))
        let y1 = max(0, min(raster.height, Int((1 - region.minY) * Double(raster.height))))
        guard x1 > x0, y1 > y0 else { return nil }
        let luma = raster.luma()
        var sum = 0.0
        for y in y0..<y1 { for x in x0..<x1 { sum += luma[y * raster.width + x] } }
        return sum / Double((x1 - x0) * (y1 - y0)) / 255
    }
}

/// Focus measurement over face pixels, not the background. A sharp poster
/// behind a blurry face must not approve a check-in.
enum FaceImageSharpness {
    static func laplacianVariance(
        in image: UIImage,
        faceBox: CGRect?,
        maximumEdge: Int = SkinRaster.workingEdge
    ) -> Double {
        guard let faceBox,
              faceBox.width > 0,
              faceBox.height > 0,
              let raster = SkinRaster(image: image, maxEdge: maximumEdge) else {
            return 0
        }

        let width = raster.width
        let height = raster.height
        let x0 = max(1, min(width - 2, Int((Double(faceBox.minX) * Double(width)).rounded(.down))))
        let x1 = max(x0 + 1, min(width - 1, Int((Double(faceBox.maxX) * Double(width)).rounded(.up))))
        // Vision uses a lower-left origin; SkinRaster rows start at the top.
        let y0 = max(1, min(height - 2, Int((Double(1 - faceBox.maxY) * Double(height)).rounded(.down))))
        let y1 = max(y0 + 1, min(height - 1, Int((Double(1 - faceBox.minY) * Double(height)).rounded(.up))))
        guard x1 - x0 >= 8, y1 - y0 >= 8 else { return 0 }

        let luma = raster.luma()
        var count = 0
        var mean = 0.0
        var m2 = 0.0
        for y in y0..<y1 {
            for x in x0..<x1 {
                let index = y * width + x
                let value = 4 * luma[index]
                    - luma[index - 1]
                    - luma[index + 1]
                    - luma[index - width]
                    - luma[index + width]
                count += 1
                let delta = value - mean
                mean += delta / Double(count)
                m2 += delta * (value - mean)
            }
        }
        return count > 1 ? m2 / Double(count) : 0
    }
}

/// The Vision adapter for the pure framing decision in `FaceAutoCapture.swift`.
/// Face landmarks are intentionally used instead of the skin-colour heuristic:
/// a hand or a warm background must never turn the viewfinder green, and the
/// same observation can animate the live scan overlay at no extra Vision pass.
enum FacePositionDetector {
    struct Detection {
        let position: FacePositionObservation
        let landmarkOverlay: FaceLandmarkOverlay?
    }

    /// Runs the single face request used by both capture guidance and the live
    /// feature overlay. Callers that only need framing can keep using
    /// `observe(in:)`; live camera frames use the complete result directly.
    static func detect(in image: UIImage) -> Detection? {
        guard let cgImage = image.cgImage else { return nil }
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: image.imageOrientation.visionOrientation,
            options: [:]
        )
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        let faces = request.results ?? []
        let subject = faces.count == 1 ? faces[0] : nil
        let position = FacePositionObservation(
            faceCount: faces.count,
            boundingBox: subject?.boundingBox,
            yawDegrees: subject?.yaw.map { $0.doubleValue * 180 / .pi },
            rollDegrees: subject?.roll.map { $0.doubleValue * 180 / .pi }
        )
        let overlay = subject.flatMap {
            landmarkOverlay(
                from: $0,
                sourceAspectRatio: Double(image.size.width / image.size.height)
            )
        }
        return Detection(position: position, landmarkOverlay: overlay)
    }

    static func observe(in image: UIImage) -> FacePositionObservation? {
        detect(in: image)?.position
    }

    private static func landmarkOverlay(
        from face: VNFaceObservation,
        sourceAspectRatio: Double
    ) -> FaceLandmarkOverlay? {
        guard let landmarks = face.landmarks else { return nil }

        func imagePoints(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
            guard let region else { return [] }
            return region.normalizedPoints.map { point in
                FaceLandmarkOverlay.imagePoint(
                    fromFaceLocalPoint: CGPoint(
                        x: CGFloat(point.x),
                        y: CGFloat(point.y)
                    ),
                    boundingBox: face.boundingBox
                )
            }
        }

        func centroid(_ points: [CGPoint]) -> CGPoint? {
            guard !points.isEmpty else { return nil }
            let totals = points.reduce(CGPoint.zero) {
                CGPoint(x: $0.x + $1.x, y: $0.y + $1.y)
            }
            return CGPoint(
                x: totals.x / CGFloat(points.count),
                y: totals.y / CGFloat(points.count)
            )
        }

        let leftEye = centroid(imagePoints(landmarks.leftPupil))
            ?? centroid(imagePoints(landmarks.leftEye))
        let rightEye = centroid(imagePoints(landmarks.rightPupil))
            ?? centroid(imagePoints(landmarks.rightEye))
        let noseCrest = imagePoints(landmarks.noseCrest)
        // Vision's coordinate space rises from the bottom of the image, so the
        // lowest crest point is the end of the nose nearest the mouth.
        let nose = noseCrest.min { $0.y < $1.y }
            ?? centroid(imagePoints(landmarks.nose))
        let mouth = centroid(imagePoints(landmarks.outerLips))

        // Vision can omit the far eye at a legitimate quarter turn. Keep the
        // remaining semantic landmarks available so Skin's side guide does not
        // disappear; frontal capture still requires all four before it can
        // turn green or fire the automatic shutter.
        guard let nose, let mouth, leftEye != nil || rightEye != nil else { return nil }
        var anchors: [FaceLandmarkAnchor: CGPoint] = [
            .nose: nose,
            .mouth: mouth,
        ]
        if let leftEye { anchors[.leftEye] = leftEye }
        if let rightEye { anchors[.rightEye] = rightEye }

        return FaceLandmarkOverlay(
            anchors: anchors,
            boundingBox: face.boundingBox,
            sourceAspectRatio: sourceAspectRatio,
            observationConfidence: Double(face.confidence)
        )
    }
}

private extension UIImage.Orientation {
    var visionOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: return .up
        case .upMirrored: return .upMirrored
        case .down: return .down
        case .downMirrored: return .downMirrored
        case .left: return .left
        case .leftMirrored: return .leftMirrored
        case .right: return .right
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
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
