import Combine
import SwiftUI

/// Stands in for Axis/Depth/ARFaceCaptureSession.swift, which needs ARKit.
///
/// No `Mirrors` marker: the real declaration is inside `#if canImport(ARKit)`,
/// so on this platform there is nothing to compare against and a drift check
/// would be comparing to an empty file. Everything the session *decides* lives
/// in the other Depth files, which this gate compiles for real — this stands in
/// only for the sensor handle.
@MainActor
final class ARFaceCaptureSession: ObservableObject {
    static var isSupported: Bool { false }

    @Published private(set) var latest: FaceMesh?
    @Published private(set) var liveRefusals: [FacePoseGate.Refusal] = []

    func start() {}
    func stop() {}
    func capture() -> FaceMesh? { nil }
}
