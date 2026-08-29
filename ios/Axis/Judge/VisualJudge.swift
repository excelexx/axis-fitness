import Foundation

/// The visual judge: given two photographs of the same region taken at
/// different times, say which way it moved.
///
/// Deliberately the only interface the rest of the app knows about, matching
/// the web app's `src/judge/types.ts` exactly — swapping providers later
/// should mean writing one new type conforming to this protocol.
enum Direction: String, Codable {
    case improved, worse, unchanged, unclear
}

enum Magnitude: String, Codable {
    case slight, noticeable, major
}

struct Verdict: Codable, Equatable {
    var direction: Direction
    var magnitude: Magnitude?
    var confidence: Double
    var evidence: [String]
    var confounds: [String]
}

struct CompareRequest {
    var baselineJPEG: Data
    var currentJPEG: Data
    var target: String
    var goal: TargetGoal
    var daysApart: Int?
}

protocol VisualJudge {
    var id: String { get }
    func compare(_ request: CompareRequest) async throws -> Verdict
}

enum JudgeError: Error, LocalizedError {
    case network(Underlying)
    case refused(String)
    case malformed(String)
    case busy(String)

    struct Underlying: Error {
        let message: String
    }

    var errorDescription: String? {
        switch self {
        case .network: return "Could not reach the judge. Check your connection."
        case .refused(let message): return message
        case .malformed(let message): return message
        case .busy(let message): return message
        }
    }
}
