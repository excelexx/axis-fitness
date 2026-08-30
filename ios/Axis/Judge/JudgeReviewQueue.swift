import Foundation

/// The verdicts a person has not yet given their own reading of.
///
/// `JudgeAgreementView` reports how often the judge and the person agreed, and
/// it has been empty since the day it shipped — because `JudgeLabelStore` can
/// record a label and **nothing in the app ever records one**. The instrument
/// exists; there was no way to put anything into it.
///
/// That is not a small omission. `brownfield/capabilities/judge/JUDGE.md` gap 2
/// is that no agreement-with-human-rater study exists for any provider on this
/// task, which makes "the judge said improved" a sentence with no known
/// relationship to reality. The cheapest possible instrument for that is the
/// person already looking at the two photographs. This is the queue that asks
/// them.
///
/// **What is deliberately not here:** any nudge, streak, count-down or reward
/// for labelling. A person pushed into producing labels produces labels, not
/// readings, and a contaminated measurement is worse than an absent one on a
/// question this specific.
struct JudgeReviewItem: Identifiable, Equatable {
    let checkInID: String
    let targetID: String
    let targetLabel: String
    let goal: TargetGoal
    /// The judge's answer. Held, but **not shown until the person has given
    /// theirs** — see `JudgeVerdictReviewView`.
    let verdict: Verdict
    let judgeId: String?
    let promptVersion: Int
    /// Newer photograph.
    let currentAt: Date
    /// The photograph it was compared against.
    let referenceAt: Date?
    let currentBlobID: String
    let referenceBlobID: String?

    var id: String { checkInID }

    /// Days between the two photographs, when both dates are known.
    var daysApart: Int? {
        guard let referenceAt else { return nil }
        return Calendar.current.dateComponents(
            [.day], from: referenceAt, to: currentAt
        ).day
    }

    /// How the interval reads in a sentence. Nil rather than "0 days" when the
    /// reference date is unknown — an invented interval on a screen about
    /// honest measurement would be a poor start.
    var intervalLabel: String? {
        guard let days = daysApart else { return nil }
        switch days {
        case ..<1: return "the same day"
        case 1: return "a day apart"
        case 2...13: return "\(days) days apart"
        case 14...59: return "\(days / 7) weeks apart"
        default: return "\(days / 30) months apart"
        }
    }
}

enum JudgeReviewQueue {

    /// Every judged check-in without a label, newest first.
    ///
    /// Only check-ins that actually produced a verdict are eligible. A saved
    /// photograph with no verdict has nothing to agree or disagree with, and
    /// including it would let a person's reading be counted against no claim at
    /// all.
    static func pending(
        accountID: String,
        in vault: AccountStore
    ) async -> [JudgeReviewItem] {
        let labels = await JudgeLabelStore.shared(for: accountID)
        let alreadyLabelled = Set(await labels.all().map(\.checkInID))
        return await all(in: vault).filter { !alreadyLabelled.contains($0.checkInID) }
    }

    /// Every judged check-in, labelled or not. Used by the count on the
    /// agreement screen, which needs a denominator.
    static func all(in vault: AccountStore) async -> [JudgeReviewItem] {
        guard let targets = try? await FaceStore.listTargets(in: vault) else { return [] }

        var items: [JudgeReviewItem] = []
        for target in targets {
            guard
                let checkIns = try? await FaceStore.listCheckIns(
                    targetId: target.id, in: vault)
            else { continue }

            // Indexed so a reference can be resolved without a nested scan.
            let byID = Dictionary(uniqueKeysWithValues: checkIns.map { ($0.id, $0) })

            for checkIn in checkIns {
                guard let verdict = checkIn.verdict else { continue }

                // The reference is recorded per check-in and is not always the
                // first photograph — see `Template.swift`. Falling back to the
                // earliest is a guess, so it is not made: an unattributable
                // pair shows one photograph rather than the wrong two.
                let reference = checkIn.referenceId.flatMap { byID[$0] }

                items.append(
                    JudgeReviewItem(
                        checkInID: checkIn.id,
                        targetID: target.id,
                        targetLabel: target.label,
                        goal: target.goal,
                        verdict: verdict,
                        judgeId: checkIn.judgeId,
                        promptVersion: JudgePrompt.version,
                        currentAt: checkIn.at,
                        referenceAt: reference?.at,
                        currentBlobID: checkIn.blobId,
                        referenceBlobID: reference?.blobId
                    )
                )
            }
        }

        return items.sorted { $0.currentAt > $1.currentAt }
    }

    /// The two photographs for one item.
    ///
    /// Returns nil for the reference rather than substituting the current one.
    /// A review screen showing the same photograph twice, labelled "then" and
    /// "now", would invite a reading of "unchanged" that means nothing.
    static func images(
        for item: JudgeReviewItem,
        in vault: AccountStore
    ) async -> (reference: Data?, current: Data)? {
        // `try?` on a throwing call returning `Data?` flattens to `Data?`,
        // so one binding covers both "the read failed" and "there is no such
        // blob" — which are the same answer for this screen.
        guard let current = try? await vault.getBlob(id: item.currentBlobID) else {
            return nil
        }

        var reference: Data?
        if let referenceBlobID = item.referenceBlobID {
            reference = (try? await vault.getBlob(id: referenceBlobID)) ?? nil
        }
        return (reference, current)
    }

    /// Records a person's reading.
    ///
    /// `judgedDirection` is stored on the label rather than looked up later, so
    /// the pairing survives a verdict being recomputed under a different model
    /// or a bumped prompt — the label would otherwise silently start being
    /// compared against an answer it was never a reading of.
    static func record(
        _ direction: Direction,
        for item: JudgeReviewItem,
        accountID: String,
        at: Date = Date()
    ) async {
        let store = await JudgeLabelStore.shared(for: accountID)
        await store.record(
            JudgeLabel(
                checkInID: item.checkInID,
                direction: direction,
                judgedDirection: item.verdict.direction,
                judgeId: item.judgeId,
                promptVersion: item.promptVersion,
                at: at
            )
        )
    }

    /// How much of the record has been read.
    struct Progress: Equatable {
        let judged: Int
        let labelled: Int

        var pending: Int { max(0, judged - labelled) }
        var isComplete: Bool { judged > 0 && pending == 0 }

        var fraction: Double {
            guard judged > 0 else { return 0 }
            return Double(labelled) / Double(judged)
        }

        /// Deliberately states the remaining work as a fact rather than as a
        /// target. "3 of 14 read" and "11 to go!" are the same number and only
        /// one of them is asking for compliance.
        var summary: String {
            guard judged > 0 else {
                return "No verdicts yet. This fills in as you check in."
            }
            guard labelled > 0 else {
                return "\(judged) verdict\(judged == 1 ? "" : "s") on record, none read yet."
            }
            guard !isComplete else {
                return "All \(judged) verdicts read."
            }
            return "\(labelled) of \(judged) verdicts read."
        }
    }

    static func progress(accountID: String, in vault: AccountStore) async -> Progress {
        let judged = await all(in: vault)
        let labels = await JudgeLabelStore.shared(for: accountID)
        let labelled = Set(await labels.all().map(\.checkInID))
        return Progress(
            judged: judged.count,
            labelled: judged.filter { labelled.contains($0.checkInID) }.count
        )
    }
}
