import Foundation

/// When to come back. Ported from `face/cadence.ts` — see that file's header
/// for why 3 days is the default rather than daily: inflammatory acne moves
/// over days to weeks, so a daily cadence produces an unbroken run of honest
/// "no change" verdicts that reads as a broken app rather than an accurate one.
let defaultCadenceDays = 3
let tooSoonDays = 1

enum DueState { case noBaseline, due, waiting }

struct CadenceInfo {
    var state: DueState
    var daysUntilDue: Int
    var label: String
}

enum CadenceChoice: String, CaseIterable, Identifiable {
    case daily = "Daily"
    case everyThreeDays = "Every 3 days"
    case weekly = "Weekly"
    var id: String { rawValue }
}

func daysForChoice(_ choice: CadenceChoice) -> Int {
    switch choice {
    case .daily: return 1
    case .everyThreeDays: return defaultCadenceDays
    case .weekly: return 7
    }
}

/// Nearest offered choice for a stored interval, rounding a tie toward the
/// LONGER interval — snapping short would quietly check in more often than
/// the stored setting asked for, which is the direction that manufactures
/// meaningless "no change" runs.
func choiceForDays(_ days: Int?) -> CadenceChoice {
    guard let days, days > 0 else { return .everyThreeDays }
    var best = CadenceChoice.everyThreeDays
    var bestGap = Double.infinity
    for choice in CadenceChoice.allCases {
        let gap = abs(Double(daysForChoice(choice) - days))
        if gap <= bestGap {
            bestGap = gap
            best = choice
        }
    }
    return best
}

func cadence(for target: FaceTarget, checkIns: [FaceCheckIn], now: Date) -> CadenceInfo {
    guard let last = checkIns.last else {
        return CadenceInfo(state: .noBaseline, daysUntilDue: 0, label: "Take your first photo")
    }
    let every = (target.cadenceDays ?? 0) > 0 ? target.cadenceDays! : defaultCadenceDays
    let elapsed = daysBetween(last.at, now)
    let remaining = max(0, every - elapsed)
    if remaining == 0 {
        return CadenceInfo(state: .due, daysUntilDue: 0, label: "Ready for a check-in")
    }
    let label = remaining == 1 ? "Next check-in tomorrow" : "Next check-in in \(remaining) days"
    return CadenceInfo(state: .waiting, daysUntilDue: remaining, label: label)
}

/// Used to qualify a verdict rather than suppress it — a comparison made
/// within a day of the baseline is far more likely to be capture noise than
/// real change, but the reading is still shown.
func tooSoonToTell(_ baselineAt: Date, _ currentAt: Date) -> Bool {
    daysBetween(baselineAt, currentAt) < tooSoonDays
}

func byUrgency(_ a: CadenceInfo, _ b: CadenceInfo) -> Bool {
    func rank(_ c: CadenceInfo) -> Int {
        switch c.state {
        case .noBaseline: return 0
        case .due: return 1
        case .waiting: return 2
        }
    }
    let ra = rank(a), rb = rank(b)
    return ra != rb ? ra < rb : a.daysUntilDue < b.daysUntilDue
}
