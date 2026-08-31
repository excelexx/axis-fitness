import Foundation

/// The eighty-four questions Axis will attempt, and how far it gets on each.
///
/// ## The two halves of the same claim
///
/// `RefusalCatalogue` is what Axis will not answer: the twenty-six corpus rows
/// where no camera can. This is the other half — the eighty-four that pass the
/// corpus's own MVP predicate — and the pair is the product's whole claim about
/// itself. `Tools/check-questions.sh` asserts they do not overlap, in both
/// directions, because a question appearing on both lists means the app is
/// refusing something it also offers, and only one of those screens is being
/// read.
///
/// One hundred and ten of 172. The remaining sixty-two need a ruler in frame,
/// true depth, a helper, a studio, or land on the far side of a medical-device
/// claim, and are neither offered nor refused: they are simply not what this
/// product is.
///
/// ## Why the counts are computed and not written down
///
/// Every summary number on the screen — how many are ready, how many are
/// blocked and on what — comes from `Question.answerability`, which comes from
/// `QuestionPrimitive.availability`. Nothing in this file or the generated one
/// can assert that a question is answerable.
///
/// That indirection is the feature. Adding the contralateral-pair primitive
/// (`P12`, open item 3 in `brownfield/STATE.md`) moves eighteen questions from
/// blocked to answerable by changing one line in `QuestionPrimitive`, and no
/// line anywhere else. Equally, deleting a capability cannot leave eighty-four
/// promises standing.
enum QuestionCatalogue {

    /// Every MVP-filter question, in corpus order.
    static var all: [Question] { generated }

    /// The questions Axis can attempt today, in whole or in part.
    ///
    /// `.limited` is included deliberately. A question where the measurement is
    /// narrower than the corpus's ideal is still a question with a real answer
    /// attached to a stated caveat, and dropping those would leave the app
    /// looking less capable than it is while making the caveat invisible.
    static var offered: [Question] {
        all.filter { $0.answerability != .blocked }
    }

    /// The questions that need a primitive Axis does not have.
    static var blocked: [Question] {
        all.filter { $0.answerability == .blocked }
    }

    static func questions(in domain: Question.Domain) -> [Question] {
        all.filter { $0.domain == domain }
    }

    static func question(id: String) -> Question? {
        all.first { $0.id == id }
    }

    /// The domains with at least one question, ordered by how much Axis can
    /// actually do in them.
    ///
    /// Not alphabetical and not corpus order. A person opening this screen is
    /// asking "what is this for?", and the domains where the answer is "quite a
    /// lot" have to come first or the list reads as a catalogue of things the
    /// app cannot do. Ties break on the number of questions, then on the raw
    /// corpus code so the order is total and the tests are not order-dependent.
    static var domainOrder: [Question.Domain] {
        let present = Set(all.map(\.domain))
        return Question.Domain.allCases
            .filter(present.contains)
            .sorted { left, right in
                let leftReady = readyCount(in: left)
                let rightReady = readyCount(in: right)
                if leftReady != rightReady { return leftReady > rightReady }
                let leftAll = questions(in: left).count
                let rightAll = questions(in: right).count
                if leftAll != rightAll { return leftAll > rightAll }
                return left.rawValue < right.rawValue
            }
    }

    private static func readyCount(in domain: Question.Domain) -> Int {
        questions(in: domain).filter { $0.answerability != .blocked }.count
    }

    /// How the eighty-four fall out, for the header of the screen.
    struct Summary: Equatable, Sendable {
        let total: Int
        let ready: Int
        let limited: Int
        let blocked: Int

        /// The primitives blocking at least one question, most-blocking first.
        ///
        /// This is the roadmap, derived rather than maintained: the top entry
        /// is the single capability that would unlock the most questions.
        let blockers: [(primitive: QuestionPrimitive, questions: Int)]

        static func == (lhs: Summary, rhs: Summary) -> Bool {
            lhs.total == rhs.total && lhs.ready == rhs.ready
                && lhs.limited == rhs.limited && lhs.blocked == rhs.blocked
                && lhs.blockers.map(\.primitive) == rhs.blockers.map(\.primitive)
                && lhs.blockers.map(\.questions) == rhs.blockers.map(\.questions)
        }
    }

    static var summary: Summary {
        var counts: [QuestionPrimitive: Int] = [:]
        for question in all {
            for primitive in question.missingPrimitives {
                counts[primitive, default: 0] += 1
            }
        }
        let blockers = counts
            .map { (primitive: $0.key, questions: $0.value) }
            // Count first, then raw value, so the order is total. An unordered
            // dictionary sorted only by count reorders itself between runs and
            // the screen's roadmap silently reshuffles.
            .sorted { $0.questions != $1.questions
                ? $0.questions > $1.questions
                : $0.primitive.rawValue < $1.primitive.rawValue }

        return Summary(
            total: all.count,
            ready: all.filter { $0.answerability == .ready }.count,
            limited: all.filter { $0.answerability == .limited }.count,
            blocked: blocked.count,
            blockers: blockers)
    }
}
