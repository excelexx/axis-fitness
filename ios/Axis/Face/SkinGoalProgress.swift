import Foundation

/// Conservative goal copy: missing comparisons and uncertain photographs never
/// become a zero, a completion percentage, or an improvement claim.
struct SkinGoalProgress {
    enum State { case needsBaseline, building, uncertain, steady, improving, worsening }
    let state: State
    let title: String
    let detail: String

    init(target: FaceTarget, checkIns: [FaceCheckIn]) {
        let ordered = checkIns.sorted { $0.seq < $1.seq }
        guard let latest = ordered.last else {
            state = .needsBaseline
            title = "Take your first scan to start tracking"
            detail = "Your first photo sets the baseline."
            return
        }
        guard ordered.count > 1 else {
            state = .building
            title = "Building your baseline"
            detail = "1 scan saved · Your next check-in starts the comparison."
            return
        }
        let epoch = Template.currentEpoch(in: ordered)
        let era = ordered.filter { ($0.referenceEpoch ?? 0) == epoch }
        let eligible = era.filter { item in
            guard item.error == nil, let verdict = item.verdict,
                  verdict.confidence.isFinite, verdict.confidence >= 0.6,
                  verdict.direction != .unclear,
                  let reference = ordered.first(where: { $0.id == item.referenceId }) ?? ordered.first,
                  item.at.timeIntervalSince(reference.at) >= 86_400 else { return false }
            return true
        }
        guard eligible.last?.id == latest.id else {
            state = .uncertain
            title = "No clear change yet"
            detail = "More comparable check-ins are needed. Uncertain scans don’t count as no change."
            return
        }
        // Multiple captures on the same day are not multiple days of evidence.
        var dates = Set<Date>()
        let daily = eligible.reversed().filter { dates.insert(Calendar.current.startOfDay(for: $0.at)).inserted }.reversed()
        guard daily.count >= 2 else {
            state = .building
            title = "Building your trend"
            detail = "One usable comparison so far · Check in again to see if it holds."
            return
        }
        let trend = summarise(Array(daily))
        switch trend.direction {
        case .better:
            state = .improving
            title = target.category == .acne && target.goal == .decrease
                ? "Visible blemishes trending down" : "Trending toward your goal"
        case .worse:
            state = .worsening
            title = target.category == .acne && target.goal == .decrease
                ? "Visible blemishes trending up" : "Trending away from your goal"
        case .flat, .unknown:
            state = .steady
            title = "No clear direction yet"
        }
        detail = "Across \(min(trend.n, trendWindow)) comparable check-ins · Compared with your \(epoch == 0 ? "starting" : "current reference") photos."
    }

    var symbol: String {
        switch state {
        case .needsBaseline, .building: return "clock"
        case .uncertain: return "questionmark.circle"
        case .steady: return "arrow.right"
        case .improving: return "arrow.down.right"
        case .worsening: return "arrow.up.right"
        }
    }
}

struct SkinNextCheckIn {
    let date: Date?
    let needsBaseline: Bool
    func isDue(at now: Date) -> Bool { needsBaseline || date.map { $0 <= now } == true }

    init(goals: [FacePhotoCollection], latestScan: Date?, calendar: Calendar = .current) {
        needsBaseline = goals.contains { $0.checkIns.isEmpty } || (goals.isEmpty && latestScan == nil)
        if needsBaseline { date = nil; return }
        if goals.isEmpty {
            date = latestScan.flatMap { calendar.date(byAdding: .day, value: 7, to: $0) }
        } else {
            date = goals.compactMap { collection in
                guard let last = collection.checkIns.max(by: { $0.seq < $1.seq }) else { return nil as Date? }
                let days = collection.target.cadenceDays.flatMap { $0 > 0 ? $0 : nil } ?? defaultCadenceDays
                return calendar.date(byAdding: .day, value: days, to: last.at)
            }.min()
        }
    }
}

extension FaceTrackingCategory {
    var trackedSigns: [SkinSign] {
        switch self {
        case .acne: return [.breakouts]
        case .redness: return [.redness]
        case .texture: return [.dehydration, .dryness, .pores]
        case .underEye: return [.darkCircles, .eyeBags]
        case .inflammation, .custom: return []
        }
    }
}
