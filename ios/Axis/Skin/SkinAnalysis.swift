import CoreGraphics
import Foundation

/// Frame quality, measured on the pixels rather than asked of the camera.
///
/// `BodyCaptureQuality` does the equivalent job for body captures, but it is
/// built around person detection and joint counts and has nothing to say about
/// a face. These three are what actually govern whether a skin measurement
/// means anything: how sharp the frame is, how well exposed, and how much of it
/// is crushed or blown.
struct SkinFrameQuality: Sendable {
    /// 0..1. Below about 0.3 the frame is visibly soft.
    let sharpness: Double
    /// Mean luma, 0..255.
    let exposure: Double
    /// Fraction of pixels crushed to black or blown to white.
    let clipping: Double
    /// The composite the readout shows, 0..1.
    let confidence: Double

    /// Laplacian variance of a sharp phone photo lands well above this.
    static let sharpnessReference = 260.0
    private static let idealExposure = 128.0

    static func measure(_ raster: SkinRaster) -> SkinFrameQuality {
        let grey = raster.luma()
        let width = raster.width
        let height = raster.height

        // Variance of the Laplacian — the standard cheap focus measure.
        var values: [Double] = []
        values.reserveCapacity(max(0, (width - 2) * (height - 2)))
        for y in 1..<max(2, height - 1) {
            for x in 1..<max(2, width - 1) {
                let i = y * width + x
                values.append(
                    4 * grey[i] - grey[i - 1] - grey[i + 1] - grey[i - width] - grey[i + width]
                )
            }
        }
        let variance: Double
        if values.isEmpty {
            variance = 0
        } else {
            let mean = values.reduce(0, +) / Double(values.count)
            variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        }
        let sharpness = clamp01(variance / sharpnessReference)

        let exposure = grey.isEmpty ? 0 : grey.reduce(0, +) / Double(grey.count)
        let clipped = grey.reduce(0) { $0 + (($1 <= 4 || $1 >= 251) ? 1 : 0) }
        let clipping = grey.isEmpty ? 0 : Double(clipped) / Double(grey.count)

        // Exposure is scored by distance from the middle of the range, since
        // both ends lose the detail every texture measurement depends on.
        let exposureScore = clamp01(1 - abs(exposure - idealExposure) / idealExposure)
        let confidence = clamp01(
            0.5 * sharpness + 0.3 * exposureScore + 0.2 * (1 - clamp01(clipping * 4))
        )

        return SkinFrameQuality(
            sharpness: sharpness,
            exposure: exposure,
            clipping: clipping,
            confidence: confidence
        )
    }
}

/// What one frame contributed.
struct SkinFrameOutcome: Identifiable, Sendable {
    let pose: String
    let found: Bool
    let quality: Double
    let sharpness: Double
    let landmarkConfidence: Double
    let regionsUsed: Int

    var id: String { pose }
}

/// The part of an analysis that is kept with the scan.
///
/// Not the whole analysis: the routine and the prose are rebuilt from this on
/// demand, because they depend on preferences that can change and there is no
/// reason to store a stale copy. The feature vector is kept because a correction
/// needs the measurement it is correcting, and because an improvement to the
/// routine builder should apply to every scan already recorded rather than only
/// to the next one.
struct SkinProfile: Codable, Equatable, Sendable {
    /// Four-letter Baumann code; "?" where the model abstained.
    var code: String
    var primary: SkinPrimaryType
    /// 0..1 confidence in the primary type.
    var confidence: Double
    var severities: [String: Int]
    /// The extractor's output, in `SkinFeature` order.
    var features: [Double]
    var measuredAt: Date

    /// Every field decodes from an older build's vault: `Codable` maps a missing
    /// key to nil, and this type is only ever read through an optional.
    init(
        code: String,
        primary: SkinPrimaryType,
        confidence: Double,
        severities: [String: Int],
        features: [Double],
        measuredAt: Date
    ) {
        self.code = code
        self.primary = primary
        self.confidence = confidence
        self.severities = severities
        self.features = features
        self.measuredAt = measuredAt
    }
}

/// What a bilateral comparison needs from the frame it came from.
struct BilateralSource: @unchecked Sendable {
    let regionMap: SkinRegionMap
    let raster: SkinRaster
}

struct SkinAnalysisResult: Sendable {
    let measured: Bool
    /// Set when the reliability gate refused the frames.
    let blocked: Bool
    let reliability: [SkinSafety.ReliabilityFinding]
    let frames: [SkinFrameOutcome]

    let vector: SkinFeatureVector
    let prediction: [SkinHead: SkinPrediction]
    let skinType: SkinTypeResult?
    let signs: [SkinSignScore]
    let priorities: [SkinSignScore]
    let routine: SkinRoutine?
    let referrals: [SkinSafety.Referral]
    let regions: [SkinRegion: SkinRegionReading]
    let regionsUsed: [SkinRegion]

    let headline: String
    let summary: String
    /// 0..1 — how much of this reading the frames actually supported.
    let confidence: Double

    /// The region masks and working raster of the frame the readings came
    /// from, kept so a bilateral comparison can be run without re-analysing.
    ///
    /// `BilateralExtractor` needs the masks to check that the two sides sample
    /// comparable areas, and the raster to compare their brightness — the one
    /// confound a single frame does not cancel. Re-deriving them would risk
    /// comparing sides measured from a differently-built mask than the readings
    /// came from, which is exactly the resolution-mismatch class of bug the
    /// synthetic fixture caught in the extractor.
    ///
    /// Only the first located frame is kept. A bilateral comparison is a
    /// within-frame operation by definition, so a second frame would be a
    /// different comparison rather than more of this one.
    var bilateralSource: BilateralSource?

    /// One capture-quality report per frame that a face was found in.
    ///
    /// Defaulted so every existing construction site still compiles, and
    /// carried on the result rather than discarded because a stored report is
    /// the raw material `QualityCalibration` needs later. A reading whose
    /// quality statistics were thrown away cannot be used to check whether the
    /// quality gate was worth having.
    var quality: [QualityReport] = []

    /// Signs no frame in this capture set could support.
    ///
    /// Empty when no frame was assessed — an unassessed capture asserts
    /// nothing, which is not the same as everything being blocked.
    var qualityBlockedSigns: Set<SkinSign> {
        SkinQualityBridge.blockedSigns(given: quality)
    }

    /// The defect to explain a suppression with, if there is one.
    var qualityPrimaryCause: QualityMeasure.Defect? {
        SkinQualityBridge.primaryCause(in: quality)
    }

    /// The signs actually worth showing: measured, and supported by the frames.
    ///
    /// This is what a screen should read. Reading `signs` directly bypasses the
    /// gate, and STATE.md records what happens when a rule is available but not
    /// the obvious thing to call.
    var reportableSigns: [SkinSignScore] {
        let blocked = qualityBlockedSigns
        guard !blocked.isEmpty else { return signs }
        return signs.filter { !blocked.contains($0.sign) }
    }

    var profile: SkinProfile? {
        guard measured, let skinType else { return nil }
        var severities: [String: Int] = [:]
        for score in signs { severities[score.sign.rawValue] = score.severity }
        return SkinProfile(
            code: skinType.code,
            primary: skinType.primary,
            confidence: skinType.primaryConfidence,
            severities: severities,
            features: vector.values.map { ($0 * 10_000).rounded() / 10_000 },
            measuredAt: Date()
        )
    }
}

/// The skin pipeline, end to end.
///
///   frames → locate → regions → features → merge → gate → model → type
///          → signs → routine → prose
///
/// Two design decisions carry most of the weight.
///
/// **Merging, not picking.** A capture set is several angles. A front frame sees
/// both cheeks poorly and the nose well; a three-quarter frame is the opposite.
/// Rather than choose one and discard the rest, each feature is averaged over
/// the frames that could actually measure it, weighted by how much that frame
/// should be trusted. A feature no frame could measure stays missing and the
/// model is told so.
///
/// **The gate comes before the model.** Makeup, filters and soft focus all make
/// skin measure better than it is. Running the model anyway and adding a
/// warning would still put a skin type and a shopping list on the screen, and
/// that is what people would read. So the gate returns first, with nothing else.
enum SkinAnalysis {

    struct Frame {
        let pose: String
        let raster: SkinRaster
        /// Landmarks, when the caller already has them.
        ///
        /// The capture flow runs Vision for live framing guidance anyway, so
        /// handing the points along avoids detecting the same face twice. The
        /// tests use the same door, because Vision will not fire on a drawn
        /// fixture and there are no photographs here to give it.
        let points: SkinFacePoints?

        init(pose: String, raster: SkinRaster, points: SkinFacePoints? = nil) {
            self.pose = pose
            self.raster = raster
            self.points = points
        }
    }

    /// The seed model, deserialised once.
    ///
    /// The length check is not ceremony: the feature order is the model's input
    /// contract, and a mismatch between a rebuilt extractor and stale weights
    /// would silently read every column wrong.
    static var seedModel: SkinModelWeights {
        precondition(
            SkinWeights.inputSize == SkinFeature.count,
            "Model weights expect \(SkinWeights.inputSize) features but the extractor produces \(SkinFeature.count). Re-run Tools/train-skin-model.sh."
        )
        return SkinWeights.seed
    }

    static func analyse(
        frames: [Frame],
        preferences: SkinPreferences = .default,
        model: SkinModelWeights? = nil
    ) -> SkinAnalysisResult {
        guard !frames.isEmpty else { return empty("No frames captured.") }

        struct Located {
            let pose: String
            let geometry: SkinGeometry
            let quality: SkinFrameQuality
            let extraction: SkinFeatureExtraction
        }

        var located: [Located] = []
        var outcomes: [SkinFrameOutcome] = []
        var qualityReports: [QualityReport] = []
        var bilateralSource: BilateralSource?

        for frame in frames {
            let quality = SkinFrameQuality.measure(frame.raster)
            let found: SkinGeometry?
            if let points = frame.points {
                found = try? SkinLandmarks.geometry(in: frame.raster, points: points)
            } else {
                found = try? SkinLandmarks.locate(in: frame.raster)
            }
            guard let geometry = found else {
                outcomes.append(SkinFrameOutcome(
                    pose: frame.pose, found: false,
                    quality: round3(quality.confidence), sharpness: round3(quality.sharpness),
                    landmarkConfidence: 0, regionsUsed: 0
                ))
                continue
            }
            // The capture-quality gate runs on the working raster the
            // measurements are actually taken from, not on the original — every
            // threshold in QualityThresholds is calibrated at that resolution
            // and is meaningless at another.
            qualityReports.append(QualityAssessor.assess(
                raster: geometry.raster,
                faceMask: QualityAssessor.mask(from: geometry.skinMask),
                framing: QualityFraming.Input(
                    box: geometry.box,
                    frameWidth: geometry.width,
                    frameHeight: geometry.height,
                    interocular: geometry.interocular,
                    rollDegrees: geometry.roll * 180 / Double.pi,
                    noseTip: geometry.noseTip,
                    leftPupil: geometry.leftPupil,
                    rightPupil: geometry.rightPupil
                )
            ))

            let regions = SkinRegions.build(from: geometry)
            if bilateralSource == nil {
                bilateralSource = BilateralSource(
                    regionMap: regions, raster: geometry.raster)
            }
            let extraction = SkinFeatureExtractor.extract(geometry: geometry, regions: regions)
            located.append(Located(
                pose: frame.pose, geometry: geometry, quality: quality, extraction: extraction
            ))
            outcomes.append(SkinFrameOutcome(
                pose: frame.pose, found: true,
                quality: round3(quality.confidence), sharpness: round3(quality.sharpness),
                landmarkConfidence: round3(geometry.confidence),
                regionsUsed: extraction.regionsUsed.count
            ))
        }

        guard !located.isEmpty else {
            return empty(
                "No face found in any frame — fill more of the viewfinder and face the camera.",
                frames: outcomes
            )
        }

        let merged = merge(located.map { ($0.geometry, $0.quality, $0.extraction) })
        let frameQuality = located.map(\.quality.confidence).reduce(0, +) / Double(located.count)
        // The sharpest frame, not the mean: one good angle is enough to measure
        // texture from, and averaging in a soft one would refuse a usable scan.
        let sharpness = located.map(\.quality.sharpness).max() ?? 0

        let reliability = SkinSafety.assess(
            vector: merged.vector,
            frame: SkinSafety.FrameCondition(quality: frameQuality, sharpness: sharpness),
            regionsUsed: merged.regionsUsed.count
        )

        if SkinSafety.isBlocked(reliability) {
            let blocker = reliability.first { $0.blocking }
            return SkinAnalysisResult(
                measured: false, blocked: true, reliability: reliability, frames: outcomes,
                vector: merged.vector, prediction: [:], skinType: nil, signs: [], priorities: [],
                routine: nil, referrals: [], regions: merged.regions, regionsUsed: merged.regionsUsed,
                headline: "Scan not usable",
                summary: blocker?.message ?? "This frame cannot be measured.",
                confidence: 0,
                bilateralSource: bilateralSource,
                quality: qualityReports
            )
        }

        let prediction = SkinModel.predictAll(model ?? seedModel, input: merged.vector.values)
        let signs = SkinSigns.score(vector: merged.vector, frameQuality: frameQuality)
        let skinType = SkinTypes.resolve(prediction: prediction, signs: signs)
        let routine = SkinRoutines.build(type: skinType, signs: signs, preferences: preferences)
        let priorities = SkinSigns.ranked(signs, limit: 5)

        let confidence = clamp01(
            frameQuality * 0.35
                + merged.vector[.landmarkConfidence] * 0.25
                + Double(merged.regionsUsed.count) / Double(SkinRegion.allCases.count) * 0.25
                + (1 - Double(merged.vector.missing.count) / Double(SkinFeature.count)) * 0.15
        )

        return SkinAnalysisResult(
            measured: true, blocked: false, reliability: reliability, frames: outcomes,
            vector: merged.vector, prediction: prediction, skinType: skinType,
            signs: signs, priorities: priorities, routine: routine,
            referrals: SkinSafety.referrals(signs: signs, vector: merged.vector),
            regions: merged.regions, regionsUsed: merged.regionsUsed,
            headline: headline(type: skinType, priorities: priorities),
            summary: summary(type: skinType, priorities: priorities, signs: signs, routine: routine),
            confidence: round3(confidence),
            bilateralSource: bilateralSource,
            quality: qualityReports
        )
    }

    /// Rebuild an analysis from the profile stored with a scan.
    ///
    /// Everything downstream of the feature vector is deterministic, so it can
    /// simply be recomputed — which also means an improvement to the routine
    /// builder immediately applies to every scan already recorded rather than
    /// only to the next one.
    ///
    /// What cannot be recovered is the per-region map and the frame outcomes:
    /// those are properties of photographs that may be gone. They come back
    /// empty, and the screen shows the regions as unmeasured rather than
    /// inventing them.
    static func rebuild(
        from profile: SkinProfile,
        preferences: SkinPreferences = .default,
        model: SkinModelWeights? = nil
    ) -> SkinAnalysisResult {
        guard profile.features.count == SkinFeature.count else {
            return empty(
                "This scan was recorded by an older version of the analysis and cannot be re-read. Scan again to refresh it.",
                headline: "Reading unavailable"
            )
        }

        let vector = SkinFeatureVector(values: profile.features)
        let prediction = SkinModel.predictAll(model ?? seedModel, input: profile.features)
        // Frame quality is not stored, so confidence is taken from what the
        // reading itself recorded rather than assumed to have been perfect.
        let frameQuality = clamp01(profile.confidence)
        let signs = SkinSigns.score(vector: vector, frameQuality: frameQuality)
        let skinType = SkinTypes.resolve(prediction: prediction, signs: signs)
        let routine = SkinRoutines.build(type: skinType, signs: signs, preferences: preferences)
        let priorities = SkinSigns.ranked(signs, limit: 5)

        return SkinAnalysisResult(
            measured: true, blocked: false, reliability: [], frames: [],
            vector: vector, prediction: prediction, skinType: skinType,
            signs: signs, priorities: priorities, routine: routine,
            referrals: SkinSafety.referrals(signs: signs, vector: vector),
            regions: [:], regionsUsed: [],
            headline: headline(type: skinType, priorities: priorities),
            summary: summary(type: skinType, priorities: priorities, signs: signs, routine: routine),
            confidence: profile.confidence
        )
    }

    // MARK: - Merging

    private struct Merged {
        let vector: SkinFeatureVector
        let regions: [SkinRegion: SkinRegionReading]
        let regionsUsed: [SkinRegion]
    }

    /// Combine several frames into one reading.
    ///
    /// Each frame's contribution to a feature is weighted by that frame's
    /// quality and landmark confidence, and a frame that could not measure the
    /// feature contributes nothing at all rather than contributing its fallback.
    /// That is the difference between three angles improving a measurement and
    /// three angles diluting it towards the midpoint.
    private static func merge(
        _ frames: [(geometry: SkinGeometry, quality: SkinFrameQuality, extraction: SkinFeatureExtraction)]
    ) -> Merged {
        var vector = SkinFeatureVector()

        for feature in SkinFeature.allCases {
            var weighted = 0.0
            var weight = 0.0
            for frame in frames where !frame.extraction.vector.isMissing(feature) {
                let w = max(0.05, frame.quality.confidence * (0.4 + 0.6 * frame.geometry.confidence))
                weighted += frame.extraction.vector[feature] * w
                weight += w
            }
            if weight == 0 {
                vector.markMissing(feature)
            } else {
                vector[feature] = weighted / weight
            }
        }

        // Region readings come from the single frame that saw each region best,
        // not from an average: averaging a well-seen cheek with a foreshortened
        // one is worse than using the good measurement alone.
        var regions: [SkinRegion: SkinRegionReading] = [:]
        var bestScore: [SkinRegion: Double] = [:]
        for frame in frames {
            let score = frame.quality.confidence * frame.geometry.confidence
            for (region, reading) in frame.extraction.readings where score > (bestScore[region] ?? -1) {
                bestScore[region] = score
                regions[region] = reading
            }
        }

        return Merged(
            vector: vector,
            regions: regions,
            regionsUsed: SkinRegion.allCases.filter { regions[$0] != nil }
        )
    }

    // MARK: - Prose

    private static func headline(type: SkinTypeResult, priorities: [SkinSignScore]) -> String {
        guard !type.primaryAbstained else { return "Skin type unclear from this scan" }
        let label = type.primary.label
        guard let top = priorities.first else { return "\(label) skin, nothing flagged" }
        return "\(label) skin · \(top.label.lowercased()) leading"
    }

    /// The paragraph under the headline.
    ///
    /// Written to answer, in order: what type, what is worst, what to do first.
    /// That ordering is deliberate — the action is the part people want, and
    /// burying it under the explanation is how these readouts get skimmed.
    private static func summary(
        type: SkinTypeResult,
        priorities: [SkinSignScore],
        signs: [SkinSignScore],
        routine: SkinRoutine
    ) -> String {
        var parts: [String] = []

        if let name = type.name {
            parts.append("\(type.code) — \(name.lowercased()).")
        } else {
            parts.append("\(type.code) — \(type.description)")
        }

        if priorities.isEmpty {
            parts.append("Nothing measured above the mild band. Keep the routine you have.")
        } else {
            let named = priorities.prefix(3)
                .map { "\($0.label.lowercased()) (\($0.severity))" }
                .joined(separator: ", ")
            parts.append("Leading: \(named).")
        }

        if routine.barrierFirst {
            parts.append(
                "Dryness at \(SkinSigns.severity(signs, .dryness)) and reactivity at \(SkinSigns.severity(signs, .sensitivity)) put every active on hold — barrier first, then re-scan."
            )
        } else if let first = routine.evening.first(where: { $0.phase == .treat }) {
            let cadence = first.frequency == .daily ? "nightly" : "on alternate nights"
            parts.append(
                "Start with \(first.ingredient.name.lowercased()), \(cadence), and change nothing else for a fortnight."
            )
        } else {
            parts.append("Cleanser, moisturiser and daily sunscreen cover what was measured. Nothing stronger is warranted.")
        }

        return parts.joined(separator: " ")
    }

    private static func empty(
        _ message: String,
        headline: String = "No reading",
        frames: [SkinFrameOutcome] = []
    ) -> SkinAnalysisResult {
        SkinAnalysisResult(
            measured: false, blocked: false, reliability: [], frames: frames,
            vector: SkinFeatureVector(), prediction: [:], skinType: nil, signs: [], priorities: [],
            routine: nil, referrals: [], regions: [:], regionsUsed: [],
            headline: headline, summary: message, confidence: 0
        )
    }

    private static func round3(_ value: Double) -> Double {
        (value * 1000).rounded() / 1000
    }
}
