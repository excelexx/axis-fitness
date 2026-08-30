import Foundation

/// Running the same pair of photographs past several judges and reporting where
/// they disagree.
///
/// `GeminiJudge`'s doc comment says the default model was chosen after a small
/// bake-off, and points at `brownfield/` for the numbers. That measurement was
/// made by hand, once, and nothing in the app can reproduce it — so the claim
/// ages without anyone noticing. This is the harness that makes it repeatable.
///
/// It is also the honest way to answer "which model should I use", which is a
/// real question now that there are three. The answer is not a benchmark score;
/// it is whether they agree with each other on your photographs, and how
/// confident each one is when they do not.
enum JudgeEvaluation {

    /// One judge's answer to one pair.
    struct Attempt: Identifiable, Equatable {
        let judgeId: String
        let verdict: Verdict?
        /// Present when the judge failed rather than answered.
        let failure: String?
        let duration: TimeInterval

        var id: String { judgeId }
        var answered: Bool { verdict != nil }
    }

    /// What several judges said about one pair.
    struct Comparison: Equatable {
        let attempts: [Attempt]

        var answered: [Attempt] { attempts.filter(\.answered) }

        /// The directions that were actually returned, deduplicated.
        var directions: Set<Direction> {
            Set(answered.compactMap { $0.verdict?.direction })
        }

        /// True when every judge that answered returned the same direction.
        ///
        /// Judges that failed are excluded rather than counted as disagreement:
        /// a rate limit is not an opinion.
        var unanimous: Bool {
            guard answered.count > 1 else { return false }
            return directions.count == 1
        }

        var disagreed: Bool {
            answered.count > 1 && directions.count > 1
        }

        /// The direction most judges returned, and how many. Nil when there is
        /// a tie — a tie is a real result and rounding it to a winner would be
        /// the same overclaiming this app avoids everywhere else.
        var majority: (direction: Direction, count: Int)? {
            let counts = Dictionary(
                grouping: answered.compactMap { $0.verdict?.direction },
                by: { $0 }
            ).mapValues(\.count)

            guard let best = counts.max(by: { $0.value < $1.value }) else { return nil }
            let tied = counts.filter { $0.value == best.value }
            guard tied.count == 1 else { return nil }
            return (best.key, best.value)
        }

        /// How far apart the confidences were. A wide spread on an agreed
        /// direction is still a reason to trust the answer less.
        var confidenceSpread: Double? {
            let values = answered.compactMap { $0.verdict?.confidence }
            guard values.count > 1, let low = values.min(), let high = values.max() else {
                return nil
            }
            return high - low
        }

        var fastest: Attempt? {
            answered.min { $0.duration < $1.duration }
        }

        /// One line for someone who is not going to read the table.
        var headline: String {
            guard answered.count > 1 else {
                return answered.isEmpty
                    ? "No judge answered."
                    : "Only one judge answered, so there is nothing to compare."
            }
            if unanimous {
                let direction = directions.first.map(String.init(describing:)) ?? "the same thing"
                return "All \(answered.count) agreed: \(direction)."
            }
            if let majority {
                return "\(majority.count) of \(answered.count) said \(majority.direction). The rest disagreed."
            }
            return "The judges disagreed, with no majority."
        }
    }

    /// Runs every judge against the same request, concurrently.
    ///
    /// Concurrent because these are independent network calls and running them
    /// in series would make a three-provider comparison take three round trips
    /// of wall time for no reason.
    ///
    /// Note this spends one call per judge. The caller is responsible for
    /// saying so before starting.
    static func compare(
        _ request: CompareRequest,
        judges: [VisualJudge],
        clock: @escaping @Sendable () -> Date = { Date() }
    ) async -> Comparison {
        var attempts: [Attempt] = []

        await withTaskGroup(of: Attempt.self) { group in
            for judge in judges {
                group.addTask {
                    let started = clock()
                    do {
                        let verdict = try await judge.compare(request)
                        return Attempt(
                            judgeId: judge.id,
                            verdict: verdict,
                            failure: nil,
                            duration: clock().timeIntervalSince(started)
                        )
                    } catch {
                        return Attempt(
                            judgeId: judge.id,
                            verdict: nil,
                            failure: error.localizedDescription,
                            duration: clock().timeIntervalSince(started)
                        )
                    }
                }
            }
            for await attempt in group {
                attempts.append(attempt)
            }
        }

        // Task groups complete in whatever order they finish, which would make
        // the table reorder itself between runs.
        return Comparison(attempts: attempts.sorted { $0.judgeId < $1.judgeId })
    }

    /// Every provider that has a key stored, ready to be compared.
    ///
    /// Returns the configured ones rather than all of them: a row that always
    /// says "no key" is noise, and asking someone to add three keys before they
    /// can compare two is a worse experience than comparing the two they have.
    @MainActor
    static func availableJudges(accountID: String) -> [VisualJudge] {
        JudgeProvider.allCases.compactMap { provider -> VisualJudge? in
            guard let key = JudgeCredentials.key(for: provider, accountID: accountID) else {
                return nil
            }
            let model = provider.defaultModel.identifier
            switch provider {
            case .gemini: return GeminiJudge(apiKey: key, model: model)
            case .openAI: return OpenAIJudge(apiKey: key, model: model)
            case .anthropic: return ClaudeJudge(apiKey: key, model: model)
            }
        }
    }
}
