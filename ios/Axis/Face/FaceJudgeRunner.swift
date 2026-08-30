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

    static func failed(_ reason: String) -> FaceJudgeOutcome {
        FaceJudgeOutcome(verdict: nil, judgeId: nil, errorText: reason)
    }
}

/// The single place the app decides how a pair of photographs gets judged.
///
/// Before this existed, `GeminiJudge` was constructed inline in the middle of a
/// 624-line view, which meant every change to provider selection, credential
/// storage, caching or budgeting had to be made inside the view file. Moving it
/// behind one non-throwing call leaves the view with a four-line call site and
/// puts the entire model layer on the other side of a seam.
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
        in vault: AccountStore
    ) async -> FaceJudgeOutcome {
        let apiKey = (try? await FaceStore.apiKey(in: vault)) ?? ""
        guard !apiKey.isEmpty else {
            return .failed(
                "No model key set yet, so this photo was saved without a verdict. Add one under You."
            )
        }

        let judge = GeminiJudge(apiKey: apiKey)
        do {
            let verdict = try await judge.compare(
                CompareRequest(
                    baselineJPEG: baselineJPEG,
                    currentJPEG: currentJPEG,
                    target: target.label,
                    goal: target.goal,
                    daysApart: daysApart
                )
            )
            return FaceJudgeOutcome(verdict: verdict, judgeId: judge.id, errorText: nil)
        } catch is CancellationError {
            return FaceJudgeOutcome(verdict: nil, judgeId: nil, errorText: nil)
        } catch let error as JudgeError {
            return .failed(error.localizedDescription)
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
