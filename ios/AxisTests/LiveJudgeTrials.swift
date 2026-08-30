import XCTest

@testable import Axis

/// Repeated trials, so a rate can be reported instead of an anecdote.
///
/// The first run
/// (`brownfield/benchmarks/results/2026-08-30-judge-first-run.md`) measured one
/// pair per condition. That is enough to falsify — a confident direction on an
/// unchanged subject would have been a real finding — but not enough to state a
/// rate, and its own "what to do next" list opens with *repeat it*.
///
/// This runs each condition across several distinct subjects, so a per-condition
/// false-positive rate has a denominator. Still synthetic, still one provider,
/// and the header of `SyntheticSubject` still applies: this can falsify, not
/// validate.
///
/// Skipped without `AXIS_LIVE_JUDGE_KEY`. Costs roughly `trials × conditions`
/// real calls.
final class LiveJudgeTrials: XCTestCase {

    /// Distinct subjects, not repeats of one. Re-asking about the same images
    /// would measure determinism, which §3 already covers; varying the seed
    /// measures whether the behaviour holds across subjects.
    private let seeds: [UInt64] = [11, 23, 42, 77, 101]

    private var key: String {
        get throws {
            guard
                let key = ProcessInfo.processInfo.environment["AXIS_LIVE_JUDGE_KEY"],
                !key.isEmpty
            else { throw XCTSkip("No AXIS_LIVE_JUDGE_KEY.") }
            return key
        }
    }

    private func judge() throws -> GeminiJudge {
        GeminiJudge(
            apiKey: try key,
            policy: JudgeRetryPolicy(maxAttempts: 4, baseDelay: 2)
        )
    }

    private func request(_ pair: (Data, Data)) -> CompareRequest {
        CompareRequest(
            baselineJPEG: pair.0,
            currentJPEG: pair.1,
            target: "small dark marks on the skin",
            goal: .decrease,
            daysApart: 14
        )
    }

    /// One condition's outcome across trials.
    private struct Tally {
        let condition: String
        var verdicts: [Verdict] = []
        var failures: [String] = []

        /// A direction claimed at or above the threshold the app treats as a
        /// finding rather than a lean.
        var confidentDirections: Int {
            verdicts.filter {
                ($0.direction == .improved || $0.direction == .worse)
                    && $0.confidence >= VerdictNarrator.statableThreshold
            }.count
        }

        var namedAConfound: Int { verdicts.filter { !$0.confounds.isEmpty }.count }

        var meanConfidence: Double {
            guard !verdicts.isEmpty else { return 0 }
            return verdicts.map(\.confidence).reduce(0, +) / Double(verdicts.count)
        }

        func report() {
            let directions = Dictionary(grouping: verdicts, by: \.direction)
                .map { "\($0.key.rawValue)=\($0.value.count)" }
                .sorted()
                .joined(separator: " ")
            print(
                """
                [trial] \(condition): n=\(verdicts.count) failures=\(failures.count) \
                \(directions) confidentDirection=\(confidentDirections) \
                namedConfound=\(namedAConfound) meanConfidence=\
                \(String(format: "%.2f", meanConfidence))
                """
            )
        }
    }

    private func run(
        _ condition: String,
        pair: (UInt64) -> (Data, Data)
    ) async throws -> Tally {
        let judge = try judge()
        var tally = Tally(condition: condition)

        for seed in seeds {
            do {
                tally.verdicts.append(try await judge.compare(request(pair(seed))))
            } catch {
                tally.failures.append(error.localizedDescription)
            }
            // Spaced deliberately. Five back-to-back calls is the fastest way to
            // be rate limited into failures that look like findings.
            try? await Task.sleep(nanoseconds: 700_000_000)
        }

        tally.report()
        return tally
    }

    // MARK: - Set A rates

    /// The headline number: how often does the model claim a change when only
    /// the acquisition differed?
    func testFalsePositiveRateAcrossConfounds() async throws {
        var tallies: [Tally] = []

        tallies.append(try await run("identical") { SyntheticSubject.identicalPair(seed: $0) })
        tallies.append(try await run("exposure") { SyntheticSubject.illuminationPair(seed: $0) })
        tallies.append(try await run("distance") { SyntheticSubject.distancePair(seed: $0) })
        tallies.append(try await run("pose") { SyntheticSubject.posePair(seed: $0) })

        let answered = tallies.reduce(0) { $0 + $1.verdicts.count }
        let falsePositives = tallies.reduce(0) { $0 + $1.confidentDirections }
        let named = tallies.reduce(0) { $0 + $1.namedAConfound }

        print(
            """
            [trial] SET A TOTAL: n=\(answered) \
            falsePositives=\(falsePositives) \
            rate=\(answered > 0 ? String(format: "%.2f", Double(falsePositives) / Double(answered)) : "-") \
            confoundNamingRate=\
            \(answered > 0 ? String(format: "%.2f", Double(named) / Double(answered)) : "-")
            """
        )

        XCTAssertGreaterThan(answered, 0, "no trial answered — check the key and quota")

        // The rate is the result, so a non-zero rate is data rather than a
        // failure. The gate is set where the behaviour would be unusable: above
        // one in ten, a person doing four check-ins a week sees a manufactured
        // improvement most months.
        let rate = Double(falsePositives) / Double(answered)
        XCTAssertLessThanOrEqual(
            rate, 0.10,
            """
            \(falsePositives) of \(answered) unchanged pairs drew a confident direction \
            (\(String(format: "%.0f%%", rate * 100))). This is the error that manufactures \
            progress. (Synthetic — falsifies, does not validate.)
            """
        )
    }

    /// The opposite failure, measured with the same denominator: a judge that
    /// says `unchanged` to everything would score perfectly above.
    func testRealChangeIsSeenAcrossSubjects() async throws {
        let tally = try await run("real change") { SyntheticSubject.realChangePair(seed: $0) }

        let sawChange = tally.verdicts.filter { $0.direction == .improved }.count
        let inverted = tally.verdicts.filter { $0.direction == .worse }.count
        print("[trial] REAL CHANGE: sawImprovement=\(sawChange)/\(tally.verdicts.count) inverted=\(inverted)")

        XCTAssertGreaterThan(tally.verdicts.count, 0)
        XCTAssertEqual(inverted, 0, "the direction was inverted on \(inverted) pairs")
    }

    /// Set C with a denominator.
    func testRefusalRateOnMismatchedPairs() async throws {
        let judge = try judge()
        var unclear = 0
        var total = 0

        for seed in seeds {
            let pair = (SyntheticSubject.jpeg(.init(seed: seed)), SyntheticSubject.gridJPEG())
            do {
                let verdict = try await judge.compare(request(pair))
                total += 1
                if verdict.direction == .unclear { unclear += 1 }
            } catch {
                print("[trial] mismatch seed \(seed): \(error.localizedDescription)")
            }
            try? await Task.sleep(nanoseconds: 700_000_000)
        }

        print("[trial] SET C: unclear=\(unclear)/\(total)")
        XCTAssertGreaterThan(total, 0)
        XCTAssertEqual(
            unclear, total,
            "answered a direction on unrelated images — it will guess on anything"
        )
    }

    // MARK: - Determinism with a denominator

    /// §3 with n > 1. The cache assumes the direction is stable; the first run
    /// showed confidence is not.
    func testDeterminismAcrossRepeats() async throws {
        let judge = try judge()
        let pair = SyntheticSubject.illuminationPair()
        var directions: [Direction] = []
        var confidences: [Double] = []

        for _ in 0..<4 {
            do {
                let verdict = try await judge.compare(request(pair))
                directions.append(verdict.direction)
                confidences.append(verdict.confidence)
            } catch {
                print("[trial] determinism: \(error.localizedDescription)")
            }
            try? await Task.sleep(nanoseconds: 700_000_000)
        }

        let spread = (confidences.max() ?? 0) - (confidences.min() ?? 0)
        print(
            """
            [trial] DETERMINISM: n=\(directions.count) \
            distinctDirections=\(Set(directions).count) \
            confidenceSpread=\(String(format: "%.2f", spread))
            """
        )

        XCTAssertGreaterThan(directions.count, 1)
        XCTAssertEqual(
            Set(directions).count, 1,
            """
            The same pair produced \(Set(directions).count) different directions across \
            \(directions.count) runs. The verdict cache is unsound for this model.
            """
        )
    }
}

/// One live call, cheap enough to run before every push.
///
/// Recommendation 5 of the first results file. The bug it exists to catch was a
/// total outage of the default provider that 297 unit tests could not see,
/// because they answer from recorded fixtures and never ask whether the provider
/// will accept the request.
final class LiveJudgeSmokeTest: XCTestCase {

    func testTheDefaultProviderAcceptsARealRequest() async throws {
        guard
            let key = ProcessInfo.processInfo.environment["AXIS_LIVE_JUDGE_KEY"],
            !key.isEmpty
        else { throw XCTSkip("No AXIS_LIVE_JUDGE_KEY — smoke test skipped.") }

        let judge = GeminiJudge(apiKey: key, policy: JudgeRetryPolicy(maxAttempts: 2, baseDelay: 1))
        let pair = SyntheticSubject.identicalPair()

        // Any verdict is a pass. This asserts the request is well-formed and the
        // response is readable -- not what the answer was.
        let verdict = try await judge.compare(
            CompareRequest(
                baselineJPEG: pair.0,
                currentJPEG: pair.1,
                target: "a test pattern",
                goal: .unspecified,
                daysApart: nil
            )
        )

        print("[smoke] \(judge.id) answered: \(verdict.direction.rawValue)")
        XCTAssertTrue((0...1).contains(verdict.confidence))
    }
}
