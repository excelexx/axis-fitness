import Foundation

/// Every verdict for one target, in time order, with the person's reading
/// alongside it where they gave one.
///
/// The app has held this data since the first check-in and has never shown it
/// as a sequence. A verdict on its own answers "did it move since the
/// reference"; a run of them answers "is it moving", which is the question
/// somebody photographing their face for three months is actually asking.
///
/// **What this deliberately does not do is fit a trend.** Four verdicts with
/// confidences between 0.5 and 0.8, from an instrument with no validated
/// relationship to reality (`JUDGE.md` gap 2), do not support a slope, a
/// projection, or a "you are improving" summary. Drawing a line through them
/// would manufacture exactly the confident wrong answer the whole product is
/// built to avoid. It shows the points and lets a person look at them.
struct JudgeTimeline: Equatable {

    struct Point: Equatable, Identifiable {
        let checkInID: String
        let at: Date
        let direction: Direction
        let magnitude: Magnitude?
        let confidence: Double
        /// The person's own reading, when they have given one.
        let reading: Direction?

        var id: String { checkInID }

        /// Whether the two readings differ. Nil when there is no reading —
        /// distinct from `false`, and a screen that conflated them would show
        /// every unread verdict as agreement.
        var agrees: Bool? {
            guard let reading else { return nil }
            return reading == direction
        }

        /// Position on a −1…1 axis where positive is toward the person's goal.
        ///
        /// `unclear` sits at zero alongside `unchanged` and is distinguished by
        /// how it is drawn rather than by where — they are different statements
        /// ("nothing moved" versus "I cannot say") and putting them at
        /// different heights would imply an ordering between them that does not
        /// exist.
        var axis: Double {
            switch direction {
            case .improved: magnitudeWeight
            case .worse: -magnitudeWeight
            case .unchanged, .unclear: 0
            }
        }

        private var magnitudeWeight: Double {
            switch magnitude {
            case .slight: 0.4
            case .noticeable: 0.7
            case .major: 1.0
            case nil: 0.55
            }
        }

        /// Whether the claim is strong enough to state as a finding at all.
        /// Below the threshold the point is drawn as a hollow mark, because a
        /// filled one reads as a result.
        var isStatable: Bool {
            direction != .unclear && confidence >= VerdictNarrator.statableThreshold
        }
    }

    let targetID: String
    let targetLabel: String
    let goal: TargetGoal
    /// Oldest first, so the sequence reads left to right.
    let points: [Point]

    var isEmpty: Bool { points.isEmpty }

    var span: (first: Date, last: Date)? {
        guard let first = points.first?.at, let last = points.last?.at else { return nil }
        return (first, last)
    }

    /// Horizontal position of a point, 0…1, **spaced by date rather than by
    /// index**.
    ///
    /// Index spacing would draw three check-ins in one week and one six months
    /// later as four evenly spaced marks, which is a picture of a completely
    /// different history. When every check-in falls on the same day there is no
    /// span to divide by, and everything collapses to the left edge — so a
    /// single-point or same-day timeline is centred instead.
    func position(of point: Point) -> Double {
        guard let span, span.last > span.first else { return 0.5 }
        let total = span.last.timeIntervalSince(span.first)
        return point.at.timeIntervalSince(span.first) / total
    }

    // MARK: - Counts, stated without inference

    var statable: Int { points.filter(\.isStatable).count }
    var read: Int { points.filter { $0.reading != nil }.count }
    var differed: Int { points.filter { $0.agrees == false }.count }

    /// A sentence about the sequence that makes no claim about direction.
    ///
    /// The temptation here is "3 of 5 improved", and it is wrong for two
    /// reasons: each verdict is against the same reference rather than against
    /// the one before it, so they are not increments to be summed; and
    /// counting outcomes from an unvalidated instrument produces a statistic
    /// with the shape of evidence and none of the substance.
    var summary: String {
        guard !points.isEmpty else { return "No verdicts yet." }
        let compared = "\(points.count) comparison\(points.count == 1 ? "" : "s")"
        guard let span, span.last > span.first else {
            return "\(compared), all on one day."
        }
        let days = max(
            1,
            Calendar.current.dateComponents([.day], from: span.first, to: span.last).day ?? 1)
        let period = days < 60 ? "\(days) days" : "\(days / 30) months"
        return "\(compared) over \(period), each against the same reference photo."
    }

    /// Assembles one timeline per target.
    static func build(
        from items: [JudgeReviewItem],
        labels: [String: Direction]
    ) -> [JudgeTimeline] {
        let grouped = Dictionary(grouping: items, by: \.targetID)

        return grouped.map { targetID, items in
            // `items` arrives newest-first from the queue; a sequence reads
            // left to right, so it is reversed here rather than at the view.
            let sorted = items.sorted { $0.currentAt < $1.currentAt }
            return JudgeTimeline(
                targetID: targetID,
                targetLabel: sorted.first?.targetLabel ?? targetID,
                goal: sorted.first?.goal ?? .unspecified,
                points: sorted.map { item in
                    Point(
                        checkInID: item.checkInID,
                        at: item.currentAt,
                        direction: item.verdict.direction,
                        magnitude: item.verdict.magnitude,
                        confidence: item.verdict.confidence,
                        reading: labels[item.checkInID]
                    )
                }
            )
        }
        // Most recently active first — a target somebody stopped tracking in
        // April should not sit above the one they photographed yesterday.
        .sorted { ($0.span?.last ?? .distantPast) > ($1.span?.last ?? .distantPast) }
    }

    static func load(accountID: String, in vault: AccountStore) async -> [JudgeTimeline] {
        let items = await JudgeReviewQueue.all(in: vault)
        let store = await JudgeLabelStore.shared(for: accountID)
        let labels = await store.all()
        return build(
            from: items,
            labels: Dictionary(
                labels.map { ($0.checkInID, $0.direction) },
                uniquingKeysWith: { first, _ in first }
            )
        )
    }
}
