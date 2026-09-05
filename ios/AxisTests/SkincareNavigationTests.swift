import XCTest
import UIKit
import SwiftUI
@testable import Axis

@MainActor
final class SkincareNavigationTests: XCTestCase {
    private func profile() -> SkinProfile {
        SkinProfile(code: "ORNT", primary: .normal, confidence: 0.8, severities: ["redness": 30],
                    features: Array(repeating: 0.35, count: SkinFeature.count), measuredAt: Date())
    }

    func testNavigationContainsOnlySkincareDestinations() {
        XCTAssertEqual(AxisTab.allCases.map(\.label), ["Today", "Scan", "Progress", "Routine"])
        XCTAssertEqual(AxisFocusID.allCases, [.skinClarity, .toneAndTexture, .consistency])
    }

    func testOrdinaryScanPhotoSavesWithoutGoalsAndLoadsInProgress() async throws {
        let vault = try AccountStore(accountID: "skin-photo-\(UUID().uuidString)")
        let jpeg = try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { context in
            UIColor.gray.setFill(); context.fill(CGRect(x: 0, y: 0, width: 10, height: 10))
        }.jpegData(compressionQuality: 0.8))
        try await SkinStore.record(profile(), frontJPEG: jpeg, in: vault)
        let data = try await vault.loadData()
        XCTAssertEqual(data.targets.count, 0)
        XCTAssertEqual(data.skinProfiles.count, 1)
        XCTAssertEqual(data.skinScanPhotos.count, 1)
        let photo = try XCTUnwrap(data.skinScanPhotos.first)
        let bytes = try await vault.getBlob(id: photo.blobID)
        XCTAssertEqual(bytes, jpeg)
        let library = SkinDashboardStore()
        await library.reload(in: vault)
        XCTAssertEqual(library.collections.first?.target.label, "All skin scans")
        XCTAssertEqual(library.collections.first?.checkIns.count, 1)
        XCTAssertTrue(library.goals.isEmpty)
        try await vault.deleteAllData()
    }

    func testDailyChecklistIsPersistedAndSeparatedByPeriodAndDay() async throws {
        let vault = try AccountStore(accountID: "skin-routine-\(UUID().uuidString)")
        let library = SkinDashboardStore()
        let step = SkinRoutineStep(ingredient: .gentleCleanser, phase: .cleanse, frequency: .daily, reason: "Cleanse")
        let now = Date()
        await library.toggle(step, period: .morning, in: vault, now: now)
        let reopened = SkinDashboardStore()
        await reopened.reload(in: vault)
        XCTAssertTrue(SkinDailyRoutine.isComplete(step: step, period: .morning, checks: reopened.checks, now: now))
        XCTAssertFalse(SkinDailyRoutine.isComplete(step: step, period: .evening, checks: reopened.checks, now: now))
        XCTAssertFalse(SkinDailyRoutine.isComplete(step: step, period: .morning, checks: reopened.checks,
                                                   now: Calendar.current.date(byAdding: .day, value: 1, to: now)!))
        await reopened.toggle(step, period: .morning, in: vault, now: now)
        let saved = try await vault.loadData()
        XCTAssertTrue(saved.skinRoutineChecks.isEmpty)
        try await vault.deleteAllData()
    }

    func testScanPhotoAndRoutineBackupRestoreAndRepeatImportAreLossless() async throws {
        let source = try AccountStore(accountID: "skin-backup-source-\(UUID().uuidString)")
        let destination = try AccountStore(accountID: "skin-backup-dest-\(UUID().uuidString)")
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])
        try await SkinStore.record(profile(), frontJPEG: jpeg, in: source)
        let now = Date()
        try await source.updateData { $0.skinRoutineChecks["morning.cleanser"] = now }
        let backup = try await VaultArchive.build(from: source)
        let parsed = try VaultArchive.parse(VaultArchive.encode(backup))
        XCTAssertEqual(parsed.skinScanPhotos?.count, 1)
        XCTAssertEqual(parsed.skinRoutineChecks?["morning.cleanser"]?.timeIntervalSince1970 ?? 0,
                       now.timeIntervalSince1970, accuracy: 0.001)
        _ = try await VaultArchive.restore(parsed, into: destination)
        _ = try await VaultArchive.restore(parsed, into: destination)
        let restored = try await destination.loadData()
        XCTAssertEqual(restored.skinScanPhotos.count, 1)
        XCTAssertEqual(restored.skinProfiles.count, 1)
        let restoredPhoto = try XCTUnwrap(restored.skinScanPhotos.first)
        XCTAssertNotEqual(restoredPhoto.blobID, backup.skinScanPhotos?.first?.blobID)
        let bytes = try await destination.getBlob(id: restoredPhoto.blobID)
        XCTAssertEqual(bytes, jpeg)
        XCTAssertNotNil(restored.skinRoutineChecks["morning.cleanser"])
        try await source.deleteAllData()
        try await destination.deleteAllData()
    }

    func testLegacyRetiredGoalsDoNotPreventSkinHistoryFromLoading() throws {
        let old = Data(#"{"targets":[],"checkIns":[],"bodyGoals":[{"id":"old-goal","category":"posture","label":"Old goal"}],"skinProfiles":[]}"#.utf8)
        let data = try Json.decoder.decode(AccountStoreData.self, from: old)
        XCTAssertEqual(data.legacyGoals.count, 1)
        let reencoded = try Json.decoder.decode(AccountStoreData.self, from: Json.encoder.encode(data))
        XCTAssertEqual(reencoded.legacyGoals, data.legacyGoals)
        XCTAssertTrue(reencoded.skinScanPhotos.isEmpty)
        XCTAssertTrue(reencoded.skinRoutineChecks.isEmpty)
    }

    func testEveningChecklistOnlyIncludesScheduledActives() {
        let cleanse = SkinRoutineStep(ingredient: .gentleCleanser, phase: .cleanse, frequency: .daily, reason: "Cleanse")
        let active = SkinRoutineStep(ingredient: .niacinamide, phase: .treat, frequency: .alternate, reason: "Treat")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 9, day: 7))!
        let routine = SkinRoutine(morning: [cleanse], evening: [cleanse, active],
                                  week: [SkinNightPlan(night: "Mon", ingredients: [], note: "Rest")],
                                  ramp: [], shopping: [], omitted: [], cautions: [], barrierFirst: false)
        XCTAssertEqual(SkinDailyRoutine.steps(in: routine, period: .evening, now: monday, calendar: calendar).map(\.id), [cleanse.id])
    }
}
