import Foundation
import XCTest

@testable import Axis

/// Turning a verdict into words.
///
/// The rule these all defend: Axis declines to make a claim when the evidence
/// does not support one. A confident-sounding sentence over a 0.3 confidence
/// is the single most damaging thing this app could do, because the whole
/// product is someone deciding whether something is working.
final class VerdictNarratorTests: XCTestCase {

    private func verdict(
        _ direction: Direction,
        magnitude: Magnitude? = .slight,
        confidence: Double = 0.8,
        evidence: [String] = [],
        confounds: [String] = []
    ) -> Verdict {
        Verdict(
            direction: direction,
            magnitude: direction == .unchanged || direction == .unclear ? nil : magnitude,
            confidence: confidence,
            evidence: evidence,
            confounds: confounds
        )
    }

    // MARK: - Confidence bands

    func testConfidenceBandsSplitWhereExpected() {
        XCTAssertEqual(VerdictNarrator.band(for: 0.0), .low)
        XCTAssertEqual(VerdictNarrator.band(for: 0.44), .low)
        XCTAssertEqual(VerdictNarrator.band(for: 0.45), .moderate)
        XCTAssertEqual(VerdictNarrator.band(for: 0.74), .moderate)
        XCTAssertEqual(VerdictNarrator.band(for: 0.75), .high)
        XCTAssertEqual(VerdictNarrator.band(for: 1.0), .high)
    }

    /// A number on screen invites comparison between check-ins that were never
    /// measured against each other.
    func testConfidenceIsAlwaysALabelNeverABareNumber() {
        for confidence in stride(from: 0.0, through: 1.0, by: 0.1) {
            let narration = VerdictNarrator.narrate(
                verdict(.improved, confidence: confidence),
                target: "jawline"
            )
            XCTAssertFalse(
                narration.confidenceLabel.contains(where: \.isNumber),
                "\(narration.confidenceLabel) leaks a number"
            )
        }
    }

    // MARK: - Refusing to overclaim

    func testADirectionBelowTheThresholdIsStatedAsALeanNotAResult() {
        let narration = VerdictNarrator.narrate(
            verdict(.improved, confidence: 0.3),
            target: "forehead blemishes"
        )
        XCTAssertTrue(narration.isInconclusive)
        XCTAssertTrue(
            narration.headline.lowercased().contains("possibly"),
            "got: \(narration.headline)"
        )
    }

    func testADirectionAboveTheThresholdIsStatedPlainly() {
        let narration = VerdictNarrator.narrate(
            verdict(.improved, magnitude: .noticeable, confidence: 0.85),
            target: "forehead blemishes"
        )
        XCTAssertFalse(narration.isInconclusive)
        XCTAssertTrue(narration.headline.contains("toward"), "got: \(narration.headline)")
        XCTAssertFalse(narration.headline.lowercased().contains("possibly"))
    }

    func testAnUnclearVerdictIsAlwaysInconclusiveEvenAtHighConfidence() {
        let narration = VerdictNarrator.narrate(
            verdict(.unclear, confidence: 0.95),
            target: "jawline"
        )
        XCTAssertTrue(narration.isInconclusive)
        XCTAssertEqual(narration.headline, "Not enough to tell")
    }

    /// "Unchanged" is a real answer, not a failure. Presenting it as a problem
    /// would push people toward reading noise as progress.
    func testUnchangedIsPresentedAsANormalResult() {
        let narration = VerdictNarrator.narrate(
            verdict(.unchanged, confidence: 0.8),
            target: "jawline"
        )
        XCTAssertEqual(narration.headline, "No change in jawline")
        XCTAssertNotNil(narration.detail)
        XCTAssertTrue(narration.detail!.contains("normal result"))
    }

    func testALowConfidenceUnchangedIsHedged() {
        let narration = VerdictNarrator.narrate(
            verdict(.unchanged, confidence: 0.3),
            target: "jawline"
        )
        XCTAssertTrue(narration.headline.contains("Probably"), "got: \(narration.headline)")
    }

    func testTheDirectionOfMovementIsNeverInverted() {
        let improved = VerdictNarrator.narrate(verdict(.improved, confidence: 0.9), target: "x")
        let worse = VerdictNarrator.narrate(verdict(.worse, confidence: 0.9), target: "x")

        XCTAssertTrue(improved.headline.contains("toward"))
        XCTAssertTrue(worse.headline.contains("away from"))
        XCTAssertNotEqual(improved.headline, worse.headline)
    }

    // MARK: - Magnitude

    func testMagnitudeAppearsInTheHeadlineWhenPresent() {
        for (magnitude, word) in [
            (Magnitude.slight, "Slight"), (.noticeable, "Noticeable"), (.major, "Large"),
        ] {
            let narration = VerdictNarrator.narrate(
                verdict(.improved, magnitude: magnitude, confidence: 0.9),
                target: "x"
            )
            XCTAssertTrue(
                narration.headline.hasPrefix(word),
                "expected \(word), got: \(narration.headline)"
            )
        }
    }

    func testAMissingMagnitudeStillProducesAUsableHeadline() {
        let narration = VerdictNarrator.narrate(
            Verdict(
                direction: .improved, magnitude: nil, confidence: 0.9, evidence: [], confounds: []
            ),
            target: "jawline"
        )
        XCTAssertFalse(narration.headline.isEmpty)
        XCTAssertTrue(narration.headline.contains("toward"))
    }

    // MARK: - Confounds

    func testConfoundsAreSurfacedWhenADirectionIsClaimed() {
        let narration = VerdictNarrator.narrate(
            verdict(.improved, confidence: 0.9, confounds: ["Warmer lighting"]),
            target: "x"
        )
        XCTAssertEqual(narration.confounds, ["Warmer lighting"])
        XCTAssertNotNil(narration.detail)
        XCTAssertTrue(narration.detail!.contains("how the two photos were taken"))
    }

    func testTheConfoundHeadingAgreesInNumber() {
        XCTAssertNil(VerdictNarrator.confoundsHeading(verdict(.improved)))
        XCTAssertEqual(
            VerdictNarrator.confoundsHeading(verdict(.improved, confounds: ["a"])),
            "One thing that was not change"
        )
        XCTAssertEqual(
            VerdictNarrator.confoundsHeading(verdict(.improved, confounds: ["a", "b"])),
            "2 things that were not change"
        )
    }

    func testAnUnclearVerdictExplainsItselfDifferentlyWithAndWithoutConfounds() {
        let bare = VerdictNarrator.narrate(verdict(.unclear), target: "x")
        let withConfounds = VerdictNarrator.narrate(
            verdict(.unclear, confounds: ["Different angle"]),
            target: "x"
        )
        XCTAssertNotEqual(bare.detail, withConfounds.detail)
        XCTAssertTrue(bare.detail!.contains("not comparable enough"))
    }

    func testEvidenceHeadingOnlyAppearsWhenThereIsEvidence() {
        XCTAssertNil(VerdictNarrator.evidenceHeading(verdict(.improved)))
        XCTAssertNotNil(VerdictNarrator.evidenceHeading(verdict(.improved, evidence: ["clearer"])))
    }

    // MARK: - Summary line

    func testTheSummaryLineCarriesBothTheClaimAndItsCertainty() {
        let line = VerdictNarrator.summaryLine(
            verdict(.improved, magnitude: .noticeable, confidence: 0.9),
            target: "jawline"
        )
        XCTAssertTrue(line.contains("toward"))
        XCTAssertTrue(line.contains("high confidence"))
    }

    // MARK: - Unjudged check-ins

    func testAnUnjudgedCheckInKeepsTheSpecificReasonWhenThereIsOne() {
        XCTAssertEqual(
            VerdictNarrator.unjudgedExplanation("No Google Gemini key set yet."),
            "No Google Gemini key set yet."
        )
    }

    func testAnUnjudgedCheckInFallsBackToSomethingRatherThanBlank() {
        XCTAssertFalse(VerdictNarrator.unjudgedExplanation(nil).isEmpty)
        XCTAssertFalse(VerdictNarrator.unjudgedExplanation("").isEmpty)
    }

    // MARK: - Nothing is ever empty

    /// A blank headline would render as an empty card, which reads as a bug
    /// rather than as an answer.
    func testEveryCombinationProducesANonEmptyHeadlineAndLabel() {
        for direction in [Direction.improved, .worse, .unchanged, .unclear] {
            for magnitude in [Magnitude.slight, .noticeable, .major] {
                for confidence in [0.0, 0.3, 0.5, 0.8, 1.0] {
                    let narration = VerdictNarrator.narrate(
                        verdict(direction, magnitude: magnitude, confidence: confidence),
                        target: "the tracked thing"
                    )
                    XCTAssertFalse(
                        narration.headline.isEmpty,
                        "\(direction) \(magnitude) \(confidence) produced no headline"
                    )
                    XCTAssertFalse(narration.confidenceLabel.isEmpty)
                }
            }
        }
    }

    func testAnEmptyTargetDoesNotProduceAMalformedSentence() {
        let narration = VerdictNarrator.narrate(verdict(.unchanged, confidence: 0.9), target: "  ")
        XCTAssertFalse(narration.headline.hasSuffix("  "))
        XCTAssertFalse(narration.headline.isEmpty)
    }
}

/// Narration when more than one model answered.
///
/// The single-model wording was written before panels existed and is still
/// correct for a single model — the point of these tests is that adding a panel
/// did not quietly change what a solo verdict reads like, and that a split
/// panel says something more specific than the generic hedge.
final class PanelNarrationTests: XCTestCase {

    private func verdict(
        _ direction: Direction,
        confidence: Double = 0.8,
        magnitude: Magnitude? = .slight,
        confounds: [String] = []
    ) -> Verdict {
        Verdict(
            direction: direction,
            magnitude: magnitude,
            confidence: confidence,
            evidence: [],
            confounds: confounds
        )
    }

    private func consensus(
        _ direction: Direction,
        responded: Int,
        agreeing: Int
    ) -> EnsembleJudge.Consensus {
        EnsembleJudge.Consensus(
            verdict: verdict(direction),
            opinions: (0..<responded).map { index in
                .init(
                    judgeId: "judge-\(index)",
                    verdict: verdict(index < agreeing ? direction : .unchanged),
                    failure: nil
                )
            },
            responded: responded,
            agreeing: agreeing
        )
    }

    // MARK: - Nothing changes for a single model

    func testASoloVerdictNarratesExactlyAsItDidBefore() {
        let solo = verdict(.improved, confidence: 0.82, magnitude: .noticeable)

        let without = VerdictNarrator.narrate(solo, target: "Left cheek")
        let withOne = VerdictNarrator.narrate(
            solo, target: "Left cheek", consensus: consensus(.improved, responded: 1, agreeing: 1))

        XCTAssertEqual(without.headline, withOne.headline)
        XCTAssertEqual(without.detail, withOne.detail)
    }

    /// Nobody should read "1 model answered" on every check-in to learn nothing.
    func testASingleModelGetsNoProvenanceLine() {
        let narration = VerdictNarrator.narrate(
            verdict(.improved),
            target: "Left cheek",
            consensus: consensus(.improved, responded: 1, agreeing: 1)
        )

        XCTAssertNil(narration.provenance)
    }

    func testNoConsensusAtAllGetsNoProvenanceLine() {
        XCTAssertNil(VerdictNarrator.narrate(verdict(.improved), target: "Chin").provenance)
    }

    // MARK: - A panel that agreed

    func testAnAgreeingPanelSaysSoWithoutChangingTheHeadline() {
        let solo = VerdictNarrator.narrate(verdict(.improved), target: "Left cheek")
        let panel = VerdictNarrator.narrate(
            verdict(.improved),
            target: "Left cheek",
            consensus: consensus(.improved, responded: 3, agreeing: 3)
        )

        XCTAssertEqual(
            panel.headline, solo.headline,
            "agreement does not change what was found, only who found it")
        XCTAssertEqual(panel.provenance, "All 3 models agreed.")
    }

    func testTwoAgreeingModelsReadAsBothRatherThanAllTwo() {
        let narration = VerdictNarrator.narrate(
            verdict(.improved),
            target: "Left cheek",
            consensus: consensus(.improved, responded: 2, agreeing: 2)
        )

        XCTAssertEqual(narration.provenance, "Both models agreed.")
    }

    // MARK: - A panel that split

    /// "Not enough to tell" reads as a property of the photographs — too dark,
    /// nothing to go on. A split panel means the photographs were legible and
    /// the models read them differently, which is a different fact.
    func testASplitPanelSaysTheModelsDisagreedRatherThanHedgingGenerically() {
        let narration = VerdictNarrator.narrate(
            verdict(.unclear, confidence: 0.25, magnitude: nil),
            target: "Left cheek",
            consensus: consensus(.unclear, responded: 2, agreeing: 1)
        )

        XCTAssertEqual(narration.headline, "The models disagreed")
        XCTAssertNotEqual(narration.headline, "Not enough to tell")
        XCTAssertTrue(narration.isInconclusive)
    }

    func testASplitPanelExplainsThatDisagreementIsTheMechanismWorking() {
        let narration = VerdictNarrator.narrate(
            verdict(.unclear, confidence: 0.25, magnitude: nil),
            target: "Left cheek",
            consensus: consensus(.unclear, responded: 3, agreeing: 1)
        )

        let detail = try? XCTUnwrap(narration.detail)
        XCTAssertTrue(detail?.contains("same two photos") ?? false, detail ?? "nil")
        XCTAssertTrue(detail?.contains("not a failure") ?? false, detail ?? "nil")
    }

    /// An unclear verdict from a *unanimous* panel is not a disagreement — all
    /// the models said unclear. The generic wording is right there.
    func testAUnanimousUnclearKeepsTheOriginalWording() {
        let narration = VerdictNarrator.narrate(
            verdict(.unclear, confidence: 0.3, magnitude: nil),
            target: "Left cheek",
            consensus: consensus(.unclear, responded: 3, agreeing: 3)
        )

        XCTAssertEqual(narration.headline, "Not enough to tell")
        XCTAssertEqual(narration.provenance, "All 3 models agreed.")
    }

    // MARK: - The two lines qualify different things

    /// `detail` is about the photographs; `provenance` is about the instrument.
    /// A surface with room for one shows `detail`.
    func testProvenanceAndDetailAreSeparateLines() {
        let narration = VerdictNarrator.narrate(
            verdict(.improved, confounds: ["Lighting differs"]),
            target: "Left cheek",
            consensus: consensus(.improved, responded: 3, agreeing: 2)
        )

        XCTAssertNotNil(narration.detail)
        XCTAssertNotNil(narration.provenance)
        XCTAssertNotEqual(narration.detail, narration.provenance)
        XCTAssertFalse(
            narration.detail?.contains("models") ?? false,
            "the detail line is about the photos, not about who looked at them")
    }
}
