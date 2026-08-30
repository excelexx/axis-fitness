import ARKit
@preconcurrency import AVFoundation
import CoreImage
import ImageIO
import SceneKit
import SwiftUI
import UniformTypeIdentifiers

enum BodyCameraState: Equatable {
    case idle
    case requestingPermission
    case starting
    case ready
    case denied
    case failed(String)

    var isReady: Bool { self == .ready }

    var statusLabel: String {
        switch self {
        case .ready: "READY"
        case .denied: "NO ACCESS"
        case .failed: "ERROR"
        case .idle, .requestingPermission, .starting: "STARTING"
        }
    }
}

enum BodyCameraError: Error, LocalizedError {
    case permissionDenied
    case cameraUnavailable
    case configurationFailed
    case notReady
    case depthUnavailable
    case captureFailed

    var errorDescription: String? {
        switch self {
        case .permissionDenied: "Camera access is off for Axis."
        case .cameraUnavailable: "The rear camera is unavailable."
        case .configurationFailed: "Axis could not start the camera."
        case .notReady: "Wait for the camera to finish starting."
        case .depthUnavailable: "Depth was interrupted for this view. Hold still and try again."
        case .captureFailed: "The photo could not be captured. Please try again."
        }
    }
}

/// High-resolution rear-camera stills for the Progress Photos route. This is
/// intentionally separate from Face's mirrored front-camera frame stream.
@MainActor
final class BodyPhotoCameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()

    @Published private(set) var state: BodyCameraState = .idle
    @Published private(set) var isCapturing = false
    @Published private(set) var liveAssessment: BodyLiveFramingAssessment = .scanning

    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "axis.body.photo-session")
    private let videoQueue = DispatchQueue(label: "axis.body.photo-live-frames")
    nonisolated private let livePoseAnalyzer = BodyLivePoseAnalyzer()
    private var isConfigured = false
    private var pendingCapture: CheckedContinuation<BodyCapturedFrame, Error>?
    private var pendingOrientation: BodyOrientation?

    func start() {
        guard state != .requestingPermission, state != .starting, state != .ready else { return }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            state = .requestingPermission
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    granted ? self.configureAndRun() : self.setDenied()
                }
            }
        case .denied, .restricted:
            setDenied()
        @unknown default:
            setDenied()
        }
    }

    func stop() {
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
        if let pendingCapture {
            pendingCapture.resume(throwing: BodyCameraError.captureFailed)
            self.pendingCapture = nil
            pendingOrientation = nil
        }
        isCapturing = false
        liveAssessment = .scanning
        if state == .ready { state = .idle }
    }

    func capture(orientation: BodyOrientation) async throws -> BodyCapturedFrame {
        guard state.isReady, !isCapturing, pendingCapture == nil else {
            throw BodyCameraError.notReady
        }

        isCapturing = true
        pendingOrientation = orientation
        return try await withCheckedThrowingContinuation { continuation in
            pendingCapture = continuation

            let settings: AVCapturePhotoSettings
            if photoOutput.availablePhotoCodecTypes.contains(.jpeg) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            } else {
                settings = AVCapturePhotoSettings()
            }
            settings.photoQualityPrioritization = .speed
            if let connection = photoOutput.connection(with: .video),
               connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func configureAndRun() {
        guard !session.isRunning else {
            state = .ready
            return
        }
        state = .starting

        if !isConfigured {
            session.beginConfiguration()
            session.sessionPreset = .photo

            guard
                let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                let input = try? AVCaptureDeviceInput(device: camera),
                session.canAddInput(input),
                session.canAddOutput(photoOutput),
                session.canAddOutput(videoOutput)
            else {
                session.commitConfiguration()
                state = .failed(BodyCameraError.configurationFailed.localizedDescription)
                return
            }

            session.addInput(input)
            session.addOutput(photoOutput)
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_32BGRA
            ]
            videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
            session.addOutput(videoOutput)
            photoOutput.maxPhotoQualityPrioritization = .speed
            session.commitConfiguration()
            isConfigured = true
        }

        sessionQueue.async { [weak self, session] in
            session.startRunning()
            Task { @MainActor in
                guard let self else { return }
                self.state = session.isRunning
                    ? .ready
                    : .failed(BodyCameraError.configurationFailed.localizedDescription)
            }
        }
    }

    private func setDenied() {
        state = .denied
    }

    private func finishCapture(_ result: Result<BodyCapturedFrame, Error>) {
        guard let continuation = pendingCapture else { return }
        pendingCapture = nil
        pendingOrientation = nil
        isCapturing = false
        continuation.resume(with: result)
    }

    nonisolated private static func pixelSize(of data: Data) -> (width: Int, height: Int)? {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return (width, height)
    }
}

extension BodyPhotoCameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            Task { @MainActor [weak self] in
                self?.finishCapture(.failure(error))
            }
            return
        }

        guard let data = photo.fileDataRepresentation(),
              let size = Self.pixelSize(of: data) else {
            Task { @MainActor [weak self] in
                self?.finishCapture(.failure(BodyCameraError.captureFailed))
            }
            return
        }

        Task { @MainActor [weak self] in
            guard let self, let orientation = self.pendingOrientation else { return }
            self.finishCapture(.success(BodyCapturedFrame(
                orientation: orientation,
                jpegData: data,
                pixelWidth: size.width,
                pixelHeight: size.height
            )))
        }
    }
}

extension BodyPhotoCameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        livePoseAnalyzer.submit(pixelBuffer: pixelBuffer) { [weak self] assessment in
            Task { @MainActor in
                guard let self, self.state.isReady else { return }
                self.liveAssessment = assessment
            }
        }
    }
}

struct BodyPhotoCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        // Keep the complete sensor frame visible instead of cropping it when
        // compact-phone safe areas change the viewfinder's aspect ratio.
        view.previewLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.previewLayer.connection?.isVideoRotationAngleSupported(90) == true {
            uiView.previewLayer.connection?.videoRotationAngle = 90
        }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

/// ARKit supplies a common calibrated RGB capture on every supported iPhone.
/// LiDAR devices add synchronized scene depth and its confidence map.
@MainActor
final class BodyARCaptureController: NSObject, ObservableObject {
    let session = ARSession()

    @Published private(set) var state: BodyCameraState = .idle
    @Published private(set) var hasDepthFrame = false
    @Published private(set) var isCapturing = false
    @Published private(set) var liveAssessment: BodyLiveFramingAssessment = .scanning
    @Published private(set) var usesDepth: Bool

    let supportsDepth: Bool

    private let imageContext = CIContext(options: [.cacheIntermediates: false])
    nonisolated private let livePoseAnalyzer = BodyLivePoseAnalyzer()

    override init() {
        let depthSupported = BodyCaptureCapabilities.supportsSceneDepth
        supportsDepth = depthSupported
        usesDepth = depthSupported
        super.init()
        session.delegate = self
    }

    func start() {
        guard state != .requestingPermission, state != .starting, state != .ready else { return }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            runSession()
        case .notDetermined:
            state = .requestingPermission
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    granted ? self.runSession() : self.setDenied()
                }
            }
        case .denied, .restricted:
            setDenied()
        @unknown default:
            setDenied()
        }
    }

    func stop() {
        session.pause()
        isCapturing = false
        hasDepthFrame = false
        liveAssessment = .scanning
        if state == .ready { state = .idle }
    }

    func switchToCameraOnly() {
        guard supportsDepth, usesDepth else { return }
        session.pause()
        hasDepthFrame = false
        usesDepth = false
        state = .starting
        runSession()
    }

    func capture(orientation: BodyOrientation) throws -> BodyCapturedFrame {
        guard state.isReady, let frame = session.currentFrame else {
            throw BodyCameraError.notReady
        }
        isCapturing = true
        defer { isCapturing = false }

        guard let image = Self.jpegData(from: frame.capturedImage, context: imageContext) else {
            throw BodyCameraError.captureFailed
        }

        let depthBundle: (
            depth: Data,
            confidence: Data?,
            width: Int,
            height: Int,
            finiteFraction: Double,
            mediumOrHighConfidenceFraction: Double?
        )?
        if usesDepth {
            guard let sceneDepth = frame.sceneDepth,
                  let capturedDepth = Self.copyDepthBundle(sceneDepth) else {
                throw BodyCameraError.depthUnavailable
            }
            depthBundle = capturedDepth
        } else {
            depthBundle = nil
        }
        let nativeWidth = CVPixelBufferGetWidth(frame.capturedImage)
        let nativeHeight = CVPixelBufferGetHeight(frame.capturedImage)
        return BodyCapturedFrame(
            orientation: orientation,
            jpegData: image.data,
            pixelWidth: image.width,
            pixelHeight: image.height,
            nativePixelWidth: nativeWidth,
            nativePixelHeight: nativeHeight,
            displayRotationDegreesClockwise: 90,
            arTimestamp: frame.timestamp,
            trackingState: Self.trackingStateLabel(frame.camera.trackingState),
            cameraIntrinsics: Self.flatten(frame.camera.intrinsics),
            cameraTransform: Self.flatten(frame.camera.transform),
            depthData: depthBundle?.depth,
            depthConfidenceData: depthBundle?.confidence,
            depthWidth: depthBundle?.width,
            depthHeight: depthBundle?.height,
            depthFiniteFraction: depthBundle?.finiteFraction,
            depthMediumOrHighConfidenceFraction: depthBundle?.mediumOrHighConfidenceFraction
        )
    }

    private func runSession() {
        state = .starting
        let configuration = ARWorldTrackingConfiguration()
        configuration.worldAlignment = .gravity
        if usesDepth {
            configuration.frameSemantics.insert(.sceneDepth)
        }
        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    private func setDenied() {
        state = .denied
    }

    private static func jpegData(
        from pixelBuffer: CVPixelBuffer,
        context: CIContext
    ) -> (data: Data, width: Int, height: Int)? {
        // ARKit's native sensor buffer is landscape. The app is portrait-only,
        // so rotate the encoded display copy while preserving calibration and
        // native resolution separately in the manifest.
        let image = CIImage(cvPixelBuffer: pixelBuffer).oriented(.right)
        guard let cgImage = context.createCGImage(image, from: image.extent) else { return nil }

        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else { return nil }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.94]
        CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return (data as Data, cgImage.width, cgImage.height)
    }

    private static func copyDepthBundle(
        _ depthData: ARDepthData
    ) -> (
        depth: Data,
        confidence: Data?,
        width: Int,
        height: Int,
        finiteFraction: Double,
        mediumOrHighConfidenceFraction: Double?
    )? {
        guard let depth = tightlyPackedData(from: depthData.depthMap, bytesPerPixel: MemoryLayout<Float32>.size) else {
            return nil
        }
        let confidence = depthData.confidenceMap.flatMap {
            tightlyPackedData(from: $0, bytesPerPixel: MemoryLayout<UInt8>.size)
        }
        let sampleCount = depth.width * depth.height
        var validDepthCount = 0
        depth.data.withUnsafeBytes { bytes in
            for index in 0..<sampleCount {
                let offset = index * MemoryLayout<Float32>.size
                let byte0 = UInt32(bytes[offset])
                let byte1 = UInt32(bytes[offset + 1]) << 8
                let byte2 = UInt32(bytes[offset + 2]) << 16
                let byte3 = UInt32(bytes[offset + 3]) << 24
                let bits = byte0 | byte1 | byte2 | byte3
                let value = Float32(bitPattern: bits)
                if value.isFinite, value > 0.2, value < 6 { validDepthCount += 1 }
            }
        }
        let confidenceFraction = confidence.map { packed in
            Double(packed.data.reduce(into: 0) { count, value in
                if value >= 1 { count += 1 }
            }) / Double(max(sampleCount, 1))
        }
        return (
            depth.data,
            confidence?.data,
            depth.width,
            depth.height,
            Double(validDepthCount) / Double(max(sampleCount, 1)),
            confidenceFraction
        )
    }

    private static func tightlyPackedData(
        from pixelBuffer: CVPixelBuffer,
        bytesPerPixel: Int
    ) -> (data: Data, width: Int, height: Int)? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let source = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let sourceRowBytes = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let destinationRowBytes = width * bytesPerPixel
        var result = Data(count: destinationRowBytes * height)
        result.withUnsafeMutableBytes { destination in
            guard let destinationBase = destination.baseAddress else { return }
            for row in 0..<height {
                memcpy(
                    destinationBase.advanced(by: row * destinationRowBytes),
                    source.advanced(by: row * sourceRowBytes),
                    destinationRowBytes
                )
            }
        }
        return (result, width, height)
    }

    private static func flatten(_ matrix: simd_float3x3) -> [Float] {
        [
            matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z,
            matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z,
            matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z
        ]
    }

    private static func trackingStateLabel(_ state: ARCamera.TrackingState) -> String {
        switch state {
        case .normal:
            return "normal"
        case .notAvailable:
            return "notAvailable"
        case let .limited(reason):
            switch reason {
            case .initializing: return "limited.initializing"
            case .excessiveMotion: return "limited.excessiveMotion"
            case .insufficientFeatures: return "limited.insufficientFeatures"
            case .relocalizing: return "limited.relocalizing"
            @unknown default: return "limited.unknown"
            }
        }
    }

    private static func flatten(_ matrix: simd_float4x4) -> [Float] {
        [
            matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z, matrix.columns.0.w,
            matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z, matrix.columns.1.w,
            matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z, matrix.columns.2.w,
            matrix.columns.3.x, matrix.columns.3.y, matrix.columns.3.z, matrix.columns.3.w
        ]
    }
}

extension BodyARCaptureController: ARSessionDelegate {
    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let containsDepth = frame.sceneDepth != nil
        livePoseAnalyzer.submit(pixelBuffer: frame.capturedImage) { [weak self] assessment in
            Task { @MainActor in
                guard let self, self.state.isReady else { return }
                self.liveAssessment = assessment
            }
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.hasDepthFrame = containsDepth
            self.state = .ready
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.state = .failed(error.localizedDescription)
        }
    }
}

struct BodyARCameraPreview: UIViewRepresentable {
    let session: ARSession

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.session = session
        view.scene = SCNScene()
        view.automaticallyUpdatesLighting = true
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}
