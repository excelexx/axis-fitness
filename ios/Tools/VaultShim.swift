import Foundation

// Stand-ins so check-vault.sh can compile the *real* AccountStore and
// VaultArchive against the macOS SDK.
//
// WHAT THIS COVERS AND WHAT IT DOES NOT
//
// The real Face and Body model files transitively import UIKit and ARKit, and
// their dependency closure reaches the body capture stack. Compiling that here
// is not possible and would not be useful — those types are stable and are
// covered by `make build` on a machine with Xcode.
//
// What IS at risk, and what this check exists for, is the vault code itself:
// AccountStore's persistence and VaultArchive's export, checksum and additive
// restore. Those are compiled for real, and Tools/VerifyVault.swift then
// exercises their behaviour end to end.
//
// The cost is stated plainly: if `FaceCheckIn` gains a field that VaultArchive
// should carry, this check will not notice. `make verify` is the gate for that.
//
// THE RULE, and why it is sharper than "mirror the real one exactly"
//
// This file also stands in for the real types when `check-tests.sh` compiles
// the XCTest suites. That makes a lax shim actively dangerous rather than
// merely incomplete: a test written against a shim the real type would reject
// compiles here and reports OK, while `make test` cannot build the target at
// all. That is not hypothetical. `FaceTarget.name` was renamed to `label` and
// `FaceCheckIn` gained required `seq` and `at`; this file kept the old shape,
// so `VaultArchiveTests` passed `make tests` and broke `make test` -- and
// because AxisTests is one compilation unit, it took every other suite in the
// repo down with it.
//
// So the rule is asymmetric, and this direction is the load-bearing one:
//
//   Every field the real type REQUIRES must be required here, with the same
//   label and the same position.
//
// A real field that is optional or defaulted may be left out. Omitting one can
// only make a call fail here that the real type accepts, which is a false
// alarm -- loud, and safe. Omitting a REQUIRED one does the opposite, and the
// opposite is invisible.
//
// `check-shim-drift.sh` reads the real declarations and enforces exactly that,
// so this comment is not the only thing holding the rule up.

// MARK: - Face

/// Mirrors Axis/Face/FaceModels.swift
struct FaceTarget: Codable, Equatable, Identifiable {
    var id: String
    var label: String
    var goal: TargetGoal
    var createdAt: Date
    var cadenceDays: Int?
    var category: FaceTrackingCategory? = nil
}

/// Mirrors Axis/Face/FaceModels.swift
enum TargetGoal: String, Codable, Equatable {
    case increase, decrease, unspecified
}

/// Mirrors Axis/Face/FaceModels.swift
enum FaceTrackingCategory: String, Codable, CaseIterable, Identifiable {
    case acne, inflammation, redness, texture, underEye, custom

    var id: String { rawValue }
}

/// Mirrors Axis/Face/FaceModels.swift
struct CaptureMetrics: Codable, Equatable {
    var framingRatio: Double
    var brightnessDelta: Double
    var blocked: Bool
    var warned: Bool
}

/// Mirrors Axis/Face/FaceModels.swift
enum CaptureSource: String, Codable {
    case camera, photoLibrary, restored
}

/// Mirrors Axis/Face/FaceModels.swift
struct CaptureProvenance: Codable, Equatable {
    var deviceModel: String
    var systemVersion: String
    var appVersion: String
    var source: CaptureSource
    var cameraPosition: String?
}

/// Mirrors Axis/Face/FaceModels.swift
///
/// `Verdict` comes from Axis/Judge/VisualJudge.swift, which is Foundation-only
/// and is compiled for real.
struct FaceCheckIn: Codable, Equatable, Identifiable {
    var id: String
    var targetId: String
    var seq: Int
    var at: Date
    var blobId: String
    var metrics: CaptureMetrics?
    var verdict: Verdict?
    var judgeId: String?
    var error: String?
    var provenance: CaptureProvenance?
    var referenceId: String?
    var referenceEpoch: Int?
    var skinFraction: Double?
}

// MARK: - Body

/// Mirrors Axis/Body/BodyModels.swift
struct BodyGoal: Codable, Hashable, Identifiable {
    let id: UUID
    let label: String
    let category: BodyGoalCategory
    let cadence: BodyGoalCadence
    let createdAt: Date
}

enum BodyGoalCategory: String, Codable {
    case measurements, bodyComposition, symmetry, posture, custom
}

enum BodyGoalCadence: String, Codable {
    case weekly, everyTwoWeeks, monthly
}

// MARK: - Profile and services

/// From Axis/UI/ProfileView.swift, which is SwiftUI. AccountStore stores it and
/// never inspects it, so a Codable of the same name is a complete stand-in for
/// the vault's purposes.
///
/// The vault used to store this and never look inside it, so a name-only
/// stand-in was enough. `VaultArchive` now carries it, and one of its fields is
/// load-bearing: `heightCentimeters` is the account-level value Body snapshots
/// into every new capture, so an archive that drops it restores a history whose
/// future readings are worse than its past ones. The fields below mirror the
/// real ones; the rest of `AxisProfile` is preference data this harness has no
/// way to construct (`AxisFocusID`, `AxisUnitSystem` and `AxisRoutine` all live
/// in SwiftUI files) and no reason to.
struct AxisProfile: Codable, Equatable {
    static let currentVersion = 2
    var version: Int = AxisProfile.currentVersion
    var displayName: String = ""
    var heightCentimeters: Double?
}

/// From Axis/Body/BodyExportPackage.swift, which pulls in the body scanning
/// stack. AccountStore calls exactly one static function on it, on invalidate.
enum BodyExportPackageService {
    static func removeAllArtifacts(accountKey: String) {}
    static func removeAllArtifacts(accountID: String) {}
}
