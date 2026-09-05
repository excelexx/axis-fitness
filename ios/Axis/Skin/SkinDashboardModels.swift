import Foundation

enum SkinTrendRange: String, CaseIterable, Identifiable {
    case days
    case weeks
    case months

    var id: String { rawValue }
    var label: String { rawValue.uppercased() }

    var interval: TimeInterval {
        switch self {
        case .days: return 7 * 86_400
        case .weeks: return 12 * 7 * 86_400
        case .months: return 12 * 31 * 86_400
        }
    }
}

struct SkinTrendPoint: Identifiable, Equatable {
    struct ID: Hashable {
        let date: Date
        let occurrence: Int
    }

    let date: Date
    let value: Int
    let occurrence: Int

    init(date: Date, value: Int, occurrence: Int = 0) {
        self.date = date
        self.value = value
        self.occurrence = occurrence
    }

    var id: ID { ID(date: date, occurrence: occurrence) }
}

enum SkinDashboardHistory {
    static func points(
        for sign: SkinSign,
        in profiles: [SkinProfile],
        range: SkinTrendRange,
        now: Date = Date()
    ) -> [SkinTrendPoint] {
        guard now.timeIntervalSinceReferenceDate.isFinite else { return [] }
        let cutoff = now.addingTimeInterval(-range.interval)
        let ordered = profiles.enumerated().sorted { lhs, rhs in
            if lhs.element.measuredAt == rhs.element.measuredAt {
                return lhs.offset < rhs.offset
            }
            return lhs.element.measuredAt < rhs.element.measuredAt
        }
        var occurrences: [Date: Int] = [:]
        return ordered.compactMap { indexedProfile in
            let profile = indexedProfile.element
            guard profile.measuredAt >= cutoff,
                  profile.measuredAt <= now,
                  profile.wasReportable(sign),
                  let value = profile.severities[sign.rawValue] else { return nil }
            let occurrence = occurrences[profile.measuredAt, default: 0]
            occurrences[profile.measuredAt] = occurrence + 1
            return SkinTrendPoint(
                date: profile.measuredAt,
                value: max(0, min(100, value)),
                occurrence: occurrence
            )
        }
    }

    static func ringFraction(_ value: Int) -> Double {
        Double(max(0, min(100, value))) / 100
    }
}

/// Stable groups make a reading easy to find across scans.
enum SkinStatGroup: String, CaseIterable, Identifiable {
    case hydration, tone, eyes, lines
    var id: String { rawValue }
    var title: String {
        switch self {
        case .hydration: return "Hydration & oil"
        case .tone: return "Tone & texture"
        case .eyes: return "Eyes"
        case .lines: return "Lines & definition"
        }
    }
    var signs: [SkinSign] {
        switch self {
        case .hydration: return [.oiliness, .dryness, .dehydration]
        case .tone: return [.redness, .sensitivity, .breakouts, .pores, .unevenTone]
        case .eyes: return [.darkCircles, .eyeBags]
        case .lines: return [.foreheadLines, .crowsFeet, .smileLines, .firmness]
        }
    }
}

extension SkinDashboardHistory {
    /// Compare only with the immediately preceding scan. Missing/unreportable
    /// readings must not silently substitute an older, unrelated comparison.
    static func previousValue(for sign: SkinSign, before date: Date?, in profiles: [SkinProfile]) -> Int? {
        guard let date,
              let previous = profiles.filter({ $0.measuredAt < date })
                .max(by: { $0.measuredAt < $1.measuredAt }),
              previous.wasReportable(sign),
              let value = previous.severities[sign.rawValue] else { return nil }
        return max(0, min(100, value))
    }
}

/// A completion card compares the two saved snapshots, never a rebuilt score
/// from a different model or an older scan with a conveniently present value.
struct SkinScanSummary: Sendable {
    struct Change: Identifiable, Sendable {
        let sign: SkinSign
        let previous: Int
        let current: Int
        var id: String { sign.rawValue }
        var delta: Int { current - previous }
    }

    let measuredAt: Date
    let skinType: String
    let previousSkinType: String?
    let isBaseline: Bool
    let comparableCount: Int
    let changes: [Change]

    init(current: SkinProfile, previous: SkinProfile?) {
        measuredAt = current.measuredAt
        skinType = current.primary.label
        previousSkinType = previous?.primary.label
        isBaseline = previous == nil
        let compared = SkinSign.allCases.compactMap { sign -> Change? in
            guard let previous, previous.wasReportable(sign), current.wasReportable(sign),
                  let before = previous.severities[sign.rawValue],
                  let after = current.severities[sign.rawValue] else { return nil }
            return Change(sign: sign, previous: max(0, min(100, before)), current: max(0, min(100, after)))
        }
        comparableCount = compared.count
        changes = Array(compared.filter { $0.delta != 0 }.sorted {
            if abs($0.delta) != abs($1.delta) { return abs($0.delta) > abs($1.delta) }
            return $0.sign.rawValue < $1.sign.rawValue
        }.prefix(3))
    }
}

/// Links only scheduled steps to reportable readings. Catalogue candidates and
/// shopping suggestions do not become part of the user's plan through the UI.
enum SkinPlanConnections {
    struct Step: Identifiable {
        let period: String
        let index: Int
        let step: SkinRoutineStep
        var id: String { "\(period.lowercased()).\(step.id)" }
    }

    static func steps(in routine: SkinRoutine) -> [Step] {
        [("Morning", routine.morning), ("Evening", routine.evening)].flatMap { period, steps in
            steps.enumerated().map { Step(period: period, index: $0.offset + 1, step: $0.element) }
        }
    }

    static func steps(for sign: SkinSign, in routine: SkinRoutine) -> [Step] {
        steps(in: routine).filter { ($0.step.ingredient.info.treats[sign] ?? 0) > 0 }
    }

    static func scores(for step: SkinRoutineStep, in scores: [SkinSignScore]) -> [SkinSignScore] {
        scores.filter { (step.ingredient.info.treats[$0.sign] ?? 0) > 0 }
    }

    static func omissions(for sign: SkinSign, in routine: SkinRoutine) -> [SkinOmission] {
        routine.omitted.filter { ($0.ingredient.info.treats[sign] ?? 0) > 0 }
    }
}

struct SkinScanPhoto: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let blobID: String
    let measuredAt: Date
}

enum SkinRoutinePeriod: String, CaseIterable, Identifiable {
    case morning, evening
    var id: String { rawValue }
    var label: String { self == .morning ? "Morning" : "Evening" }
    static func current(at date: Date = Date(), calendar: Calendar = .current) -> Self {
        calendar.component(.hour, from: date) < 16 ? .morning : .evening
    }
}

enum SkinDailyRoutine {
    static func key(step: SkinRoutineStep, period: SkinRoutinePeriod) -> String {
        "\(period.rawValue).\(step.id)"
    }

    static func isComplete(step: SkinRoutineStep, period: SkinRoutinePeriod,
                           checks: [String: Date], now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let date = checks[key(step: step, period: period)] else { return false }
        return calendar.isDate(date, inSameDayAs: now)
    }

    static func steps(in routine: SkinRoutine, period: SkinRoutinePeriod,
                      now: Date = Date(), calendar: Calendar = .current) -> [SkinRoutineStep] {
        guard period == .evening else { return routine.morning }
        let nightIndex = (calendar.component(.weekday, from: now) + 5) % 7
        guard routine.week.indices.contains(nightIndex) else { return routine.evening }
        let ingredients = Set(routine.week[nightIndex].ingredients)
        return routine.evening.filter { $0.phase != .treat || ingredients.contains($0.ingredient) }
    }

    static func highlights(in scores: [SkinSignScore], pinned: [String]) -> [SkinSignScore] {
        let selected = pinned.compactMap { key in scores.first { $0.sign.rawValue == key } }
        let remaining = scores.filter { !pinned.contains($0.sign.rawValue) }.sorted {
            $0.severity == $1.severity ? $0.id < $1.id : $0.severity > $1.severity
        }
        return Array((selected + remaining).prefix(3))
    }
}
