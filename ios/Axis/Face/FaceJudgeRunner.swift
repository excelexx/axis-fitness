import Foundation

/// What a comparison produced, in the shape the check-in record needs.
///
/// A failure is a value here rather than a thrown error because a failed
/// comparison is not a failed check-in: the photo is still saved, and the
/// reason is stored alongside it. That was already the behaviour inline in
/// `FaceCheckView`; naming it keeps it from being lost.
struct FaceJudgeOutcome {
    var verdict: Verdict?
    var judgeId: String?
    var errorText: String?
    /// Set when the pair was comparable enough to judge but something about the
    /// acquisition should temper how the verdict is read. Nothing renders this
    /// yet; it is recorded so a surface can.
    var advisory: String?
    /// True when the answer came from the cache rather than the provider.
    /// Nothing renders this yet; it is what makes the settings screen able to
    /// say the cache is doing something.
    var servedFromCache = false

    static func failed(_ reason: String) -> FaceJudgeOutcome {
        FaceJudgeOutcome(verdict: nil, judgeId: nil, errorText: reason)
    }
}

/// The single place the app decides how a pair of photographs gets judged.
///
/// Before this existed, `GeminiJudge` was constructed inline in the middle of a
/// 624-line view, which meant provider selection, credential storage, caching
/// and budgeting all had to be changed inside a view file. Everything that has
/// since been added — three providers, a Keychain, a verdict cache, an offline
/// judge — landed here without that view changing again.
///
/// Deliberately non-throwing: mapping `JudgeError` to display text is a judge
/// concern, not a view concern, and returning it in the outcome means the call
/// site has no `catch` to keep in sync.
enum FaceJudgeRunner {
    static func run(
        baselineJPEG: Data,
        currentJPEG: Data,
        target: FaceTarget,
        daysApart: Int?,
        accountID: String,
        // Optional with a default so the existing call site is unaffected.
        // Provenance has been recorded on every check-in since it was added and
        // read by nothing; passing it here is the opt-in.
        referenceProvenance: CaptureProvenance? = nil,
        currentProvenance: CaptureProvenance? = nil
    ) async -> FaceJudgeOutcome {
        let log = await JudgeDiagnostics.shared(for: accountID)

        let judge: VisualJudge
        switch JudgeFactory.make(accountID: accountID) {
        case .success(let made):
            judge = made
        case .failure(let reason):
            await log.record(.init(judgeId: "none", outcome: .noKey))
            return .failed(reason.message)
        }

        // Resize before anything else looks at the pixels.
        //
        // Order matters here in a way that is not obvious. `JudgeExposureGuard`
        // documents itself as reading "the images actually about to be
        // transmitted, after any re-encoding" — so it has to run on the
        // prepared bytes, not the captured ones. Measuring the originals and
        // sending something else would make the gate an approximation of the
        // thing it is gating.
        //
        // It also makes the pair symmetric, which the exposure reading quietly
        // depends on: mean luma over a 16×16 grid is comparable between two
        // images of the same framing and less so between a portrait and a
        // landscape crop of the same face.
        let preparation = JudgeImagePipeline.prepare(
            CompareRequest(
                baselineJPEG: baselineJPEG,
                currentJPEG: currentJPEG,
                target: target.label,
                goal: target.goal,
                daysApart: daysApart
            ),
            for: JudgeSettings.selectedProvider
        )
        let request = preparation.request

        // Measured, not assumed: exposure was the only acquisition confound
        // that produced a false positive in
        // brownfield/benchmarks/results/2026-08-30-judge-trials.md, and the
        // model named the lighting difference every time while still
        // misattributing it once. Checked here, before a call is spent.
        var advisory: String?

        // A different phone is a different sensor and a different processing
        // stack, and it is invisible in the frame -- the model's own confound
        // list will never mention it. Provenance is the only signal that
        // carries it.
        let provenance = JudgeProvenanceGuard.assess(
            reference: referenceProvenance, current: currentProvenance
        )
        if let note = provenance.message {
            advisory = note
        }

        if let assessment = JudgeExposureGuard.assess(
            baseline: request.baselineJPEG, current: request.currentJPEG
        ) {
            guard assessment.shouldSend else {
                await log.record(.init(judgeId: judge.id, outcome: .notComparable))
                return .failed(assessment.message ?? "These photos are not comparable.")
            }
            // Both can apply. Exposure is the measured failure mode, so it
            // leads; the provenance note follows rather than being replaced.
            if let exposureNote = assessment.message {
                advisory = [advisory, exposureNote].compactMap { $0 }.joined(separator: " ")
            }
        }

        // Keyed on the images, the question and the prompt version, so a
        // changed prompt or a switched model misses rather than serving an
        // answer measured with a different instrument.
        let cache = await JudgeCache.shared(for: accountID)
        let cacheKey = JudgeCache.key(request: request, judgeId: judge.id)
        let ledger = await JudgeLedgers.shared(for: accountID)

        if let hit = await cache.verdict(for: cacheKey) {
            // A cached answer costs nothing, so it is recorded but never
            // charged against the daily ceiling.
            await ledger.recordCacheHit()
            await log.record(.init(judgeId: judge.id, outcome: .servedFromCache))
            return FaceJudgeOutcome(
                verdict: hit,
                judgeId: judge.id,
                errorText: nil,
                advisory: advisory,
                servedFromCache: true
            )
        }

        // Checked only on the paying path, and only after the cache misses.
        let decision = await ledger.check()
        if let blocked = decision.message {
            await log.record(.init(judgeId: judge.id, outcome: .blockedByBudget))
            return .failed(blocked)
        }

        let startedAt = Date()
        do {
            await ledger.recordCall()
            let verdict = try await judge.compare(request)
            await cache.store(verdict, judgeId: judge.id, for: cacheKey)
            await log.record(
                .init(
                    judgeId: judge.id,
                    outcome: .answered,
                    duration: Date().timeIntervalSince(startedAt)
                )
            )
            return FaceJudgeOutcome(
                verdict: verdict, judgeId: judge.id, errorText: nil, advisory: advisory
            )
        } catch is CancellationError {
            // The caller checks cancellation before saving, so an all-nil
            // outcome here never reaches a record.
            return FaceJudgeOutcome(verdict: nil, judgeId: nil, errorText: nil)
        } catch let error as JudgeError {
            // Back off rather than letting a rate limit become three more
            // rate-limited calls.
            if case .busy = error { await ledger.recordBusy() }
            await log.record(
                .init(
                    judgeId: judge.id,
                    outcome: JudgeDiagnosticEntry.outcome(for: error),
                    duration: Date().timeIntervalSince(startedAt),
                    detail: error.localizedDescription
                )
            )
            return .failed(error.localizedDescription)
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
