import Foundation

/// The shapes of data the statistics below operate on, and the validation that
/// each one is actually the shape it claims to be.
///
/// ## Why the types are this pedantic
///
/// Every statistic in this module is defined for a specific experimental
/// design, and applying one to the wrong design produces a number rather than
/// an error. That is the recurring failure the whole corpus is organised
/// around, and `brownfield/STATE.md` records the most recent instance of it in
/// this very repository:
///
/// > `JudgeAgreement.partitioned` documented the rule that labels are only
/// > comparable within one model at one prompt version. It was tested. It was
/// > called by nothing — so every screen pooled, and two further instruments
/// > were built on the pooled number before anyone noticed.
///
/// A rule written as a helper and never wired in is invisible. So the rules
/// here are in the *types*: a `RepeatedMeasures` cannot be constructed with
/// ragged rows, and there is no way to hand a paired-comparison function two
/// unpaired arrays. The check cannot be forgotten because there is no path
/// around it.
enum StatsSample {

    /// Why a sample could not be used.
    enum Failure: Error, Equatable, CustomStringConvertible {
        case empty
        case tooFewSubjects(needed: Int, got: Int)
        case tooFewRepeats(needed: Int, got: Int)
        case raggedRows(expected: Int, got: Int, atRow: Int)
        case mismatchedLengths(Int, Int)
        case notFinite(atIndex: Int)
        case zeroVariance

        var description: String {
            switch self {
            case .empty:
                return "no observations"
            case .tooFewSubjects(let needed, let got):
                return "needs at least \(needed) subjects, got \(got)"
            case .tooFewRepeats(let needed, let got):
                return "needs at least \(needed) repeats per subject, got \(got)"
            case .raggedRows(let expected, let got, let row):
                return "row \(row) has \(got) observations, expected \(expected)"
            case .mismatchedLengths(let a, let b):
                return "paired series differ in length: \(a) vs \(b)"
            case .notFinite(let index):
                return "observation \(index) is not a finite number"
            case .zeroVariance:
                return "every observation is identical, so no variance can be estimated"
            }
        }
    }

    // MARK: - Repeated measures

    /// `subjects × repeats`, complete and rectangular.
    ///
    /// This is the design the repeatability study in
    /// `brownfield/reports/BENCHMARKS.md` specifies: at least 30 subjects, at
    /// least 5 within-session repeats **with full repositioning between
    /// repeats**. Every ICC form and every repeatability coefficient below
    /// takes this and nothing else.
    ///
    /// Rectangular rather than ragged on purpose. The unbalanced ICC estimators
    /// exist, they are messier, and pretending to support them would invite
    /// someone to pass a set where half the subjects have one capture — for
    /// which the within-subject variance is not estimable at all, and the
    /// estimator would still return a number.
    struct RepeatedMeasures {
        /// `values[subject][repeat]`.
        let values: [[Double]]
        let subjectCount: Int
        let repeatCount: Int

        init(_ values: [[Double]], minimumSubjects: Int = 2, minimumRepeats: Int = 2) throws {
            guard let first = values.first else { throw Failure.empty }
            let width = first.count

            guard values.count >= minimumSubjects else {
                throw Failure.tooFewSubjects(needed: minimumSubjects, got: values.count)
            }
            guard width >= minimumRepeats else {
                throw Failure.tooFewRepeats(needed: minimumRepeats, got: width)
            }
            for (index, row) in values.enumerated() where row.count != width {
                throw Failure.raggedRows(expected: width, got: row.count, atRow: index)
            }
            var flatIndex = 0
            for row in values {
                for value in row {
                    guard value.isFinite else { throw Failure.notFinite(atIndex: flatIndex) }
                    flatIndex += 1
                }
            }

            self.values = values
            self.subjectCount = values.count
            self.repeatCount = width
        }

        var flattened: [Double] { values.flatMap { $0 } }
        var observationCount: Int { subjectCount * repeatCount }

        /// Mean of each subject's repeats.
        var subjectMeans: [Double] {
            values.map { row in row.reduce(0, +) / Double(row.count) }
        }

        /// Mean of each repeat across subjects — the "rater" or "session"
        /// means, in ICC terms.
        var repeatMeans: [Double] {
            (0..<repeatCount).map { column in
                var total = 0.0
                for row in values { total += row[column] }
                return total / Double(subjectCount)
            }
        }

        var grandMean: Double {
            let all = flattened
            return all.reduce(0, +) / Double(all.count)
        }
    }

    // MARK: - Paired series

    /// Two measurements of the same thing, in the same order.
    ///
    /// The design Bland & Altman 1986 is written for. The type refuses
    /// mismatched lengths, which is the only way to accidentally compare
    /// subject 4's left cheek to subject 5's right one.
    struct Paired {
        let a: [Double]
        let b: [Double]
        var count: Int { a.count }

        init(a: [Double], b: [Double], minimumCount: Int = 3) throws {
            guard !a.isEmpty, !b.isEmpty else { throw Failure.empty }
            guard a.count == b.count else {
                throw Failure.mismatchedLengths(a.count, b.count)
            }
            guard a.count >= minimumCount else {
                throw Failure.tooFewSubjects(needed: minimumCount, got: a.count)
            }
            for (index, value) in a.enumerated() where !value.isFinite {
                throw Failure.notFinite(atIndex: index)
            }
            for (index, value) in b.enumerated() where !value.isFinite {
                throw Failure.notFinite(atIndex: index)
            }
            self.a = a
            self.b = b
        }

        /// b − a, per pair.
        var differences: [Double] {
            zip(a, b).map { $1 - $0 }
        }

        /// (a + b) / 2, per pair — the x-axis of a Bland-Altman plot.
        ///
        /// The average rather than either series, because neither is a
        /// reference. Plotting against one of them manufactures a correlation
        /// between difference and magnitude out of nothing, which is the single
        /// most common error in applying this method.
        var averages: [Double] {
            zip(a, b).map { ($0 + $1) / 2 }
        }
    }

    // MARK: - Two-way layout

    /// The mean squares of a two-way ANOVA without interaction.
    ///
    /// Factored out because every ICC form is a different ratio of these same
    /// four quantities, and computing them once makes the differences between
    /// the forms legible instead of buried in three near-identical functions.
    struct MeanSquares {
        /// Between subjects ("rows").
        let betweenSubjects: Double
        /// Between repeats/raters ("columns").
        let betweenRepeats: Double
        /// Residual/error.
        let error: Double
        /// Within subjects, i.e. repeats and error pooled — the one-way term.
        let withinSubjects: Double

        let subjectCount: Int
        let repeatCount: Int

        init(_ sample: RepeatedMeasures) {
            let n = sample.subjectCount
            let k = sample.repeatCount
            let grand = sample.grandMean
            let subjectMeans = sample.subjectMeans
            let repeatMeans = sample.repeatMeans

            var subjectSS = 0.0
            for mean in subjectMeans {
                let delta = mean - grand
                subjectSS += delta * delta
            }
            subjectSS *= Double(k)

            var repeatSS = 0.0
            for mean in repeatMeans {
                let delta = mean - grand
                repeatSS += delta * delta
            }
            repeatSS *= Double(n)

            var totalSS = 0.0
            for row in sample.values {
                for value in row {
                    let delta = value - grand
                    totalSS += delta * delta
                }
            }

            let errorSS = totalSS - subjectSS - repeatSS
            let withinSS = totalSS - subjectSS

            self.betweenSubjects = n > 1 ? subjectSS / Double(n - 1) : 0
            self.betweenRepeats = k > 1 ? repeatSS / Double(k - 1) : 0
            self.error = (n > 1 && k > 1) ? errorSS / Double((n - 1) * (k - 1)) : 0
            self.withinSubjects = n * (k - 1) > 0 ? withinSS / Double(n * (k - 1)) : 0
            self.subjectCount = n
            self.repeatCount = k
        }
    }
}
