import Foundation

/// The measurement, taken off the device with its caveats attached.
///
/// Everything the judge layer measures — agreement, calibration, panel
/// disagreement, estimate accuracy — currently lives on one phone and dies
/// with it. That is the right default for photographs and the wrong one for
/// *findings*: `brownfield/capabilities/judge/JUDGE.md` gap 2 stays open partly
/// because nobody can pool observations, and one person's forty comparisons
/// are worth more as a line in a corpus than as a screen they alone can see.
///
/// **What this is not.** `Backup` already exports history, photographs
/// included, for restoring onto another device. This is a different artefact
/// with a different rule: it carries no photograph, no target label and no
/// account identifier, because a measurement does not need them and a file
/// people are encouraged to share should not carry them. What survives is
/// directions, confidences, dates and counts.
///
/// **The caveats travel with the numbers.** Every limitation the screens state
/// is written into the file itself, in full, as text. A rate extracted from
/// here and pasted into a document without them would be exactly the
/// overclaim this whole layer is built to prevent, and the only defence
/// available at that distance is making the caveat impossible to leave behind.
struct JudgeRecordExport: Codable {

    static let kind = "axis-judge-measurements"
    static let version = 1

    /// One comparison, stripped to what a measurement needs.
    struct Comparison: Codable {
        /// A stable pseudonym rather than the real check-in identifier.
        ///
        /// Check-in ids are generated locally and are not secrets, but they
        /// join this file to a backup of the same account, and there is no
        /// reason a pooled measurement should be linkable back to a person's
        /// photo history.
        let id: String
        let daysApart: Int?
        let direction: String
        let magnitude: String?
        let confidence: Double
        let judge: String?
        let promptVersion: Int
        /// The person's own reading, when they gave one.
        let reading: String?
        let agreed: Bool?
    }

    struct AgreementSummary: Codable {
        let total: Int
        let agreed: Int
        let rate: Double?
        /// Claims of change the person did not see. The error mode that
        /// manufactures progress, and the one worth pooling above all others.
        let falseChange: Int
        let reportable: Bool
    }

    /// One instrument's record. The file carries several rather than one.
    ///
    /// A model plus a prompt version is an instrument, and answers from
    /// different instruments are not on one scale — see `JudgeInstrument`. A
    /// file that flattened them would hand a pooler a number describing no
    /// measurement anybody made, which is worse than handing them nothing,
    /// because it would be used.
    struct InstrumentRecord: Codable {
        let judge: String
        let promptVersion: Int
        let agreement: AgreementSummary
        let calibration: [CalibrationBand]
    }

    struct CalibrationBand: Codable {
        let lower: Double
        let upper: Double
        let total: Int
        let agreed: Int
        let meanConfidence: Double
        let reportable: Bool
    }

    let kind: String
    let version: Int
    let exportedAt: Date
    let promptVersion: Int
    let comparisons: [Comparison]
    /// Per instrument, never pooled.
    let instruments: [InstrumentRecord]
    /// Readings whose check-in produced no verdict, so no instrument owns them.
    /// Counted rather than dropped.
    let unattributableReadings: Int
    /// Written into the file rather than left on the screen it came from.
    let limitations: [String]

    // MARK: - Limitations

    /// Stated once, exported verbatim, and asserted by a test.
    ///
    /// Each of these is a specific thing a reader could otherwise wrongly
    /// conclude from the numbers above it.
    static let limitations: [String] = [
        """
        Readings are a second opinion, not ground truth. No agreement-with-human-rater \
        study exists for any provider on this task, and the person giving the reading is \
        also sometimes wrong about their own face. An agreement rate here is not an \
        accuracy.
        """,
        """
        This is one person's photographs, their lighting and their camera. It is a case \
        series, not a sample, and nothing in it generalises without pooling.
        """,
        """
        Readings were collected blind: the person answered before seeing the model's \
        verdict. A rate collected the other way round measures compliance and must not be \
        pooled with this one.
        """,
        """
        Every comparison is against that target's reference photograph, not against the \
        previous check-in, so the comparisons within a target are not independent \
        observations of change over time.
        """,
        """
        Confidence is the model's own claim about itself and has not been calibrated \
        against anything except the readings in this file.
        """,
        """
        Records are reported per instrument — one model at one prompt version. Answers \
        from different instruments are not on one scale and must not be summed into a \
        single rate, here or after pooling.
        """,
    ]

    // MARK: - Building

    static func build(
        items: [JudgeReviewItem],
        labels: [JudgeLabel],
        at exportedAt: Date
    ) -> JudgeRecordExport {
        let readings = Dictionary(
            labels.map { ($0.checkInID, $0) }, uniquingKeysWith: { first, _ in first })

        // Pseudonyms are assigned by position in the exported order, so the
        // file is self-consistent and carries nothing back to the device.
        let comparisons = items.enumerated().map { index, item -> Comparison in
            let label = readings[item.checkInID]
            return Comparison(
                id: String(format: "c%04d", index + 1),
                daysApart: item.daysApart,
                direction: item.verdict.direction.rawValue,
                magnitude: item.verdict.magnitude?.rawValue,
                confidence: item.verdict.confidence,
                judge: item.judgeId,
                promptVersion: item.promptVersion,
                reading: label?.direction.rawValue,
                agreed: label?.agrees
            )
        }

        let confidences = Dictionary(
            items.map { ($0.checkInID, $0.verdict.confidence) },
            uniquingKeysWith: { first, _ in first })
        let split = JudgeInstruments.split(labels: labels)

        let instruments = split.instruments.map { instrument -> InstrumentRecord in
            let scoped = split.elements(for: instrument)
            let report = JudgeAgreement.report(for: scoped)
            let curve = JudgeCalibrationCurve.build(from: scoped, confidences: confidences)
            return InstrumentRecord(
                judge: instrument.judgeId,
                promptVersion: instrument.promptVersion,
                agreement: AgreementSummary(
                    total: report.total,
                    agreed: report.agreed,
                    // Nil rather than 0 below the floor. A rate of "0.0" in a
                    // file is indistinguishable from a measured zero once it
                    // has been pasted into a spreadsheet.
                    rate: report.isReportable ? report.agreementRate : nil,
                    falseChange: report.falseChange,
                    reportable: report.isReportable
                ),
                calibration: curve.bins.map { bin in
                    CalibrationBand(
                        lower: bin.lower,
                        upper: bin.upper,
                        total: bin.total,
                        agreed: bin.agreed,
                        meanConfidence: bin.meanConfidence,
                        reportable: bin.isReportable
                    )
                }
            )
        }

        return JudgeRecordExport(
            kind: kind,
            version: version,
            exportedAt: exportedAt,
            promptVersion: JudgePrompt.version,
            comparisons: comparisons,
            instruments: instruments,
            unattributableReadings: split.unattributable,
            limitations: limitations
        )
    }

    static func load(
        accountID: String,
        in vault: AccountStore,
        at exportedAt: Date = Date()
    ) async -> JudgeRecordExport {
        let items = await JudgeReviewQueue.all(in: vault)
        let store = await JudgeLabelStore.shared(for: accountID)
        return build(items: items, labels: await store.all(), at: exportedAt)
    }

    // MARK: - Writing

    /// Pretty-printed with sorted keys.
    ///
    /// The file is meant to be read by a person deciding whether to trust it
    /// before it is read by anything else, and a single-line JSON blob is not
    /// readable. Sorted keys also make two exports diffable.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    func write(to directory: URL = FileManager.default.temporaryDirectory) throws -> URL {
        let stamp = exportedAt.formatted(.iso8601.year().month().day())
        let url = directory.appendingPathComponent("axis-measurements-\(stamp).json")
        try encoded().write(to: url, options: .atomic)
        return url
    }

    /// A one-line description of what is in the file, for the screen that
    /// offers it.
    var summary: String {
        let read = comparisons.filter { $0.reading != nil }.count
        guard !comparisons.isEmpty else {
            return "Nothing to export yet — this fills in as verdicts are produced and read."
        }
        let instrumentNote =
            instruments.count > 1
            ? " Reported separately for \(instruments.count) instruments."
            : ""
        return """
            \(comparisons.count) comparison\(comparisons.count == 1 ? "" : "s"), \
            \(read) with your reading.\(instrumentNote) No photographs, no labels, no \
            account details.
            """
    }
}
