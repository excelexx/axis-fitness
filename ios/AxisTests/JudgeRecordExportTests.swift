import Foundation
import XCTest

@testable import Axis

/// The measurement, leaving the device.
///
/// Two properties matter and both are adversarial: the file must carry nothing
/// that identifies a person or their photographs, and it must carry every
/// caveat that qualifies its numbers. The second is the unusual one — a rate
/// pasted out of here into a document without its limitations would be the
/// exact overclaim this layer exists to prevent, and at that distance the only
/// defence is making the caveat impossible to leave behind.
final class JudgeRecordExportTests: XCTestCase {

    private let exportedAt = Date(timeIntervalSince1970: 1_790_000_000)

    private func item(
        checkIn: String,
        target: String = "t_1",
        label: String = "Under-eye puffiness",
        direction: Direction = .improved,
        confidence: Double = 0.7,
        daysAgo: Int = 10
    ) -> JudgeReviewItem {
        JudgeReviewItem(
            checkInID: checkIn,
            targetID: target,
            targetLabel: label,
            goal: .decrease,
            verdict: Verdict(
                direction: direction, magnitude: .slight, confidence: confidence,
                evidence: ["A mark near the jaw is smaller"],
                confounds: ["Lighting differs"]),
            judgeId: "gemini:gemini-3.5-flash-lite",
            promptVersion: JudgePrompt.version,
            currentAt: exportedAt.addingTimeInterval(TimeInterval(-daysAgo * 86_400)),
            referenceAt: exportedAt.addingTimeInterval(-60 * 86_400),
            currentBlobID: "blob_\(checkIn)",
            referenceBlobID: "blob_ref"
        )
    }

    private func label(
        _ id: String, person: Direction, model: Direction
    ) -> JudgeLabel {
        JudgeLabel(
            checkInID: id, direction: person, judgedDirection: model,
            judgeId: "gemini:gemini-3.5-flash-lite",
            promptVersion: JudgePrompt.version, at: exportedAt)
    }

    // MARK: - What must not be in it

    /// The adversarial test. Serialises the whole file and searches the bytes
    /// for anything that should never have been there — rather than asserting
    /// field by field, which only catches the fields somebody remembered.
    func testTheFileCarriesNothingIdentifying() throws {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "ci_secret_123", label: "Under-eye puffiness")],
            labels: [label("ci_secret_123", person: .improved, model: .improved)],
            at: exportedAt
        )
        let json = try XCTUnwrap(String(data: record.encoded(), encoding: .utf8))

        for forbidden in [
            "ci_secret_123",  // the real check-in id
            "blob_",  // any blob reference
            "Under-eye",  // the tracker's name, which the person wrote
            "t_1",  // the target id
            "jaw",  // evidence text, which describes the photograph
            "Lighting differs",  // confound text, likewise
        ] {
            XCTAssertFalse(
                json.contains(forbidden),
                "the measurement file must not contain \"\(forbidden)\"")
        }
    }

    /// Ids are replaced by positional pseudonyms so the file is self-consistent
    /// and carries nothing back to the device.
    func testComparisonsGetStablePseudonyms() {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a"), item(checkIn: "b"), item(checkIn: "c")],
            labels: [],
            at: exportedAt
        )

        XCTAssertEqual(record.comparisons.map(\.id), ["c0001", "c0002", "c0003"])
        XCTAssertEqual(Set(record.comparisons.map(\.id)).count, 3)
    }

    // MARK: - What must be in it

    func testEveryLimitationTravelsWithTheNumbers() throws {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a")],
            labels: [label("a", person: .improved, model: .improved)],
            at: exportedAt
        )

        XCTAssertEqual(record.limitations, JudgeRecordExport.limitations)
        XCTAssertFalse(record.limitations.isEmpty)

        let json = try XCTUnwrap(String(data: record.encoded(), encoding: .utf8))
        for phrase in [
            "not ground truth",
            "case series",
            "blind",
            "not against the previous check-in",
            "model's own claim about itself",
        ] {
            XCTAssertTrue(
                json.lowercased().contains(phrase.lowercased()),
                "the file must say \"\(phrase)\"")
        }
    }

    /// The blinding is a property of how the readings were collected, and a
    /// rate collected the other way round must not be pooled with this one. The
    /// file has to say so or a pooler cannot know.
    func testTheFileStatesThatReadingsWereCollectedBlind() {
        let stated = JudgeRecordExport.limitations.joined(separator: " ").lowercased()

        XCTAssertTrue(stated.contains("answered before seeing"), stated)
        XCTAssertTrue(stated.contains("compliance"), stated)
    }

    func testTheFileNamesItsKindAndVersion() {
        let record = JudgeRecordExport.build(items: [], labels: [], at: exportedAt)

        XCTAssertEqual(record.kind, "axis-judge-measurements")
        XCTAssertEqual(record.version, JudgeRecordExport.version)
        XCTAssertEqual(record.promptVersion, JudgePrompt.version)
    }

    /// Distinct from the history backup, which does carry photographs. A tool
    /// reading one must never mistake it for the other.
    func testItsKindDiffersFromTheHistoryBackup() {
        XCTAssertNotEqual(JudgeRecordExport.kind, "axis-face-backup")
    }

    // MARK: - The numbers

    func testAReadingIsPairedWithTheVerdictItWasAReadingOf() {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a", direction: .improved)],
            labels: [label("a", person: .unchanged, model: .improved)],
            at: exportedAt
        )
        let comparison = record.comparisons[0]

        XCTAssertEqual(comparison.direction, "improved")
        XCTAssertEqual(comparison.reading, "unchanged")
        XCTAssertEqual(comparison.agreed, false)
    }

    func testAnUnreadComparisonHasNoReadingRatherThanAFalseOne() {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a")], labels: [], at: exportedAt)

        XCTAssertNil(record.comparisons[0].reading)
        XCTAssertNil(
            record.comparisons[0].agreed,
            "unread and disagreed must not collapse into each other")
    }

    /// A rate of "0.0" in a file is indistinguishable from a measured zero once
    /// it has been pasted into a spreadsheet.
    func testAnUnreportableRateIsAbsentRatherThanZero() throws {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a")],
            labels: [label("a", person: .improved, model: .improved)],
            at: exportedAt
        )
        let only = try XCTUnwrap(record.instruments.first)

        XCTAssertFalse(only.agreement.reportable)
        XCTAssertNil(only.agreement.rate)
        XCTAssertEqual(only.agreement.total, 1, "the count is still honest")
    }

    func testAReportableRateIsPresent() throws {
        let items = (0..<12).map { item(checkIn: "c\($0)") }
        let labels = (0..<12).map {
            label("c\($0)", person: $0 < 9 ? .improved : .unchanged, model: .improved)
        }

        let record = JudgeRecordExport.build(items: items, labels: labels, at: exportedAt)
        let only = try XCTUnwrap(record.instruments.first)

        XCTAssertTrue(only.agreement.reportable)
        XCTAssertEqual(only.agreement.rate ?? 0, 0.75, accuracy: 0.001)
        XCTAssertEqual(only.agreement.falseChange, 3)
    }

    func testCalibrationBandsAreCarriedWithTheirOwnReportabilityFlag() throws {
        let items = (0..<12).map { item(checkIn: "c\($0)", confidence: 0.9) }
        let labels = (0..<12).map {
            label("c\($0)", person: $0 < 6 ? .improved : .unchanged, model: .improved)
        }

        let record = JudgeRecordExport.build(items: items, labels: labels, at: exportedAt)
        let calibration = try XCTUnwrap(record.instruments.first).calibration
        let top = try XCTUnwrap(calibration.last)

        XCTAssertEqual(top.total, 12)
        XCTAssertTrue(top.reportable)
        XCTAssertEqual(top.meanConfidence, 0.9, accuracy: 0.001)
        XCTAssertTrue(
            calibration.contains { $0.total == 0 && $0.reportable == false },
            "empty bands are exported too, so a reader can see where there is no data")
    }

    /// The defect this split exists to fix, as a test.
    ///
    /// Switching model halfway would previously have produced one rate that is
    /// an average of two models' agreement, weighted by however many check-ins
    /// fell either side of the switch.
    func testTwoModelsProduceTwoRecordsRatherThanOneAverage() throws {
        // Gemini: agrees every time. Claude: never.
        var labels: [JudgeLabel] = []
        var items: [JudgeReviewItem] = []
        for index in 0..<12 {
            let id = "g\(index)"
            items.append(item(checkIn: id))
            labels.append(
                JudgeLabel(
                    checkInID: id, direction: .improved, judgedDirection: .improved,
                    judgeId: "gemini:gemini-3.5-flash-lite",
                    promptVersion: JudgePrompt.version, at: exportedAt))
        }
        for index in 0..<12 {
            let id = "a\(index)"
            items.append(item(checkIn: id))
            labels.append(
                JudgeLabel(
                    checkInID: id, direction: .unchanged, judgedDirection: .improved,
                    judgeId: "anthropic:claude-sonnet-5",
                    promptVersion: JudgePrompt.version, at: exportedAt))
        }

        let record = JudgeRecordExport.build(items: items, labels: labels, at: exportedAt)

        XCTAssertEqual(record.instruments.count, 2)
        let rates = record.instruments.compactMap(\.agreement.rate).sorted()
        XCTAssertEqual(rates, [0, 1], "two instruments, two rates, neither averaged")
        XCTAssertFalse(
            rates.contains(0.5), "0.5 would be the pooled figure describing neither")
    }

    /// A prompt change makes a new instrument out of the same model.
    func testAPromptVersionBumpSplitsTheRecord() {
        let labels = [
            JudgeLabel(
                checkInID: "a", direction: .improved, judgedDirection: .improved,
                judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 1, at: exportedAt),
            JudgeLabel(
                checkInID: "b", direction: .improved, judgedDirection: .improved,
                judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 2, at: exportedAt),
        ]

        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a"), item(checkIn: "b")],
            labels: labels, at: exportedAt)

        XCTAssertEqual(record.instruments.count, 2)
        XCTAssertEqual(Set(record.instruments.map(\.promptVersion)), [1, 2])
    }

    /// A reading against a check-in that produced no verdict belongs to no
    /// instrument. Counted rather than dropped.
    func testUnattributableReadingsAreCounted() {
        let orphan = JudgeLabel(
            checkInID: "u", direction: .improved, judgedDirection: nil,
            judgeId: nil, promptVersion: JudgePrompt.version, at: exportedAt)

        let record = JudgeRecordExport.build(
            items: [item(checkIn: "u")], labels: [orphan], at: exportedAt)

        XCTAssertEqual(record.unattributableReadings, 1)
        XCTAssertTrue(record.instruments.isEmpty)
    }

    // MARK: - The file itself

    /// A single-line JSON blob is not readable, and this file is meant to be
    /// read by a person deciding whether to trust it.
    func testTheFileIsPrettyPrintedAndDiffable() throws {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a")], labels: [], at: exportedAt)
        let json = try XCTUnwrap(String(data: record.encoded(), encoding: .utf8))

        XCTAssertTrue(json.contains("\n"), "not pretty-printed")
        let keys = ["comparisons", "exportedAt", "instruments", "kind", "limitations"]
        let positions = keys.compactMap { json.range(of: "\"\($0)\"")?.lowerBound }
        XCTAssertEqual(positions, positions.sorted(), "keys are not sorted, so two exports will not diff")
    }

    func testEncodingRoundTrips() throws {
        let record = JudgeRecordExport.build(
            items: [item(checkIn: "a")],
            labels: [label("a", person: .worse, model: .improved)],
            at: exportedAt
        )

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(
            JudgeRecordExport.self, from: try record.encoded())

        XCTAssertEqual(decoded.comparisons.map(\.id), record.comparisons.map(\.id))
        XCTAssertEqual(decoded.limitations, record.limitations)
        XCTAssertEqual(decoded.comparisons[0].reading, "worse")
    }

    func testTheFileIsWrittenWithADatedName() throws {
        let record = JudgeRecordExport.build(items: [], labels: [], at: exportedAt)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = try record.write(to: directory)

        XCTAssertTrue(url.lastPathComponent.hasPrefix("axis-measurements-"))
        XCTAssertEqual(url.pathExtension, "json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testTheSummaryDescribesWhatIsInTheFile() {
        let empty = JudgeRecordExport.build(items: [], labels: [], at: exportedAt)
        XCTAssertTrue(empty.summary.contains("Nothing to export yet"), empty.summary)

        let some = JudgeRecordExport.build(
            items: [item(checkIn: "a"), item(checkIn: "b")],
            labels: [label("a", person: .improved, model: .improved)],
            at: exportedAt
        )
        XCTAssertTrue(some.summary.contains("2 comparisons"), some.summary)
        XCTAssertTrue(some.summary.contains("1 with your reading"), some.summary)
        XCTAssertTrue(some.summary.contains("No photographs"), some.summary)
    }
}
