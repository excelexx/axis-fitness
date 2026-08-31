import XCTest
@testable import Axis

/// The eighty-four offered questions, their capability layer, and the boundary
/// between this catalogue and the refusal list.
///
/// `Tools/verify-questions.sh` runs most of these assertions without Xcode and
/// runs first. This suite exists for the two things that harness cannot reach:
/// the relationship between `QuestionCatalogue` and `RefusalCatalogue`, which
/// only holds inside the app module, and the guarantee that the whole feature
/// compiles against the real types rather than against a shim.
final class QuestionCatalogueTests: XCTestCase {

    // MARK: - The set

    func testCatalogueIsTheEightyFourMVPQuestions() {
        XCTAssertEqual(QuestionCatalogue.all.count, 84)
    }

    func testIdentifiersAreUnique() {
        let ids = QuestionCatalogue.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testEveryQuestionCarriesItsCorpusFields() {
        for question in QuestionCatalogue.all {
            XCTAssertFalse(question.question.isEmpty, question.id)
            XCTAssertFalse(question.target.isEmpty, question.id)
            XCTAssertFalse(question.horizon.isEmpty, question.id)
            XCTAssertFalse(question.primitives.isEmpty, question.id)
        }
    }

    /// The MVP predicate excludes `cap > 2` and `reach = "H"`. A row arriving
    /// that needs a studio or a second person means the generator's filter and
    /// the corpus's have come apart, which the byte-diff gate cannot see if
    /// both sides were regenerated from the same wrong rule.
    func testNothingRequiresAStudioOrAHelper() {
        for question in QuestionCatalogue.all {
            XCTAssertTrue((1...2).contains(question.captureFriction), question.id)
            XCTAssertTrue(
                question.reach == .selfCapture || question.reach == .mirror,
                question.id)
        }
    }

    // MARK: - The boundary with the refusal list

    /// The one invariant that spans both catalogues.
    ///
    /// Two screens, one offering a question and the other declining it, is
    /// worse than either alone: the person has no way to tell which is the
    /// product's actual position, and nothing in the app would report the
    /// contradiction. `Tools/check-questions.sh` asserts this by regex over the
    /// source; this asserts it over the values the app actually ships.
    func testOfferedAndRefusedQuestionsDoNotOverlap() {
        let offered = Set(QuestionCatalogue.all.map(\.id))
        let refused = Set(RefusalCatalogue.all.map(\.id))
        XCTAssertTrue(
            offered.isDisjoint(with: refused),
            "on both lists: \(offered.intersection(refused).sorted())")
    }

    func testTheTwoCataloguesTogetherAreOneHundredAndTen() {
        XCTAssertEqual(QuestionCatalogue.all.count + RefusalCatalogue.all.count, 110)
    }

    // MARK: - Answerability is derived

    /// Restated independently of `Question.answerability` so this is a second
    /// implementation rather than the same expression asserted twice.
    private func questionExpectedAnswerability(
        _ question: Question
    ) -> Question.Answerability {
        let states = question.primitives.map(\.availability)
            + [question.site.availability]
        if states.contains(.absent) { return .blocked }
        if states.contains(.restricted) { return .limited }
        return .ready
    }

    func testAnswerabilityIsTheWeakestOfMeasurementAndSubject() {
        for question in QuestionCatalogue.all {
            XCTAssertEqual(
                question.answerability,
                questionExpectedAnswerability(question),
                question.id)
        }
    }

    func testNothingOfferedRestsOnAnAbsentPrimitive() {
        for question in QuestionCatalogue.offered {
            XCTAssertTrue(question.missingPrimitives.isEmpty, question.id)
        }
    }

    func testEveryBlockedQuestionNamesWhatIsMissingAndWhy() {
        for question in QuestionCatalogue.blocked {
            // Blocked by the measurement, the subject, or both — but never
            // silently.
            XCTAssertFalse(question.obstacles.isEmpty, question.id)
            if question.missingPrimitives.isEmpty {
                XCTAssertTrue(question.isBlockedBySite, question.id)
            }
            for primitive in question.missingPrimitives {
                XCTAssertNotNil(primitive.absenceReason, primitive.rawValue)
            }
        }
    }

    func testOfferedAndBlockedPartitionTheCatalogue() {
        let offered = Set(QuestionCatalogue.offered.map(\.id))
        let blocked = Set(QuestionCatalogue.blocked.map(\.id))
        XCTAssertTrue(offered.isDisjoint(with: blocked))
        XCTAssertEqual(offered.count + blocked.count, QuestionCatalogue.all.count)
    }

    /// The headline numbers are the product's claim about itself. A corpus edit
    /// that moves them should have to be acknowledged rather than silently
    /// restating what the app promises.
    func testTheClaimTheAppMakesAboutItself() {
        let summary = QuestionCatalogue.summary
        XCTAssertEqual(summary.total, 84)
        // Halved when the subject became a second axis of availability.
        // Landmark geometry finds faces, so it never could answer "can I lift
        // my arm higher"; the sclera and lips are occluders, cut out before any
        // colour is read; Vision reports no hairline at all. See QuestionSite.
        XCTAssertEqual(summary.ready, 9)
        XCTAssertEqual(summary.limited, 31)
        XCTAssertEqual(summary.blocked, 44)
        XCTAssertEqual(summary.ready + summary.limited + summary.blocked, summary.total)
    }

    // MARK: - The subject

    /// A primitive is only available for some anatomy, and forgetting that is
    /// what let the catalogue report *can I lift my arm higher than last week*
    /// as answerable today.
    func testEveryReadyQuestionIsAboutAFace() {
        for question in QuestionCatalogue.all where question.answerability == .ready {
            XCTAssertTrue(
                question.site == .facialLandmark || question.site == .facialSkin,
                "\(question.id) is ready but is about \(question.site.rawValue)")
        }
    }

    func testEverySiteStatesEitherARestrictionOrAnAbsence() {
        for site in QuestionSite.allCases {
            switch site.availability {
            case .present:
                XCTAssertNotNil(site.witness, site.rawValue)
                XCTAssertNil(site.restriction, site.rawValue)
                XCTAssertNil(site.absenceReason, site.rawValue)
            case .restricted:
                XCTAssertNotNil(site.witness, site.rawValue)
                XCTAssertNotNil(site.restriction, site.rawValue)
                XCTAssertNil(site.absenceReason, site.rawValue)
            case .absent:
                XCTAssertNil(site.witness, site.rawValue)
                XCTAssertNotNil(site.absenceReason, site.rawValue)
                XCTAssertNil(site.restriction, site.rawValue)
            }
            XCTAssertFalse(site.plainName.isEmpty, site.rawValue)
        }
    }

    /// The four claims that were false before the subject existed.
    ///
    /// Pinned individually because each is a different way of overclaiming and
    /// a change that restored any one of them would be a regression a count
    /// alone would not catch.
    func testTheQuestionsThatWereOverclaimedAreBlocked() {
        let expected: [String: QuestionSite] = [
            "I03": .bodySilhouette,        // shoulder range of motion
            "N03": .facialFeatureSurface,  // sclera — an occluder
            "T03": .hairline,              // Vision reports no trichion
            "M08": .external,              // hairs on a shower floor
        ]
        for (identifier, site) in expected {
            guard let question = QuestionCatalogue.question(id: identifier) else {
                return XCTFail("\(identifier) is missing from the catalogue")
            }
            XCTAssertEqual(question.site, site, identifier)
            XCTAssertNotEqual(question.answerability, .ready, identifier)
        }
    }

    // MARK: - The capability layer

    func testEveryPrimitiveStatesEitherARestrictionOrAnAbsenceOrNeither() {
        for primitive in QuestionPrimitive.allCases {
            switch primitive.availability {
            case .present:
                XCTAssertNotNil(primitive.witness, primitive.rawValue)
                XCTAssertNil(primitive.restriction, primitive.rawValue)
                XCTAssertNil(primitive.absenceReason, primitive.rawValue)
            case .restricted:
                XCTAssertNotNil(primitive.witness, primitive.rawValue)
                XCTAssertNotNil(primitive.restriction, primitive.rawValue)
                XCTAssertNil(primitive.absenceReason, primitive.rawValue)
            case .absent:
                XCTAssertNil(primitive.witness, primitive.rawValue)
                XCTAssertNil(primitive.restriction, primitive.rawValue)
                XCTAssertNotNil(primitive.absenceReason, primitive.rawValue)
            }
        }
    }

    func testAllFourteenPrimitivesAreClassified() {
        XCTAssertEqual(QuestionPrimitive.allCases.count, 14)
        for primitive in QuestionPrimitive.allCases {
            XCTAssertFalse(primitive.name.isEmpty, primitive.rawValue)
            XCTAssertFalse(primitive.plainName.isEmpty, primitive.rawValue)
        }
    }

    // MARK: - The roadmap

    /// The contralateral pair is the larger blocker again.
    ///
    /// It was built — `Axis/Bilateral` is real code with 93 executed checks —
    /// and then withheld, because running it over real photographs showed every
    /// measurement it could compare moving as much under a six percent exposure
    /// change as between two sides of a face. A deliberately reddened cheek is
    /// found and then vanishes. See `BilateralMeasure.hasGroundedNoiseModel`.
    func testTheContralateralPairBlocksTheMostAndSaysWhy() {
        let blockers = QuestionCatalogue.summary.blockers
        XCTAssertEqual(blockers.count, 2)
        XCTAssertEqual(blockers.first?.primitive, .p12)
        XCTAssertEqual(blockers.first?.questions, 18)
        XCTAssertEqual(blockers.last?.primitive, .p9)
        XCTAssertEqual(blockers.last?.questions, 9)
    }

    /// An absent capability owes an explanation, and this one owes a measured
    /// explanation rather than "unsupported".
    func testBilateralExplainsItsAbsenceInMeasuredTerms() {
        XCTAssertEqual(QuestionPrimitive.p12.availability, .absent)
        XCTAssertNil(QuestionPrimitive.p12.witness)
        XCTAssertNil(QuestionPrimitive.p12.restriction)
        let reason = QuestionPrimitive.p12.absenceReason
        XCTAssertNotNil(reason)
        XCTAssertTrue(reason?.contains("exposure") == true, reason ?? "")
    }

    /// A dictionary is unordered. The first version of `summary` sorted only on
    /// the count, so two blockers on equal counts would reorder themselves
    /// between evaluations and the roadmap card would disagree with itself
    /// across a redraw.
    func testTheBlockerOrderIsStable() {
        let first = QuestionCatalogue.summary.blockers.map(\.primitive)
        let second = QuestionCatalogue.summary.blockers.map(\.primitive)
        XCTAssertEqual(first, second)
    }

    func testBlockerCountsAgreeWithTheQuestionsTheyBlock() {
        for blocker in QuestionCatalogue.summary.blockers {
            let actual = QuestionCatalogue.all
                .filter { $0.missingPrimitives.contains(blocker.primitive) }
                .count
            XCTAssertEqual(actual, blocker.questions, blocker.primitive.rawValue)
        }
    }

    // MARK: - Domains

    func testDomainOrderCoversExactlyTheDomainsInUse() {
        let order = QuestionCatalogue.domainOrder
        XCTAssertEqual(Set(order), Set(QuestionCatalogue.all.map(\.domain)))
        XCTAssertEqual(Set(order).count, order.count)
        XCTAssertEqual(order.count, 17)
    }

    func testDomainOrderIsStableAndLeadsWithWhatAxisCanDo() {
        XCTAssertEqual(QuestionCatalogue.domainOrder, QuestionCatalogue.domainOrder)
        let offeredCounts = QuestionCatalogue.domainOrder.map { domain in
            QuestionCatalogue.questions(in: domain)
                .filter { $0.answerability != .blocked }.count
        }
        XCTAssertEqual(offeredCounts, offeredCounts.sorted(by: >))
    }

    func testAllTwentyCorpusDomainsHaveACase() {
        XCTAssertEqual(Question.Domain.allCases.count, 20)
        for domain in Question.Domain.allCases {
            XCTAssertFalse(domain.title.isEmpty, domain.rawValue)
        }
    }

    // MARK: - Phrasing

    /// The corpus is not all questions: the `ARB` rows are instructions, and a
    /// question mark on an imperative turns a quotation into a paraphrase. The
    /// phrasings are the one part of this corpus that came from real people.
    func testInstructionsDoNotGetAQuestionMark() {
        for identifier in ["Z01", "Z04"] {
            let question = QuestionCatalogue.question(id: identifier)
            XCTAssertNotNil(question, identifier)
            XCTAssertFalse(question?.prompt.hasSuffix("?") ?? true, question?.prompt ?? "")
        }
    }

    /// Three rows bury the interrogative mid-sentence, and one of those opens
    /// on a capital `I`, which is why the opener match is case-insensitive.
    func testQuestionsWithUnusualOpenersAreStillRecognised() {
        for identifier in ["F03", "F10", "W02"] {
            let question = QuestionCatalogue.question(id: identifier)
            XCTAssertEqual(question?.prompt.hasSuffix("?"), true, identifier)
        }
    }

    func testEveryPromptOpensOnACapital() {
        for question in QuestionCatalogue.all {
            XCTAssertEqual(question.prompt.first?.isUppercase, true, question.id)
        }
    }

    func testThePhrasingIsTheCorpusAndNotARewrite() {
        for question in QuestionCatalogue.all {
            let stripped = question.prompt.hasSuffix("?")
                ? String(question.prompt.dropLast())
                : question.prompt
            XCTAssertEqual(
                stripped.lowercased(), question.question.lowercased(), question.id)
        }
    }

    // MARK: - Lookup

    func testLookupByIdentifier() {
        XCTAssertEqual(QuestionCatalogue.question(id: "F02")?.domain, .fitness)
        XCTAssertNil(QuestionCatalogue.question(id: "ZZ9"))
    }

    func testDomainFilteringPartitionsTheCatalogue() {
        let total = Question.Domain.allCases
            .map { QuestionCatalogue.questions(in: $0).count }
            .reduce(0, +)
        XCTAssertEqual(total, QuestionCatalogue.all.count)
    }

    // MARK: - The derivation, driven directly

    /// A negative control on `answerability`. The catalogue happens to contain
    /// examples of all three states today; it does not have to, and a test that
    /// only reads the shipped data cannot tell a working reduction from one
    /// that returns a constant.
    func testAnswerabilityReducesOverArbitraryPrimitiveSets() {
        func questionMade(
            with primitives: [QuestionPrimitive],
            site: QuestionSite = .facialSkin
        ) -> Question {
            Question(
                id: "T00",
                domain: .skin,
                question: "is this a test",
                target: "nothing",
                evidence: .detectable,
                metricBasis: .constructed,
                scaleBasis: .free,
                reach: .selfCapture,
                regulatory: .wellness,
                horizon: "1 wk",
                captureFriction: 1,
                appearanceRisk: false,
                highRisk: false,
                needsClarification: false,
                primitives: primitives,
                site: site,
                note: "")
        }

        // Exemplars chosen at runtime rather than named. The first version of
        // this test hardcoded `.p12` as the absent one, and building
        // `Axis/Bilateral` moved it to restricted — so a test whose whole job
        // was to prove the reduction still worked failed for a reason that had
        // nothing to do with the reduction.
        func first(_ availability: QuestionPrimitive.Availability) -> QuestionPrimitive? {
            QuestionPrimitive.allCases.first { $0.availability == availability }
        }
        guard let present = first(.present),
              let restricted = first(.restricted),
              let absent = first(.absent) else {
            return XCTFail("the catalogue no longer has one of each availability")
        }

        XCTAssertEqual(questionMade(with: [present]).answerability, .ready)
        XCTAssertEqual(questionMade(with: [present, restricted]).answerability, .limited)
        XCTAssertEqual(questionMade(with: [present, absent]).answerability, .blocked)
        // An absent primitive outranks a restricted one in either order.
        XCTAssertEqual(questionMade(with: [restricted, absent]).answerability, .blocked)
        XCTAssertEqual(questionMade(with: [absent, restricted]).answerability, .blocked)
        // A question with no primitives claims nothing rather than everything.
        XCTAssertEqual(questionMade(with: []).answerability, .ready)

        // The subject is the other axis, and it dominates the same way.
        XCTAssertEqual(
            questionMade(with: [present], site: .teeth).answerability, .blocked)
        XCTAssertEqual(
            questionMade(with: [present], site: .bodySilhouette).answerability, .limited)
        XCTAssertTrue(questionMade(with: [present], site: .teeth).isBlockedBySite)
        XCTAssertFalse(questionMade(with: [absent], site: .facialSkin).isBlockedBySite)
    }
}
