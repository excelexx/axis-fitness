import Foundation

/// Which instrument produced a verdict.
///
/// A model plus a prompt version. Two verdicts from different instruments are
/// not on one scale, so a rate computed across both is a rate for a measurement
/// nobody made.
///
/// **This was already the stated rule and was being broken everywhere.**
/// `JudgeAgreement.partitioned` has documented it since the day it shipped, is
/// tested, and was called by nothing: the agreement screen, the reliability
/// diagram and the export all pooled. `JudgeLabel` records `judgeId` and
/// `promptVersion` on every reading for exactly this purpose, and nothing read
/// them back. The cache has always keyed on both. The reference epochs make the
/// same distinction for photographs. This type is the missing half.
///
/// The consequence of pooling is not academic. Switch from Gemini to Claude
/// after twenty comparisons and the agreement rate silently becomes an average
/// of two different models' agreement with you, weighted by however many
/// check-ins happened to fall either side of the switch — a number that
/// describes neither model and moves when you change nothing.
struct JudgeInstrument: Hashable, Identifiable, Comparable {
    let judgeId: String
    let promptVersion: Int

    var id: String { "\(judgeId)@v\(promptVersion)" }

    /// The catalogue name where there is one, falling back to the raw
    /// identifier so a retired model still reads as something.
    var displayName: String {
        let model = JudgeModel.catalogue.first { $0.judgeIdentifier == judgeId }
        return model?.displayName ?? judgeId
    }

    /// The prompt version is shown only when it is not the current one.
    ///
    /// On a device that has never seen a prompt change — which is every device
    /// today — "Gemini 3.5 Flash Lite (prompt v1)" is noise. It becomes
    /// information the moment a second version exists, and not before.
    func label(currentPromptVersion: Int = JudgePrompt.version) -> String {
        guard promptVersion != currentPromptVersion else { return displayName }
        return "\(displayName) · prompt v\(promptVersion)"
    }

    /// Whether this is a panel rather than a single model.
    var isPanel: Bool { judgeId.hasPrefix("ensemble(") }

    static func < (left: JudgeInstrument, right: JudgeInstrument) -> Bool {
        if left.promptVersion != right.promptVersion {
            return left.promptVersion > right.promptVersion
        }
        return left.displayName < right.displayName
    }
}

/// A record split by the instrument that produced it.
///
/// Deliberately offers no "all instruments" option. A combined figure is the
/// thing this type exists to prevent, and providing it as a convenient default
/// would guarantee it becomes the number people quote.
struct JudgeInstrumentSplit<Element> {
    /// Ordered: current prompt version first, then alphabetical.
    let instruments: [JudgeInstrument]
    let elements: [JudgeInstrument: [Element]]
    /// Readings whose check-in had no verdict, so no instrument is attributable.
    let unattributable: Int

    var isEmpty: Bool { instruments.isEmpty }

    /// True when everything came from one instrument, in which case no screen
    /// needs to offer a choice.
    var isSingleInstrument: Bool { instruments.count == 1 }

    func elements(for instrument: JudgeInstrument) -> [Element] {
        elements[instrument] ?? []
    }

    /// The instrument a screen should show first: the one with the most
    /// observations, because that is the one whose numbers are worth reading.
    /// Ties break toward the most recent prompt version via `Comparable`.
    var primary: JudgeInstrument? {
        instruments.max { left, right in
            let leftCount = elements(for: left).count
            let rightCount = elements(for: right).count
            if leftCount != rightCount { return leftCount < rightCount }
            return left > right
        }
    }

    /// A sentence for a screen showing one instrument out of several.
    ///
    /// States what is excluded, because a filtered number presented without its
    /// filter is a misleading number.
    func scopeNote(for instrument: JudgeInstrument) -> String? {
        guard instruments.count > 1 else { return nil }
        let others = instruments.count - 1
        return """
            Showing \(instrument.label()) only. \(others) other \
            \(others == 1 ? "instrument has" : "instruments have") their own record — \
            answers from different models or prompt versions are not on one scale, so \
            Axis does not average them.
            """
    }
}

extension JudgeLabel {
    /// The instrument this reading was a reading of, when there was one.
    var instrument: JudgeInstrument? {
        guard let judgeId else { return nil }
        return JudgeInstrument(judgeId: judgeId, promptVersion: promptVersion)
    }
}

extension JudgeReviewItem {
    var instrument: JudgeInstrument? {
        guard let judgeId else { return nil }
        return JudgeInstrument(judgeId: judgeId, promptVersion: promptVersion)
    }
}

enum JudgeInstruments {

    /// Splits labels by instrument.
    static func split(labels: [JudgeLabel]) -> JudgeInstrumentSplit<JudgeLabel> {
        split(labels, by: \.instrument)
    }

    /// Splits labels by instrument, counting re-judgements.
    ///
    /// A reading is about a *pair of photographs*, not about a model — so once
    /// another instrument has answered the same pair, that reading pairs with
    /// the new answer too. This is what stops a model change from resetting a
    /// record built over months: the readings survive, and they attach to
    /// whichever instruments have answered.
    ///
    /// The re-judged copy carries the new instrument's answer as
    /// `judgedDirection`, so everything downstream — agreement, calibration,
    /// the export — sees a normal label and needs no special case.
    static func split(
        labels: [JudgeLabel],
        rejudgements: [Rejudgement]
    ) -> JudgeInstrumentSplit<JudgeLabel> {
        let readings = Dictionary(
            labels.map { ($0.checkInID, $0) }, uniquingKeysWith: { first, _ in first })

        let derived = rejudgements.compactMap { rejudgement -> JudgeLabel? in
            guard let reading = readings[rejudgement.checkInID] else { return nil }
            return JudgeLabel(
                checkInID: reading.checkInID,
                direction: reading.direction,
                judgedDirection: rejudgement.verdict.direction,
                judgeId: rejudgement.judgeId,
                promptVersion: rejudgement.promptVersion,
                // The reading's own date, not the re-judgement's. When the
                // person looked is the fact worth keeping; when a model was
                // asked again is bookkeeping.
                at: reading.at
            )
        }

        // A re-judgement of a pair the original instrument also answered
        // produces two labels with the same check-in under two instruments,
        // which is correct — they are two observations of two instruments.
        return split(labels + derived, by: \.instrument)
    }

    static func split(items: [JudgeReviewItem]) -> JudgeInstrumentSplit<JudgeReviewItem> {
        split(items, by: \.instrument)
    }

    private static func split<Element>(
        _ elements: [Element],
        by instrument: (Element) -> JudgeInstrument?
    ) -> JudgeInstrumentSplit<Element> {
        var grouped: [JudgeInstrument: [Element]] = [:]
        var unattributable = 0

        for element in elements {
            guard let key = instrument(element) else {
                unattributable += 1
                continue
            }
            grouped[key, default: []].append(element)
        }

        return JudgeInstrumentSplit(
            instruments: grouped.keys.sorted(),
            elements: grouped,
            unattributable: unattributable
        )
    }
}
