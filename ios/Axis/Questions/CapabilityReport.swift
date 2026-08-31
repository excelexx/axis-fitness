import Foundation

/// What this build can and cannot answer, computed rather than claimed.
///
/// ## Why generate this instead of writing it down
///
/// `brownfield/STATE.md` records the same failure repeatedly: a rule written as
/// a helper and never wired in reads as enforced; an instrument that ships with
/// no reading reads as measured. A hand-maintained capability list is the same
/// shape of problem — it is correct on the day it is written and drifts
/// silently after, and nothing fails when it does.
///
/// So this derives everything from the corpus and from
/// `MeasurementPrimitive.isImplemented`. When a primitive lands, the numbers
/// move on their own. When one is claimed and is not there, the numbers say so.
///
/// It is used by the roadmap screen, by `make questions`, and by anyone asking
/// "what does this actually do" — which should have one answer rather than
/// three.
enum CapabilityReport {

    struct Summary: Sendable, Equatable {
        let total: Int
        /// Would never be answered, at any level of engineering.
        let refused: Int
        /// Passes the MVP filter.
        let inScope: Int
        /// Answerable on this build today.
        let answerable: Int
        /// In scope, but needs a primitive that does not exist.
        let blockedOnPrimitives: Int
        /// Answerable from a single frame with no history.
        let singleFrame: Int

        var answerableFraction: Double {
            total > 0 ? Double(answerable) / Double(total) : 0
        }

        /// One line, and deliberately unflattering.
        var headline: String {
            "\(answerable) of \(total) questions answerable today; "
                + "\(inScope) in scope; \(refused) will never be answered."
        }
    }

    static func summary(
        corpus: [Question] = QuestionCorpus.all
    ) -> Summary {
        let refused = corpus.filter { Refusal.reason(for: $0) != nil }
        let inScope = corpus.filter { question in
            question.scale != .metricScale
                && question.signalToNoise != .undetectable
                && question.reachability != .helper
                && question.reachability != .impossible
                && question.regulatory != .medicalDevice
                && question.visibility == .visible
        }
        let answerable = inScope.filter(\.primitivesAvailable)
        return Summary(
            total: corpus.count,
            refused: refused.count,
            inScope: inScope.count,
            answerable: answerable.count,
            blockedOnPrimitives: inScope.count - answerable.count,
            singleFrame: corpus.filter {
                $0.primitives.contains(.bilateralComparison)
            }.count)
    }

    /// Which missing primitives block the most questions.
    ///
    /// The roadmap, in the order that would unlock the most. It is derived
    /// rather than argued, which is the point: an engineer's sense of what to
    /// build next and the corpus's demand distribution are different things,
    /// and only one of them is written down.
    static func blockingPrimitives(
        corpus: [Question] = QuestionCorpus.all
    ) -> [(primitive: MeasurementPrimitive, blocks: Int)] {
        var counts: [MeasurementPrimitive: Int] = [:]
        for question in corpus where Refusal.reason(for: question) == nil {
            for primitive in question.missingPrimitives {
                counts[primitive, default: 0] += 1
            }
        }
        return counts
            .map { (primitive: $0.key, blocks: $0.value) }
            .sorted {
                $0.blocks == $1.blocks
                    ? $0.primitive.rawValue < $1.primitive.rawValue
                    : $0.blocks > $1.blocks
            }
    }

    /// What each domain looks like.
    ///
    /// Included because the aggregate hides the shape: hair is almost entirely
    /// blocked on one primitive, while appearance questions are spread across
    /// several.
    static func byDomain(
        corpus: [Question] = QuestionCorpus.all
    ) -> [(domain: Question.Domain, total: Int, answerable: Int, refused: Int)] {
        Question.Domain.allCases.compactMap { domain in
            let questions = corpus.filter { $0.domain == domain }
            guard !questions.isEmpty else { return nil }
            return (
                domain: domain,
                total: questions.count,
                answerable: questions.filter {
                    Refusal.reason(for: $0) == nil && $0.primitivesAvailable
                }.count,
                refused: questions.filter { Refusal.reason(for: $0) != nil }.count)
        }
        .sorted { $0.total > $1.total }
    }

    /// A plain-text report, for a diagnostics screen or a build log.
    static func text(corpus: [Question] = QuestionCorpus.all) -> String {
        let summary = self.summary(corpus: corpus)
        var lines: [String] = []
        lines.append("Capability report")
        lines.append("")
        lines.append(summary.headline)
        lines.append("")
        lines.append("  total questions        \(summary.total)")
        lines.append("  answerable today       \(summary.answerable)")
        lines.append("  in scope, not built    \(summary.blockedOnPrimitives)")
        lines.append("  will never be answered \(summary.refused)")
        lines.append("  need no history at all \(summary.singleFrame)")
        lines.append("")

        let blocking = blockingPrimitives(corpus: corpus)
        if !blocking.isEmpty {
            lines.append("Missing primitives, by how many questions they block:")
            for entry in blocking.prefix(8) {
                lines.append(String(
                    format: "  %-4@ %-34@ %d",
                    entry.primitive.rawValue as NSString,
                    entry.primitive.label as NSString,
                    entry.blocks))
            }
            lines.append("")
        }

        lines.append("By domain:")
        for entry in byDomain(corpus: corpus) {
            lines.append(String(
                format: "  %-22@ %2d total  %2d answerable  %2d refused",
                entry.domain.label as NSString,
                entry.total, entry.answerable, entry.refused))
        }
        return lines.joined(separator: "\n")
    }

    /// The single most valuable thing to build next, and what it would unlock.
    ///
    /// Returns nil when nothing is blocked, which will not happen for a long
    /// time.
    static func nextPrimitive(
        corpus: [Question] = QuestionCorpus.all
    ) -> (primitive: MeasurementPrimitive, unlocks: Int)? {
        guard let top = blockingPrimitives(corpus: corpus).first else { return nil }
        // How many questions become answerable if *only* this one lands —
        // which is smaller than how many it blocks, because most questions need
        // several. Reporting the blocking count as the unlock count is the
        // flattering error, and it is the one a roadmap slide always makes.
        let unlocked = corpus.filter { question in
            Refusal.reason(for: question) == nil
                && !question.primitivesAvailable
                && question.missingPrimitives == [top.primitive]
        }.count
        return (primitive: top.primitive, unlocks: unlocked)
    }
}
