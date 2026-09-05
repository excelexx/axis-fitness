// A minimal stand-in for the iOS-only surface the Skin screens touch, used only
// by Tools/check-skin-ui.sh.
//
// The design system and capture surface are SwiftUI, and SwiftUI exists on
// macOS — so almost all of that code can be compiled on a machine with no Xcode. What
// stands in the way is a handful of symbols: `UIFont`, which `AxisFont` uses
// only to ask whether a face is registered; two navigation modifiers that are
// iOS-only; and the account plumbing the screen reads its data through.
//
// Everything here has the shape the real thing has, so a file that compiles
// against this compiles against the real one. What it does not check is
// behaviour or layout — only that every call still exists and still type-checks,
// which is the failure mode that actually bites when a screen is written on a
// machine that cannot build it.
//
// Never compiled into the app or the real test target.

import AVFoundation
import Foundation
import SwiftUI

// MARK: - UIKit

/// `AxisFont` uses this only to ask whether a custom face is registered, and
/// answers "no" when it is not — which is the fallback path, so the shim
/// exercises the same branch a machine without the TTFs would.
struct UIFont {
    init?(name: String, size: CGFloat) { nil }
}

// MARK: - iOS-only SwiftUI

enum NavigationBarItemTitleDisplayMode { case inline, large, automatic }

extension View {
    func navigationBarTitleDisplayMode(_ mode: NavigationBarItemTitleDisplayMode) -> some View { self }

    func fullScreenCover<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
    }
}

// MARK: - Liquid Glass (iOS 26)

/// `Glass` and `glassEffect` are unavailable to this macOS-only check even
/// though the SDK now exposes the two glass button styles, so only the missing
/// surface API is shimmed here.
///
/// Shimmed rather than routed around, because the point of this check is to
/// compile the *real* `Components.swift`: a change to `Card` or `Segmented`
/// that breaks the Skin screens should be caught, and it will not be if the
/// components are faked. The cost is that this needs a line adding whenever the
/// design system reaches for another API this SDK does not have — the failure
/// says `cannot find type` and names it, which is the whole fix.
struct Glass {
    static let regular = Glass()
    func tint(_ color: Color?) -> Glass { self }
    func interactive(_ isInteractive: Bool = true) -> Glass { self }
}

extension View {
    func glassEffect<S: Shape>(_ glass: Glass, in shape: S) -> some View { self }
}

// MARK: - Images and capture

/// Only the two entry points the scan screen uses.
final class UIImage {
    init?(data: Data) { nil }
    func jpegData(compressionQuality: CGFloat) -> Data? { nil }
}

/// The decode step, which is the whole of `SkinRaster+Image.swift`. Stubbed
/// rather than excluded, so `SkinStore.analyse` is still compiled.
extension SkinRaster {
    init?(image: UIImage, maxEdge: Int = SkinRaster.workingEdge) { nil }
}

/// From `FaceModels.swift`, which is not otherwise part of this check.
func newId(_ prefix: String) -> String { "\(prefix)_stub" }

/// Mirrors Axis/Face/FaceAutoCapture.swift
///
/// `CameraController` publishes this, so the shim cannot describe the
/// controller without it. Compiling the real file here is not an option: it
/// reaches `Comparability`, which imports UIKit.
struct FacePositionObservation: Equatable, Sendable {
    let faceCount: Int
    let boundingBox: CGRect?
    let yawDegrees: Double?
    let rollDegrees: Double?
}

enum FaceLandmarkAnchor: String, CaseIterable, Hashable, Sendable {
    case leftEye
    case rightEye
    case nose
    case mouth
}

/// Mirrors Axis/Face/FaceAutoCapture.swift
///
/// The capture guide deliberately exposes only four semantic anchors. The
/// earlier polyline and mesh shim could let SkinScanView compile against an API
/// that no longer existed in the app.
struct FaceLandmarkOverlay: Equatable, Sendable {
    static let minimumObservationConfidence = 0.55
    static let minimumVisibleAnchorCount = 3

    let anchors: [FaceLandmarkAnchor: CGPoint]
    let boundingBox: CGRect
    let sourceAspectRatio: Double
    let observationConfidence: Double

    var keyPoints: [CGPoint] {
        FaceLandmarkAnchor.allCases.compactMap { anchors[$0] }
    }
}

/// Mirrors Axis/Face/FaceAutoCapture.swift
struct FaceDotTarget: Equatable, Sendable {
    let anchors: [FaceLandmarkAnchor: CGPoint]
    let boundingBox: CGRect
    let sourceAspectRatio: Double

    init(_ overlay: FaceLandmarkOverlay) {
        anchors = overlay.anchors
        boundingBox = overlay.boundingBox
        sourceAspectRatio = overlay.sourceAspectRatio
    }

    static func baseline(from overlay: FaceLandmarkOverlay) -> FaceDotTarget? {
        FaceDotTarget(overlay)
    }

    static func sideBaseline(from overlay: FaceLandmarkOverlay) -> FaceDotTarget? {
        FaceDotTarget(overlay)
    }
}

enum FaceDotAdjustment: Equatable, Sendable {
    case moveLeft
    case moveRight
    case raisePhone
    case lowerPhone
    case align

    var framingHint: FaceCaptureFramingHint {
        switch self {
        case .moveLeft: return .moveLeft
        case .moveRight: return .moveRight
        case .raisePhone: return .raisePhone
        case .lowerPhone: return .lowerPhone
        case .align: return .matchDots
        }
    }
}

/// Mirrors Axis/Face/FaceAutoCapture.swift
struct FaceDotAlignmentAssessment: Equatable, Sendable {
    static let maximumRMSError = 0.12
    static let maximumPointError = 0.16

    let matches: Bool
    let rmsError: Double
    let maximumError: Double
    let adjustment: FaceDotAdjustment

    static func assess(
        live: FaceLandmarkOverlay?,
        target: FaceDotTarget?,
        previewSize: CGSize = CGSize(width: 300, height: 400),
        minimumMatchedAnchors: Int = FaceLandmarkAnchor.allCases.count
    ) -> FaceDotAlignmentAssessment? {
        guard live != nil, target != nil,
              previewSize.width > 0, previewSize.height > 0 else { return nil }
        return FaceDotAlignmentAssessment(
            matches: true,
            rmsError: 0,
            maximumError: 0,
            adjustment: .align
        )
    }
}

enum FaceCaptureFramingHint: Equatable, Sendable {
    case noFace
    case multipleFaces
    case center
    case closer
    case back
    case moveLeft
    case moveRight
    case raisePhone
    case lowerPhone
    case matchDots
    case faceForward
    case improveLighting
    case holdStill
    case focus
    case good

    var instruction: String {
        switch self {
        case .noFace: return "Place your face in the frame"
        case .multipleFaces: return "Only one face in the frame"
        case .center: return "Center your face"
        case .closer: return "Move a little closer"
        case .back: return "Move back a little"
        case .moveLeft: return "Move slightly left"
        case .moveRight: return "Move slightly right"
        case .raisePhone: return "Raise the phone slightly"
        case .lowerPhone: return "Lower the phone slightly"
        case .matchDots: return "Tilt or turn until each dot sits in its ring"
        case .faceForward: return "Face the camera straight on"
        case .improveLighting: return "Use clear, even light on your face"
        case .holdStill: return "Hold still"
        case .focus: return "Hold still — letting the camera focus"
        case .good: return "Dots aligned — hold still"
        }
    }
}

enum FaceOverlayReadiness {
    static func alignmentHint(
        framing: FaceCaptureFramingHint,
        dots: FaceDotAlignmentAssessment?
    ) -> FaceCaptureFramingHint {
        guard framing == .good else { return framing }
        guard let dots else { return .improveLighting }
        return dots.matches ? .good : dots.adjustment.framingHint
    }

    static func isGreen(alignmentHint: FaceCaptureFramingHint) -> Bool {
        alignmentHint == .good
    }
}

/// Mirrors Axis/Face/FaceAutoCapture.swift
struct FaceCaptureFrameQuality: Equatable, Sendable {
    let laplacianVariance: Double
    let movementScore: Double?

    static let minimumLaplacianVariance = 70.0
    static let maximumMovementScore = 1.0

    var isSharp: Bool {
        laplacianVariance.isFinite && laplacianVariance >= Self.minimumLaplacianVariance
    }

    var isStable: Bool {
        guard let movementScore, movementScore.isFinite else { return false }
        return movementScore <= Self.maximumMovementScore
    }
}

enum FaceCaptureFraming {
    static func distanceHint(
        position: FacePositionObservation?
    ) -> FaceCaptureFramingHint {
        guard let position, position.faceCount > 0 else { return .noFace }
        return position.faceCount == 1 ? .good : .multipleFaces
    }

    static func readinessHint(
        framing: FaceCaptureFramingHint,
        quality: FaceCaptureFrameQuality?
    ) -> FaceCaptureFramingHint {
        guard framing == .good else { return framing }
        guard let quality, quality.isStable else { return .holdStill }
        return quality.isSharp ? .good : .focus
    }
}

/// Mirrors Axis/Face/FaceAutoCapture.swift
struct FaceCaptureFrameSample: Equatable, Sendable {
    let id: Int
    let position: FacePositionObservation?
    let skinFraction: Double
    let quality: FaceCaptureFrameQuality
    let landmarkOverlay: FaceLandmarkOverlay?
    let faceBrightness: Double?
}

/// Stands in for the pure debounce gate used by SkinScanView. The real timing
/// policy is covered by AxisTests; this shim only keeps the capture surface's
/// calls honest during the lightweight macOS type-check.
struct FaceAutoCaptureGate: Equatable, Sendable {
    var progress: Double { 0 }
    enum Update: Equatable, Sendable {
        case notReady
        case stabilizing(goodSamples: Int, requiredSamples: Int)
        case capture
        case latched
    }

    init(
        requiredGoodSamples: Int = 6,
        requiredStableDuration: TimeInterval = 1.25,
        maximumSampleGap: TimeInterval = 0.65
    ) {}

    mutating func sample(
        _ hint: FaceCaptureFramingHint?,
        at timestamp: TimeInterval
    ) -> Update {
        hint == .good && timestamp.isFinite ? .capture : .notReady
    }

    mutating func reset() {}
}

/// Stands in for the overlay view in FaceCheckView.swift, which this gate does
/// not compile. No `Mirrors` marker: it is a view, and only its call shape
/// matters here.
struct FaceLandmarkScanOverlay: View {
    let landmarks: FaceLandmarkOverlay?
    let target: FaceDotTarget?
    let isReady: Bool
    let readyColor: Color

    var body: some View { Color.clear }
}

enum FacePositionDetector {
    static func observe(in image: UIImage) -> FacePositionObservation? { nil }
}

/// Mirrors `CameraController`'s public surface exactly. If the real one gains a
/// member the screen starts using, this stops compiling — which is the point,
/// and it worked: `isUnavailable` and `configurationFailed` arrived with the
/// guided-capture change and this check named the missing member before the
/// Skin screens were built anywhere else.
@MainActor
final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()
    @Published var isRunning = false
    @Published var authorizationDenied = false
    @Published private(set) var configurationFailed = false
    @Published var liveSkinFraction: Double?
    @Published var liveFacePosition: FacePositionObservation?
    @Published private(set) var liveFaceCaptureSample: FaceCaptureFrameSample?
    @Published private(set) var positionName: String = "front-wide"

    var isUnavailable: Bool { authorizationDenied || configurationFailed }

    func start() {}
    func stop() {}
    func capture() -> UIImage? { nil }
    func capture(analysedSampleID: Int) -> UIImage? { nil }
}

struct CameraPreviewView: View {
    let session: AVCaptureSession
    var body: some View { Color.black }
}

// MARK: - Account plumbing

/// Only what `SkinStore` and the repeatability helpers actually reach for.
final class AccountStore {
    private var data = AccountStoreData()

    func loadData() throws -> AccountStoreData { data }
    func updateDataAndPutBlobs<Result>(_ update: (inout AccountStoreData) throws -> (Result, [String: Data])) throws -> Result {
        try update(&data).0
    }
    func deleteBlob(id: String) {}

    @discardableResult
    func updateData<Result>(_ update: (inout AccountStoreData) throws -> Result) throws -> Result {
        try update(&data)
    }
}

/// Mirrors Axis/Vault/AccountStore.swift
///
/// Cut down to the fields the skin and repeatability code reads. Every field of
/// the real type is defaulted, so nothing here can be "missing" in the sense
/// that breaks a call -- but a field here that the real type does not have
/// still would be, and `check-shim-drift.sh` checks that direction.
struct AccountStoreData: Codable {
    var skinRoutineChecks: [String: Date] = [:]
    var skinScanPhotos: [SkinScanPhoto] = []
    var skinCaptureSetup: SkinCaptureSetup?
    var skinProfiles: [SkinProfile] = []
    var skinCorrections: [SkinCorrection] = []
    var skinPreferences: SkinPreferences = .default
    var measurements: MeasurementStore.Record = MeasurementStore.Record()
}

/// The enum itself is not mirrored: the real one nests `ControlReading`, whose
/// required fields the drift check would then demand here. `Record` is what the
/// harvest touches, so `Record` is what is marked.
enum MeasurementStore {
    /// Mirrors Axis/Record/MeasurementStore.swift
    ///
    /// Only the two fields the harvest touches. The real record layer depends
    /// on the measurand schema and the plan runner, and this gate compiles
    /// neither -- pulling them in to reach two stored properties would make a
    /// fast check slow for nothing. The rest are defaulted there, so omitting
    /// them can only fail loudly here, never pass falsely.
    struct Record: Codable {
        var pairs: [PersonalNoise.Pair] = []
        var harvest: NoiseHarvestState = .empty

        init() {}
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var store: AccountStore?
    var currentUser: AuthenticatedUser?
    let skinAnalysis = SkinAnalysisCoordinator()
}

/// From Axis/Auth/Authentication.swift. The backup screen reads only the id,
/// to scope "last saved" per account.
struct AuthenticatedUser: Equatable, Identifiable {
    let id: String
    let displayName: String?
    let email: String?
    let providerIDs: [String]
}

// The capture sheet passes its front photo to the unified goal writer. The
// real storage and judging integration is exercised by UnifiedFaceScanTests.
// The general surface gate uses VaultShim's Codable camera types instead.
#if !AXIS_SURFACES_UI_CHECK
enum CaptureSource { case camera, photoLibrary }
struct CaptureProvenance {
    var deviceModel: String { "test-device" }
    static func current(source: CaptureSource, cameraPosition: String?) -> Self { Self() }
}
enum FaceStore {
    @MainActor
    static func recordScanGoals(image: UIImage, provenance: CaptureProvenance,
                               accountID: String, in vault: AccountStore) async throws -> String { "" }
}
#endif
