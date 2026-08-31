import Foundation

/// Finding the moment a series stopped being about the person.
///
/// ## The brief
///
/// `brownfield/STATE.md`, uncontested next action 4:
///
/// > **Reference-patch drift detector.** The in-frame patch is physically
/// > constant, so any unexplained step in its measured value is an OS update, a
/// > lens hand-off, or a new learned prior. Changepoint-detect on it and
/// > segment the trend at the step rather than reporting through it. **No
/// > published work does this, and it is the only defence found against silent
/// > photometric drift.**
///
/// `ControlDrift` answers *has this one capture drifted from the baseline?*
/// This answers the harder question over a whole series: *when did it change,
/// and should the trend be split there?*
///
/// The difference matters because photometric drift is not usually a one-off.
/// An OS update changes the camera pipeline permanently, so every capture after
/// it is offset from every capture before it. `ControlDrift` would reject each
/// new capture forever; what is needed is to notice the step, cut the series
/// there, and carry on with a new baseline.
///
/// ## The method, and why this one
///
/// Binary segmentation with a CUSUM-style statistic: for every candidate split
/// point, how much better does two-means explain the series than one mean?
/// Take the best, test it against a threshold, recurse into each half.
///
/// It is the simplest method that fits the shape of the problem, and the shape
/// is unusually favourable: the signal being segmented is a quantity that
/// *should not change at all*, so the null model is a constant, and any step is
/// by construction instrumental. A general changepoint problem has to separate
/// real trend from artefact; this one does not.
///
/// PROVENANCE: the *method* is textbook binary segmentation. The threshold is
/// `[inference]` and unvalidated, like everything else in this codebase that
/// has never seen a real capture series.
enum ChangepointDetector {

    /// One point in the control series.
    struct Point: Sendable, Equatable {
        let at: Date
        let value: Double
        /// Provenance, so a detected step can be *explained* rather than only
        /// reported. A step that coincides with an OS change is a different
        /// finding from one that does not.
        let provenance: MeasurementProvenance?

        init(at: Date, value: Double, provenance: MeasurementProvenance? = nil) {
            self.at = at
            self.value = value
            self.provenance = provenance
        }
    }

    /// A detected step.
    struct Changepoint: Sendable, Equatable {
        /// Index of the first point *after* the step.
        let index: Int
        let at: Date
        /// Mean before minus mean after.
        let shift: Double
        /// The test statistic, in units of the series' own noise.
        let strength: Double
        /// What in the provenance changed at this point, if anything.
        ///
        /// The whole value of the composition: a step that lines up with a lens
        /// hand-off is explained, and an unexplained one is a warning that
        /// something changed nobody recorded.
        let explanation: [MeasurementProvenance.Break]

        var isExplained: Bool { !explanation.isEmpty }
    }

    /// Fewest points either side of a candidate split.
    ///
    /// Four. Below that the two-means fit is describing noise — with two points
    /// a side, any series has a "step" somewhere.
    static let minimumSegment = 4

    /// How strong a step must be, in units of the residual standard deviation.
    ///
    /// PROVENANCE: `[inference]`, unvalidated. Deliberately high: a false
    /// changepoint splits a person's history in half and orphans their
    /// baseline, which is a far worse outcome than reporting through a small
    /// step. The asymmetry of the harms sets the threshold, not a p-value.
    static let minimumStrength = 4.0

    /// How much better the two-means model must fit than a straight line.
    ///
    /// A step and a slow ramp both make one mean fit badly, and binary
    /// segmentation on its own cannot tell them apart — VerifyControl caught it
    /// splitting a gentle linear drift as though it were an OS update.
    ///
    /// They are genuinely different findings. A step is instrumental: something
    /// changed between two captures and nothing changed in between. A ramp is
    /// the shape a *real* slow change makes — a control region tanning over a
    /// summer, say — and cutting the series there would discard real history to
    /// defend against an artefact that is not present.
    ///
    /// So a candidate must beat a straight line by this factor in residual
    /// variance, not merely beat a constant. `flat, jump, flat` is what a step
    /// looks like, and a line fits that badly.
    ///
    /// PROVENANCE: `[inference]`, unvalidated.
    static let minimumAdvantageOverRamp = 1.6

    /// Detect changepoints in a control series, earliest first.
    ///
    /// - Parameter points: the control region's readings, in time order.
    static func detect(_ points: [Point]) -> [Changepoint] {
        guard points.count >= minimumSegment * 2 else { return [] }
        var found: [Changepoint] = []
        segment(points, offset: 0, into: &found)
        return found.sorted { $0.index < $1.index }
    }

    private static func segment(
        _ points: [Point],
        offset: Int,
        into found: inout [Changepoint]
    ) {
        guard points.count >= minimumSegment * 2 else { return }
        guard let split = bestSplit(points) else { return }
        guard split.strength >= minimumStrength else { return }

        let before = Array(points[..<split.index])
        let after = Array(points[split.index...])

        found.append(Changepoint(
            index: offset + split.index,
            at: points[split.index].at,
            shift: split.shift,
            strength: split.strength,
            explanation: explain(before: before, after: after)))

        segment(before, offset: offset, into: &found)
        segment(after, offset: offset + split.index, into: &found)
    }

    /// The best single split, by reduction in within-segment variance.
    static func bestSplit(
        _ points: [Point]
    ) -> (index: Int, shift: Double, strength: Double)? {
        let values = points.map(\.value)
        guard values.count >= minimumSegment * 2 else { return nil }

        let total = StatsDescriptive.variance(values)
        guard total > 0 else { return nil }

        var best: (index: Int, shift: Double, strength: Double)?
        for index in minimumSegment...(values.count - minimumSegment) {
            let left = Array(values[..<index])
            let right = Array(values[index...])
            let leftMean = StatsDescriptive.mean(left)
            let rightMean = StatsDescriptive.mean(right)

            // Pooled within-segment variance is the residual after fitting two
            // means. If a step is real this collapses; if it is not, it barely
            // moves.
            var residual = 0.0
            for value in left { residual += (value - leftMean) * (value - leftMean) }
            for value in right { residual += (value - rightMean) * (value - rightMean) }
            let pooled = residual / Double(max(1, values.count - 2))
            guard pooled > 1e-12 else { continue }

            // A two-sample t-like statistic. Not converted to a p-value: the
            // threshold is set by the asymmetry of the harms rather than by a
            // significance level, and dressing it as a p-value would imply a
            // null-hypothesis test nobody is running.
            let standardError = (pooled * (1 / Double(left.count) + 1 / Double(right.count)))
                .squareRoot()
            guard standardError > 1e-12 else { continue }
            let strength = abs(leftMean - rightMean) / standardError

            if best == nil || strength > best!.strength {
                best = (index: index, shift: leftMean - rightMean, strength: strength)
            }
        }

        // A step must beat a straight line, not merely a constant. Without
        // this, any slow drift is reported as an instrument change.
        guard let candidate = best else { return nil }
        let linear = linearResidualVariance(values)
        let stepped = twoMeansResidualVariance(values, splitAt: candidate.index)
        guard stepped > 1e-15 else { return candidate }
        guard linear / stepped >= minimumAdvantageOverRamp else { return nil }
        return candidate
    }

    /// Residual variance after fitting two means either side of a split.
    static func twoMeansResidualVariance(_ values: [Double], splitAt index: Int) -> Double {
        guard index > 0, index < values.count else { return .infinity }
        let left = Array(values[..<index])
        let right = Array(values[index...])
        let leftMean = StatsDescriptive.mean(left)
        let rightMean = StatsDescriptive.mean(right)
        var residual = 0.0
        for value in left { residual += (value - leftMean) * (value - leftMean) }
        for value in right { residual += (value - rightMean) * (value - rightMean) }
        return residual / Double(max(1, values.count - 2))
    }

    /// Residual variance after fitting one straight line.
    ///
    /// The alternative model a genuine step has to beat. Reuses the same
    /// regression `StatsAgreement` uses for proportional bias rather than a
    /// second implementation of least squares.
    static func linearResidualVariance(_ values: [Double]) -> Double {
        guard values.count > 2 else { return .infinity }
        let x = (0..<values.count).map(Double.init)
        let (slope, _) = StatsAgreement.regressionSlope(x: x, y: values)
        let meanX = StatsDescriptive.mean(x)
        let meanY = StatsDescriptive.mean(values)
        let intercept = meanY - slope * meanX
        var residual = 0.0
        for index in 0..<values.count {
            let predicted = intercept + slope * x[index]
            let delta = values[index] - predicted
            residual += delta * delta
        }
        return residual / Double(values.count - 2)
    }

    /// What changed in the provenance across a split.
    ///
    /// Compares the last capture before the step with the first after it. A
    /// step that coincides with an OS update or a lens hand-off is explained;
    /// one that does not is the more worrying case, because something changed
    /// that nothing recorded.
    static func explain(
        before: [Point],
        after: [Point]
    ) -> [MeasurementProvenance.Break] {
        guard let last = before.last?.provenance,
              let first = after.first?.provenance else { return [] }
        return first.breaks(against: last)
    }

    // MARK: - Using the result

    /// The segments a series should be reported in.
    ///
    /// Returns index ranges. A caller charting a trend must draw one line per
    /// segment rather than one through them all — "segment the trend at the
    /// step rather than reporting through it".
    static func segments(_ points: [Point]) -> [Range<Int>] {
        let cuts = detect(points).map(\.index)
        guard !cuts.isEmpty else { return points.isEmpty ? [] : [0..<points.count] }
        var ranges: [Range<Int>] = []
        var start = 0
        for cut in cuts {
            if cut > start { ranges.append(start..<cut) }
            start = cut
        }
        if start < points.count { ranges.append(start..<points.count) }
        return ranges
    }

    /// The most recent segment — the only one a current reading may be compared
    /// against.
    static func currentSegment(_ points: [Point]) -> Range<Int>? {
        segments(points).last
    }

    /// What to tell the person about a detected step.
    ///
    /// An explained step is reassuring and worth saying; an unexplained one is
    /// a genuine warning and says less, because there is less that is known.
    static func message(for changepoint: Changepoint) -> String {
        if let cause = changepoint.explanation.first {
            return "Axis started measuring slightly differently around this "
                + "point. \(cause.explanation) Readings before and after are "
                + "compared separately."
        }
        return "Something about how your photos are being measured changed "
            + "around this point, and Axis cannot tell what. Readings before "
            + "and after are compared separately."
    }
}
