import Foundation

enum TargetGoal: String, Codable {
    case increase, decrease, unspecified
}

/// What comparability measured about a check-in's pair, kept for calibration.
/// See `Comparability.swift` for why these thresholds are loose on purpose.
struct CaptureMetrics: Codable, Equatable {
    var framingRatio: Double
    var brightnessDelta: Double
    var blocked: Bool
    var warned: Bool
}

struct FaceTarget: Codable, Identifiable, Equatable {
    var id: String
    var label: String
    var goal: TargetGoal
    var createdAt: Date
    var cadenceDays: Int?
}

struct FaceCheckIn: Codable, Identifiable, Equatable {
    var id: String
    var targetId: String
    var seq: Int
    var at: Date
    var blobId: String
    var metrics: CaptureMetrics?
    var verdict: Verdict?
    var judgeId: String?
    var error: String?
}

func newId(_ prefix: String) -> String {
    "\(prefix)_\(UUID().uuidString)"
}

func daysBetween(_ a: Date, _ b: Date) -> Int {
    max(0, Int((abs(b.timeIntervalSince(a)) / 86_400).rounded()))
}

/// Buckets and direction only, matching `face/store.ts` `describe()` — no
/// numbers, because a decimal here would imply a precision the judge has not
/// earned.
func describeVerdict(_ verdict: Verdict, label: String) -> String {
    let subject = label.trimmingCharacters(in: .whitespaces).isEmpty ? "This" : label
    switch verdict.direction {
    case .unclear: return "Not enough to go on for \(subject) yet."
    case .unchanged: return "No clear change in \(subject) yet."
    case .improved, .worse:
        let size: String
        switch verdict.magnitude {
        case .major: size = "clearly"
        case .noticeable: size = "noticeably"
        default: size = "slightly"
        }
        let word = verdict.direction == .improved ? "better" : "worse"
        return "\(subject) looks \(size) \(word) than your baseline."
    }
}
