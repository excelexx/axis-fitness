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
// These shims carry only the fields the vault reads, and any field added here
// must mirror the real one exactly.

// MARK: - Face

struct FaceTarget: Codable, Equatable, Identifiable {
    var id: String
    var name: String = ""
    var goal: TargetGoal = .improve
    var createdAt: Date = Date(timeIntervalSince1970: 0)
}

enum TargetGoal: String, Codable, Equatable {
    case improve, maintain
}

/// `Verdict` comes from Axis/Judge/VisualJudge.swift, which is Foundation-only
/// and is compiled for real.
struct FaceCheckIn: Codable, Equatable, Identifiable {
    var id: String
    var targetId: String = ""
    var blobId: String
    var takenAt: Date = Date(timeIntervalSince1970: 0)
    var verdict: Verdict?
    var error: String?
}

// MARK: - Body

struct BodyGoal: Codable, Hashable, Identifiable {
    let id: UUID
    var metric: String = ""
    var target: Double = 0
    var createdAt: Date = Date(timeIntervalSince1970: 0)
}

// MARK: - Profile and services

/// From Axis/UI/ProfileView.swift, which is SwiftUI. AccountStore stores it and
/// never inspects it, so a Codable of the same name is a complete stand-in for
/// the vault's purposes.
struct AxisProfile: Codable, Equatable {
    static let currentVersion = 1
    var version: Int = AxisProfile.currentVersion
    var displayName: String?
}

/// From Axis/Body/BodyExportPackage.swift, which pulls in the body scanning
/// stack. AccountStore calls exactly one static function on it, on invalidate.
enum BodyExportPackageService {
    static func removeAllArtifacts(accountKey: String) {}
    static func removeAllArtifacts(accountID: String) {}
}
