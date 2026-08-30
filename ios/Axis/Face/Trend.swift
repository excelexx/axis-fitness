import Foundation

/// Turning a run of verdicts into something worth reading. Ported from
/// `face/trend.ts` — see that file for the reasoning behind every rule here;
/// none of it is arbitrary.
let trendWindow = 5

/// Positive means "moved the way the user wants". `unclear` is excluded
/// entirely rather than scored as zero — "we could not tell" is not the same
/// as "nothing changed", and averaging them together would dilute real signal.
func score(_ verdict: Verdict) -> Double? {
    switch verdict.direction {
    case .unclear: return nil
    case .unchanged: return 0
    case .improved, .worse:
        let size: Double
        switch verdict.magnitude {
        case .major: size = 3
        case .noticeable: size = 2
        default: size = 1
        }
        return verdict.direction == .improved ? size : -size
    }
}

/// Scores for the current reference era only.
///
/// A verdict says how far the photograph sits from whatever it was compared
/// against. Two verdicts measured against different references are distances
/// from different origins, so averaging them into one trend compares things
/// that were never on the same scale. `Template` changes the reference rarely
/// and with hysteresis for exactly this reason; when it does, the trend starts
/// again rather than reporting through the discontinuity.
///
/// Records written before epochs existed have no `referenceEpoch` and are all
/// treated as one implicit era, so existing histories behave exactly as before.
private func scored(_ checkIns: [FaceCheckIn]) -> [Double] {
    let era = Template.currentEpoch(in: checkIns)
    return checkIns
        .filter { ($0.referenceEpoch ?? 0) == era }
        .compactMap { $0.verdict.flatMap(score) }
}

enum TrendDirection { case better, worse, flat, unknown }

struct Trend {
    var direction: TrendDirection
    var n: Int
    var percentile: Double?
}

func summarise(_ checkIns: [FaceCheckIn]) -> Trend {
    let scores = scored(checkIns)
    guard !scores.isEmpty else { return Trend(direction: .unknown, n: 0, percentile: nil) }

    let window = Array(scores.suffix(trendWindow))
    let mean = window.reduce(0, +) / Double(window.count)

    // Two rules keep one flattering photo from reading as progress: a single
    // comparison is never a trend however strong it looks, and the window has
    // to average past half a step before it earns a direction.
    let direction: TrendDirection
    if window.count < 2 { direction = .flat }
    else if mean > 0.5 { direction = .better }
    else if mean < -0.5 { direction = .worse }
    else { direction = .flat }

    let today = scores.last!
    let earlier = scores.dropLast()
    let percentile: Double? = earlier.count >= 2
        ? Double(earlier.filter { $0 <= today }.count) / Double(earlier.count)
        : nil

    return Trend(direction: direction, n: scores.count, percentile: percentile)
}

func describeTrend(_ trend: Trend) -> String? {
    guard trend.direction != .unknown, trend.n >= 2 else { return nil }
    if trend.direction == .flat { return "No clear direction across your last \(trend.n)." }
    let word = trend.direction == .better ? "better" : "worse"
    return "Trending \(word) across your last \(min(trend.n, trendWindow)) check-ins."
}

func describeStanding(_ trend: Trend) -> String? {
    guard let percentile = trend.percentile else { return nil }
    if percentile >= 0.8 { return "One of your best check-ins so far." }
    if percentile <= 0.2 { return "One of your tougher check-ins so far." }
    return "About average for you."
}

enum ReadingWeight { case none, single, run }

func weight(of checkIns: [FaceCheckIn]) -> ReadingWeight {
    let judged = scored(checkIns).count
    if judged == 0 { return .none }
    return judged == 1 ? .single : .run
}

let singleReadingCaveat = "That is one comparison, not a trend — check in again to see if it holds."

/// The one line to show for a target on a list screen. Prefers the trend over
/// any single verdict, and hedges a lone reading so it does not read as fact.
func headline(for checkIns: [FaceCheckIn], label: String) -> String {
    if let fromTrend = describeTrend(summarise(checkIns)) { return fromTrend }

    if checkIns.count > 1, let verdict = checkIns.last?.verdict {
        let said = describeVerdict(verdict, label: label)
        if weight(of: checkIns) == .single {
            let lowered = said.prefix(1).lowercased() + said.dropFirst()
            return "First read: \(lowered)"
        }
        return said
    }

    // Order matters: a check-in that failed to get a verdict still happened,
    // and reporting it as "no photos yet" would contradict the timestamp
    // shown right beside it.
    if checkIns.isEmpty { return "No photos yet" }
    if checkIns.count == 1 { return "Baseline set — check in again to compare" }
    return "Saved, but not judged yet"
}
