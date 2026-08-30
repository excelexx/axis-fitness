import Foundation
import UIKit

/// CRUD against the vault, mirroring `face/store.ts`. Every write is a full
/// read-modify-write of `VaultData` — fine at the scale of a few hundred
/// check-ins, and it keeps the on-disk format a single source of truth
/// instead of reimplementing a database.
enum FaceStore {
    static func createTarget(label: String, goal: TargetGoal, cadenceDays: Int = defaultCadenceDays) -> FaceTarget {
        FaceTarget(id: newId("tgt"), label: label.trimmingCharacters(in: .whitespaces), goal: goal, createdAt: Date(), cadenceDays: cadenceDays)
    }

    static func saveTarget(_ target: FaceTarget, in vault: Vault) async throws {
        var data = try await vault.loadData()
        if let index = data.targets.firstIndex(where: { $0.id == target.id }) {
            data.targets[index] = target
        } else {
            data.targets.append(target)
        }
        try await vault.saveData(data)
    }

    static func listTargets(in vault: Vault) async throws -> [FaceTarget] {
        try await vault.loadData().targets.sorted { $0.createdAt < $1.createdAt }
    }

    static func setCadence(_ target: FaceTarget, days: Int, in vault: Vault) async throws -> FaceTarget {
        var updated = target
        updated.cadenceDays = days
        try await saveTarget(updated, in: vault)
        return updated
    }

    static func deleteTarget(_ targetId: String, in vault: Vault) async throws {
        let checkIns = try await listCheckIns(targetId: targetId, in: vault)
        for checkIn in checkIns {
            await vault.deleteBlob(id: checkIn.blobId)
        }
        var data = try await vault.loadData()
        data.targets.removeAll { $0.id == targetId }
        data.checkIns.removeAll { $0.targetId == targetId }
        try await vault.saveData(data)
    }

    /// Oldest first, ordered by an explicit sequence number rather than the
    /// timestamp alone — two check-ins recorded in the same millisecond tie on
    /// `at`, and a tie sorts arbitrarily, which can silently promote a later
    /// photo to index 0 and compare everything against the wrong baseline.
    /// (This bit the web app; caught by a flaky test, not by design review.)
    static func listCheckIns(targetId: String, in vault: Vault) async throws -> [FaceCheckIn] {
        try await vault.loadData().checkIns
            .filter { $0.targetId == targetId }
            .sorted { $0.seq != $1.seq ? $0.seq < $1.seq : ($0.at != $1.at ? $0.at < $1.at : $0.id < $1.id) }
    }

    struct NewCheckIn {
        var targetId: String
        var jpegData: Data
        var verdict: Verdict?
        var judgeId: String?
        var error: String?
        var metrics: CaptureMetrics?
        var seq: Int
        /// Required, not optional: a capture with no record of what produced
        /// it is a data point that can never be segmented later.
        var provenance: CaptureProvenance
        var referenceId: String?
        var referenceEpoch: Int?
        var skinFraction: Double?
    }

    /// Blob goes in first: a record pointing at a missing photograph renders
    /// as a broken check-in forever, whereas an orphan blob is invisible.
    @discardableResult
    static func recordCheckIn(_ input: NewCheckIn, in vault: Vault) async throws -> FaceCheckIn {
        let blobId = newId("blob")
        try await vault.putBlob(id: blobId, jpegData: input.jpegData)
        let checkIn = FaceCheckIn(
            id: newId("chk"), targetId: input.targetId, seq: input.seq, at: Date(),
            blobId: blobId, metrics: input.metrics, verdict: input.verdict,
            judgeId: input.judgeId, error: input.error,
            provenance: input.provenance,
            referenceId: input.referenceId, referenceEpoch: input.referenceEpoch,
            skinFraction: input.skinFraction
        )
        var data = try await vault.loadData()
        data.checkIns.append(checkIn)
        try await vault.saveData(data)
        return checkIn
    }

    static func apiKey(in vault: Vault) async throws -> String {
        try await vault.loadData().apiKey
    }

    static func saveApiKey(_ key: String, in vault: Vault) async throws {
        var data = try await vault.loadData()
        data.apiKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        try await vault.saveData(data)
    }
}

/// Enough of a key to recognise, never enough to use — shown so someone can
/// confirm which key is stored without the full secret on screen.
func maskKey(_ apiKey: String) -> String {
    let key = apiKey.trimmingCharacters(in: .whitespaces)
    guard key.count > 8 else { return "••••" }
    return "\(key.prefix(4))…\(key.suffix(4))"
}

/// A cheap shape check so an obvious paste error is caught at entry rather
/// than surfacing later as a failed check-in. Deliberately loose.
func looksLikeApiKey(_ value: String) -> Bool {
    let key = value.trimmingCharacters(in: .whitespaces)
    return key.count >= 20 && !key.contains(where: { $0.isWhitespace })
}
