import Foundation
import UIKit

enum FaceStoreError: Error, LocalizedError {
    case targetMissing

    var errorDescription: String? {
        "This Face tracker no longer exists."
    }
}

/// CRUD against the signed-in account's protected local store, mirroring
/// `face/store.ts`. Every write is a full
/// read-modify-write of `AccountStoreData` — fine at the scale of a few hundred
/// check-ins, and it keeps the on-disk format a single source of truth
/// instead of reimplementing a database.
enum FaceStore {
    static func createTarget(
        label: String,
        goal: TargetGoal,
        cadenceDays: Int = defaultCadenceDays,
        category: FaceTrackingCategory? = nil
    ) -> FaceTarget {
        FaceTarget(
            id: newId("tgt"),
            label: label.trimmingCharacters(in: .whitespaces),
            goal: goal,
            createdAt: Date(),
            cadenceDays: cadenceDays,
            category: category
        )
    }

    static func saveTarget(_ target: FaceTarget, in vault: AccountStore) async throws {
        try await vault.updateData { data in
            if let index = data.targets.firstIndex(where: { $0.id == target.id }) {
                data.targets[index] = target
            } else {
                data.targets.append(target)
            }
        }
    }

    static func listTargets(in vault: AccountStore) async throws -> [FaceTarget] {
        try await vault.loadData().targets.sorted { $0.createdAt < $1.createdAt }
    }

    static func setCadence(_ target: FaceTarget, days: Int, in vault: AccountStore) async throws -> FaceTarget {
        var updated = target
        updated.cadenceDays = days
        try await vault.updateData { data in
            guard let index = data.targets.firstIndex(where: { $0.id == target.id }) else {
                throw FaceStoreError.targetMissing
            }
            data.targets[index] = updated
        }
        return updated
    }

    static func deleteTarget(_ targetId: String, in vault: AccountStore) async throws {
        let blobIDs = try await vault.updateData { data -> [String] in
            let removedBlobIDs = data.checkIns
                .filter { $0.targetId == targetId }
                .map(\.blobId)
            data.targets.removeAll { $0.id == targetId }
            data.checkIns.removeAll { $0.targetId == targetId }
            return removedBlobIDs
        }
        for blobID in blobIDs {
            await vault.deleteBlob(id: blobID)
        }
    }

    /// Oldest first, ordered by an explicit sequence number rather than the
    /// timestamp alone — two check-ins recorded in the same millisecond tie on
    /// `at`, and a tie sorts arbitrarily, which can silently promote a later
    /// photo to index 0 and compare everything against the wrong baseline.
    /// (This bit the web app; caught by a flaky test, not by design review.)
    static func listCheckIns(targetId: String, in vault: AccountStore) async throws -> [FaceCheckIn] {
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
    static func recordCheckIn(_ input: NewCheckIn, in vault: AccountStore) async throws -> FaceCheckIn {
        let blobId = newId("blob")
        let checkIn = FaceCheckIn(
            id: newId("chk"), targetId: input.targetId, seq: input.seq, at: Date(),
            blobId: blobId, metrics: input.metrics, verdict: input.verdict,
            judgeId: input.judgeId, error: input.error,
            provenance: input.provenance,
            referenceId: input.referenceId, referenceEpoch: input.referenceEpoch,
            skinFraction: input.skinFraction
        )
        try await vault.updateDataAndPutBlobs { data in
            guard data.targets.contains(where: { $0.id == input.targetId }) else {
                throw FaceStoreError.targetMissing
            }
            data.checkIns.append(checkIn)
            return ((), [blobId: input.jpegData])
        }
        return checkIn
    }

    static func apiKey(in vault: AccountStore) async throws -> String {
        try await vault.loadData().apiKey
    }

    static func saveApiKey(_ key: String, in vault: AccountStore) async throws {
        try await vault.updateData { data in
            data.apiKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        }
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

extension FaceStore {
    /// A normal three-angle scan supplies one consistent front photograph to
    /// every active goal. Existing reference selection and comparison gates
    /// still decide whether each pair supports a verdict.
    @MainActor
    static func recordScanGoals(
        image: UIImage,
        provenance: CaptureProvenance,
        accountID: String,
        in vault: AccountStore
    ) async throws -> String {
        let targets = try await listTargets(in: vault)
        guard !targets.isEmpty else { return "Your skin reading is ready" }
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let skinFraction = Comparability.liveSkinFraction(of: image)
        var saved = 0
        var unavailable = 0
        var unsaved: [String] = []
        for target in targets {
            try Task.checkCancellation()
            do {
                let history = try await listCheckIns(targetId: target.id, in: vault)
                let choice = Template.choose(from: history)
                var outcome = FaceJudgeOutcome(verdict: nil, judgeId: nil, errorText: nil)
                var metrics: CaptureMetrics?
                if let reference = choice?.reference {
                    if let data = try await vault.getBlob(id: reference.blobId),
                       let baseline = UIImage(data: data) {
                        let gate = Comparability.compare(baseline: baseline, current: image)
                        metrics = .init(framingRatio: gate.framingRatio,
                                        brightnessDelta: gate.brightnessDelta,
                                        blocked: !gate.ok, warned: gate.warning != nil)
                        if gate.ok {
                            outcome = await FaceJudgeRunner.run(
                                baselineJPEG: data, currentJPEG: jpeg, target: target,
                                daysApart: daysBetween(reference.at, Date()), accountID: accountID,
                                referenceProvenance: reference.provenance,
                                currentProvenance: provenance
                            )
                        } else {
                            outcome = .failed(gate.reason ?? "These photos are not comparable.")
                        }
                    } else {
                        outcome = .failed("The reference photo could not be read.")
                    }
                }
                try Task.checkCancellation()
                try await recordCheckIn(.init(
                    targetId: target.id, jpegData: jpeg, verdict: outcome.verdict,
                    judgeId: outcome.judgeId, error: outcome.errorText, metrics: metrics,
                    seq: (history.map(\.seq).max() ?? -1) + 1, provenance: provenance,
                    referenceId: choice?.reference.id, referenceEpoch: choice?.epoch ?? 0,
                    skinFraction: skinFraction
                ), in: vault)
                saved += 1
                if outcome.errorText != nil { unavailable += 1 }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                unsaved.append(target.label)
            }
        }
        if !unsaved.isEmpty {
            return "Skin readings ready · Could not save goal check-ins for: \(unsaved.joined(separator: ", ")). Try another scan."
        }
        if unavailable > 0 {
            return "Skin readings ready · \(saved) goal check-ins saved · \(unavailable) could not be evaluated. Open goals for details."
        }
        return "Skin readings ready · \(saved) \(saved == 1 ? "goal" : "goals") updated"
    }
}
