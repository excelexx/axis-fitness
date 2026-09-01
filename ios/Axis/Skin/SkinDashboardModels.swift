import Foundation

/// The Face tab's three self-contained dashboard sections.
///
/// This remains independent of SwiftUI so the default and ordering can be
/// checked by the standalone Skin test harness as well as the iOS test target.
enum FaceDashboardPanel: String, CaseIterable, Identifiable {
    case stats
    case plan
    case photos

    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
}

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
