import SwiftUI

/// Shared by the three skincare screens so a saved scan updates every tab.
@MainActor
final class SkinDashboardStore: ObservableObject {
    @Published private(set) var history: [SkinProfile] = []
    @Published private(set) var reading: SkinAnalysisResult?
    @Published private(set) var collections: [FacePhotoCollection] = []
    @Published private(set) var checks: [String: Date] = [:]
    @Published private(set) var loaded = false
    @Published private(set) var error: String?
    @Published private(set) var savingChecks: Set<String> = []
    private var loadID = UUID()

    var profile: SkinProfile? { history.last }
    var goals: [FacePhotoCollection] { collections.filter { $0.id != "skin-scans" } }

    /// Keep every displayed number on the saved scale used by the graphs and
    /// radar. Rebuilt metadata may explain a reading, but must not replace it.
    var savedScores: [SkinSignScore] {
        guard let profile else { return [] }
        return (reading?.reportableSigns ?? []).compactMap { score in
            guard profile.wasReportable(score.sign), let saved = profile.severities[score.id] else { return nil }
            let value = max(0, min(100, saved))
            return SkinSignScore(sign: score.sign, severity: value, band: .of(severity: value),
                                 confidence: score.confidence, detail: score.detail, drivers: score.drivers)
        }
    }

    func reload(in vault: AccountStore?) async {
        guard let vault else { return }
        let id = UUID()
        loadID = id
        do {
            let data = try await vault.loadData()
            let model = try await SkinStore.model(in: vault)
            guard loadID == id, !Task.isCancelled else { return }
            history = data.skinProfiles.sorted { $0.measuredAt < $1.measuredAt }
            reading = history.last.map { SkinAnalysis.rebuild(from: $0, preferences: data.skinPreferences, model: model) }
            checks = data.skinRoutineChecks
            collections = data.targets.sorted { $0.createdAt < $1.createdAt }.map { target in
                FacePhotoCollection(target: target, checkIns: data.checkIns.filter { $0.targetId == target.id }
                    .sorted { $0.seq < $1.seq })
            }
            // A presentation-only collection lets the photo comparison UI show
            // ordinary scans even when the person hasn't created a goal.
            if !data.skinScanPhotos.isEmpty {
                let photos = data.skinScanPhotos.sorted { $0.measuredAt < $1.measuredAt }
                collections.insert(FacePhotoCollection(
                    target: FaceTarget(id: "skin-scans", label: "All skin scans", goal: .decrease,
                                       createdAt: photos[0].measuredAt, cadenceDays: 7),
                    checkIns: photos.enumerated().map { index, photo in
                        FaceCheckIn(id: photo.id, targetId: "skin-scans", seq: index,
                                    at: photo.measuredAt, blobId: photo.blobID)
                    }), at: 0)
            }
            error = nil
        } catch {
            guard loadID == id else { return }
            self.error = error.localizedDescription
        }
        loaded = true
    }

    func toggle(_ step: SkinRoutineStep, period: SkinRoutinePeriod, in vault: AccountStore?, now: Date = Date()) async {
        guard let vault else { return }
        let key = SkinDailyRoutine.key(step: step, period: period)
        guard savingChecks.insert(key).inserted else { return }
        defer { savingChecks.remove(key) }
        let complete = !SkinDailyRoutine.isComplete(step: step, period: period, checks: checks, now: now)
        do {
            try await vault.updateData { data in
                if complete { data.skinRoutineChecks[key] = now }
                else { data.skinRoutineChecks.removeValue(forKey: key) }
            }
            if complete { checks[key] = now } else { checks.removeValue(forKey: key) }
            error = nil
        } catch { self.error = "Couldn’t save your routine check. Please try again." }
    }
}
