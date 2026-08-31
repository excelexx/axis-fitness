import XCTest
@testable import Axis

final class TodaySnapshotTests: XCTestCase {
    func testLoadingModulesDoNotExposeStaleDerivedClaims() throws {
        let calendar = torontoCalendar
        let now = try date(2026, 8, 4, calendar: calendar)
        let target = faceTarget(id: "loading", label: "Texture", createdAt: now)
        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodySessions: [bodySession(at: now)],
                bodyLoading: true,
                faceTargets: [target],
                faceCheckIns: [faceCheckIn(targetID: target.id, at: now)],
                faceLoading: true
            ),
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(snapshot.summary.badge, "Updating")
        XCTAssertEqual(snapshot.body.loadState, .loading)
        XCTAssertEqual(snapshot.face.loadState, .loading)
        XCTAssertEqual(snapshot.body.countLabel, "1 scan")
        XCTAssertEqual(snapshot.face.countLabel, "Updating record")
        XCTAssertTrue(snapshot.attention.isEmpty)
        XCTAssertTrue(snapshot.recentChanges.isEmpty)
        XCTAssertTrue(snapshot.upcoming.isEmpty)
        XCTAssertNil(snapshot.recordHealth)
    }

    func testUnresolvedBodyCadenceDoesNotInventAReminder() throws {
        let calendar = torontoCalendar
        let now = try date(2026, 8, 20, calendar: calendar)
        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodySessions: [bodySession(at: try date(2026, 8, 1, calendar: calendar))],
                bodyCadenceDays: 1,
                bodyCadenceResolved: false
            ),
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(snapshot.body.loadState, .ready)
        XCTAssertEqual(snapshot.body.countLabel, "1 scan")
        XCTAssertNil(snapshot.body.nextDueAt)
        XCTAssertFalse(snapshot.attention.contains { $0.module == .body })
        XCTAssertFalse(snapshot.upcoming.contains { $0.module == .body })
    }

    func testReminderUsesCalendarDaysAcrossDaylightSavingTime() throws {
        let calendar = torontoCalendar
        let completed = try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2025,
            month: 3,
            day: 8,
            hour: 23,
            minute: 30
        )))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2025,
            month: 3,
            day: 9,
            hour: 23,
            minute: 45
        )))

        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodySessions: [bodySession(at: completed)],
                bodyCadenceDays: 1
            ),
            now: now,
            calendar: calendar
        )

        XCTAssertTrue(snapshot.attention.contains { $0.kind == .dueToday })
        XCTAssertFalse(snapshot.attention.contains { $0.kind == .overdue })
    }

    func testCompletingCheckInAdvancesNextReminder() throws {
        let calendar = torontoCalendar
        let now = try date(2026, 8, 4, calendar: calendar)
        let prior = try date(2026, 8, 1, calendar: calendar)

        let dueSnapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodySessions: [bodySession(at: prior)],
                bodyCadenceDays: 3
            ),
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(dueSnapshot.attention.first?.kind, .dueToday)

        let completedSnapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodySessions: [bodySession(at: now), bodySession(at: prior)],
                bodyCadenceDays: 3
            ),
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(completedSnapshot.upcoming.first?.state, .upcoming(days: 3))
        XCTAssertFalse(completedSnapshot.attention.contains { $0.module == .body && $0.kind == .dueToday })
        XCTAssertTrue(completedSnapshot.recentChanges.isEmpty)
    }

    func testEmptyRecordDoesNotInventRemindersOrChanges() {
        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(),
            now: Date(timeIntervalSince1970: 1_700_000_000),
            calendar: torontoCalendar
        )

        XCTAssertEqual(snapshot.summary.badge, "No history yet")
        XCTAssertTrue(snapshot.isFirstRun)
        XCTAssertEqual(snapshot.body.loadState, .empty)
        XCTAssertEqual(snapshot.face.loadState, .empty)
        XCTAssertTrue(snapshot.attention.isEmpty)
        XCTAssertTrue(snapshot.recentChanges.isEmpty)
        XCTAssertTrue(snapshot.upcoming.isEmpty)
    }

    func testSavedBodyGoalEndsFirstRunBeforeTheFirstScan() {
        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(bodyGoalCount: 1),
            now: Date(timeIntervalSince1970: 1_700_000_000),
            calendar: torontoCalendar
        )

        XCTAssertFalse(snapshot.isFirstRun)
        XCTAssertEqual(snapshot.body.loadState, .empty)
        XCTAssertEqual(snapshot.face.loadState, .empty)
    }

    func testLoadingOrFailedRecordsNeverPresentFirstRunAsKnownEmpty() {
        let loading = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(bodyLoading: true),
            now: Date(timeIntervalSince1970: 1_700_000_000),
            calendar: torontoCalendar
        )
        let failed = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(faceFailure: "Unavailable"),
            now: Date(timeIntervalSince1970: 1_700_000_000),
            calendar: torontoCalendar
        )

        XCTAssertFalse(loading.isFirstRun)
        XCTAssertFalse(failed.isFirstRun)
    }

    func testExistingFaceOrRecoveredHistorySuppressesFirstRun() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let target = faceTarget(id: "existing", label: "Texture", createdAt: now)
        let faceGoal = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(faceTargets: [target]),
            now: now,
            calendar: torontoCalendar
        )
        let skinHistory = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(skinProfileCount: 1),
            now: now,
            calendar: torontoCalendar
        )
        let recoveredBodyHistory = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodyRecoveryWarning: "A damaged Body record was recovered.",
                bodyRecoveredSessionLossCount: 1
            ),
            now: now,
            calendar: torontoCalendar
        )

        XCTAssertFalse(faceGoal.isFirstRun)
        XCTAssertFalse(skinHistory.isFirstRun)
        XCTAssertFalse(recoveredBodyHistory.isFirstRun)
    }

    func testOneModuleCanRemainUsefulWhenTheOtherFails() throws {
        let target = faceTarget(id: "face_ready", label: "Redness", createdAt: Date())
        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(
                bodyFailure: "Body storage is unavailable.",
                faceTargets: [target]
            ),
            now: Date(timeIntervalSince1970: 1_700_000_000),
            calendar: torontoCalendar
        )

        XCTAssertEqual(snapshot.body.loadState, .failed("Body storage is unavailable."))
        XCTAssertEqual(snapshot.face.loadState, .ready)
        XCTAssertEqual(snapshot.attention.first?.kind, .sourceFailure)
        XCTAssertEqual(snapshot.attention.first?.destination, .bodyDashboard)
    }

    func testMoreOverdueReminderRanksFirstWithinItsPriority() throws {
        let calendar = torontoCalendar
        let now = try date(2026, 8, 10, calendar: calendar)
        let oldest = faceTarget(id: "oldest", label: "Oldest", createdAt: now)
        let newer = faceTarget(id: "newer", label: "Newer", createdAt: now)
        let input = TodaySnapshotInput(
            faceTargets: [oldest, newer],
            faceCheckIns: [
                faceCheckIn(targetID: oldest.id, at: try date(2026, 8, 1, calendar: calendar)),
                faceCheckIn(targetID: newer.id, at: try date(2026, 8, 5, calendar: calendar))
            ]
        )

        let snapshot = TodaySnapshotBuilder.make(input: input, now: now, calendar: calendar)

        XCTAssertEqual(snapshot.attention.map(\.title), ["Oldest is overdue", "Newer is overdue"])
    }

    func testReminderAttentionKeepsItsIdentityWhenDueBecomesOverdue() throws {
        let calendar = torontoCalendar
        let completed = try date(2026, 8, 1, calendar: calendar)
        let input = TodaySnapshotInput(
            bodySessions: [bodySession(at: completed)],
            bodyCadenceDays: 1
        )
        let due = TodaySnapshotBuilder.make(
            input: input,
            now: try date(2026, 8, 2, calendar: calendar),
            calendar: calendar
        )
        let overdue = TodaySnapshotBuilder.make(
            input: input,
            now: try date(2026, 8, 3, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(due.attention.first?.id, "body:attention")
        XCTAssertEqual(overdue.attention.first?.id, due.attention.first?.id)
    }

    func testTrendTransitionRemainsInRecentChangesAfterConfirmingRead() throws {
        let calendar = torontoCalendar
        let target = faceTarget(
            id: "trend",
            label: "Texture",
            createdAt: try date(2026, 8, 1, calendar: calendar),
            cadenceDays: 30
        )
        let improved = Verdict(
            direction: .improved,
            magnitude: .noticeable,
            confidence: 0.9,
            evidence: [],
            confounds: []
        )
        let checkIns = [
            faceCheckIn(id: "baseline", targetID: target.id, seq: 0, at: try date(2026, 8, 1, calendar: calendar)),
            faceCheckIn(id: "read_1", targetID: target.id, seq: 1, at: try date(2026, 8, 2, calendar: calendar), verdict: improved),
            faceCheckIn(id: "read_2", targetID: target.id, seq: 2, at: try date(2026, 8, 3, calendar: calendar), verdict: improved),
            faceCheckIn(id: "read_3", targetID: target.id, seq: 3, at: try date(2026, 8, 4, calendar: calendar), verdict: improved)
        ]

        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(faceTargets: [target], faceCheckIns: checkIns),
            now: try date(2026, 8, 4, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(snapshot.recentChanges.count, 1)
        XCTAssertTrue(snapshot.recentChanges[0].id.hasSuffix("read_2"))
        XCTAssertEqual(snapshot.recentChanges[0].title, "Texture is trending better")
    }

    func testWarnedComparisonsDoNotClaimConsistentRecordHealth() throws {
        let calendar = torontoCalendar
        let target = faceTarget(
            id: "quality",
            label: "Redness",
            createdAt: try date(2026, 8, 1, calendar: calendar),
            cadenceDays: 30
        )
        let verdict = Verdict(
            direction: .unchanged,
            magnitude: nil,
            confidence: 0.8,
            evidence: [],
            confounds: []
        )
        let warned = CaptureMetrics(
            framingRatio: 1.2,
            brightnessDelta: 0.2,
            blocked: false,
            warned: true
        )
        let checkIns = [
            faceCheckIn(id: "warn_1", targetID: target.id, seq: 1, at: try date(2026, 8, 2, calendar: calendar), metrics: warned, verdict: verdict),
            faceCheckIn(id: "warn_2", targetID: target.id, seq: 2, at: try date(2026, 8, 3, calendar: calendar), metrics: warned, verdict: verdict)
        ]

        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(faceTargets: [target], faceCheckIns: checkIns),
            now: try date(2026, 8, 3, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(snapshot.recordHealth?.title, "Some Face captures need cleaner conditions")
        XCTAssertTrue(snapshot.recordHealth?.detail.hasPrefix("0 of your last 2") == true)
    }

    func testOldNegativeTrendDoesNotRemainAttentionAfterReferenceEraReset() throws {
        let calendar = torontoCalendar
        let target = faceTarget(
            id: "reset",
            label: "Inflammation",
            createdAt: try date(2026, 8, 1, calendar: calendar),
            cadenceDays: 30
        )
        let worse = Verdict(
            direction: .worse,
            magnitude: .noticeable,
            confidence: 0.9,
            evidence: [],
            confounds: []
        )
        let checkIns = [
            faceCheckIn(id: "old_1", targetID: target.id, seq: 1, at: try date(2026, 8, 1, calendar: calendar), verdict: worse, referenceEpoch: 0),
            faceCheckIn(id: "old_2", targetID: target.id, seq: 2, at: try date(2026, 8, 2, calendar: calendar), verdict: worse, referenceEpoch: 0),
            faceCheckIn(id: "new_reference", targetID: target.id, seq: 3, at: try date(2026, 8, 3, calendar: calendar), referenceEpoch: 1)
        ]

        let snapshot = TodaySnapshotBuilder.make(
            input: TodaySnapshotInput(faceTargets: [target], faceCheckIns: checkIns),
            now: try date(2026, 8, 3, calendar: calendar),
            calendar: calendar
        )

        XCTAssertFalse(snapshot.attention.contains { $0.kind == .negativeChange })
        XCTAssertEqual(snapshot.face.headline, "Building reliable Face trends")
    }

    func testOrphanFaceCheckInsDoNotChangeModuleDatesOrHealth() throws {
        let calendar = torontoCalendar
        let target = faceTarget(
            id: "active",
            label: "Active",
            createdAt: try date(2026, 8, 1, calendar: calendar),
            cadenceDays: 30
        )
        let activeDate = try date(2026, 8, 2, calendar: calendar)
        let orphanDate = try date(2026, 8, 20, calendar: calendar)
        let input = TodaySnapshotInput(
            faceTargets: [target],
            faceCheckIns: [
                faceCheckIn(id: "active", targetID: target.id, seq: 0, at: activeDate),
                faceCheckIn(id: "orphan_1", targetID: "deleted", seq: 1, at: orphanDate),
                faceCheckIn(id: "orphan_2", targetID: "deleted", seq: 2, at: orphanDate)
            ]
        )

        let snapshot = TodaySnapshotBuilder.make(input: input, now: activeDate, calendar: calendar)

        XCTAssertEqual(snapshot.face.latestAt, activeDate)
        XCTAssertNil(snapshot.recordHealth)
    }

    private var torontoCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        calendar: Calendar
    ) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    private func bodySession(at date: Date) -> BodyScanSession {
        BodyScanSession(
            id: UUID(),
            createdAt: date,
            kind: .photos,
            route: .progressPhotos,
            heightCentimeters: nil,
            frames: [],
            captureDeviceIdentifier: nil,
            analysis: nil
        )
    }

    private func faceTarget(
        id: String,
        label: String,
        createdAt: Date,
        cadenceDays: Int = 1
    ) -> FaceTarget {
        FaceTarget(
            id: id,
            label: label,
            goal: .decrease,
            createdAt: createdAt,
            cadenceDays: cadenceDays,
            category: .custom
        )
    }

    private func faceCheckIn(
        id: String? = nil,
        targetID: String,
        seq: Int = 0,
        at date: Date,
        metrics: CaptureMetrics? = nil,
        verdict: Verdict? = nil,
        error: String? = nil,
        referenceEpoch: Int? = nil
    ) -> FaceCheckIn {
        FaceCheckIn(
            id: id ?? "check_\(targetID)",
            targetId: targetID,
            seq: seq,
            at: date,
            blobId: "blob_\(targetID)",
            metrics: metrics,
            verdict: verdict,
            judgeId: nil,
            error: error,
            provenance: nil,
            referenceId: nil,
            referenceEpoch: referenceEpoch,
            skinFraction: nil
        )
    }
}
