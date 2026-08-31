import Foundation

/// Does the capture-quality gate actually predict measurement repeatability?
///
/// ## Why this file exists
///
/// `QualityThresholds` opens with an admission: every threshold in it was
/// calibrated against a synthetic fixture, none has been validated against
/// photographs, and the acceptance criterion the whole module claims to meet —
/// OFIQ's, that quality must predict repeatability rather than prettiness — is
/// unverified.
///
/// `brownfield/STATE.md` is blunt about what happens when a surface accumulates
/// instruments in that state:
///
/// > Five instruments now ship with no readings taken. […] Each is written to
/// > be able to return "this was not worth doing". None has been run on real
/// > photographs. **Building a sixth is how a surface accumulates unfalsifiable
/// > machinery** — take a reading first.
///
/// This is the instrument that takes the reading. It consumes what
/// `NoiseHarvest` collects in ordinary use — pairs of captures taken seconds
/// apart, where any difference is by construction measurement error — and asks
/// whether the quality statistics of those frames predict how big that error
/// was.
///
/// ## The test
///
/// For each harvested pair, take the absolute difference in a measurand — that
/// is one realisation of the measurement error — and the worse of the two
/// frames' values for a quality statistic. Regress the first on the second.
///
/// If the gate works, worse quality predicts larger error and the slope is
/// positive and significant. If it does not, the slope is indistinguishable
/// from zero, and **that is a real result the code is written to report**:
/// `Verdict.notPredictive` says so in words, and its recommendation is to stop
/// spending friction on the threshold rather than to tune it.
///
/// ## What it cannot do
///
/// It cannot validate a threshold's *position*, only the direction and strength
/// of the relationship. Finding that `noiseSigma` predicts error does not show
/// that 3.4 is the right place to draw the line; it shows that drawing a line
/// there is meaningful at all. Positioning needs the full study.
///
/// It is also blind to any defect that never occurs in the harvested pairs. The
/// harvest deliberately only asks after a *clean* first capture, so the sample
/// is biased toward good frames — which is the conservative direction for this
/// test, since it removes the easy cases and makes a positive result harder to
/// obtain, but it does mean an absent relationship might be absent only over
/// the narrow range sampled. `Reading.statisticRange` is reported for that
/// reason.
enum QualityCalibration {

    /// One pair's contribution: how big the error was, and how bad the frames
    /// were by one statistic.
    struct Observation: Sendable, Equatable {
        /// |second − first| for the measurand.
        let absoluteDifference: Double
        /// The worse of the two frames' values for the statistic.
        ///
        /// Worse rather than mean, because a pair is only as good as its weaker
        /// frame: the difference between a clean capture and a poor one is
        /// dominated by the poor one.
        let worstStatistic: Double
    }

    /// What the calibration found for one (measurand, statistic) combination.
    struct Reading: Sendable, Equatable {
        let measurand: String
        let statistic: String
        /// Slope of |difference| on the statistic.
        let slope: Double
        let pValue: Double
        /// Pearson correlation, for magnitude.
        let correlation: Double
        let observationCount: Int
        /// Range of the statistic actually observed, which bounds what the
        /// result can be generalised to.
        let statisticRange: ClosedRange<Double>
        /// Whether a *higher* value of this statistic is expected to mean worse
        /// quality. Carried because the direction differs by statistic —
        /// `noiseSigma` rising is worse, `laplacianVariance` rising is better —
        /// and a slope's sign is uninterpretable without it.
        let higherIsWorse: Bool

        var verdict: Verdict {
            guard observationCount >= minimumObservations else {
                return .insufficientData(
                    have: observationCount, need: minimumObservations)
            }
            guard pValue < 0.05 else { return .notPredictive }
            // The slope must point the way the statistic claims. A significant
            // slope in the *wrong* direction is not a success — it means worse
            // frames measured more repeatably, which is either a sign error in
            // the metric or a confound, and is worth flagging loudly rather
            // than counting as validation.
            let pointsRightWay = higherIsWorse ? slope > 0 : slope < 0
            return pointsRightWay ? .predictive : .inverted
        }

        var summary: String {
            String(
                format: "%@ vs %@: slope %.4g, r %.3f, p %.3g, n=%d — %@",
                measurand, statistic, slope, correlation, pValue,
                observationCount, verdict.sentence)
        }
    }

    enum Verdict: Equatable, Sendable {
        /// Worse quality predicts larger error, as intended.
        case predictive
        /// No detectable relationship. The threshold is buying nothing.
        case notPredictive
        /// A significant relationship in the wrong direction.
        case inverted
        case insufficientData(have: Int, need: Int)

        /// Written as a sentence because these are meant to be read by a person
        /// deciding what to do, and "notPredictive" alone reads as a failure
        /// of the calibration rather than as a finding about the gate.
        var sentence: String {
            switch self {
            case .predictive:
                return "worse frames really do measure less repeatably, so "
                    + "gating on this statistic is buying something"
            case .notPredictive:
                return "no relationship — over the range sampled, this "
                    + "statistic does not predict measurement error, and "
                    + "gating on it is spending friction for nothing"
            case .inverted:
                return "RELATIONSHIP IS BACKWARDS — worse frames measured more "
                    + "repeatably, which points at a sign error or a confound, "
                    + "not at a working gate"
            case .insufficientData(let have, let need):
                return "NOT MEASURED — \(have) of \(need) observations"
            }
        }
    }

    /// Fewest observations before a verdict other than `insufficientData`.
    ///
    /// Fifteen. Below that the slope's confidence interval is wide enough that
    /// a null result is uninformative — it would mean "we could not detect a
    /// relationship", which a reader will hear as "there is none".
    static let minimumObservations = 15

    /// Run the calibration for one measurand against one quality statistic.
    static func calibrate(
        measurand: String,
        statistic: String,
        higherIsWorse: Bool,
        pairs: [PersonalNoise.Pair],
        qualityByCapture: [Date: QualityReport]
    ) -> Reading {
        var observations: [Observation] = []

        for pair in pairs {
            guard let a = pair.first[measurand], let b = pair.second[measurand],
                  a.isFinite, b.isFinite else { continue }
            guard let firstReport = qualityByCapture[pair.firstAt],
                  let secondReport = qualityByCapture[pair.secondAt],
                  let firstValue = firstReport.statistics[statistic],
                  let secondValue = secondReport.statistics[statistic],
                  firstValue.isFinite, secondValue.isFinite else { continue }

            observations.append(Observation(
                absoluteDifference: abs(b - a),
                worstStatistic: higherIsWorse
                    ? max(firstValue, secondValue)
                    : min(firstValue, secondValue)
            ))
        }

        let x = observations.map(\.worstStatistic)
        let y = observations.map(\.absoluteDifference)
        let (slope, p) = StatsAgreement.regressionSlope(x: x, y: y)
        let correlation = StatsDescriptive.pearson(x, y)
        let low = x.min() ?? 0
        let high = x.max() ?? 0

        return Reading(
            measurand: measurand,
            statistic: statistic,
            slope: slope,
            pValue: p,
            correlation: correlation,
            observationCount: observations.count,
            statisticRange: low...max(low, high),
            higherIsWorse: higherIsWorse
        )
    }

    /// The statistics worth calibrating, and which direction is worse.
    ///
    /// Not every statistic in a `QualityReport` — only those the gate actually
    /// thresholds on, because a statistic nobody gates on cannot be spending
    /// friction and so has nothing to answer for.
    static let gatedStatistics: [(name: String, higherIsWorse: Bool)] = [
        ("laplacianVariance", false),
        ("tenengrad", false),
        ("gradientAnisotropy", true),
        ("highlightClipFraction", true),
        ("shadowClipFraction", true),
        ("faceDynamicRange", false),
        ("illuminationAsymmetry", true),
        ("hardShadowEdgeStrength", true),
        ("skinLocusDistance", true),
        ("noiseSigma", true),
        ("faceWidthFraction", false),
        ("yawDegrees", true),
    ]

    /// Calibrate every gated statistic against one measurand.
    static func calibrateAll(
        measurand: String,
        pairs: [PersonalNoise.Pair],
        qualityByCapture: [Date: QualityReport]
    ) -> [Reading] {
        gatedStatistics.map {
            calibrate(
                measurand: measurand,
                statistic: $0.name,
                higherIsWorse: $0.higherIsWorse,
                pairs: pairs,
                qualityByCapture: qualityByCapture)
        }
    }

    /// A report a person can act on: which gates are earning their friction.
    ///
    /// Ordered so the useless ones are visible. A gate that is `notPredictive`
    /// across every measurand is a candidate for deletion, and saying so is the
    /// point — `brownfield/reports/CONSUMER_REFRAME.md` puts friction above
    /// almost everything, so a check that costs a retake and predicts nothing
    /// is actively harmful.
    static func report(_ readings: [Reading]) -> String {
        guard !readings.isEmpty else {
            return "NOT MEASURED — no harvested pairs with quality reports yet."
        }
        var lines: [String] = []
        let predictive = readings.filter { $0.verdict == .predictive }
        let useless = readings.filter { $0.verdict == .notPredictive }
        let inverted = readings.filter { $0.verdict == .inverted }
        let thin = readings.filter {
            if case .insufficientData = $0.verdict { return true }
            return false
        }

        lines.append("Quality calibration — does the gate predict repeatability?")
        lines.append("")
        if !inverted.isEmpty {
            lines.append("BACKWARDS (\(inverted.count)) — investigate before shipping:")
            for reading in inverted { lines.append("  " + reading.summary) }
            lines.append("")
        }
        if !predictive.isEmpty {
            lines.append("Earning their friction (\(predictive.count)):")
            for reading in predictive.sorted(by: { abs($0.correlation) > abs($1.correlation) }) {
                lines.append("  " + reading.summary)
            }
            lines.append("")
        }
        if !useless.isEmpty {
            lines.append("Buying nothing over the range sampled (\(useless.count)) — "
                + "consider dropping the gate rather than tuning it:")
            for reading in useless { lines.append("  " + reading.summary) }
            lines.append("")
        }
        if !thin.isEmpty {
            lines.append("NOT MEASURED (\(thin.count)): "
                + thin.map(\.statistic).joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }
}
