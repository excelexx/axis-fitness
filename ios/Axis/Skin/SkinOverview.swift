import Foundation

/// Presentation scores only. These do not change saved measurements, train the
/// model, or represent a probability/percentage of healthy skin.
enum SkinOverviewAxis: String, CaseIterable, Identifiable {
    case oilBalance, hydration, clarity, evenTone, smoothness
    var id: String { rawValue }
    var label: String {
        switch self {
        case .oilBalance: return "Oil balance"
        case .hydration: return "Hydration"
        case .clarity: return "Clarity"
        case .evenTone: return "Even tone"
        case .smoothness: return "Smoothness"
        }
    }
    var sourceSigns: [SkinSign] {
        switch self {
        case .oilBalance: return [.oiliness, .dryness]
        case .hydration: return [.dehydration]
        case .clarity: return [.breakouts]
        case .evenTone: return [.redness, .unevenTone]
        case .smoothness: return [.dryness, .dehydration]
        }
    }
    var explanation: String {
        switch self {
        case .oilBalance:
            return "100 minus the higher of oiliness and dryness. Either excessive shine or visible dryness reduces this score; less oil alone does not earn a high balance score."
        case .hydration:
            return "100 minus the dehydration reading. This reflects visible fine-texture cues, not a direct measurement of water in your skin."
        case .clarity:
            return "100 minus the breakouts reading. This reflects visible breakout-like spots, not a diagnosis, a blemish count, or a percentage clear."
        case .evenTone:
            return "100 minus the higher of redness and uneven tone. It follows visible colour variation, not skin colour or lightness."
        case .smoothness:
            return "100 minus the saved surface-roughness feature, scaled to 0–100. This is a photo-texture proxy, not a measurement of how skin feels."
        }
    }

    /// Use saved values for both latest and history. Rebuilding an old scan
    /// with today's model must not move its points or its baseline outline.
    func value(in profile: SkinProfile) -> Int? {
        guard sourceSigns.allSatisfy({ profile.wasReportable($0) && profile.severities[$0.rawValue] != nil }) else {
            return nil
        }
        if self == .smoothness {
            guard profile.features.indices.contains(SkinFeature.roughnessGlobal.offset) else { return nil }
            let roughness = profile.features[SkinFeature.roughnessGlobal.offset]
            guard roughness.isFinite, roughness >= 0 else { return nil }
            return 100 - Int((min(1, roughness) * 100).rounded())
        }
        let concern = sourceSigns.compactMap { profile.severities[$0.rawValue] }.max() ?? 0
        return 100 - max(0, min(100, concern))
    }

    func confidence(in scores: [SkinSignScore]) -> Double? {
        let values = sourceSigns.compactMap { sign in scores.first { $0.sign == sign }?.confidence }
        guard values.count == sourceSigns.count, values.allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
        return values.map { min(1, $0) }.min()
    }

    func points(in history: [SkinProfile], range: SkinTrendRange, now: Date = Date()) -> [SkinTrendPoint] {
        guard now.timeIntervalSinceReferenceDate.isFinite else { return [] }
        var occurrences: [Date: Int] = [:]
        return history.enumerated().sorted {
            $0.element.measuredAt == $1.element.measuredAt
                ? $0.offset < $1.offset : $0.element.measuredAt < $1.element.measuredAt
        }.compactMap { _, profile in
            guard profile.measuredAt >= now.addingTimeInterval(-range.interval),
                  profile.measuredAt <= now, let value = value(in: profile) else { return nil }
            let occurrence = occurrences[profile.measuredAt, default: 0]
            occurrences[profile.measuredAt] = occurrence + 1
            return SkinTrendPoint(date: profile.measuredAt, value: value, occurrence: occurrence)
        }
    }
}
