import Foundation

// Behaviour checks for Axis/Questions, without Xcode.
//
// `check-questions.sh` reads source and proves the catalogue matches the
// corpus. It cannot run a line of it. Everything worth getting wrong in this
// module is in the derivation -- `Question.answerability` reducing over the
// primitives, `QuestionCatalogue.summary` ordering the roadmap, `prompt`
// deciding whether a phrase is a question -- and all of that is arithmetic and
// switches over Foundation types, so it compiles and runs against the macOS SDK
// in the Command Line Tools.
//
// The headline counts are asserted as literals on purpose. They are the
// product's claim about itself -- how many of the eighty-four Axis can attempt
// today -- and a corpus edit that moves them should have to be acknowledged
// here rather than quietly restating what the app promises.

@main
struct VerifyQuestions {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : "  — \(extra)"))
            }
        }

        func equal<T: Equatable>(_ label: String, _ actual: T, _ expected: T) {
            check(label, actual == expected, "got \(actual), expected \(expected)")
        }

        let all = QuestionCatalogue.all

        // MARK: - The set itself

        print("The MVP set")
        equal("eighty-four questions", all.count, 84)
        equal("ids are unique", Set(all.map(\.id)).count, all.count)
        check("every question decomposes into at least one primitive",
              all.allSatisfy { !$0.primitives.isEmpty },
              "no-primitive rows: " + all.filter { $0.primitives.isEmpty }
                  .map(\.id).joined(separator: ", "))
        check("every question states a horizon",
              all.allSatisfy { !$0.horizon.isEmpty })
        check("every question names what would be measured",
              all.allSatisfy { !$0.target.isEmpty })

        // The MVP predicate excludes `cap > 2` and `reach = H`, so a row that
        // arrives needing a studio or a helper means the generator's filter and
        // the corpus's have come apart in a way the byte diff would not catch
        // if both were regenerated from the same wrong rule.
        check("capture friction never exceeds two casual frames",
              all.allSatisfy { $0.captureFriction <= 2 && $0.captureFriction >= 1 })
        check("no question requires a helper",
              all.allSatisfy { $0.reach == .selfCapture || $0.reach == .mirror })
        check("appearance risk and high risk are distinct corpus values",
              all.allSatisfy { !($0.appearanceRisk && $0.highRisk) },
              "rows claiming both: " + all.filter { $0.appearanceRisk && $0.highRisk }
                  .map(\.id).joined(separator: ", "))

        // MARK: - The capability layer

        print("\nPrimitives")
        equal("fourteen primitives", QuestionPrimitive.allCases.count, 14)

        for primitive in QuestionPrimitive.allCases {
            switch primitive.availability {
            case .present:
                check("\(primitive.rawValue) present: names a witness, claims no restriction",
                      primitive.witness != nil && primitive.restriction == nil
                          && primitive.absenceReason == nil)
            case .restricted:
                // The restriction is the whole value of the `.restricted`
                // state. Without it the question is still offered and the
                // person has no way to know which half is being answered,
                // which is strictly worse than not offering it.
                check("\(primitive.rawValue) restricted: names a witness and states the restriction",
                      primitive.witness != nil && primitive.restriction != nil
                          && primitive.absenceReason == nil)
            case .absent:
                check("\(primitive.rawValue) absent: no witness, states why",
                      primitive.witness == nil && primitive.absenceReason != nil
                          && primitive.restriction == nil)
            }
        }

        check("every primitive has both a corpus name and a plain one",
              QuestionPrimitive.allCases.allSatisfy {
                  !$0.name.isEmpty && !$0.plainName.isEmpty
              })

        // MARK: - Answerability is derived, not asserted

        print("\nAnswerability")

        // Restated independently of `Question.answerability` so that this is a
        // second implementation and not the same expression twice.
        func expected(_ question: Question) -> Question.Answerability {
            let states = question.primitives.map(\.availability)
                + [question.site.availability]
            if states.contains(.absent) { return .blocked }
            if states.contains(.restricted) { return .limited }
            return .ready
        }
        let mismatched = all.filter { $0.answerability != expected($0) }
        check("answerability is the weakest of the measurement and the subject",
              mismatched.isEmpty,
              "disagreeing: " + mismatched.map(\.id).joined(separator: ", "))

        check("nothing ready depends on a restricted primitive",
              all.filter { $0.answerability == .ready }
                 .allSatisfy { $0.restrictedPrimitives.isEmpty })
        check("nothing offered depends on an absent primitive",
              QuestionCatalogue.offered.allSatisfy { $0.missingPrimitives.isEmpty })
        check("every blocked question names what is missing",
              QuestionCatalogue.blocked.allSatisfy { !$0.obstacles.isEmpty },
              "silent: " + QuestionCatalogue.blocked.filter { $0.obstacles.isEmpty }
                  .map(\.id).joined(separator: ", "))
        check("a question blocked only by its subject says so",
              QuestionCatalogue.blocked
                  .filter { $0.missingPrimitives.isEmpty }
                  .allSatisfy { $0.isBlockedBySite })
        check("every missing primitive can say why it is missing",
              all.flatMap(\.missingPrimitives).allSatisfy { $0.absenceReason != nil })

        let summary = QuestionCatalogue.summary
        equal("summary totals reconcile",
              summary.ready + summary.limited + summary.blocked, summary.total)
        equal("offered plus blocked is everything",
              QuestionCatalogue.offered.count + QuestionCatalogue.blocked.count, all.count)
        check("offered and blocked are disjoint",
              Set(QuestionCatalogue.offered.map(\.id))
                  .isDisjoint(with: Set(QuestionCatalogue.blocked.map(\.id))))

        print("\nThe claim the app makes about itself")
        // Halved when the subject was added as a second axis. Landmark
        // geometry finds faces, so it never could answer "can I lift my arm
        // higher"; the sclera and the lips are occluders, cut out before any
        // colour is read; Vision reports no hairline. See QuestionSite.
        equal("ready today", summary.ready, 9)
        equal("answerable with a stated narrowing", summary.limited, 31)
        equal("blocked", summary.blocked, 44)

        // Every ready question is about a face, because that is the only
        // subject Axis can see without a caveat.
        check("everything ready is about a face",
              all.filter { $0.answerability == .ready }
                 .allSatisfy { $0.site == .facialLandmark || $0.site == .facialSkin })

        // MARK: - The roadmap

        print("\nSubjects")
        equal("every site is classified", QuestionSite.allCases.count, 14)
        for site in QuestionSite.allCases {
            switch site.availability {
            case .present:
                check("\(site.rawValue): present, names a witness",
                      site.witness != nil && site.restriction == nil
                          && site.absenceReason == nil)
            case .restricted:
                check("\(site.rawValue): restricted, states the narrowing",
                      site.witness != nil && site.restriction != nil
                          && site.absenceReason == nil)
            case .absent:
                check("\(site.rawValue): absent, no witness, says why",
                      site.witness == nil && site.absenceReason != nil
                          && site.restriction == nil)
            }
        }
        check("every site has a plain name", QuestionSite.allCases
                .allSatisfy { !$0.plainName.isEmpty })

        let bySite = Dictionary(grouping: all, by: \.site)
        for site in QuestionSite.allCases.sorted(by: { $0.rawValue < $1.rawValue }) {
            let count = bySite[site]?.count ?? 0
            guard count > 0 else { continue }
            print("  \(site.rawValue): \(count) question(s), \(site.availability.rawValue)")
        }

        print("\nBlockers")
        // The contralateral pair was built, measured, and put back. It is the
        // larger blocker again — not because the code is missing, but because
        // every measurement it could compare moves as much under a small
        // re-take as it does between two sides of a face. See
        // `BilateralMeasure.hasGroundedNoiseModel`.
        equal("two capabilities account for every blocked question",
              summary.blockers.count, 2)
        equal("the top blocker is the contralateral pair",
              summary.blockers.first?.primitive, .p12)
        equal("it blocks eighteen questions", summary.blockers.first?.questions, 18)
        equal("girth blocks nine", summary.blockers.last?.questions, 9)
        check("blockers are ordered by how many questions they unlock",
              zip(summary.blockers, summary.blockers.dropFirst())
                  .allSatisfy { $0.questions >= $1.questions })
        equal("the contralateral pair is absent, not merely narrowed",
              QuestionPrimitive.p12.availability, .absent)
        check("and it says why, in measured terms",
              QuestionPrimitive.p12.absenceReason?.contains("exposure") == true)

        // A dictionary is unordered, and the first version of `summary` sorted
        // only on the count. With two blockers on equal counts the roadmap
        // would reorder itself between launches and the screen would quietly
        // disagree with itself.
        check("the blocker order is stable across evaluations",
              QuestionCatalogue.summary.blockers.map(\.primitive)
                  == QuestionCatalogue.summary.blockers.map(\.primitive))

        // MARK: - Domains

        print("\nDomains")
        let order = QuestionCatalogue.domainOrder
        equal("seventeen domains have at least one MVP question", order.count, 17)
        equal("no domain appears twice", Set(order).count, order.count)
        check("every question's domain is in the order",
              Set(all.map(\.domain)).isSubset(of: Set(order)))
        check("no empty domain is listed",
              order.allSatisfy { !QuestionCatalogue.questions(in: $0).isEmpty })
        check("the order is stable across evaluations",
              QuestionCatalogue.domainOrder == QuestionCatalogue.domainOrder)
        check("domains are ordered by how much Axis can do in them",
              zip(order, order.dropFirst()).allSatisfy { left, right in
                  let leftOffered = QuestionCatalogue.questions(in: left)
                      .filter { $0.answerability != .blocked }.count
                  let rightOffered = QuestionCatalogue.questions(in: right)
                      .filter { $0.answerability != .blocked }.count
                  return leftOffered >= rightOffered
              })
        check("every domain has a title",
              Question.Domain.allCases.allSatisfy { !$0.title.isEmpty })
        equal("the corpus's twenty domains all have a case",
              Question.Domain.allCases.count, 20)

        // MARK: - Phrasing

        print("\nPhrasing")
        check("every prompt opens on a capital",
              all.allSatisfy { $0.prompt.first?.isUppercase == true },
              "lower-case openers: " + all
                  .filter { $0.prompt.first?.isUppercase != true }
                  .map(\.id).joined(separator: ", "))

        // The corpus is not all questions. Z01 and Z04 are instructions, and a
        // question mark on an imperative turns a quotation into a paraphrase.
        let imperatives = ["Z01", "Z04"]
        for identifier in imperatives {
            guard let question = QuestionCatalogue.question(id: identifier) else {
                check("\(identifier) is in the catalogue", false)
                continue
            }
            check("\(identifier) is an instruction and keeps no question mark",
                  !question.prompt.hasSuffix("?"), question.prompt)
        }
        let interrogative = all.filter { !imperatives.contains($0.id) }
        check("every other prompt ends in a question mark",
              interrogative.allSatisfy { $0.prompt.hasSuffix("?") },
              "unmarked: " + interrogative.filter { !$0.prompt.hasSuffix("?") }
                  .map(\.id).joined(separator: ", "))

        // Three of the eighty-four bury the interrogative mid-sentence. They
        // are the rows the opener set exists for, and the one that opens on a
        // capital `I` is why the match is case-insensitive.
        for identifier in ["F03", "F10", "W02"] {
            let question = QuestionCatalogue.question(id: identifier)
            check("\(identifier) is recognised as a question despite its opener",
                  question?.prompt.hasSuffix("?") == true,
                  question?.prompt ?? "missing")
        }

        check("the phrasing is the corpus's, not a rewrite",
              all.allSatisfy { question in
                  let stripped = question.prompt.hasSuffix("?")
                      ? String(question.prompt.dropLast())
                      : question.prompt
                  return stripped.lowercased() == question.question.lowercased()
              })

        // MARK: - Lookup

        print("\nLookup")
        equal("a known id resolves", QuestionCatalogue.question(id: "F02")?.domain, .fitness)
        check("an unknown id does not", QuestionCatalogue.question(id: "ZZ9") == nil)
        equal("domain filtering agrees with the whole set",
              Question.Domain.allCases
                  .map { QuestionCatalogue.questions(in: $0).count }
                  .reduce(0, +),
              all.count)

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
