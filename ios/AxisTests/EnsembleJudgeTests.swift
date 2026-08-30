import Foundation
import XCTest

@testable import Axis

/// A judge that answers from a script, with no network at all.
///
/// The panel's behaviour is entirely a function of what its members return, so
/// these tests never touch a transport. That is deliberate: a test that has to
/// stand up three HTTP stubs to check a tie-breaking rule is testing the stubs.
private struct StubJudge: VisualJudge {
    let id: String
    var verdict: Verdict?
    var error: Error?
    /// Seconds to wait before answering. Used to prove the members run
    /// concurrently rather than one after another.
    var delay: Duration = .zero

    func compare(_ request: CompareRequest) async throws -> Verdict {
        if delay > .zero { try await Task.sleep(for: delay) }
        if let error { throw error }
        guard let verdict else {
            throw JudgeError.malformed("stub with neither verdict nor error")
        }
        return verdict
    }
}

private func verdict(
    _ direction: Direction,
    confidence: Double = 0.8,
    magnitude: Magnitude? = .slight,
    evidence: [String] = [],
    confounds: [String] = []
) -> Verdict {
    Verdict(
        direction: direction,
        magnitude: magnitude,
        confidence: confidence,
        evidence: evidence,
        confounds: confounds
    )
}

private let anyRequest = CompareRequest(
    baselineJPEG: Data("a".utf8),
    currentJPEG: Data("b".utf8),
    target: "Left cheek",
    goal: .decrease,
    daysApart: 21
)

final class EnsembleCombiningTests: XCTestCase {

    // MARK: - Majority

    func testAMajorityCarriesItsDirection() {
        let combined = EnsembleJudge.combine([
            verdict(.improved), verdict(.improved), verdict(.unchanged),
        ])

        XCTAssertEqual(combined.verdict.direction, .improved)
        XCTAssertEqual(combined.agreeing, 2)
    }

    /// Two models saying opposite things is not an average of the two. It is
    /// the absence of an answer, and reporting a direction would invent one.
    func testASplitPanelReportsUnclearRatherThanSplittingTheDifference() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, confidence: 0.9), verdict(.worse, confidence: 0.9),
        ])

        XCTAssertEqual(combined.verdict.direction, .unclear)
        XCTAssertNil(combined.verdict.magnitude, "a direction nobody agreed on has no size")
    }

    func testAThreeWaySplitIsAlsoUnclear() {
        let combined = EnsembleJudge.combine([
            verdict(.improved), verdict(.worse), verdict(.unchanged),
        ])

        XCTAssertEqual(combined.verdict.direction, .unclear)
        XCTAssertEqual(combined.agreeing, 1)
    }

    /// The measured failure, run through the panel.
    ///
    /// The trials found a model returning a confident `improved` on a pair
    /// where only the exposure changed, having named the lighting difference in
    /// its own answer. This is that case with two colleagues who read it
    /// correctly.
    func testTheMeasuredFalsePositiveIsOutvoted() {
        let combined = EnsembleJudge.combine([
            verdict(
                .improved, confidence: 0.85,
                confounds: ["Lighting differs noticeably between the two photos"]),
            verdict(.unchanged, confidence: 0.7, magnitude: nil, confounds: ["Brighter"]),
            verdict(.unchanged, confidence: 0.6, magnitude: nil),
        ])

        XCTAssertEqual(combined.verdict.direction, .unchanged)
        XCTAssertTrue(
            combined.verdict.confounds.contains {
                $0.lowercased().contains("lighting")
            },
            "the outvoted model's confound is still a confound")
    }

    // MARK: - Confidence

    /// The asymmetry the panel is built on: agreement may lower a claim, never
    /// raise one.
    func testAgreementNeverRaisesConfidenceAboveTheMostCautiousMember() {
        for count in 2...5 {
            let verdicts = Array(repeating: verdict(.improved, confidence: 0.6), count: count)
            let combined = EnsembleJudge.combine(verdicts)

            XCTAssertLessThanOrEqual(
                combined.verdict.confidence, 0.6,
                """
                \(count) models agreeing at 0.6 produced \(combined.verdict.confidence). \
                Models trained on overlapping data fail together; agreement is not \
                evidence the shared answer is right.
                """
            )
        }
    }

    /// A mean would report a confidence neither model held.
    func testConfidenceTakesTheLowestRatherThanTheMean() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, confidence: 0.9), verdict(.improved, confidence: 0.3),
        ])

        XCTAssertLessThanOrEqual(combined.verdict.confidence, 0.3)
        XCTAssertNotEqual(combined.verdict.confidence, 0.6, accuracy: 0.001)
    }

    func testADissentingVoteLowersConfidence() {
        let unanimous = EnsembleJudge.combine([
            verdict(.improved, confidence: 0.8),
            verdict(.improved, confidence: 0.8),
            verdict(.improved, confidence: 0.8),
        ])
        let contested = EnsembleJudge.combine([
            verdict(.improved, confidence: 0.8),
            verdict(.improved, confidence: 0.8),
            verdict(.unchanged, confidence: 0.8),
        ])

        XCTAssertLessThan(contested.verdict.confidence, unanimous.verdict.confidence)
    }

    /// The rule that makes a split panel useful rather than merely noisy: it
    /// can never produce a sentence that states a direction.
    func testASplitPanelCannotProduceAStatableClaim() {
        for confidence in [0.5, 0.7, 0.9, 1.0] {
            let combined = EnsembleJudge.combine([
                verdict(.improved, confidence: confidence),
                verdict(.worse, confidence: confidence),
            ])

            XCTAssertLessThan(
                combined.verdict.confidence, VerdictNarrator.statableThreshold,
                "a split at \(confidence) must stay below the threshold for stating a claim")

            let narrated = VerdictNarrator.narrate(combined.verdict, target: "Left cheek")
            XCTAssertFalse(
                narrated.headline.lowercased().contains("improve"),
                narrated.headline)
        }
    }

    func testConfidenceStaysWithinZeroAndOne() {
        for confidence in [0.0, 0.5, 1.0] {
            let combined = EnsembleJudge.combine([
                verdict(.improved, confidence: confidence),
                verdict(.improved, confidence: confidence),
            ])
            XCTAssertGreaterThanOrEqual(combined.verdict.confidence, 0)
            XCTAssertLessThanOrEqual(combined.verdict.confidence, 1)
        }
    }

    // MARK: - Magnitude

    func testMagnitudeIsTheMostCautiousTheAgreeingModelsNamed() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, magnitude: .major),
            verdict(.improved, magnitude: .slight),
            verdict(.improved, magnitude: .noticeable),
        ])

        XCTAssertEqual(
            combined.verdict.magnitude, .slight,
            "slight is the claim all three support")
    }

    /// Declining to name a magnitude is a position — the model did not see
    /// enough to size the change — and inventing one on its behalf overstates
    /// the panel.
    func testOneModelDecliningToSizeTheChangeLeavesThePanelWithoutAMagnitude() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, magnitude: .noticeable),
            verdict(.improved, magnitude: nil),
        ])

        XCTAssertNil(combined.verdict.magnitude)
    }

    // MARK: - Evidence and confounds

    /// Intersecting would mean the panel reports fewer caveats than its most
    /// careful member — the opposite of what a panel is for.
    func testConfoundsAreUnionedNotIntersected() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, confounds: ["Lighting differs"]),
            verdict(.improved, confounds: ["Head is turned"]),
        ])

        XCTAssertEqual(combined.verdict.confounds.count, 2)
        XCTAssertTrue(combined.verdict.confounds.contains("Lighting differs"))
        XCTAssertTrue(combined.verdict.confounds.contains("Head is turned"))
    }

    /// Two models describing one observation should read as one finding.
    func testNearlyIdenticalObservationsAreListedOnce() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, evidence: ["Redness reduced on the cheek"]),
            verdict(.improved, evidence: ["redness reduced on the cheek."]),
            verdict(.improved, evidence: ["  "]),
        ])

        XCTAssertEqual(combined.verdict.evidence, ["Redness reduced on the cheek"])
    }

    /// Evidence comes from every model, including outvoted ones. What a
    /// dissenting model saw is still an observation about the photographs.
    func testEvidenceFromAnOutvotedModelIsKept() {
        let combined = EnsembleJudge.combine([
            verdict(.improved, evidence: ["Redness reduced"]),
            verdict(.improved, evidence: ["Tone more even"]),
            verdict(.worse, evidence: ["A new mark near the jaw"]),
        ])

        XCTAssertTrue(combined.verdict.evidence.contains("A new mark near the jaw"))
    }

    // MARK: - Determinism

    /// The same panel must not report two different answers on two runs.
    func testAnExactTieIsBrokenTheSameWayEveryTime() {
        let verdicts = [verdict(.improved), verdict(.unchanged)]
        let answers = (0..<25).map { _ in EnsembleJudge.combine(verdicts).verdict.direction }

        XCTAssertEqual(Set(answers).count, 1, "a tie resolved by dictionary order is a bug")
        XCTAssertEqual(
            answers[0], .unclear,
            "and an even split is unclear regardless of which directions split it")
    }

    func testASingleVerdictPassesThroughUnchanged() {
        let only = verdict(.improved, confidence: 0.77, magnitude: .noticeable)
        let combined = EnsembleJudge.combine([only])

        XCTAssertEqual(combined.verdict.direction, .improved)
        XCTAssertEqual(combined.verdict.magnitude, .noticeable)
        XCTAssertEqual(combined.verdict.confidence, 0.77, accuracy: 0.001)
    }
}

final class EnsembleJudgeTests: XCTestCase {

    // MARK: - Identity

    /// A cached verdict from a two-model panel must never be served to a
    /// three-model one.
    func testThePanelIdentifierNamesItsMembers() {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "gemini:flash", verdict: verdict(.improved)),
            StubJudge(id: "openai:gpt", verdict: verdict(.improved)),
        ])

        XCTAssertTrue(panel.id.contains("gemini:flash"))
        XCTAssertTrue(panel.id.contains("openai:gpt"))
        XCTAssertNotEqual(
            panel.id,
            EnsembleJudge(members: Array(panel.members.prefix(1))).id)
    }

    /// The order members were configured in is not part of what the panel is.
    func testThePanelIdentifierDoesNotDependOnMemberOrder() {
        let a = StubJudge(id: "a", verdict: verdict(.improved))
        let b = StubJudge(id: "b", verdict: verdict(.improved))

        XCTAssertEqual(
            EnsembleJudge(members: [a, b]).id,
            EnsembleJudge(members: [b, a]).id)
    }

    // MARK: - Running

    func testEveryMemberIsAskedAndTheResultsAreCombined() async throws {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "a", verdict: verdict(.improved, confidence: 0.9)),
            StubJudge(id: "b", verdict: verdict(.improved, confidence: 0.6)),
            StubJudge(id: "c", verdict: verdict(.unchanged, confidence: 0.8)),
        ])

        let consensus = try await panel.consensus(anyRequest)

        XCTAssertEqual(consensus.responded, 3)
        XCTAssertEqual(consensus.agreeing, 2)
        XCTAssertEqual(consensus.verdict.direction, .improved)
        XCTAssertFalse(consensus.isUnanimous)
        XCTAssertEqual(consensus.summary, "2 of 3 models agreed; 1 did not.")
    }

    /// The panel's whole value is not depending on any one model, so one
    /// provider being down should cost a vote rather than the comparison.
    func testAFailedMemberCostsAVoteRatherThanTheComparison() async throws {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "a", verdict: verdict(.improved)),
            StubJudge(id: "b", verdict: verdict(.improved)),
            StubJudge(id: "c", verdict: nil, error: JudgeError.busy("Rate limited")),
        ])

        let consensus = try await panel.consensus(anyRequest)

        XCTAssertEqual(consensus.responded, 2)
        XCTAssertEqual(consensus.verdict.direction, .improved)
        XCTAssertEqual(consensus.opinions.count, 3, "the failure is still reported")
        XCTAssertNotNil(consensus.opinions.first { $0.judgeId == "c" }?.failure)
    }

    /// Treating a timeout as a dissenting vote would let a flaky network
    /// manufacture uncertainty.
    func testAFailureIsNotCountedAsDisagreement() async throws {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "a", verdict: verdict(.improved)),
            StubJudge(id: "b", verdict: verdict(.improved)),
            StubJudge(id: "c", verdict: nil, error: JudgeError.busy("Rate limited")),
        ])

        let consensus = try await panel.consensus(anyRequest)

        XCTAssertTrue(consensus.isUnanimous)
        XCTAssertEqual(consensus.dissented, 0)
        XCTAssertEqual(consensus.summary, "Both models agreed.")
    }

    /// One survivor is a single model's verdict. Dressing it up as a consensus
    /// would overstate what happened.
    func testOneSurvivorIsReturnedAsItselfRatherThanAsAConsensus() async throws {
        let alone = verdict(.improved, confidence: 0.9, magnitude: .major)
        let panel = EnsembleJudge(members: [
            StubJudge(id: "a", verdict: alone),
            StubJudge(id: "b", verdict: nil, error: JudgeError.busy("Down")),
        ])

        let consensus = try await panel.consensus(anyRequest)

        XCTAssertEqual(consensus.responded, 1)
        XCTAssertEqual(consensus.verdict, alone, "unmodified — no share, no floor")
        XCTAssertEqual(consensus.summary, "One model answered.")
    }

    /// "The panel produced nothing" tells a person nothing they can act on;
    /// "No OpenAI key set yet" does.
    func testTotalFailureSurfacesARealReason() async {
        let panel = EnsembleJudge(members: [
            StubJudge(
                id: "a", verdict: nil,
                error: JudgeFactory.Unavailable.noKey(.openAI)),
            StubJudge(id: "b", verdict: nil, error: JudgeError.busy("Rate limited")),
        ])

        do {
            _ = try await panel.consensus(anyRequest)
            XCTFail("expected a throw")
        } catch let error as JudgeError {
            guard case .refused(let message) = error else {
                return XCTFail("expected .refused, got \(error)")
            }
            XCTAssertFalse(message.isEmpty)
            XCTAssertNotEqual(message, "None of the models could be reached.")
        } catch {
            XCTFail("expected a JudgeError, got \(error)")
        }
    }

    func testAnEmptyPanelRefusesRatherThanCrashing() async {
        let panel = EnsembleJudge(members: [])

        do {
            _ = try await panel.consensus(anyRequest)
            XCTFail("expected a throw")
        } catch {
            XCTAssertTrue(error is JudgeError)
        }
    }

    /// Wall clock is the slowest member, not the sum. Three sequential calls
    /// to models that take a second each would make a check-in take three.
    func testMembersRunConcurrently() async throws {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "a", verdict: verdict(.improved), delay: .milliseconds(300)),
            StubJudge(id: "b", verdict: verdict(.improved), delay: .milliseconds(300)),
            StubJudge(id: "c", verdict: verdict(.improved), delay: .milliseconds(300)),
        ])

        let started = ContinuousClock.now
        _ = try await panel.consensus(anyRequest)
        let elapsed = ContinuousClock.now - started

        XCTAssertLessThan(
            elapsed, .milliseconds(750),
            "three 300ms members took \(elapsed); sequentially that would be 900ms")
    }

    /// The task group yields in completion order, which is a race. The report
    /// has to be stable or the same three verdicts render differently each run.
    func testTheReportIsOrderedDeterministically() async throws {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "c", verdict: verdict(.improved), delay: .milliseconds(1)),
            StubJudge(id: "a", verdict: verdict(.improved), delay: .milliseconds(60)),
            StubJudge(id: "b", verdict: verdict(.improved), delay: .milliseconds(30)),
        ])

        let consensus = try await panel.consensus(anyRequest)

        XCTAssertEqual(consensus.opinions.map(\.judgeId), ["a", "b", "c"])
    }

    // MARK: - Transparency

    /// Reporting one call to one provider while three go out to three would be
    /// a defensible approximation and a misleading one.
    func testThePanelDoesNotReportASingleOutboundRequest() throws {
        let panel = EnsembleJudge(members: [
            StubJudge(id: "a", verdict: verdict(.improved)),
            StubJudge(id: "b", verdict: verdict(.improved)),
        ])

        XCTAssertNil(try panel.outboundRequest(for: anyRequest))
    }
}

/// A judge's identifier and its catalogue entry have to agree, or a record
/// filed under one is read back under the other.
///
/// This is not a hypothetical tidy-up. `JudgeProvider.openAI.rawValue` is
/// `"openAI"` and every OpenAI judge has always reported `"openai:"`. Nothing
/// noticed until the panel screen tried to reconstruct a panel's identifier
/// from catalogue entries to look up its record — which would have shown an
/// empty history forever, with nothing on screen to indicate why.
final class JudgeIdentifierAgreementTests: XCTestCase {

    /// The guard. Builds a real judge for every catalogue entry and compares
    /// what it calls itself against what the entry predicts.
    func testEveryCatalogueEntryPredictsItsJudgesIdentifier() {
        for model in JudgeModel.catalogue {
            let judge: VisualJudge
            switch model.provider {
            case .gemini: judge = GeminiJudge(apiKey: "k", model: model.identifier)
            case .openAI: judge = OpenAIJudge(apiKey: "k", model: model.identifier)
            case .anthropic: judge = ClaudeJudge(apiKey: "k", model: model.identifier)
            }

            XCTAssertEqual(
                judge.id, model.judgeIdentifier,
                """
                \(model.displayName): the judge reports \(judge.id) but the catalogue \
                predicts \(model.judgeIdentifier). Anything keyed on one and looked up \
                by the other silently finds nothing.
                """
            )
        }
    }

    /// The case that hid the bug: for two of three providers the two spellings
    /// happen to coincide, so a test over one provider would have passed.
    func testTheCatalogueKeyAndTheJudgeIdentifierGenuinelyDiffer() {
        let openAI = JudgeProvider.openAI.defaultModel

        XCTAssertNotEqual(
            openAI.id, openAI.judgeIdentifier,
            "if these ever become equal, this test is no longer guarding anything")
        XCTAssertEqual(JudgeProvider.gemini.defaultModel.id, JudgeProvider.gemini.defaultModel.judgeIdentifier)
    }

    /// A panel's identifier reconstructed from catalogue entries must equal the
    /// one the built panel reports, or the record is written and read under
    /// different names.
    func testAReconstructedPanelIdentifierMatchesTheRealOne() {
        let models = [
            JudgeProvider.openAI.defaultModel,
            JudgeProvider.gemini.defaultModel,
        ]
        let built = EnsembleJudge(members: [
            OpenAIJudge(apiKey: "k", model: models[0].identifier),
            GeminiJudge(apiKey: "k", model: models[1].identifier),
        ])

        XCTAssertEqual(EnsembleJudge.panelIdentifier(for: models), built.id)
    }

    func testTheReconstructedIdentifierIgnoresTheOrderModelsWereListedIn() {
        let models = [
            JudgeProvider.anthropic.defaultModel,
            JudgeProvider.gemini.defaultModel,
        ]

        XCTAssertEqual(
            EnsembleJudge.panelIdentifier(for: models),
            EnsembleJudge.panelIdentifier(for: models.reversed()))
    }
}
