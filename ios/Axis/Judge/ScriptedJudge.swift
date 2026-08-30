#if AXIS_MOCK_AUTH

import CryptoKit
import Foundation

/// A judge that answers without a network or a key.
///
/// Every path after a capture — the verdict card, the trend, the epoch notice,
/// the error states — was only reachable by holding a paid API key and taking
/// two real photographs. That made the most interesting part of the app the
/// hardest part to look at, and it made the failure branches effectively
/// untestable by hand.
///
/// The answer is derived from a digest of the two images, so it is stable: the
/// same pair always produces the same verdict, which is what the real judge
/// does at `temperature: 0` and what the cache assumes. It is not random, and
/// it is not a fixed reply — a fixed reply would never show you the "worse" or
/// "unclear" rendering.
///
/// Debug builds only.
struct ScriptedJudge: VisualJudge {
    let id = "scripted:v1"

    /// Forced outcomes, for exercising a branch on demand rather than hunting
    /// for a pair of images that happens to hash into it.
    enum Behaviour: String, CaseIterable, Identifiable {
        case derived
        case refused
        case busy
        case malformed
        case offline

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .derived: "Derived from the photos"
            case .refused: "Always refuses"
            case .busy: "Always busy"
            case .malformed: "Always malformed"
            case .offline: "Always offline"
            }
        }
    }

    var behaviour: Behaviour = .derived
    /// Simulated round trip, so the pending state is visible rather than
    /// flashing past.
    var latency: Duration = .milliseconds(700)

    func compare(_ request: CompareRequest) async throws -> Verdict {
        try await Task.sleep(for: latency)

        switch behaviour {
        case .refused:
            throw JudgeError.refused("The provider declined to analyse this photo.")
        case .busy:
            throw JudgeError.busy("The judge is busy right now. Your photo was saved — try again.")
        case .malformed:
            throw JudgeError.malformed("Judge returned malformed JSON.")
        case .offline:
            throw JudgeError.network(.init(message: "The network appears to be offline."))
        case .derived:
            return Self.verdict(for: request)
        }
    }

    /// Deterministic in the pair of images and the target, and weighted the way
    /// the real thing is: most short intervals genuinely show nothing, and the
    /// prompt tells the model to prefer "unchanged" over inventing a change.
    static func verdict(for request: CompareRequest) -> Verdict {
        var hasher = SHA256()
        hasher.update(data: request.baselineJPEG)
        hasher.update(data: request.currentJPEG)
        hasher.update(data: Data(request.target.utf8))
        let digest = Array(hasher.finalize())

        let roll = Int(digest[0]) % 100
        let direction: Direction
        switch roll {
        case ..<45: direction = .unchanged
        case ..<70: direction = .improved
        case ..<85: direction = .worse
        default: direction = .unclear
        }

        let magnitude: Magnitude? = {
            guard direction == .improved || direction == .worse else { return nil }
            switch Int(digest[1]) % 3 {
            case 0: return .slight
            case 1: return .noticeable
            default: return .major
            }
        }()

        // Never a confident 0.9 on an "unclear": the confidence has to track
        // the direction or the UI reads as more certain than the answer is.
        let confidence: Double = {
            let base = Double(digest[2]) / 255
            switch direction {
            case .unclear: return 0.2 + base * 0.25
            case .unchanged: return 0.55 + base * 0.35
            case .improved, .worse: return 0.45 + base * 0.45
            }
        }()

        let evidencePool = [
            "Redness reduced along the jawline",
            "Fewer raised spots on the cheek",
            "Texture looks smoother near the chin",
            "Outline appears more defined",
            "Marks sit lower in contrast",
        ]
        let confoundPool = [
            "Lighting is warmer in the newer photo",
            "Head is turned slightly further right",
            "Camera is closer in the second image",
            "Skin looks damp in one photo",
        ]

        func pick(_ pool: [String], seed: UInt8, count: Int) -> [String] {
            guard count > 0 else { return [] }
            let start = Int(seed) % pool.count
            return (0..<min(count, pool.count)).map { pool[(start + $0) % pool.count] }
        }

        return Verdict(
            direction: direction,
            magnitude: magnitude,
            confidence: min(1, max(0, confidence)),
            evidence: direction == .unclear ? [] : pick(evidencePool, seed: digest[3], count: 1 + Int(digest[4]) % 2),
            confounds: pick(confoundPool, seed: digest[5], count: Int(digest[6]) % 3)
        )
    }
}

#endif
