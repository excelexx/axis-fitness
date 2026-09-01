// A minimal stand-in for the iOS-only surface the Skin screens touch, used only
// by Tools/check-skin-ui.sh.
//
// The design system and the readout are SwiftUI, and SwiftUI exists on macOS —
// so almost all of that code can be compiled on a machine with no Xcode. What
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

/// Mirrors Axis/Face/FaceAutoCapture.swift
///
/// Added when `main` published live landmark overlays: `SkinScanView` reads
/// `camera.liveFaceCaptureSample?.landmarkOverlay`, and without these three
/// types the skin-UI gate could not compile it. `make skin` was red on `main`
/// for exactly this reason — the shim is a second copy of a declaration, and a
/// copy that nothing compares to its original drifts.
struct FaceLandmarkOverlay: Equatable, Sendable {
    struct Polyline: Equatable, Sendable {
        let points: [CGPoint]
        let closesPath: Bool
    }

    static let minimumObservationConfidence = 0.55

    let featureLines: [Polyline]
    let meshLines: [Polyline]
    let keyPoints: [CGPoint]
    let boundingBox: CGRect
    let sourceAspectRatio: Double
    let observationConfidence: Double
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

/// Mirrors Axis/Face/FaceAutoCapture.swift
struct FaceCaptureFrameSample: Equatable, Sendable {
    let id: Int
    let position: FacePositionObservation?
    let skinFraction: Double
    let quality: FaceCaptureFrameQuality
    let landmarkOverlay: FaceLandmarkOverlay?
}

/// Stands in for the overlay view in FaceCheckView.swift, which this gate does
/// not compile. No `Mirrors` marker: it is a view, and only its call shape
/// matters here.
struct FaceLandmarkScanOverlay: View {
    let landmarks: FaceLandmarkOverlay
    let isReady: Bool
    let readyColor: Color

    var body: some View { Color.clear }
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
}

struct CameraPreviewView: View {
    let session: AVCaptureSession
    var body: some View { Color.black }
}

// MARK: - Account plumbing

/// Only what `SkinView` and `SkinStore` actually reach for.
final class AccountStore {
    private var data = AccountStoreData()

    func loadData() throws -> AccountStoreData { data }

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
