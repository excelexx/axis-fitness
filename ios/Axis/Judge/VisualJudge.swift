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

    /// The request `compare` would issue, without issuing it.
    ///
    /// Exists so the app can show a person exactly what leaves the device,
    /// derived from the code that actually sends it rather than from a
    /// description maintained alongside it. A description maintained alongside
    /// the thing it describes is a description that eventually lies.
    ///
    /// Judges with no network — the debug scripted one — return nil.
    ///
    /// Named differently from the adapters' own non-optional `makeURLRequest`
    /// on purpose. If this requirement were spelled the same way, an adapter
    /// returning a non-optional `URLRequest` would fail to witness it, the
    /// default below would silently win, and the transparency screen would
    /// report that nothing is sent. Each adapter bridges explicitly instead.
    func outboundRequest(for request: CompareRequest) throws -> URLRequest?
}

extension VisualJudge {
    func outboundRequest(for request: CompareRequest) throws -> URLRequest? { nil }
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
