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

/// Pure identity gate for asynchronous still callbacks. AVCapture guarantees
/// settings IDs are process-unique, so a delayed callback cannot complete a
/// continuation created by a later camera lifecycle.
enum BodyPhotoCallbackEligibility {
    static func matchesPendingCapture(
        callbackSettingsID: Int64,
        pendingSettingsID: Int64?,
        pendingSessionGeneration: UInt64?,
        currentSessionGeneration: UInt64,
        wantsRunning: Bool
    ) -> Bool {
        wantsRunning
            && pendingSettingsID == callbackSettingsID
            && pendingSessionGeneration == currentSessionGeneration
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
    private var pendingPhotoSettingsID: Int64?
    private var pendingPhotoSessionGeneration: UInt64?
    private var expectedOrientation: BodyOrientation = .front
    private var liveAnalysisGeneration: UInt64 = 0
    private var sessionGeneration: UInt64 = 0
    private var wantsRunning = false

    func start() {
        guard state != .requestingPermission, state != .starting, state != .ready else { return }
        wantsRunning = true
        sessionGeneration &+= 1
        let generation = sessionGeneration
        liveAnalysisGeneration = livePoseAnalyzer.setExpectedOrientation(expectedOrientation)

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun(generation: generation)
        case .notDetermined:
            state = .requestingPermission
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self,
                          self.wantsRunning,
                          generation == self.sessionGeneration else { return }
                    granted
                        ? self.configureAndRun(generation: generation)
                        : self.setDenied(generation: generation)
                }
            }
        case .denied, .restricted:
            setDenied(generation: generation)
        @unknown default:
            setDenied(generation: generation)
        }
    }

    func stop() {
        wantsRunning = false
        sessionGeneration &+= 1
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
        if let pendingCapture {
            pendingCapture.resume(throwing: BodyCameraError.captureFailed)
            self.pendingCapture = nil
            pendingOrientation = nil
        }
        pendingPhotoSettingsID = nil
        pendingPhotoSessionGeneration = nil
        isCapturing = false
        liveAnalysisGeneration = livePoseAnalyzer.invalidate()
        liveAssessment = .scanning
        state = .idle
    }

    func capture(orientation: BodyOrientation) async throws -> BodyCapturedFrame {
        guard wantsRunning, state.isReady, !isCapturing, pendingCapture == nil else {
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
            // The live gate has already asked the subject to hold still. Favor
            // detail and camera stabilization for the actual saved still.
            settings.photoQualityPrioritization = .quality
            pendingPhotoSettingsID = settings.uniqueID
            pendingPhotoSessionGeneration = sessionGeneration
            if let connection = photoOutput.connection(with: .video),
               connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func setExpectedOrientation(_ orientation: BodyOrientation) {
        expectedOrientation = orientation
        liveAssessment = .scanning
        liveAnalysisGeneration = livePoseAnalyzer.setExpectedOrientation(orientation)
    }

    private func configureAndRun(generation: UInt64) {
        guard wantsRunning, generation == sessionGeneration else { return }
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
            if camera.isFocusModeSupported(.continuousAutoFocus)
                || camera.isExposureModeSupported(.continuousAutoExposure) {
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
                    camera.isSubjectAreaChangeMonitoringEnabled = true
                    camera.unlockForConfiguration()
                } catch {
                    // The body-region sharpness gate still prevents an
                    // unfocused frame from reaching the automatic shutter.
                }
            }
            session.addOutput(photoOutput)
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_32BGRA
            ]
            videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
            session.addOutput(videoOutput)
            photoOutput.maxPhotoQualityPrioritization = .quality
            session.commitConfiguration()
            isConfigured = true
        }

        sessionQueue.async { [weak self, session] in
            if !session.isRunning { session.startRunning() }
            Task { @MainActor in
                guard let self,
                      self.wantsRunning,
                      generation == self.sessionGeneration else { return }
                self.state = session.isRunning
                    ? .ready
                    : .failed(BodyCameraError.configurationFailed.localizedDescription)
            }
        }
    }

    private func setDenied(generation: UInt64) {
        guard wantsRunning, generation == sessionGeneration else { return }
        wantsRunning = false
        state = .denied
    }

    private func finishCapture(
        _ result: Result<BodyCapturedFrame, Error>,
        photoSettingsID: Int64
    ) {
        guard let continuation = pendingCapture,
              BodyPhotoCallbackEligibility.matchesPendingCapture(
                  callbackSettingsID: photoSettingsID,
                  pendingSettingsID: pendingPhotoSettingsID,
                  pendingSessionGeneration: pendingPhotoSessionGeneration,
                  currentSessionGeneration: sessionGeneration,
                  wantsRunning: wantsRunning
              ) else { return }
        pendingCapture = nil
        pendingOrientation = nil
        pendingPhotoSettingsID = nil
        pendingPhotoSessionGeneration = nil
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
        let photoSettingsID = photo.resolvedSettings.uniqueID
        if let error {
            Task { @MainActor [weak self] in
                self?.finishCapture(
                    .failure(error),
                    photoSettingsID: photoSettingsID
                )
            }
            return
        }

        guard let data = photo.fileDataRepresentation(),
              let size = Self.pixelSize(of: data) else {
            Task { @MainActor [weak self] in
                self?.finishCapture(
                    .failure(BodyCameraError.captureFailed),
                    photoSettingsID: photoSettingsID
                )
            }
            return
        }

        Task { @MainActor [weak self] in
            guard let self, let orientation = self.pendingOrientation else { return }
            self.finishCapture(
                .success(BodyCapturedFrame(
                    orientation: orientation,
                    jpegData: data,
                    pixelWidth: size.width,
                    pixelHeight: size.height
                )),
                photoSettingsID: photoSettingsID
            )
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
        livePoseAnalyzer.submit(pixelBuffer: pixelBuffer) { [weak self] assessment, generation in
            Task { @MainActor in
                guard let self,
                      self.state.isReady,
                      generation == self.liveAnalysisGeneration,
                      assessment.expectedOrientation == self.expectedOrientation else { return }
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

/// Samples ARKit depth in-place at a modest cadence. The scan walks the pixel
/// buffers directly (including row padding) and allocates no per-frame copies;
/// the full depth payload is copied only after the shutter fires.
private final class BodyLiveDepthReadinessAnalyzer: @unchecked Sendable {
    private let lock = NSLock()
    private var lastEvaluationTimestamp = -Double.infinity
    private var cachedResult = false
    private static let minimumEvaluationInterval = 0.25

    func isCaptureReady(
        depthData: ARDepthData?,
        timestamp: TimeInterval
    ) -> Bool {
        guard let depthData else {
            lock.lock()
            lastEvaluationTimestamp = timestamp
            cachedResult = false
            lock.unlock()
            return false
        }

        lock.lock()
        if timestamp >= lastEvaluationTimestamp,
           timestamp - lastEvaluationTimestamp < Self.minimumEvaluationInterval {
            let result = cachedResult
            lock.unlock()
            return result
        }
        lastEvaluationTimestamp = timestamp
        lock.unlock()

        let finiteFraction = Self.finiteDepthFraction(in: depthData.depthMap)
        let confidenceFraction = depthData.confidenceMap.flatMap {
            Self.mediumOrHighConfidenceFraction(in: $0)
        }
        let result = BodyDepthCaptureReadinessGate.isReady(
            finiteDepthFraction: finiteFraction,
            mediumOrHighConfidenceFraction: confidenceFraction
        )

        lock.lock()
        cachedResult = result
        lock.unlock()
        return result
    }

    func reset() {
        lock.lock()
        lastEvaluationTimestamp = -Double.infinity
        cachedResult = false
        lock.unlock()
    }

    private static func finiteDepthFraction(in pixelBuffer: CVPixelBuffer) -> Double? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard width > 0, height > 0 else { return nil }
        let valuesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
            / MemoryLayout<Float32>.stride
        let values = base.assumingMemoryBound(to: Float32.self)
        var validCount = 0
        for row in 0..<height {
            let rowValues = values.advanced(by: row * valuesPerRow)
            for column in 0..<width {
                let value = rowValues[column]
                if value.isFinite, value > 0.2, value < 6 { validCount += 1 }
            }
        }
        return Double(validCount) / Double(width * height)
    }

    private static func mediumOrHighConfidenceFraction(
        in pixelBuffer: CVPixelBuffer
    ) -> Double? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard width > 0, height > 0 else { return nil }
        let rowBytes = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let values = base.assumingMemoryBound(to: UInt8.self)
        var acceptedCount = 0
        for row in 0..<height {
            let rowValues = values.advanced(by: row * rowBytes)
            for column in 0..<width where rowValues[column] >= 1 {
                acceptedCount += 1
            }
        }
        return Double(acceptedCount) / Double(width * height)
    }
}

/// ARSession delegates are nonisolated. This small synchronized gate rejects
/// frames queued before a pause/restart before they can repopulate pose
/// stability or readiness for the new lifecycle.
private final class BodyARFrameLifecycleGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isRunning = false
    private var minimumTimestamp = -Double.infinity

    func begin(after timestamp: TimeInterval) {
        lock.lock()
        minimumTimestamp = timestamp
        isRunning = true
        lock.unlock()
    }

    func stop() {
        lock.lock()
        isRunning = false
        lock.unlock()
    }

    func accepts(timestamp: TimeInterval) -> Bool {
        lock.lock()
        let accepted = isRunning && timestamp > minimumTimestamp
        lock.unlock()
        return accepted
    }
}

/// ARKit supplies a common calibrated RGB capture on every supported iPhone.
/// LiDAR devices add synchronized scene depth and its confidence map.
@MainActor
final class BodyARCaptureController: NSObject, ObservableObject {
    let session = ARSession()

    @Published private(set) var state: BodyCameraState = .idle
    @Published private(set) var hasDepthFrame = false
    @Published private(set) var depthIsCaptureReady = false
    @Published private(set) var trackingIsNormal = false
    @Published private(set) var isCapturing = false
    @Published private(set) var liveAssessment: BodyLiveFramingAssessment = .scanning
    @Published private(set) var usesDepth: Bool

    let supportsDepth: Bool

    private let imageContext = CIContext(options: [.cacheIntermediates: false])
    nonisolated private let livePoseAnalyzer = BodyLivePoseAnalyzer()
    nonisolated private let liveDepthReadinessAnalyzer = BodyLiveDepthReadinessAnalyzer()
    nonisolated private let frameLifecycleGate = BodyARFrameLifecycleGate()
    private var expectedOrientation: BodyOrientation = .front
    private var liveAnalysisGeneration: UInt64 = 0
    private var sessionGeneration: UInt64 = 0
    private var wantsRunning = false
    private var minimumAcceptedFrameTimestamp = -Double.infinity

    override init() {
        let depthSupported = BodyCaptureCapabilities.supportsSceneDepth
        supportsDepth = depthSupported
        usesDepth = depthSupported
        super.init()
        session.delegate = self
    }

    func start() {
        guard state != .requestingPermission, state != .starting, state != .ready else { return }
        wantsRunning = true
        sessionGeneration &+= 1
        let generation = sessionGeneration
        liveAnalysisGeneration = livePoseAnalyzer.setExpectedOrientation(expectedOrientation)

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            runSession(generation: generation)
        case .notDetermined:
            state = .requestingPermission
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self,
                          self.wantsRunning,
                          generation == self.sessionGeneration else { return }
                    granted
                        ? self.runSession(generation: generation)
                        : self.setDenied(generation: generation)
                }
            }
        case .denied, .restricted:
            setDenied(generation: generation)
        @unknown default:
            setDenied(generation: generation)
        }
    }

    func stop() {
        wantsRunning = false
        sessionGeneration &+= 1
        frameLifecycleGate.stop()
        session.pause()
        isCapturing = false
        hasDepthFrame = false
        depthIsCaptureReady = false
        trackingIsNormal = false
        liveAnalysisGeneration = livePoseAnalyzer.invalidate()
        liveDepthReadinessAnalyzer.reset()
        liveAssessment = .scanning
        state = .idle
    }

    func switchToCameraOnly() {
        guard wantsRunning, supportsDepth, usesDepth else { return }
        sessionGeneration &+= 1
        let generation = sessionGeneration
        frameLifecycleGate.stop()
        session.pause()
        hasDepthFrame = false
        depthIsCaptureReady = false
        trackingIsNormal = false
        liveAssessment = .scanning
        liveAnalysisGeneration = livePoseAnalyzer.setExpectedOrientation(expectedOrientation)
        liveDepthReadinessAnalyzer.reset()
        usesDepth = false
        state = .starting
        runSession(generation: generation)
    }

    func capture(orientation: BodyOrientation) throws -> BodyCapturedFrame {
        guard wantsRunning, state.isReady, let frame = session.currentFrame else {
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

    func setExpectedOrientation(_ orientation: BodyOrientation) {
        expectedOrientation = orientation
        liveAssessment = .scanning
        liveAnalysisGeneration = livePoseAnalyzer.setExpectedOrientation(orientation)
    }

    private func runSession(generation: UInt64) {
        guard wantsRunning, generation == sessionGeneration else { return }
        state = .starting
        hasDepthFrame = false
        depthIsCaptureReady = false
        trackingIsNormal = false
        liveAssessment = .scanning
        liveDepthReadinessAnalyzer.reset()
        let configuration = ARWorldTrackingConfiguration()
        configuration.worldAlignment = .gravity
        configuration.isAutoFocusEnabled = true
        if usesDepth {
            configuration.frameSemantics.insert(.sceneDepth)
        }
        minimumAcceptedFrameTimestamp = session.currentFrame?.timestamp ?? -Double.infinity
        frameLifecycleGate.begin(after: minimumAcceptedFrameTimestamp)
        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    private func setDenied(generation: UInt64) {
        guard wantsRunning, generation == sessionGeneration else { return }
        wantsRunning = false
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
        let frameTimestamp = frame.timestamp
        guard frameLifecycleGate.accepts(timestamp: frameTimestamp) else { return }
        let containsDepth = frame.sceneDepth != nil
        let depthIsReady = liveDepthReadinessAnalyzer.isCaptureReady(
            depthData: frame.sceneDepth,
            timestamp: frame.timestamp
        )
        let trackingIsNormal: Bool
        if case .normal = frame.camera.trackingState {
            trackingIsNormal = true
        } else {
            trackingIsNormal = false
        }
        livePoseAnalyzer.submit(pixelBuffer: frame.capturedImage) { [weak self] assessment, generation in
            Task { @MainActor in
                guard let self,
                      self.wantsRunning,
                      self.state.isReady,
                      frameTimestamp > self.minimumAcceptedFrameTimestamp,
                      generation == self.liveAnalysisGeneration,
                      assessment.expectedOrientation == self.expectedOrientation else { return }
                self.liveAssessment = assessment
            }
        }
        Task { @MainActor [weak self] in
            guard let self,
                  self.wantsRunning,
                  frameTimestamp > self.minimumAcceptedFrameTimestamp,
                  self.state == .starting || self.state == .ready else { return }
            self.hasDepthFrame = containsDepth
            self.depthIsCaptureReady = depthIsReady
            self.trackingIsNormal = trackingIsNormal
            self.state = .ready
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            guard let self, self.wantsRunning else { return }
            self.state = .failed(error.localizedDescription)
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
