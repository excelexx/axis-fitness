import Foundation
import XCTest

@testable import Axis

/// The question corpus, its compiler, and the refusal list.
///
/// The corpus is generated from
/// `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §3 rather than retyped,
/// so these assert the **transcription** as well as the behaviour — a generator
/// bug would be invisible by inspection across 172 rows.
///
/// The refusals carry the most weight. The dossier's finding is that
/// signal-to-noise is "the only field that determines whether the product should
/// answer", and 26 of 172 questions must be refused. A compiler that answers
/// them is not slightly wrong; it is reporting measurements that do not exist.
final class QuestionCorpusTests: XCTestCase {

    // MARK: - Transcription

    func testTheCorpusIsComplete() {
        XCTAssertEqual(QuestionCorpus.all.count, 172)
        XCTAssertEqual(Set(QuestionCorpus.all.map(\.id)).count, 172)
        XCTAssertTrue(QuestionCorpus.all.allSatisfy {
            !$0.text.isEmpty && !$0.target.isEmpty
        })
    }

    /// Distributions from the dossier's own table — the cheapest check that the
    /// generator dropped or duplicated nothing.
    func testDistributionsMatchTheDossier() {
        let snr = QuestionCorpus.distribution(\.signalToNoise)
        XCTAssertEqual(snr[.detectable], 67)
        XCTAssertEqual(snr[.marginal], 79)
        XCTAssertEqual(snr[.undetectable], 26)

        let stationarity = QuestionCorpus.distribution(\.stationarity)
        XCTAssertEqual(stationarity[.globalShape], 71)
        XCTAssertEqual(stationarity[.persistent], 47)
        XCTAssertEqual(stationarity[.ephemeral], 31)
        XCTAssertEqual(stationarity[.distributional], 14)
        XCTAssertEqual(stationarity[.recurrentAtSite], 6)
        XCTAssertEqual(stationarity[.migratory], 3)
    }

    /// The axis the dossier calls MVP-defining: 114 of 172 are scale-free and
    /// only 4 need true metric scale, which is why the metric-scale problem was
    /// deprioritised.
    func testOnlyFourQuestionsNeedTrueMetricScale() {
        let scale = QuestionCorpus.distribution(\.scale)
        XCTAssertEqual(scale[.metricScale], 4)
        XCTAssertEqual(scale[.scaleFree], 114)
    }

    /// STATE.md: "the question corpus is 164/172 invented rather than sampled
    /// from real users". Any roadmap weighted by it inherits that.
    func testTheObservedFractionIsSmallAndTheCorpusSaysSo() {
        XCTAssertLessThan(QuestionCorpus.observedFraction, 0.06)
    }

    // MARK: - Lexicon

    /// Keyword ordering is the most likely bug in the lexicon and it fails
    /// silently by mapping a question to the wrong anatomy.
    func testSpecificAnatomyKeywordsBeatGeneralOnes() throws {
        let eyeBags = try XCTUnwrap(QuestionCorpus.question(id: "A01"))
        XCTAssertEqual(QuestionLexicon.anatomy(for: eyeBags), .infraorbital)

        let hooded = try XCTUnwrap(QuestionCorpus.question(id: "A06"))
        XCTAssertEqual(QuestionLexicon.anatomy(for: hooded), .upperEyelid)
    }

    /// A composite target must beat its own components: "shoulder-to-waist"
    /// contains both "shoulder" and "waist" and is about neither.
    func testCompositeTargetsBeatTheirComponents() throws {
        let ratio = try XCTUnwrap(QuestionCorpus.question(id: "F02"))
        XCTAssertEqual(QuestionLexicon.anatomy(for: ratio), .silhouette)
    }

    /// Not zero, and it should not be. Some rows are genuinely undirected —
    /// "just tell me if anything about me is changing" — and forcing them onto
    /// an anatomy would be a worse answer than admitting they have none.
    func testFewRowsFailToResolveToAnAnatomy() {
        let unmatched = QuestionCorpus.all.filter { !QuestionLexicon.anatomyMatched(for: $0) }
        XCTAssertLessThanOrEqual(unmatched.count, 8,
                                 unmatched.map(\.id).joined(separator: ","))
    }

    /// The compiler must never emit a record the vault would refuse.
    func testEveryCompiledMeasurandSatisfiesTheSchema() {
        for question in QuestionCorpus.all {
            for measurand in QuestionCompiler.measurands(for: question) {
                XCTAssertTrue(measurand.isValid,
                              "\(question.id): \(measurand.validate())")
            }
        }
    }

    /// A scale-free question does not measure a length, it measures a *ratio*
    /// of lengths. This is the one place the SF/SN/MS axis changes the shape of
    /// the record rather than just its units.
    func testScaleFreeDimensionalPropertiesBecomeRatios() throws {
        let bilateralArm = try XCTUnwrap(QuestionCorpus.question(id: "F03"))
        XCTAssertEqual(bilateralArm.scale, .scaleFree)
        XCTAssertEqual(QuestionLexicon.recordedProperty(for: bilateralArm), .ratio)
    }

    // MARK: - Refusals

    func testEveryUndetectableQuestionIsRefused() {
        for question in QuestionCorpus.undetectable {
            XCTAssertNotNil(Refusal.reason(for: question), question.id)
        }
    }

    func testTheCompilerNeverPlansAnUndetectableQuestion() {
        for question in QuestionCorpus.undetectable {
            if case .plan = QuestionCompiler.compile(question) {
                XCTFail("planned an undetectable question: \(question.id)")
            }
        }
    }

    /// The claim is that a medical-device question is never answered -- not that
    /// it is always refused on the regulatory ground.
    ///
    /// `Refusal.reason(for:)` is ordered safety, then legality, then physics,
    /// and says why: the safety ground is the one that does not change if the
    /// instrument improves. K01-K04 are paediatric and high-risk as well as
    /// medical-device, so they refuse as `harmfulToAnswer`, which also withholds
    /// the explanation rather than inviting a rephrasing. Asserting
    /// `.medicalClaim` for every row demanded the weaker of the two grounds for
    /// questions about imaging a child.
    func testMedicalDeviceQuestionsAreRefused() {
        for question in QuestionCorpus.all where question.regulatory == .medicalDevice {
            guard let reason = Refusal.reason(for: question) else {
                XCTFail("answered a medical-device question: \(question.id)")
                continue
            }
            XCTAssertTrue(
                reason == .medicalClaim || reason == .harmfulToAnswer,
                "\(question.id) refused as \(reason), which is neither ground "
                    + "that may stand in for a medical claim")
        }
    }

    /// The precedence itself, so that reordering `reason(for:)` is a test
    /// failure rather than a silently gentler refusal on a child's photograph.
    func testASafetyGroundOutranksTheRegulatoryOne() {
        let both = QuestionCorpus.all.filter {
            $0.regulatory == .medicalDevice && $0.safety == .highRisk
                && $0.domain == .paediatric
        }
        XCTAssertFalse(both.isEmpty, "the corpus no longer exercises the overlap")
        for question in both {
            XCTAssertEqual(Refusal.reason(for: question), .harmfulToAnswer, question.id)
        }
    }

    /// The one row that does not fit the imaging stack and is still answerable:
    /// speaking F0 falls about 33 Hz over three months on testosterone. A
    /// camera-shaped product would refuse it by reflex.
    func testTheNonImagingQuestionIsNotRefusedForBeingInvisible() throws {
        let voice = try XCTUnwrap(QuestionCorpus.question(id: "T05"))
        XCTAssertEqual(voice.dimensionality, .nonImaging)
        XCTAssertNotEqual(Refusal.reason(for: voice), .notVisible)
    }

    /// A bare refusal teaches nothing and gets retried. Every refusal offers a
    /// redirect — except safety refusals, where offering an alternative invites
    /// the negotiation the refusal exists to avoid.
    func testEveryRefusalRedirectsExceptOnSafety() {
        for (question, reason) in Refusal.all() {
            let response = Refusal.response(for: question)
            if reason == .harmfulToAnswer {
                XCTAssertNil(response?.insteadQuestionID, question.id)
                XCTAssertNil(response?.detail, question.id)
            } else {
                XCTAssertNotNil(response?.insteadQuestionID, question.id)
            }
        }
    }

    func testARedirectIsItselfAnswerableAndNoMoreEffort() throws {
        for (question, _) in Refusal.all() {
            guard let targetID = Refusal.response(for: question)?.insteadQuestionID,
                  let redirect = QuestionCorpus.question(id: targetID) else { continue }
            XCTAssertNil(Refusal.reason(for: redirect),
                         "\(question.id) redirects to refused \(redirect.id)")
            XCTAssertLessThanOrEqual(redirect.captureCost, question.captureCost, question.id)
            XCTAssertNotEqual(redirect.id, question.id)
        }
    }

    /// Reasons are about measurement physics rather than topic: "am I better
    /// looking than last year" and "did I lose muscle on my cut" are refused
    /// for entirely different reasons and need entirely different replacements.
    func testRefusalsSpanSeveralDistinctReasons() {
        XCTAssertGreaterThanOrEqual(Refusal.distribution().count, 4)
    }

    // MARK: - Compiler

    /// A protocol that varies between re-asks produces a metric that changes
    /// for reasons unrelated to the body — the one failure this product cannot
    /// survive.
    func testCompilationIsDeterministic() throws {
        let question = try XCTUnwrap(QuestionCorpus.question(id: "A02"))
        XCTAssertEqual(QuestionCompiler.plan(for: question).planHash,
                       QuestionCompiler.plan(for: question).planHash)
    }

    /// The flagship: answered from one frame, so it has no horizon at all.
    func testTheBilateralFlagshipCompilesToATwoSidedPlan() throws {
        let question = try XCTUnwrap(QuestionCorpus.question(id: "F03"))
        guard case .plan(let plan) = QuestionCompiler.compile(question) else {
            return XCTFail("expected a plan")
        }
        XCTAssertEqual(plan.measurands.count, 2)
        XCTAssertEqual(plan.measurands.first?.target.anatomy,
                       plan.measurands.last?.target.anatomy)
        XCTAssertNotEqual(plan.measurands.first?.target.laterality,
                          plan.measurands.last?.target.laterality)
        XCTAssertNil(plan.horizon)
        XCTAssertEqual(plan.output, .bilateralDifference)
    }

    /// An ordinal must never become a raw quantity, which would imply the
    /// grades can be subtracted.
    func testOrdinalQuestionsNeverYieldARawQuantity() {
        for question in QuestionCorpus.all where question.metric == .ordinalOnly {
            XCTAssertNotEqual(QuestionCompiler.output(for: question), .quantity, question.id)
        }
    }

    func testCaveatsAreAttachedWhereTheCorpusDemandsThem() {
        for question in QuestionCorpus.all {
            let caveats = QuestionCompiler.caveats(for: question)
            if question.metric == .constructed {
                XCTAssertTrue(caveats.contains(.unvalidatedMetric), question.id)
            }
            if question.stationarity == .ephemeral {
                XCTAssertTrue(caveats.contains(.diurnal), question.id)
            }
            if question.signalToNoise == .marginal {
                XCTAssertTrue(caveats.contains(.marginalSignal), question.id)
            }
        }
    }

    /// Most plans are not runnable on this build, and the type says so rather
    /// than pretending.
    func testMostPlansAreHonestlyMarkedNotYetRunnable() {
        let plans = QuestionCorpus.all.compactMap { question -> MeasurementPlan? in
            if case .plan(let plan) = QuestionCompiler.compile(question) { return plan }
            return nil
        }
        XCTAssertLessThan(plans.filter(\.isRunnable).count, plans.count)
    }

    // MARK: - Matching

    func testEveryQuestionMatchesItselfBest() {
        for question in QuestionCorpus.all {
            XCTAssertEqual(QuestionMatcher.best(question.text)?.id, question.id, question.id)
        }
    }

    /// A wrong match produces a confident measurement of the wrong thing, so
    /// there has to be a floor. Token overlap alone let a single rare word
    /// carry a match: "the weather tomorrow" found "is my swelling worse in hot
    /// weather".
    func testNonsenseDoesNotMatch() {
        for nonsense in ["what is the capital of france",
                         "zzzz qqqq wwww",
                         "how do i cancel my subscription",
                         "the weather tomorrow"] {
            XCTAssertNil(QuestionMatcher.best(nonsense), nonsense)
        }
        XCTAssertTrue(QuestionMatcher.match("").isEmpty)
    }

    func testUnrecognisedTextStillOffersSuggestions() {
        XCTAssertFalse(QuestionMatcher.suggestions(for: "my skin").isEmpty)
        if case .unrecognised = QuestionCompiler.compile(text: "what is the capital of france") {
            // Correct: reports unrecognised rather than guessing.
        } else {
            XCTFail("expected unrecognised")
        }
    }

    // MARK: - The MVP filter

    func testTheMVPFilterExcludesWhatItClaimsTo() {
        let mvp = QuestionCorpus.mvpFilter
        XCTAssertGreaterThan(mvp.count, 60)
        XCTAssertLessThan(mvp.count, QuestionCorpus.all.count)
        XCTAssertTrue(mvp.allSatisfy { $0.signalToNoise != .undetectable })
        XCTAssertTrue(mvp.allSatisfy { $0.reachability != .helper })
        XCTAssertTrue(mvp.allSatisfy { $0.scale != .metricScale })
        XCTAssertTrue(mvp.allSatisfy { $0.regulatory != .medicalDevice })
    }

    /// The dossier reports contemporaneous bilateral comparison as 18% of the
    /// corpus and the highest-leverage composition in the document.
    func testTheBilateralSetIsAroundEighteenPercent() {
        let fraction = Double(QuestionCorpus.bilateral.count) / Double(QuestionCorpus.all.count)
        XCTAssertGreaterThan(fraction, 0.10)
        XCTAssertLessThan(fraction, 0.25)
    }
}
