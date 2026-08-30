import Foundation

/// Asking the current instrument about a pair an older one already answered.
///
/// **The problem this solves is one the instrument split created.** Verdicts
/// are only comparable within one model at one prompt version
/// (`JudgeInstrument`), which is correct and has a cost: switch model after
/// twenty comparisons and you own two records of ten, neither of which clears
/// the floor for reporting a rate. The readings you gave are still perfectly
/// good — a person's answer about a pair of photographs does not expire when a
/// model does — but they are stranded against verdicts from an instrument you
/// no longer use.
///
/// Re-judging asks the current instrument about those same pairs. The readings
/// you already gave then pair with the new answers, and a record built over
/// months survives a model change instead of being reset by it.
///
/// **It never overwrites the original verdict.** What an older instrument said
/// about a pair is a fact about that instrument and stays on the check-in. A
/// re-judgement is an additional observation attributed to a different
/// instrument, held here rather than on the check-in record — which has room
/// for exactly one verdict and belongs to the Face module.
///
/// **It is never automatic.** Re-judging spends one provider call per pair,
/// and a feature that quietly re-ran forty comparisons because somebody tapped
/// a different model in a picker would be the arrives-as-a-bill failure the
/// budget ledger exists to prevent. Every run is asked for explicitly, with the
/// count and the cost stated first.
struct Rejudgement: Codable, Equatable, Identifiable {
    let checkInID: String
    let judgeId: String
    let promptVersion: Int
    let verdict: Verdict
    let at: Date

    var id: String { "\(checkInID)@\(judgeId)@v\(promptVersion)" }

    var instrument: JudgeInstrument {
        JudgeInstrument(judgeId: judgeId, promptVersion: promptVersion)
    }
}

/// Re-judgements, per account.
///
/// Bounded like every other judge-side log, and for the same reason: this is
/// evidence about instruments, not a second copy of the person's history.
actor JudgeRejudgeStore {
    static let capacity = 400

    private let accountID: String
    private let defaults: UserDefaults
    private var records: [String: Rejudgement]

    init(accountID: String, defaults: UserDefaults = .standard) {
        self.accountID = accountID
        self.defaults = defaults
        if
            let data = defaults.data(forKey: Self.key(accountID)),
            let decoded = try? JSONDecoder().decode([String: Rejudgement].self, from: data)
        {
            records = decoded
        } else {
            records = [:]
        }
    }

    /// Re-running the same pair on the same instrument replaces rather than
    /// appends. It is the same question asked twice at temperature 0, not two
    /// observations — counting it twice would weight that pair double in every
    /// rate downstream.
    func record(_ rejudgement: Rejudgement) {
        records[rejudgement.id] = rejudgement
        if records.count > Self.capacity {
            // Oldest first, so a long-running record loses its least
            // interesting entries rather than its newest.
            let excess = records.count - Self.capacity
            for key in records.values.sorted(by: { $0.at < $1.at }).prefix(excess).map(\.id) {
                records.removeValue(forKey: key)
            }
        }
        persist()
    }

    func all() -> [Rejudgement] {
        records.values.sorted { $0.at > $1.at }
    }

    func rejudgement(checkInID: String, instrument: JudgeInstrument) -> Rejudgement? {
        records["\(checkInID)@\(instrument.judgeId)@v\(instrument.promptVersion)"]
    }

    /// Which check-ins this instrument has already answered, so a re-run does
    /// not spend a call on a pair it has already paid for.
    func answered(by instrument: JudgeInstrument) -> Set<String> {
        Set(
            records.values
                .filter { $0.instrument == instrument }
                .map(\.checkInID)
        )
    }

    func clear() {
        records = [:]
        defaults.removeObject(forKey: Self.key(accountID))
    }

    static func key(_ accountID: String) -> String {
        "axis.judge.rejudgements.\(accountID)"
    }

    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(accountID))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: Self.key(accountID))
    }
}

/// One store per account, mirroring the other registries here.
actor JudgeRejudgeStores {
    static let shared = JudgeRejudgeStores()
    private var stores: [String: JudgeRejudgeStore] = [:]

    func store(for accountID: String) -> JudgeRejudgeStore {
        if let existing = stores[accountID] { return existing }
        let created = JudgeRejudgeStore(accountID: accountID)
        stores[accountID] = created
        return created
    }

    /// Drops the cached actor for an account.
    ///
    /// Clearing the defaults is not enough on its own: a live actor holds its
    /// records in memory and would keep serving them — and persist them back —
    /// after the deletion the person asked for.
    func forget(_ accountID: String) {
        stores.removeValue(forKey: accountID)
    }
}

extension JudgeRejudgeStore {
    static func forget(_ accountID: String) async {
        await JudgeRejudgeStores.shared.forget(accountID)
    }
}

extension JudgeRejudgeStore {
    static func shared(for accountID: String) async -> JudgeRejudgeStore {
        await JudgeRejudgeStores.shared.store(for: accountID)
    }
}

// MARK: - What is worth re-judging

enum JudgeRejudge {

    /// A pair worth asking again about, and why.
    struct Candidate: Equatable, Identifiable {
        let item: JudgeReviewItem
        /// The person's reading, when they gave one.
        let reading: Direction?

        var id: String { item.checkInID }

        /// A pair with a reading is worth far more than one without: re-judging
        /// it produces a *paired* observation, which is what the agreement and
        /// calibration records are made of. One without a reading only adds a
        /// verdict nobody has read.
        var isPaired: Bool { reading != nil }
    }

    struct Plan: Equatable {
        let target: JudgeInstrument
        let candidates: [Candidate]
        /// Pairs the target instrument has already answered — either because it
        /// produced the original verdict, or because it has been asked since.
        /// Either way, asking again would pay for an answer already held.
        let alreadyAnswered: Int

        var pairedCount: Int { candidates.filter(\.isPaired).count }
        var callCount: Int { candidates.count }
        var isEmpty: Bool { candidates.isEmpty }

        /// States the cost and the benefit in the same breath, in calls rather
        /// than adjectives.
        var summary: String {
            guard !candidates.isEmpty else {
                return alreadyAnswered > 0
                    ? "\(target.label()) has already answered every pair on record."
                    : "Nothing to re-judge — no verdicts from another instrument."
            }
            let paired =
                pairedCount > 0
                ? " \(pairedCount) of them already have your reading, so re-judging turns them into comparisons you can use straight away."
                : " None of them has your reading yet, so re-judging adds verdicts but not comparisons."
            return """
                \(callCount) pair\(callCount == 1 ? "" : "s") to ask \(target.label()) \
                about — \(callCount) request\(callCount == 1 ? "" : "s").\(paired)
                """
        }
    }

    /// What re-judging under `target` would involve.
    ///
    /// Excludes pairs the target has already answered, and pairs it produced in
    /// the first place. Both would be paying for an answer already held.
    static func plan(
        target: JudgeInstrument,
        items: [JudgeReviewItem],
        labels: [JudgeLabel],
        alreadyAnswered: Set<String>
    ) -> Plan {
        let readings = Dictionary(
            labels.map { ($0.checkInID, $0.direction) }, uniquingKeysWith: { first, _ in first })

        var candidates: [Candidate] = []
        var skipped = 0

        for item in items {
            if item.instrument == target || alreadyAnswered.contains(item.checkInID) {
                skipped += 1
                continue
            }
            candidates.append(Candidate(item: item, reading: readings[item.checkInID]))
        }

        // Pairs with a reading first: if a run is cancelled or hits the budget
        // half way, the calls already spent should be the ones that produced
        // usable comparisons.
        candidates.sort { left, right in
            if left.isPaired != right.isPaired { return left.isPaired }
            return left.item.currentAt > right.item.currentAt
        }

        return Plan(target: target, candidates: candidates, alreadyAnswered: skipped)
    }

    static func plan(
        target: JudgeInstrument,
        accountID: String,
        in vault: AccountStore
    ) async -> Plan {
        let items = await JudgeReviewQueue.all(in: vault)
        let labels = await JudgeLabelStore.shared(for: accountID).all()
        let store = await JudgeRejudgeStore.shared(for: accountID)
        return plan(
            target: target,
            items: items,
            labels: labels,
            alreadyAnswered: await store.answered(by: target)
        )
    }
}

// MARK: - Running a plan

/// Executes a re-judge plan, one pair at a time.
///
/// **Sequential rather than concurrent, deliberately.** The panel runs its
/// members in parallel because they are one comparison and the person is
/// waiting; this is forty comparisons nobody is waiting for, and firing them at
/// once is the fastest way to be rate-limited into a partial run. One at a
/// time also means a cancellation stops cleanly on a pair boundary, and the
/// budget is re-checked before every call rather than once at the start.
@MainActor
final class JudgeRejudgeRunner: ObservableObject {

    enum State: Equatable {
        case idle
        case running(done: Int, total: Int)
        case finished(Summary)
        case failed(String)
    }

    struct Summary: Equatable {
        let asked: Int
        let answered: Int
        let failed: Int
        /// Stopped early because the daily ceiling was reached, or because the
        /// person cancelled.
        let stoppedEarly: Bool

        var text: String {
            guard asked > 0 else { return "Nothing was asked." }
            var parts = ["\(answered) of \(asked) answered"]
            if failed > 0 { parts.append("\(failed) failed") }
            if stoppedEarly { parts.append("stopped before the end") }
            return parts.joined(separator: ", ") + "."
        }
    }

    @Published private(set) var state: State = .idle

    private var task: Task<Void, Never>?

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    /// Runs the plan against `judge`, storing each answer.
    ///
    /// Takes the judge rather than building one, so a caller can hand it the
    /// scripted judge in a debug build and so this never has to reach for a
    /// credential itself.
    func run(
        _ plan: JudgeRejudge.Plan,
        judge: VisualJudge,
        accountID: String,
        in vault: AccountStore,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        guard !plan.isEmpty, !isRunning else { return }

        state = .running(done: 0, total: plan.callCount)
        task = Task { [weak self] in
            let store = await JudgeRejudgeStore.shared(for: accountID)
            let ledger = await JudgeLedgers.shared(for: accountID)
            let log = await JudgeDiagnostics.shared(for: accountID)

            var answered = 0
            var failed = 0
            var asked = 0
            var stoppedEarly = false

            for candidate in plan.candidates {
                if Task.isCancelled {
                    stoppedEarly = true
                    break
                }

                // Re-checked per call, not once up front. A long run can cross
                // the ceiling part way through, and the honest thing is to stop
                // there rather than to have refused to start.
                let decision = await ledger.check(calls: 1)
                guard decision.isAllowed else {
                    stoppedEarly = true
                    break
                }

                guard
                    let images = await JudgeReviewQueue.images(
                        for: candidate.item, in: vault),
                    let reference = images.reference
                else {
                    // The reference photograph is gone, so there is no pair to
                    // ask about. Not a failure of the judge and not counted as
                    // one.
                    continue
                }

                let prepared = JudgeImagePipeline.prepare(
                    CompareRequest(
                        baselineJPEG: reference,
                        currentJPEG: images.current,
                        target: candidate.item.targetLabel,
                        goal: candidate.item.goal,
                        daysApart: candidate.item.daysApart
                    ),
                    for: JudgeSettings.providersInUse
                ).request

                asked += 1
                await ledger.recordCall()

                do {
                    let verdict = try await judge.compare(prepared)
                    await store.record(
                        Rejudgement(
                            checkInID: candidate.item.checkInID,
                            judgeId: judge.id,
                            promptVersion: JudgePrompt.version,
                            verdict: verdict,
                            at: now()
                        )
                    )
                    answered += 1
                    await log.record(.init(judgeId: judge.id, outcome: .answered))
                } catch is CancellationError {
                    stoppedEarly = true
                    break
                } catch let error as JudgeError {
                    failed += 1
                    // A rate limit part way through a long run means the rest
                    // of the run will be rate limited too. Back off and stop
                    // rather than burning the remaining budget on refusals.
                    if case .busy = error {
                        await ledger.recordBusy()
                        stoppedEarly = true
                        await log.record(
                            .init(judgeId: judge.id, outcome: .busy,
                                detail: error.localizedDescription))
                        break
                    }
                    await log.record(
                        .init(
                            judgeId: judge.id,
                            outcome: JudgeDiagnosticEntry.outcome(for: error),
                            detail: error.localizedDescription))
                } catch {
                    failed += 1
                }

                await self?.publish(.running(done: asked, total: plan.callCount))
            }

            await self?.publish(
                .finished(
                    Summary(
                        asked: asked, answered: answered, failed: failed,
                        stoppedEarly: stoppedEarly))
            )
        }
    }

    private func publish(_ next: State) {
        state = next
        if case .finished = next { task = nil }
    }
}
