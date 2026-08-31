import Foundation

/// Matching free text against the corpus.
///
/// ## Why not an embedding, and why not a model
///
/// `MEASUREMENT_COMPILER.md` requires that the same question produce the same
/// plan on re-ask, on a different day, on a slightly different photo — and
/// records that nobody has measured whether an LLM-based compiler does. An
/// embedding model would be deterministic given fixed weights, but it would
/// also be several megabytes and a Core ML conversion for a task that is, in
/// this product, matching against 172 fixed strings.
///
/// So: token overlap with inverse-document weighting, which is a 1970s
/// technique and exactly adequate here. It is deterministic, it is inspectable
/// when it goes wrong, and it costs nothing.
///
/// ## The threshold is the interesting part
///
/// A matcher that always returns its best guess is worse than useless for this
/// product, because a wrong match produces a *confident measurement of the
/// wrong thing* — the failure mode this whole codebase keeps finding. So there
/// is a floor, below which the answer is "I do not know what you are asking",
/// and `VerifyQuestions` drives it with deliberate nonsense to check the floor
/// actually holds.
enum QuestionMatcher {

    struct Match: Sendable, Equatable {
        let question: Question
        /// 0...1.
        let score: Double
    }

    /// How many content words a query and a question must share.
    ///
    /// Token overlap alone lets a *single rare word* carry a match, and
    /// VerifyQuestions caught exactly that: "the weather tomorrow" matched "is
    /// my swelling worse in hot weather" at above threshold, because "weather"
    /// is rare enough in the corpus that its inverse-document weight dominated
    /// a two-word query.
    ///
    /// Requiring two shared words is the cheapest fix that does not also break
    /// legitimate short queries — and single-word queries are exempted, since
    /// "pores" should still find something.
    static let minimumSharedTokens = 2

    /// Below this, no match is returned.
    ///
    /// PROVENANCE: chosen so that every corpus question matches its own text at
    /// 1.0 and a plausible paraphrase clears it, while unrelated text does not.
    /// Verified in both directions by `VerifyQuestions`, which is the only
    /// reason to believe it.
    static let acceptThreshold = 0.34

    /// Words carrying no discriminating information.
    ///
    /// Deliberately short. An aggressive stop list would strip "my", which is
    /// the word that distinguishes a question about oneself from a general one,
    /// and "or", which appears in the corpus's most characteristic phrasings
    /// ("...or is it just the lighting").
    static let stopWords: Set<String> = [
        "a", "an", "the", "is", "are", "was", "were", "be", "been", "am",
        "do", "does", "did", "have", "has", "had", "it", "its", "this", "that",
        "to", "of", "in", "on", "at", "for", "with", "and", "but",
        "i", "me", "you", "im", "ive",
    ]

    static func tokenise(_ text: String) -> [String] {
        text.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 1 && !stopWords.contains($0) }
    }

    /// Inverse document frequency over the corpus.
    ///
    /// Without it, "my" and "getting" dominate every score and the matcher
    /// returns whichever question is longest. Computed rather than hard-coded
    /// so it stays correct as corpus rows are added.
    static func inverseDocumentFrequency(in corpus: [Question]) -> [String: Double] {
        var documentCount: [String: Int] = [:]
        for question in corpus {
            for token in Set(tokenise(question.text + " " + question.target)) {
                documentCount[token, default: 0] += 1
            }
        }
        let total = Double(max(corpus.count, 1))
        return documentCount.mapValues { log(total / Double($0)) + 1 }
    }

    /// Score `text` against every question, best first.
    static func match(_ text: String, in corpus: [Question] = QuestionCorpus.all) -> [Match] {
        let queryTokens = Set(tokenise(text))
        guard !queryTokens.isEmpty else { return [] }
        let idf = inverseDocumentFrequency(in: corpus)

        let matches = corpus.map { question -> Match in
            let questionTokens = Set(tokenise(question.text + " " + question.target))
            guard !questionTokens.isEmpty else { return Match(question: question, score: 0) }

            let shared = queryTokens.intersection(questionTokens)
            // One shared rare word is a coincidence, not a match.
            guard shared.count >= min(minimumSharedTokens, queryTokens.count) else {
                return Match(question: question, score: 0)
            }
            let sharedWeight = shared.reduce(0.0) { $0 + (idf[$1] ?? 1) }
            let queryWeight = queryTokens.reduce(0.0) { $0 + (idf[$1] ?? 1) }
            let questionWeight = questionTokens.reduce(0.0) { $0 + (idf[$1] ?? 1) }

            // Symmetric overlap: the geometric mean of "how much of the query
            // was matched" and "how much of the question was matched". Using
            // only the first lets a one-word query match a long question
            // perfectly; using only the second lets a rambling query match
            // nothing.
            guard queryWeight > 0, questionWeight > 0 else {
                return Match(question: question, score: 0)
            }
            let score = sharedWeight / (queryWeight * questionWeight).squareRoot()
            return Match(question: question, score: min(1, score))
        }

        return matches
            .filter { $0.score > 0 }
            .sorted {
                // Ties broken by id so the ordering is total and the same query
                // never returns two different "best" matches between runs.
                $0.score == $1.score ? $0.question.id < $1.question.id : $0.score > $1.score
            }
    }

    /// The single best match, or nil below the threshold.
    static func best(_ text: String, in corpus: [Question] = QuestionCorpus.all) -> Question? {
        guard let top = match(text, in: corpus).first, top.score >= acceptThreshold else {
            return nil
        }
        return top.question
    }

    /// Questions to offer when nothing matched well enough.
    ///
    /// Returns the highest-scoring few regardless of the threshold, because
    /// "did you mean one of these" is a useful thing to show even when none is
    /// good enough to act on — and it is honest in a way that silently picking
    /// the top one is not.
    static func suggestions(
        for text: String,
        in corpus: [Question] = QuestionCorpus.all,
        limit: Int = 3
    ) -> [Question] {
        Array(match(text, in: corpus).prefix(limit).map(\.question))
    }
}
