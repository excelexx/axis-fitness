import Foundation
import XCTest

@testable import Axis

/// A model plus a prompt version is an instrument, and instruments do not pool.
///
/// This was the stated rule from the day `JudgeAgreement.partitioned` shipped —
/// documented, tested, and called by nothing. Every screen pooled. These tests
/// pin the rule at the level everything now goes through.
final class JudgeInstrumentTests: XCTestCase {

    private func label(
        _ id: String,
        judge: String? = "gemini:gemini-3.5-flash-lite",
        promptVersion: Int = 1,
        person: Direction = .improved,
        model: Direction? = .improved
    ) -> JudgeLabel {
        JudgeLabel(
            checkInID: id,
            direction: person,
            judgedDirection: model,
            judgeId: judge,
            promptVersion: promptVersion,
            at: Date()
        )
    }

    // MARK: - Identity

    func testAnInstrumentIsAModelAndAPromptVersion() {
        let v1 = JudgeInstrument(judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 1)
        let v2 = JudgeInstrument(judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 2)
        let other = JudgeInstrument(judgeId: "anthropic:claude-sonnet-5", promptVersion: 1)

        XCTAssertNotEqual(v1, v2, "a prompt change makes a new instrument")
        XCTAssertNotEqual(v1, other)
        XCTAssertEqual(
            v1, JudgeInstrument(judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 1))
    }

    /// Wire identifiers are not for reading.
    func testTheLabelUsesTheCatalogueNameWhereThereIsOne() {
        let known = JudgeInstrument(
            judgeId: JudgeProvider.gemini.defaultModel.judgeIdentifier, promptVersion: 1)

        XCTAssertEqual(known.displayName, "Gemini 3.5 Flash Lite")
        XCTAssertFalse(known.displayName.contains(":"))
    }

    /// A model retired from the catalogue still appears in an old record.
    func testARetiredModelStillReadsAsSomething() {
        let gone = JudgeInstrument(judgeId: "openai:a-model-that-was-retired", promptVersion: 1)

        XCTAssertEqual(gone.displayName, "openai:a-model-that-was-retired")
        XCTAssertFalse(gone.displayName.isEmpty)
    }

    /// On a device that has never seen a prompt change — every device today —
    /// "(prompt v1)" is noise. It becomes information the moment a second
    /// version exists, and not before.
    func testThePromptVersionIsShownOnlyWhenItIsNotTheCurrentOne() {
        let current = JudgeInstrument(
            judgeId: JudgeProvider.gemini.defaultModel.judgeIdentifier,
            promptVersion: JudgePrompt.version)
        let old = JudgeInstrument(
            judgeId: JudgeProvider.gemini.defaultModel.judgeIdentifier,
            promptVersion: JudgePrompt.version - 1)

        XCTAssertFalse(current.label().contains("prompt v"))
        XCTAssertTrue(old.label().contains("prompt v\(JudgePrompt.version - 1)"))
    }

    func testAPanelIsRecognisedAsOne() {
        let panel = JudgeInstrument(judgeId: "ensemble(a+b)", promptVersion: 1)
        let single = JudgeInstrument(judgeId: "gemini:flash", promptVersion: 1)

        XCTAssertTrue(panel.isPanel)
        XCTAssertFalse(single.isPanel)
    }

    // MARK: - Splitting

    func testLabelsSplitByModel() {
        let split = JudgeInstruments.split(labels: [
            label("a", judge: "gemini:gemini-3.5-flash-lite"),
            label("b", judge: "gemini:gemini-3.5-flash-lite"),
            label("c", judge: "anthropic:claude-sonnet-5"),
        ])

        XCTAssertEqual(split.instruments.count, 2)
        XCTAssertFalse(split.isSingleInstrument)
        XCTAssertEqual(
            split.elements(
                for: JudgeInstrument(
                    judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 1)
            ).count,
            2
        )
    }

    func testLabelsSplitByPromptVersionEvenOnOneModel() {
        let split = JudgeInstruments.split(labels: [
            label("a", promptVersion: 1),
            label("b", promptVersion: 2),
        ])

        XCTAssertEqual(split.instruments.count, 2)
    }

    func testOneModelOneVersionIsASingleInstrument() {
        let split = JudgeInstruments.split(labels: [label("a"), label("b"), label("c")])

        XCTAssertTrue(split.isSingleInstrument)
        XCTAssertNil(
            split.scopeNote(for: split.instruments[0]),
            "there is nothing to say about scope when there is only one")
    }

    /// A reading against a check-in with no verdict belongs to no instrument.
    /// Counted rather than dropped, so it is visible somewhere.
    func testALabelWithNoJudgeIsUnattributableRatherThanLost() {
        let split = JudgeInstruments.split(labels: [
            label("a"),
            label("b", judge: nil, model: nil),
        ])

        XCTAssertEqual(split.instruments.count, 1)
        XCTAssertEqual(split.unattributable, 1)
    }

    func testAnEmptyRecordSplitsToNothing() {
        let split = JudgeInstruments.split(labels: [])

        XCTAssertTrue(split.isEmpty)
        XCTAssertNil(split.primary)
        XCTAssertEqual(split.unattributable, 0)
    }

    // MARK: - Ordering and default

    /// The screen opens on the instrument with the most observations, because
    /// that is the one whose numbers are worth reading.
    func testThePrimaryInstrumentIsTheOneWithTheMostObservations() {
        let split = JudgeInstruments.split(labels: [
            label("a", judge: "anthropic:claude-sonnet-5"),
            label("b", judge: "gemini:gemini-3.5-flash-lite"),
            label("c", judge: "gemini:gemini-3.5-flash-lite"),
            label("d", judge: "gemini:gemini-3.5-flash-lite"),
        ])

        XCTAssertEqual(split.primary?.judgeId, "gemini:gemini-3.5-flash-lite")
    }

    /// A picker that reordered itself as counts changed would move under the
    /// reader's finger.
    func testInstrumentOrderIsStableAndNewestPromptVersionFirst() {
        let instruments = [
            JudgeInstrument(judgeId: "b:model", promptVersion: 1),
            JudgeInstrument(judgeId: "a:model", promptVersion: 2),
            JudgeInstrument(judgeId: "a:model", promptVersion: 1),
        ].sorted()

        XCTAssertEqual(instruments.map(\.promptVersion), [2, 1, 1])
        XCTAssertEqual(
            instruments.dropFirst().map(\.judgeId), ["a:model", "b:model"],
            "within one version, alphabetical")
    }

    // MARK: - The scope note

    /// A filtered number presented without its filter is a misleading number.
    func testTheScopeNoteNamesWhatIsExcludedAndWhy() throws {
        let split = JudgeInstruments.split(labels: [
            label("a", judge: "gemini:gemini-3.5-flash-lite"),
            label("b", judge: "anthropic:claude-sonnet-5"),
            label("c", judge: "openai:gpt-5.2"),
        ])
        let note = try XCTUnwrap(split.scopeNote(for: split.instruments[0]))

        XCTAssertTrue(note.contains("2 other instruments have"), note)
        XCTAssertTrue(note.contains("not on one scale"), note)
        XCTAssertTrue(note.contains("does not average"), note)
    }

    func testTheScopeNoteAgreesInNumber() throws {
        let split = JudgeInstruments.split(labels: [
            label("a", judge: "gemini:gemini-3.5-flash-lite"),
            label("b", judge: "anthropic:claude-sonnet-5"),
        ])
        let note = try XCTUnwrap(split.scopeNote(for: split.instruments[0]))

        XCTAssertTrue(note.contains("1 other instrument has"), note)
    }

    // MARK: - The rule, restated at the level that enforces it

    /// The defect this replaces, as a test on the underlying report.
    ///
    /// Two models, one agreeing always and one never. Pooled, the rate is 0.5 —
    /// a number describing neither, that moves when the person changes nothing
    /// but which model they use.
    func testPoolingTwoModelsProducesARateDescribingNeither() {
        var mixed: [JudgeLabel] = []
        for index in 0..<10 {
            mixed.append(
                label("g\(index)", judge: "gemini:flash", person: .improved, model: .improved))
            mixed.append(
                label(
                    "a\(index)", judge: "anthropic:sonnet", person: .unchanged,
                    model: .improved))
        }

        let pooled = JudgeAgreement.report(for: mixed)
        XCTAssertEqual(pooled.agreementRate ?? 0, 0.5, accuracy: 0.001)

        let split = JudgeInstruments.split(labels: mixed)
        let rates = split.instruments
            .map { JudgeAgreement.report(for: split.elements(for: $0)) }
            .compactMap(\.agreementRate)
            .sorted()

        XCTAssertEqual(rates, [0, 1], "split, the two instruments are unambiguous")
        XCTAssertFalse(rates.contains(0.5))
    }
}
