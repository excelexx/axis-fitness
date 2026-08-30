import Foundation

/// A person's own reading of a comparison, recorded alongside the judge's.
///
/// The product's central claim is that the verdict means something. Nothing in
/// the app has ever tested that: a verdict is produced, shown, and never
/// checked against anything. `brownfield/capabilities/judge/JUDGE.md` records
/// this as gap 2 — no agreement-with-human-rater study exists for any provider
/// on this task, so "the judge said improved" has no known relationship to "it
/// improved".
///
/// The cheapest possible instrument for that is the person already looking at
/// the two photographs. Asking them what they see, storing it, and comparing
/// afterwards turns an unmeasurable claim into a measurable one, on exactly the
/// distribution that matters — their photographs, their lighting, their
/// bathroom.
///
/// Deliberately not framed as correcting the judge. A label is a second
/// opinion, not ground truth: people are also wrong about their own faces, and
/// treating a label as the answer would swap one unvalidated instrument for
/// another.
struct JudgeLabel: Codable, Equatable, Identifiable {
    /// The check-in this is a reading of.
    let checkInID: String
    let direction: Direction
    /// What the judge said at the time, so agreement can be computed later
    /// without re-reading the check-in record — and so a label survives a
    /// verdict being recomputed under a different model.
    let judgedDirection: Direction?
    let judgeId: String?
    let promptVersion: Int
    let at: Date

    var id: String { checkInID }

    var agrees: Bool? {
        guard let judgedDirection else { return nil }
        return judgedDirection == direction
    }
}

/// How often the judge and the person agreed.
///
/// Reported as a confusion matrix rather than a single accuracy number, because
/// the interesting failures are directional. A judge that says `improved` when
/// a person says `unchanged` is optimistic in a way that matters for this
/// product; one that says `unclear` when a person is confident is merely
/// cautious. A single percentage hides both.
struct JudgeAgreementReport: Equatable {
    /// `matrix[judged][labelled]` = count.
    let matrix: [Direction: [Direction: Int]]
    let total: Int
    let agreed: Int
    /// Labels recorded against a check-in that had no verdict. Not counted in
    /// the rate — there is nothing to agree with.
    let unjudged: Int

    var agreementRate: Double? {
        guard total > 0 else { return nil }
        return Double(agreed) / Double(total)
    }

    /// Cases where the judge claimed a direction and the person saw none. The
    /// error mode this product most needs to avoid, because it manufactures
    /// progress.
    var falseChange: Int {
        var count = 0
        for (judged, labels) in matrix where judged == .improved || judged == .worse {
            count += labels[.unchanged] ?? 0
        }
        return count
    }

    /// Cases where the person saw a change and the judge did not. A miss —
    /// less damaging than a false change, and worth separating from it.
    var missedChange: Int {
        let row = matrix[.unchanged] ?? [:]
        return (row[.improved] ?? 0) + (row[.worse] ?? 0)
    }

    /// The judge and the person disagreed about which way it moved. Rare and
    /// serious: it means one of them is reading the pair backwards.
    var inverted: Int {
        let improved = matrix[.improved]?[.worse] ?? 0
        let worse = matrix[.worse]?[.improved] ?? 0
        return improved + worse
    }

    /// Below this, a rate is noise and should not be shown as a finding. Chosen
    /// as the point where a single disagreement stops moving the number by more
    /// than ten points.
    static let minimumUsefulSample = 10

    var isReportable: Bool { total >= Self.minimumUsefulSample }

    var headline: String {
        guard total > 0 else {
            return "No comparisons have been checked yet."
        }
        guard isReportable else {
            return "\(total) checked. At least \(Self.minimumUsefulSample) are needed before a rate means anything."
        }
        let percent = Int(((agreementRate ?? 0) * 100).rounded())
        return "You and the model agreed on \(agreed) of \(total) — \(percent)%."
    }

    /// The finding worth surfacing, if there is one. Nil when nothing stands
    /// out, because inventing an observation from a small sample is exactly the
    /// overclaiming this app avoids elsewhere.
    var notableFinding: String? {
        guard isReportable else { return nil }
        if inverted > 0 {
            return """
                On \(inverted) comparison\(inverted == 1 ? "" : "s") you and the model \
                disagreed about which direction it moved. Worth looking at those pairs.
                """
        }
        if falseChange > total / 4 {
            return """
                The model called a change on \(falseChange) comparisons where you saw none. \
                That is the error worth knowing about — it is the one that manufactures progress.
                """
        }
        if missedChange > total / 4 {
            return """
                You saw a change on \(missedChange) comparisons where the model did not. \
                Consider whether those pairs were framed consistently.
                """
        }
        return nil
    }
}

enum JudgeAgreement {
    static func report(for labels: [JudgeLabel]) -> JudgeAgreementReport {
        var matrix: [Direction: [Direction: Int]] = [:]
        var agreed = 0
        var total = 0
        var unjudged = 0

        for label in labels {
            guard let judged = label.judgedDirection else {
                unjudged += 1
                continue
            }
            total += 1
            matrix[judged, default: [:]][label.direction, default: 0] += 1
            if judged == label.direction { agreed += 1 }
        }

        return JudgeAgreementReport(
            matrix: matrix,
            total: total,
            agreed: agreed,
            unjudged: unjudged
        )
    }

    /// Labels are only comparable within one prompt version and one judge.
    ///
    /// The same rule as the verdict cache and the reference epochs: answers
    /// produced by different instruments are not on one scale, so pooling them
    /// would report an agreement rate for a measurement nobody made.
    static func partitioned(_ labels: [JudgeLabel]) -> [String: [JudgeLabel]] {
        Dictionary(grouping: labels.filter { $0.judgeId != nil }) { label in
            "\(label.judgeId ?? "none")@v\(label.promptVersion)"
        }
    }
}

/// Stores labels for one account.
///
/// `UserDefaults` rather than the account record, for the same reason the judge
/// settings live there: this is evidence about the instrument, not part of the
/// person's history, and it must not enter the Codable shape that Face history
/// and Body fixtures decode.
actor JudgeLabelStore {
    private let accountID: String
    private let defaults: UserDefaults
    private var labels: [String: JudgeLabel]

    init(accountID: String, defaults: UserDefaults = .standard) {
        self.accountID = accountID
        self.defaults = defaults
        if
            let data = defaults.data(forKey: Self.key(accountID)),
            let decoded = try? JSONDecoder().decode([String: JudgeLabel].self, from: data)
        {
            labels = decoded
        } else {
            labels = [:]
        }
    }

    /// Re-labelling replaces rather than appends. A person changing their mind
    /// about a pair is a correction, not a second observation, and counting it
    /// twice would weight that pair double.
    func record(_ label: JudgeLabel) {
        labels[label.checkInID] = label
        persist()
    }

    func label(for checkInID: String) -> JudgeLabel? {
        labels[checkInID]
    }

    func all() -> [JudgeLabel] {
        labels.values.sorted { $0.at > $1.at }
    }

    func report() -> JudgeAgreementReport {
        JudgeAgreement.report(for: Array(labels.values))
    }

    func remove(checkInID: String) {
        labels.removeValue(forKey: checkInID)
        persist()
    }

    func clear() {
        labels = [:]
        defaults.removeObject(forKey: Self.key(accountID))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(labels) else { return }
        defaults.set(data, forKey: Self.key(accountID))
    }

    static func key(_ accountID: String) -> String {
        "axis.judge.labels.\(accountID)"
    }

    static func removeAll(accountID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(accountID))
    }

    // MARK: - Registry

    private static let registry = Registry()

    private actor Registry {
        private var stores: [String: JudgeLabelStore] = [:]
        func store(for accountID: String) -> JudgeLabelStore {
            if let existing = stores[accountID] { return existing }
            let made = JudgeLabelStore(accountID: accountID)
            stores[accountID] = made
            return made
        }
        func forget(_ accountID: String) { stores.removeValue(forKey: accountID) }
    }

    static func shared(for accountID: String) async -> JudgeLabelStore {
        await registry.store(for: accountID)
    }

    static func forget(_ accountID: String) async {
        await registry.forget(accountID)
    }
}
