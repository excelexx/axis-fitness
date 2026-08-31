import Foundation

enum TodayDestination: Hashable {
    case bodyDashboard
    case faceDashboard
    case bodyGoalSetup
    case faceGoalSetup
}

enum TodayModuleID: String, CaseIterable, Hashable, Identifiable {
    case body
    case face

    var id: String { rawValue }
}

enum TodayModuleLoadState: Equatable {
    case loading
    case empty
    case ready
    case failed(String)
}

struct TodaySummary: Equatable {
    let message: String
    let badge: String
    let attentionCount: Int
}

struct TodayModuleSnapshot: Equatable {
    let module: TodayModuleID
    let loadState: TodayModuleLoadState
    let headline: String
    let detail: String
    let countLabel: String
    let latestAt: Date?
    let observationStartedAt: Date?
    let nextDueAt: Date?
}

enum TodayReminderState: Equatable {
    case upcoming(days: Int)
    case dueToday
    case overdue(days: Int)
}

struct TodayReminder: Identifiable, Equatable {
    let id: String
    let module: TodayModuleID
    let targetID: String?
    let title: String
    let cadenceDays: Int
    let lastCompletedAt: Date
    let dueDate: Date
    let state: TodayReminderState
    let detail: String
    let destination: TodayDestination
}

enum TodayAttentionKind: Int, Equatable {
    case sourceFailure = 0
    case recoveredData = 1
    case comparisonFailure = 2
    case captureQuality = 3
    case overdue = 4
    case dueToday = 5
    case negativeChange = 6
}

struct TodayAttentionItem: Identifiable, Equatable {
    let id: String
    let kind: TodayAttentionKind
    let module: TodayModuleID
    let title: String
    let detail: String
    let date: Date
    let urgency: Int
    let destination: TodayDestination
}

struct TodayChange: Identifiable, Equatable {
    let id: String
    let module: TodayModuleID
    let title: String
    let detail: String
    let date: Date
    let destination: TodayDestination
}

struct TodayRecordHealth: Equatable {
    let title: String
    let detail: String
}

struct TodaySnapshot: Equatable {
    let generatedAt: Date
    /// True only after both module records have loaded successfully and no
    /// Body goal, Body scan, or Face goal exists yet.
    let isFirstRun: Bool
    let summary: TodaySummary
    let attention: [TodayAttentionItem]
    let body: TodayModuleSnapshot
    let face: TodayModuleSnapshot
    let recentChanges: [TodayChange]
    let upcoming: [TodayReminder]
    let recordHealth: TodayRecordHealth?
}

struct TodaySnapshotInput {
    var bodySessions: [BodyScanSession] = []
    var bodyGoalCount = 0
    var skinProfileCount = 0
    var bodyCadenceDays = 14
    var bodyCadenceResolved = true
    var bodyLoading = false
    var bodyFailure: String?
    var bodyRecoveryWarning: String?
    var bodyRecoveredSessionLossCount = 0
    var faceTargets: [FaceTarget] = []
    var faceCheckIns: [FaceCheckIn] = []
    var faceLoading = false
    var faceFailure: String?
}

enum TodaySnapshotBuilder {
    private static let defaultBodyCadenceDays = 14

    static func make(
        input: TodaySnapshotInput,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> TodaySnapshot {
        let bodyResult = buildBody(input: input, now: now, calendar: calendar)
        let faceResult = buildFace(input: input, now: now, calendar: calendar)

        let allAttention = (bodyResult.attention + faceResult.attention).sorted(by: attentionOrder)
        let attention = Array(allAttention.prefix(3))
        let upcoming = (bodyResult.reminders + faceResult.reminders)
            .filter {
                if case .upcoming = $0.state { return true }
                return false
            }
            .sorted {
                if $0.dueDate != $1.dueDate { return $0.dueDate < $1.dueDate }
                return $0.id < $1.id
            }

        let changes = (bodyResult.changes + faceResult.changes)
            .sorted {
                if $0.date != $1.date { return $0.date > $1.date }
                return $0.id < $1.id
            }

        let hasHistory = bodyResult.snapshot.latestAt != nil || faceResult.snapshot.latestAt != nil
        let isLoading = bodyResult.snapshot.loadState == .loading
            || faceResult.snapshot.loadState == .loading
        let summary: TodaySummary
        if !allAttention.isEmpty {
            let count = allAttention.count
            summary = TodaySummary(
                message: count == 1
                    ? "One part of your record needs attention."
                    : "\(count) parts of your record need attention.",
                badge: count == 1 ? "1 to review" : "\(count) to review",
                attentionCount: count
            )
        } else if isLoading {
            summary = TodaySummary(
                message: "Updating your Body and Face summaries…",
                badge: "Updating",
                attentionCount: 0
            )
        } else if hasHistory {
            summary = TodaySummary(
                message: "You're all caught up. Your progress is summarized below.",
                badge: "All caught up",
                attentionCount: 0
            )
        } else {
            summary = TodaySummary(
                message: "Body and Face summaries will appear here as your record grows.",
                badge: "No history yet",
                attentionCount: 0
            )
        }

        return TodaySnapshot(
            generatedAt: now,
            isFirstRun: bodyResult.snapshot.loadState == .empty
                && faceResult.snapshot.loadState == .empty
                && input.bodyGoalCount == 0
                && input.faceCheckIns.isEmpty
                && input.skinProfileCount == 0
                && input.bodyRecoveryWarning == nil
                && input.bodyRecoveredSessionLossCount == 0,
            summary: summary,
            attention: attention,
            body: bodyResult.snapshot,
            face: faceResult.snapshot,
            recentChanges: Array(changes.prefix(3)),
            upcoming: Array(upcoming.prefix(3)),
            recordHealth: faceResult.recordHealth
        )
    }

    private struct ModuleResult {
        let snapshot: TodayModuleSnapshot
        let reminders: [TodayReminder]
        let attention: [TodayAttentionItem]
        let changes: [TodayChange]
        var recordHealth: TodayRecordHealth?
    }

    private enum FaceTrendState: Equatable {
        case improving
        case stable
        case worsening
        case unclear
    }

    private struct FaceTrendEvent {
        let state: FaceTrendState
        let checkInID: String
        let change: TodayChange
    }

    private static func buildBody(
        input: TodaySnapshotInput,
        now: Date,
        calendar: Calendar
    ) -> ModuleResult {
        let sessions = input.bodyFailure == nil
            ? input.bodySessions.sorted(by: bodySessionOrder)
            : []
        var attention: [TodayAttentionItem] = []
        var changes: [TodayChange] = []

        if let failure = input.bodyFailure {
            attention.append(TodayAttentionItem(
                id: "body:load-failure",
                kind: .sourceFailure,
                module: .body,
                title: "Body could not be refreshed",
                detail: failure,
                date: now,
                urgency: 0,
                destination: .bodyDashboard
            ))
        }

        let canDerive = input.bodyFailure == nil && !input.bodyLoading

        if canDerive, input.bodyRecoveredSessionLossCount > 0 {
            attention.append(TodayAttentionItem(
                id: "body:recovered-data",
                kind: .recoveredData,
                module: .body,
                title: "Body recovered a damaged record",
                detail: input.bodyRecoveryWarning
                    ?? "Open Body to review the records that could be recovered.",
                date: now,
                urgency: input.bodyRecoveredSessionLossCount,
                destination: .bodyDashboard
            ))
        }

        let cadence = positive(input.bodyCadenceDays, fallback: defaultBodyCadenceDays)
        let reminder = canDerive && input.bodyCadenceResolved ? sessions.first.flatMap {
            makeReminder(
                id: "body",
                module: .body,
                targetID: nil,
                title: "Body check-in",
                lastCompletedAt: $0.createdAt,
                cadenceDays: cadence,
                destination: .bodyDashboard,
                now: now,
                calendar: calendar
            )
        } : nil
        if let reminder, let item = attentionItem(for: reminder) {
            attention.append(item)
        }

        let comparison = BodyComparisonEngine.summary(sessions: sessions, orientation: .front)
        if canDerive,
           let latest = sessions.first,
           comparison.baselineSessionID != nil,
           comparison.latestSessionID == latest.id,
           comparison.releaseState != .unavailable {
            changes.append(TodayChange(
                id: "body:comparison:\(latest.id.uuidString)",
                module: .body,
                title: "Body history updated",
                detail: comparison.primaryGuidance,
                date: latest.createdAt,
                destination: .bodyDashboard
            ))
        }

        let state: TodayModuleLoadState
        if let failure = input.bodyFailure {
            state = .failed(failure)
        } else if input.bodyLoading {
            state = .loading
        } else {
            state = sessions.isEmpty ? .empty : .ready
        }

        let headline: String
        let detail: String
        switch state {
        case .loading:
            headline = "Loading Body"
            detail = "Your Body history and reminder are being refreshed."
        case .failed:
            headline = "Body is unavailable"
            detail = "Your Face dashboard can still load while Body is retried."
        case .empty:
            headline = "No Body history yet"
            detail = "Body summaries will appear here once that module has a record."
        case .ready:
            if sessions.count == 1 {
                headline = "Your Body baseline is saved"
                detail = "One more comparable session is needed before a change can be described."
            } else {
                headline = "Your Body history is building"
                detail = comparison.primaryGuidance
            }
        }

        return ModuleResult(
            snapshot: TodayModuleSnapshot(
                module: .body,
                loadState: state,
                headline: headline,
                detail: detail,
                countLabel: input.bodyLoading && sessions.isEmpty
                    ? "Updating record"
                    : countLabel(sessions.count, singular: "scan", plural: "scans"),
                latestAt: sessions.first?.createdAt,
                observationStartedAt: sessions.last?.createdAt,
                nextDueAt: reminder?.dueDate
            ),
            reminders: reminder.map { [$0] } ?? [],
            attention: attention,
            changes: changes,
            recordHealth: nil
        )
    }

    private static func buildFace(
        input: TodaySnapshotInput,
        now: Date,
        calendar: Calendar
    ) -> ModuleResult {
        let targets = input.faceFailure == nil && !input.faceLoading
            ? input.faceTargets.sorted(by: faceTargetOrder)
            : []
        let targetIDs = Set(targets.map(\.id))
        let activeCheckIns = input.faceCheckIns.filter { targetIDs.contains($0.targetId) }
        let grouped = Dictionary(grouping: activeCheckIns, by: \.targetId)
        var reminders: [TodayReminder] = []
        var attention: [TodayAttentionItem] = []
        var changes: [TodayChange] = []
        var improving = 0
        var stable = 0
        var worsening = 0
        var unclear = 0

        if let failure = input.faceFailure {
            attention.append(TodayAttentionItem(
                id: "face:load-failure",
                kind: .sourceFailure,
                module: .face,
                title: "Face could not be refreshed",
                detail: failure,
                date: now,
                urgency: 0,
                destination: .faceDashboard
            ))
        }

        for target in targets {
            let checkIns = (grouped[target.id] ?? []).sorted(by: checkInOrder)
            let currentState = trendState(for: checkIns)
            switch currentState {
            case .improving: improving += 1
            case .stable: stable += 1
            case .worsening: worsening += 1
            case .unclear: unclear += 1
            }

            if let latest = checkIns.last {
                let cadence = positive(target.cadenceDays, fallback: defaultCadenceDays)
                let reminder = makeReminder(
                    id: "face:\(target.id)",
                    module: .face,
                    targetID: target.id,
                    title: target.label,
                    lastCompletedAt: latest.at,
                    cadenceDays: cadence,
                    destination: .faceDashboard,
                    now: now,
                    calendar: calendar
                )
                reminders.append(reminder)
                if let item = attentionItem(for: reminder) { attention.append(item) }

                if latest.seq > 0, latest.error != nil {
                    attention.append(TodayAttentionItem(
                        id: "face:\(target.id):comparison-failure:\(latest.id)",
                        kind: .comparisonFailure,
                        module: .face,
                        title: "\(target.label) was saved but not compared",
                        detail: "The photo is still in your history. Open Face to review the record.",
                        date: latest.at,
                        urgency: 0,
                        destination: .faceDashboard
                    ))
                } else if latest.seq > 0, let metrics = latest.metrics,
                          metrics.blocked || metrics.warned {
                    attention.append(TodayAttentionItem(
                        id: "face:\(target.id):capture-quality:\(latest.id)",
                        kind: .captureQuality,
                        module: .face,
                        title: metrics.blocked
                            ? "A \(target.label) comparison was withheld"
                            : "Capture conditions changed for \(target.label)",
                        detail: "Framing or light differed from the reference. Open Face for the full context.",
                        date: latest.at,
                        urgency: metrics.blocked ? 1 : 0,
                        destination: .faceDashboard
                    ))
                }

                let events = faceTrendEvents(target: target, checkIns: checkIns)
                changes.append(contentsOf: events.map(\.change))
                if let event = events.last,
                   event.state == .worsening,
                   currentState == .worsening {
                    attention.append(TodayAttentionItem(
                        id: "face:\(target.id):negative-change:\(event.checkInID)",
                        kind: .negativeChange,
                        module: .face,
                        title: "\(target.label) is worth a closer look",
                        detail: event.change.detail,
                        date: event.change.date,
                        urgency: 0,
                        destination: .faceDashboard
                    ))
                }
            }
        }

        let state: TodayModuleLoadState
        if let failure = input.faceFailure {
            state = .failed(failure)
        } else if input.faceLoading {
            state = .loading
        } else {
            state = targets.isEmpty ? .empty : .ready
        }

        let headline: String
        let detail: String
        switch state {
        case .loading:
            headline = "Loading Face"
            detail = "Your Face goals and reminders are being refreshed."
        case .failed:
            headline = "Face is unavailable"
            detail = "Your Body dashboard can still load while Face is retried."
        case .empty:
            headline = "No Face goals yet"
            detail = "Face summaries will appear here once that module has a record."
        case .ready:
            if worsening > 0 {
                headline = countLabel(worsening, singular: "goal needs a closer look", plural: "goals need a closer look")
            } else if improving > 0 {
                headline = countLabel(improving, singular: "goal is trending better", plural: "goals are trending better")
            } else if stable > 0 {
                headline = countLabel(stable, singular: "goal is holding steady", plural: "goals are holding steady")
            } else {
                headline = "Building reliable Face trends"
            }
            detail = unclear > 0
                ? countLabel(unclear, singular: "goal still needs more evidence", plural: "goals still need more evidence")
                : "Every active goal has enough comparable history for a direction."
        }

        let latestAt = activeCheckIns.map(\.at).max()
        let nextDueAt = reminders.map(\.dueDate).min()
        return ModuleResult(
            snapshot: TodayModuleSnapshot(
                module: .face,
                loadState: state,
                headline: headline,
                detail: detail,
                countLabel: input.faceLoading && targets.isEmpty
                    ? "Updating record"
                    : countLabel(targets.count, singular: "goal", plural: "goals"),
                latestAt: latestAt,
                observationStartedAt: activeCheckIns.map(\.at).min(),
                nextDueAt: nextDueAt
            ),
            reminders: reminders,
            attention: attention,
            changes: changes,
            recordHealth: recordHealth(checkIns: activeCheckIns)
        )
    }

    private static let defaultCadenceDays = 3

    private static func makeReminder(
        id: String,
        module: TodayModuleID,
        targetID: String?,
        title: String,
        lastCompletedAt: Date,
        cadenceDays: Int,
        destination: TodayDestination,
        now: Date,
        calendar: Calendar
    ) -> TodayReminder {
        let today = calendar.startOfDay(for: now)
        let completed = calendar.startOfDay(for: lastCompletedAt)
        let dueDate = calendar.date(byAdding: .day, value: cadenceDays, to: completed) ?? completed
        let delta = calendar.dateComponents([.day], from: today, to: dueDate).day ?? 0
        let state: TodayReminderState
        let dueLabel: String
        if delta < 0 {
            let days = abs(delta)
            state = .overdue(days: days)
            dueLabel = days == 1 ? "1 day overdue" : "\(days) days overdue"
        } else if delta == 0 {
            state = .dueToday
            dueLabel = "Due today"
        } else {
            state = .upcoming(days: delta)
            dueLabel = delta == 1 ? "Tomorrow" : "In \(delta) days"
        }

        return TodayReminder(
            id: id,
            module: module,
            targetID: targetID,
            title: title,
            cadenceDays: cadenceDays,
            lastCompletedAt: lastCompletedAt,
            dueDate: dueDate,
            state: state,
            detail: "\(dueLabel) · \(cadenceLabel(cadenceDays))",
            destination: destination
        )
    }

    private static func attentionItem(for reminder: TodayReminder) -> TodayAttentionItem? {
        switch reminder.state {
        case .upcoming:
            return nil
        case .dueToday:
            return TodayAttentionItem(
                id: "\(reminder.id):attention",
                kind: .dueToday,
                module: reminder.module,
                title: "\(reminder.title) is due today",
                detail: reminder.detail,
                date: reminder.dueDate,
                urgency: 0,
                destination: reminder.destination
            )
        case .overdue(let days):
            return TodayAttentionItem(
                id: "\(reminder.id):attention",
                kind: .overdue,
                module: reminder.module,
                title: "\(reminder.title) is overdue",
                detail: reminder.detail,
                date: reminder.dueDate,
                urgency: days,
                destination: reminder.destination
            )
        }
    }

    private static func faceChange(
        target: FaceTarget,
        state: FaceTrendState,
        checkIns: [FaceCheckIn],
        date: Date
    ) -> TodayChange {
        let title: String
        switch state {
        case .improving: title = "\(target.label) is trending better"
        case .stable: title = "\(target.label) is holding steady"
        case .worsening: title = "\(target.label) needs a closer look"
        case .unclear: title = "\(target.label) is still building a signal"
        }
        return TodayChange(
            id: "face:\(target.id):trend:\(checkIns.last?.id ?? "none")",
            module: .face,
            title: title,
            detail: describeTrend(summarise(checkIns)) ?? headline(for: checkIns, label: target.label),
            date: date,
            destination: .faceDashboard
        )
    }

    /// Rebuild trend transitions from immutable history so a meaningful event
    /// does not disappear merely because a later check-in confirms the same
    /// direction. Reference-era changes naturally restart at `unclear` because
    /// `summarise` scopes each prefix to its current era.
    private static func faceTrendEvents(
        target: FaceTarget,
        checkIns: [FaceCheckIn]
    ) -> [FaceTrendEvent] {
        var previousState: FaceTrendState = .unclear
        var events: [FaceTrendEvent] = []

        for index in checkIns.indices {
            let history = Array(checkIns.prefix(through: index))
            let state = trendState(for: history)
            if state != .unclear, state != previousState {
                let checkIn = checkIns[index]
                events.append(FaceTrendEvent(
                    state: state,
                    checkInID: checkIn.id,
                    change: faceChange(
                        target: target,
                        state: state,
                        checkIns: history,
                        date: checkIn.at
                    )
                ))
            }
            previousState = state
        }
        return events
    }

    private static func trendState(for checkIns: [FaceCheckIn]) -> FaceTrendState {
        let trend = summarise(checkIns)
        guard trend.n >= 2 else { return .unclear }
        switch trend.direction {
        case .better: return .improving
        case .flat: return .stable
        case .worse: return .worsening
        case .unknown: return .unclear
        }
    }

    private static func recordHealth(checkIns: [FaceCheckIn]) -> TodayRecordHealth? {
        let recentAttempts = checkIns
            .filter { $0.seq > 0 }
            .sorted {
                if $0.at != $1.at { return $0.at > $1.at }
                return $0.id < $1.id
            }
            .prefix(10)
        guard recentAttempts.count >= 2 else { return nil }
        let usable = recentAttempts.filter {
            $0.verdict != nil
                && $0.error == nil
                && $0.metrics?.blocked != true
                && $0.metrics?.warned != true
        }.count
        let total = recentAttempts.count
        return TodayRecordHealth(
            title: usable == total
                ? "Face comparisons are consistently usable"
                : "Some Face captures need cleaner conditions",
            detail: "\(usable) of your last \(total) Face comparisons produced a usable read. This is capture consistency, not a score of your progress."
        )
    }

    private static func attentionOrder(_ lhs: TodayAttentionItem, _ rhs: TodayAttentionItem) -> Bool {
        if lhs.kind.rawValue != rhs.kind.rawValue { return lhs.kind.rawValue < rhs.kind.rawValue }
        if lhs.urgency != rhs.urgency { return lhs.urgency > rhs.urgency }
        if lhs.date != rhs.date { return lhs.date > rhs.date }
        return lhs.id < rhs.id
    }

    private static func bodySessionOrder(_ lhs: BodyScanSession, _ rhs: BodyScanSession) -> Bool {
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private static func faceTargetOrder(_ lhs: FaceTarget, _ rhs: FaceTarget) -> Bool {
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id < rhs.id
    }

    private static func checkInOrder(_ lhs: FaceCheckIn, _ rhs: FaceCheckIn) -> Bool {
        if lhs.seq != rhs.seq { return lhs.seq < rhs.seq }
        if lhs.at != rhs.at { return lhs.at < rhs.at }
        return lhs.id < rhs.id
    }

    private static func positive(_ value: Int?, fallback: Int) -> Int {
        guard let value, value > 0 else { return fallback }
        return value
    }

    private static func countLabel(_ count: Int, singular: String, plural: String) -> String {
        "\(count) \(count == 1 ? singular : plural)"
    }

    private static func cadenceLabel(_ days: Int) -> String {
        switch days {
        case 1: return "Daily"
        case 7: return "Weekly"
        case 14: return "Every 2 weeks"
        case 30: return "Every 30 days"
        default: return "Every \(days) days"
        }
    }
}
