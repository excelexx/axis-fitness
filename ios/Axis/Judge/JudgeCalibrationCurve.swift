import Foundation

/// Is the model's confidence worth anything?
///
/// `JudgeAgreementReport` answers "how often did it agree". This answers a
/// sharper question that agreement alone cannot: **when it said 0.9, did it
/// agree nine times in ten?** A model that is right 60% of the time and says so
/// is a usable instrument. A model that is right 60% of the time and says 0.9
/// every time is a worse instrument than one that says nothing, because the
/// number invites a trust it has not earned — and `VerdictNarrator` uses that
/// number to decide whether to state a finding at all.
///
/// This is a reliability diagram: verdicts binned by stated confidence, each
/// bin's agreement rate compared against the confidence the model claimed in
/// it. Perfect calibration is agreement ≈ confidence, the diagonal.
///
/// **What it measures, stated precisely.** The comparison is against the
/// person's reading, not against truth. Nobody knows the truth here —
/// `JUDGE.md` gap 2 — and a person is also wrong about their own face. So this
/// measures *calibration against a second opinion*, which is weaker than
/// calibration against ground truth and is the strongest thing available. A
/// screen that presented it as accuracy would be doing the exact thing this
/// file exists to detect.
struct JudgeCalibrationCurve: Equatable {

    /// One confidence band.
    ///
    /// Boundaries are chosen to put `VerdictNarrator.statableThreshold` on a
    /// bin edge rather than inside a bin. A band that straddled the threshold
    /// would mix claims the app states as findings with claims it hedges, and
    /// the resulting rate would describe neither.
    struct Bin: Equatable, Identifiable {
        let lower: Double
        let upper: Double
        let total: Int
        let agreed: Int
        /// Mean of the confidences actually observed in this bin, not the
        /// midpoint. A bin holding four verdicts all at 0.51 is not centred at
        /// 0.6, and plotting it there would misstate the model's claim.
        let meanConfidence: Double

        var id: String { "\(lower)-\(upper)" }

        var agreementRate: Double? {
            guard total > 0 else { return nil }
            return Double(agreed) / Double(total)
        }

        /// Below this a rate is noise. One disagreement in three moves the
        /// figure by 33 points.
        static let minimumUsefulSample = 5

        var isReportable: Bool { total >= Self.minimumUsefulSample }

        /// Positive means the model claimed more confidence than its agreement
        /// justified — overconfident, which is the direction that matters here.
        /// A model that understates is merely modest; one that overstates
        /// manufactures trust.
        var gap: Double? {
            guard let agreementRate else { return nil }
            return meanConfidence - agreementRate
        }

        var label: String {
            "\(Int(lower * 100))–\(Int(upper * 100))%"
        }
    }

    let bins: [Bin]
    let total: Int
    let unreadable: Int

    /// Bin edges. `statableThreshold` (0.5) is an edge by construction.
    static let edges: [Double] = [0, 0.5, 0.7, 0.85, 1.0001]

    /// Overall sample floor before any of this is worth showing.
    ///
    /// Higher than a single bin's floor, because a curve needs several
    /// populated bins to say anything a single rate does not.
    static let minimumUsefulSample = 20

    var isReportable: Bool { total >= Self.minimumUsefulSample }
    var reportableBins: [Bin] { bins.filter(\.isReportable) }

    /// The worst overconfidence across reportable bins.
    var worstOverconfidence: Bin? {
        reportableBins
            .filter { ($0.gap ?? 0) > 0 }
            .max { ($0.gap ?? 0) < ($1.gap ?? 0) }
    }

    /// Within this, the model's confidence tracks its agreement well enough to
    /// be worth reading as a number. Generous on purpose: this is a small
    /// sample from one person, and a tight band would flag noise as a defect.
    static let acceptableGap = 0.15

    /// The headline, written so it can say the number is not worth trusting.
    var summary: String {
        guard total > 0 else {
            return """
                Nothing to compare yet. This fills in as you read verdicts \
                yourself — it needs both the model's answer and yours.
                """
        }
        guard isReportable else {
            let remaining = Self.minimumUsefulSample - total
            return """
                \(total) read so far. \(remaining) more before the confidence numbers can \
                be checked against anything.
                """
        }
        guard let worst = worstOverconfidence, let gap = worst.gap, gap > Self.acceptableGap
        else {
            return """
                Across \(total) comparisons, the model's confidence tracked how often you \
                agreed with it. When it sounded sure, it usually was.
                """
        }
        return """
            In the \(worst.label) band the model claimed about \
            \(percent(worst.meanConfidence)) confidence and matched your reading \
            \(percent(worst.agreementRate ?? 0)) of the time. It is overstating certainty \
            in that band by roughly \(percent(gap)).
            """
    }

    /// The caveat that has to travel with every number above.
    static let scopeNote = """
        This compares the model against your reading, not against the truth — nobody \
        knows the truth here, and you are also sometimes wrong about your own face. It \
        measures whether the model's confidence means anything, not whether it is right.
        """

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    // MARK: - Building

    static func build(from labels: [JudgeLabel], confidences: [String: Double])
        -> JudgeCalibrationCurve
    {
        // A label whose check-in has no recorded confidence cannot be binned.
        // Counted separately rather than dropped silently — a curve built from
        // half the record while claiming the whole of it is the kind of quiet
        // omission this file is about.
        var usable: [(confidence: Double, agreed: Bool)] = []
        var unreadable = 0

        for label in labels {
            guard
                let judged = label.judgedDirection,
                let confidence = confidences[label.checkInID]
            else {
                unreadable += 1
                continue
            }
            usable.append((confidence, judged == label.direction))
        }

        var bins: [Bin] = []
        for index in 0..<(edges.count - 1) {
            let lower = edges[index]
            let upper = edges[index + 1]
            let inBin = usable.filter { $0.confidence >= lower && $0.confidence < upper }
            bins.append(
                Bin(
                    lower: lower,
                    // The final edge is nudged past 1 so a confidence of
                    // exactly 1.0 lands in the top bin rather than nowhere.
                    // Reported as 100 rather than as that nudge.
                    upper: Swift.min(upper, 1.0),
                    total: inBin.count,
                    agreed: inBin.filter(\.agreed).count,
                    meanConfidence: inBin.isEmpty
                        ? (lower + Swift.min(upper, 1.0)) / 2
                        : inBin.map(\.confidence).reduce(0, +) / Double(inBin.count)
                )
            )
        }

        return JudgeCalibrationCurve(
            bins: bins, total: usable.count, unreadable: unreadable)
    }

    /// One curve per instrument, never a pooled one.
    ///
    /// Confidence means something different coming from a different model, and
    /// averaging two models' calibration produces a curve describing neither.
    /// See `JudgeInstrument`.
    static func load(
        accountID: String,
        in vault: AccountStore
    ) async -> (split: JudgeInstrumentSplit<JudgeLabel>, curves: [JudgeInstrument: JudgeCalibrationCurve]) {
        let store = await JudgeLabelStore.shared(for: accountID)
        let labels = await store.all()
        let items = await JudgeReviewQueue.all(in: vault)
        let confidences = Dictionary(
            items.map { ($0.checkInID, $0.verdict.confidence) },
            uniquingKeysWith: { first, _ in first }
        )

        // A re-judged pair has a different confidence from the original, so
        // the lookup is per instrument rather than per check-in.
        let rejudgements = await JudgeRejudgeStore.shared(for: accountID).all()
        let split = JudgeInstruments.split(labels: labels, rejudgements: rejudgements)

        var curves: [JudgeInstrument: JudgeCalibrationCurve] = [:]
        for instrument in split.instruments {
            var scoped = confidences
            for rejudgement in rejudgements where rejudgement.instrument == instrument {
                scoped[rejudgement.checkInID] = rejudgement.verdict.confidence
            }
            curves[instrument] = build(
                from: split.elements(for: instrument), confidences: scoped)
        }
        return (split, curves)
    }
}
