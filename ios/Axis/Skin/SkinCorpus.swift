import Foundation

/// The training corpus, and an honest account of where it comes from.
///
/// There is no labelled dermatology dataset in this repository and there is not
/// going to be one: a corpus of real faces is neither mine to distribute nor
/// something a user should have to trust. So the seed weights are trained on a
/// *simulator of the feature extractor*, not on photographs.
///
/// What that means precisely:
///
///   - Each sample starts from latent skin state — how much sebum, how dry, how
///     reactive, how pigmented, how lined — drawn from a plausible population.
///   - The fifty-seven features are generated from those latents using the same
///     relationships the extractor is built on, plus noise, plus the confounds
///     that actually bite: lighting lifts every shine feature at once, deep
///     pigment suppresses measured erythema, a soft frame flattens texture.
///   - The labels come from the latents by explicit rule, not from the features.
///
/// That last point is what makes the exercise worth anything. The model does
/// not see the rule; it has to recover it from a noisy, confounded view, and it
/// fails on the samples where the view genuinely does not contain the answer.
/// Those failures are the point — they are what the abstention threshold and
/// the temperature are fitted against.
///
/// One further thing the simulator models on purpose, because leaving it out
/// produces a flattering and dishonest number: the label is the person's
/// underlying skin type, but the photograph shows one particular Tuesday. Sebum
/// output swings with the hour and the season, a cold week dries everyone out,
/// a moisturiser applied twenty minutes ago hides dryness, a mattifying primer
/// hides oil. `observe` inserts that gap, and it is why the type head lands in
/// the eighties rather than the high nineties. A model that scored 98% here
/// would only mean the simulator had been made too easy.
///
/// What this corpus is: a prior good enough to be useful on day one, and honest
/// about being a prior. What it is not: evidence about real skin. The real
/// signal enters through `SkinPersonalisation`, where the user's own
/// corrections fine-tune the model on the only labels that are ground truth for
/// them.
enum SkinCorpus {

    /// Latent skin state. Everything in 0..1.
    struct Latents {
        var sebumT: Double
        var sebumU: Double
        var dryness: Double
        var reactivity: Double
        var pigmentBurden: Double
        var ageing: Double
        /// Constitutive tone, 0 = deeply pigmented, 1 = very light.
        var tone: Double
        var lesions: Double
        /// The thing that moves under-eye shadow week to week.
        var fatigue: Double
        // Capture nuisance, not skin.
        var lighting: Double
        var softness: Double
        var cast: Double
        var landmarkQuality: Double
    }

    struct Sample {
        var features: [Double]
        var labels: [SkinHead: Int]
    }

    /// Class-defining thresholds. Written once, here, and never inferred.
    enum LabelRules {
        static let oilyZone = 0.55
        static let dryZone = 0.35
        static let dryBarrier = 0.5
        static let sensitive = 0.5
        static let pigmented = 0.5
        static let lined = 0.5
    }

    /// The label rule.
    ///
    /// Deliberately written the way a clinician describes the axes rather than
    /// the way the features happen to fall out, so the model is being asked to
    /// recover a definition it cannot see rather than to reproduce an
    /// arithmetic identity.
    static func label(_ latents: Latents) -> [SkinHead: Int] {
        let tOily = latents.sebumT >= LabelRules.oilyZone
        let uOily = latents.sebumU >= LabelRules.oilyZone
        let uDry = latents.sebumU < LabelRules.dryZone
        let barrierDry = latents.dryness >= LabelRules.dryBarrier

        let type: Int
        if tOily && uOily {
            type = 0 // oily
        } else if !tOily && barrierDry {
            type = 1 // dry
        } else if tOily && (uDry || barrierDry) {
            type = 2 // combination
        } else if latents.sebumT >= LabelRules.dryZone && barrierDry {
            type = 2
        } else {
            type = 3 // normal
        }

        return [
            .type: type,
            .sensitivity: latents.reactivity >= LabelRules.sensitive ? 0 : 1,
            .pigment: latents.pigmentBurden >= LabelRules.pigmented ? 0 : 1,
            .ageing: latents.ageing >= LabelRules.lined ? 0 : 1
        ]
    }

    /// Draw a latent state.
    ///
    /// Four broad archetypes drawn evenly, then blurred so the boundaries are
    /// genuinely fuzzy rather than four separated clusters. The even draw is
    /// deliberate: a realistic population leaves "normal" at a few per cent, and
    /// no amount of class weighting rescues a class the model has seen fifty
    /// times. The prior is restored by the temperature fit and by the fact that
    /// the app never reports a bare class without its probability.
    static func drawLatents(_ random: inout SkinRandom) -> Latents {
        let archetype = Int(random.next() * 4)
        var sebumT: Double
        var sebumU: Double
        var dryness: Double

        switch archetype {
        case 0:
            sebumT = random.bump(centre: 0.78, spread: 0.16)
            sebumU = random.bump(centre: 0.68, spread: 0.18)
            dryness = random.bump(centre: 0.20, spread: 0.16)
        case 1:
            sebumT = random.bump(centre: 0.22, spread: 0.14)
            sebumU = random.bump(centre: 0.16, spread: 0.12)
            dryness = random.bump(centre: 0.68, spread: 0.20)
        case 2:
            sebumT = random.bump(centre: 0.70, spread: 0.18)
            sebumU = random.bump(centre: 0.24, spread: 0.16)
            dryness = random.bump(centre: 0.45, spread: 0.24)
        default:
            sebumT = random.bump(centre: 0.44, spread: 0.16)
            sebumU = random.bump(centre: 0.40, spread: 0.16)
            dryness = random.bump(centre: 0.30, spread: 0.16)
        }

        // Reactivity correlates with dryness — a compromised barrier is a
        // reactive one — but not perfectly, which is why it is a separate axis.
        let reactivity = clamp01(0.35 * dryness + 0.65 * random.bump(centre: 0.45, spread: 0.28))
        let tone = random.uniform(0.05, 0.98)
        // Post-inflammatory marks are both more likely and more persistent on
        // richer tones; the corpus has to carry that or the pigment head learns
        // tone instead.
        let pigmentBurden = clamp01(
            random.bump(centre: 0.42, spread: 0.26) + (1 - tone) * 0.18 + random.bump(centre: 0, spread: 0.10)
        )
        let ageing = clamp01(random.bump(centre: 0.45, spread: 0.30))
        let lesions = clamp01(
            0.45 * sebumT + 0.30 * reactivity + random.bump(centre: 0.15, spread: 0.20) - 0.15
        )

        return Latents(
            sebumT: sebumT,
            sebumU: sebumU,
            dryness: dryness,
            reactivity: reactivity,
            pigmentBurden: pigmentBurden,
            ageing: ageing,
            tone: tone,
            lesions: lesions,
            fatigue: random.bump(centre: 0.45, spread: 0.30),
            lighting: random.bump(centre: 0.50, spread: 0.22),
            softness: random.bump(centre: 0.30, spread: 0.22),
            cast: random.bump(centre: 0.20, spread: 0.16),
            landmarkQuality: random.bump(centre: 0.72, spread: 0.20)
        )
    }

    /// The day's state, given the underlying one.
    ///
    /// Three effects, all of them things that genuinely happen between a
    /// person's skin type and the photograph they take of it:
    ///
    ///   diurnal    sebum output rises through the day and swings with the
    ///              season, so one frame is a noisy read on the underlying rate
    ///   weather    a cold, dry week moves everyone towards the dry end at once
    ///   products   the confound with teeth. A mattifying primer suppresses
    ///              shine on genuinely oily skin; an occlusive moisturiser hides
    ///              flaking on genuinely dry skin. Both push the measurement
    ///              towards the middle, which is exactly the direction that
    ///              turns a correct answer into "normal".
    ///
    /// The label is not recomputed afterwards. That is the point: the model is
    /// asked for the underlying type from a frame that only shows today.
    static func observe(_ latents: Latents, _ random: inout SkinRandom) -> Latents {
        let diurnal = random.gaussian(sigma: 0.11)
        let weather = random.gaussian(sigma: 0.10)
        // A quarter of frames are taken over product that masks the thing being
        // measured — a rate chosen to be a real problem without dominating.
        let masked = random.next() < 0.25
        let mattify = masked && latents.sebumT > 0.5 ? random.uniform(0.15, 0.35) : 0
        let occlude = masked && latents.dryness > 0.45 ? random.uniform(0.15, 0.40) : 0

        var day = latents
        day.sebumT = clamp01(latents.sebumT + diurnal - mattify)
        day.sebumU = clamp01(latents.sebumU + diurnal * 0.8 - mattify * 0.7)
        day.dryness = clamp01(latents.dryness + weather - occlude)
        day.reactivity = clamp01(latents.reactivity + random.gaussian(sigma: 0.09))
        day.fatigue = clamp01(latents.fatigue + random.gaussian(sigma: 0.14))
        day.lesions = clamp01(latents.lesions + random.gaussian(sigma: 0.10))
        // Pigment and structure move over months, not days.
        day.pigmentBurden = clamp01(latents.pigmentBurden + random.gaussian(sigma: 0.04))
        day.ageing = clamp01(latents.ageing + random.gaussian(sigma: 0.03))
        return day
    }

    /// Generate the feature vector a latent state would produce.
    ///
    /// Every line is the extractor's own reasoning run backwards, and the
    /// confounds are deliberate:
    ///
    ///   `lighting` scales every specular feature together, because a brighter
    ///     room genuinely does raise measured shine everywhere — the T:U ratio
    ///     is the feature that survives it, and the model has to discover that.
    ///   `tone` suppresses the erythema index and lifts the melanin index,
    ///     because that is what the optics do. A model trained without it would
    ///     learn "darker skin is calmer skin", which is the exact failure this
    ///     app must not have.
    ///   `softness` flattens every texture feature, so a soft frame looks like
    ///     smooth skin — which is why capture quality is a feature the model can
    ///     see rather than something hidden from it.
    static func features(_ latents: Latents, _ random: inout SkinRandom) -> [Double] {
        var vector = SkinFeatureVector()
        let light = 0.7 + latents.lighting * 0.6
        let sharp = 1 - latents.softness * 0.65

        func noise(_ sigma: Double) -> Double { random.gaussian(sigma: sigma) }
        func set(_ feature: SkinFeature, _ value: Double) { vector[feature] = value }

        // Tone and global colour
        set(.toneITA, latents.tone + noise(0.03))
        set(.melaninGlobal, 0.9 - latents.tone * 0.7 + latents.pigmentBurden * 0.08 + noise(0.05))
        set(
            .erythemaGlobal,
            // Measured redness is real reactivity attenuated by pigment.
            (0.18 + latents.reactivity * 0.5 + latents.lesions * 0.25)
                * (0.45 + latents.tone * 0.55) + noise(0.06)
        )
        set(.lightnessSpread, 0.2 + latents.pigmentBurden * 0.45 + latents.lesions * 0.18 + noise(0.06))
        set(.erythemaSpread, 0.15 + latents.reactivity * 0.4 + latents.lesions * 0.3 + noise(0.07))

        // Shine
        let shineT = latents.sebumT * light
        let shineU = latents.sebumU * light
        set(.shineTZone, shineT + noise(0.06))
        set(.shineUZone, shineU + noise(0.06))
        set(.shineRatio, clamp01(log2((shineT + 0.05) / (shineU + 0.05)) / 3 + 0.5) + noise(0.04))
        set(.shineIntensity, shineT * 0.85 + noise(0.07))
        // Diffuse when it is sebum, tight when it is a lamp — and a bright room
        // makes a point source more likely, which is the confound worth having.
        set(.shineDiffuseness, 0.75 - latents.lighting * 0.25 + noise(0.10))
        set(.shineForehead, shineT * random.uniform(0.9, 1.1) + noise(0.06))
        set(.shineNose, min(1, shineT * random.uniform(1.0, 1.25)) + noise(0.07))
        set(.shineCheek, shineU * random.uniform(0.85, 1.1) + noise(0.06))
        set(.shineChin, shineT * 0.4 + shineU * 0.6 + noise(0.07))

        // Pores — visibility tracks sebum and, separately, structural ageing.
        let pore = 0.15 + latents.sebumT * 0.55 + latents.ageing * 0.25
        set(.poreDensityNose, pore * sharp * random.uniform(0.9, 1.15) + noise(0.07))
        set(.poreDensityCheek, pore * 0.6 * sharp + noise(0.07))
        set(.poreSizeNose, 0.2 + latents.sebumT * 0.4 + latents.ageing * 0.25 + noise(0.08))
        set(.poreCoverageTZone, pore * 0.8 * sharp + noise(0.07))

        // Dryness
        set(.flakeUZone, latents.dryness * 0.85 * sharp + noise(0.07))
        set(.flakeTZone, latents.dryness * 0.45 * sharp * (1 - latents.sebumT * 0.5) + noise(0.06))
        set(.flakeCheek, latents.dryness * 0.9 * sharp + noise(0.08))
        set(.microtextureU, (0.2 + latents.dryness * 0.55 + latents.ageing * 0.15) * sharp + noise(0.07))
        set(
            .roughnessGlobal,
            (0.2 + latents.dryness * 0.35 + latents.lesions * 0.3 + latents.ageing * 0.15) * sharp + noise(0.06)
        )
        set(.roughnessCheek, (0.18 + latents.dryness * 0.45 + latents.ageing * 0.12) * sharp + noise(0.07))

        // Lines
        let line = latents.ageing * sharp
        set(.lineForeheadDensity, line * random.uniform(0.85, 1.15) + noise(0.07))
        // Alignment is high whenever there are real lines and near chance when
        // there are none, which is what makes it informative beyond density.
        set(.lineForeheadAlignment, 0.35 + line * 0.5 + noise(0.09))
        set(.lineForeheadLongest, line * 0.9 + noise(0.09))
        set(.lineGlabella, line * random.uniform(0.6, 1.0) + noise(0.08))
        set(.lineCrowsFeet, line * random.uniform(0.9, 1.2) + noise(0.07))
        set(.lineCrowsFeetLongest, line * 0.85 + noise(0.09))
        set(.lineNasolabial, 0.15 + line * 0.75 + noise(0.08))
        set(.linePerioral, line * 0.7 + noise(0.08))
        set(.lineUnderEye, line * 0.6 + latents.dryness * 0.2 + noise(0.08))

        // Periorbital
        let shadow = latents.fatigue * 0.6 + latents.ageing * 0.3
        set(.underEyeDarkness, 0.15 + shadow * 0.65 + latents.pigmentBurden * 0.2 + noise(0.07))
        set(.underEyeVascular, 0.1 + latents.fatigue * 0.55 * latents.tone + noise(0.08))
        set(.underEyePigment, 0.1 + latents.pigmentBurden * 0.6 * (1 - latents.tone * 0.4) + noise(0.08))
        set(.underEyeAsymmetry, abs(noise(0.12)) + latents.fatigue * 0.1)
        set(.eyeBagShadow, latents.fatigue * 0.55 + latents.ageing * 0.35 + noise(0.08))
        set(.eyeBagSharpness, latents.fatigue * 0.45 + latents.ageing * 0.4 + noise(0.09))
        set(.underEyeLineDensity, line * 0.55 + latents.fatigue * 0.2 + noise(0.08))

        // Pigment
        set(.spotDensity, latents.pigmentBurden * 0.75 * sharp + noise(0.07))
        set(.spotContrast, 0.15 + latents.pigmentBurden * 0.55 + noise(0.08))
        set(.spotSizeMean, 0.25 + latents.pigmentBurden * 0.3 + latents.ageing * 0.2 + noise(0.09))
        set(.melaninSpreadCheek, 0.15 + latents.pigmentBurden * 0.55 + noise(0.07))
        set(.evenness, 1 - (0.2 + latents.pigmentBurden * 0.5 + latents.lesions * 0.2) + noise(0.06))

        // Vascular
        let measuredRed = (0.15 + latents.reactivity * 0.55) * (0.45 + latents.tone * 0.55)
        set(.erythemaCheek, measuredRed + latents.lesions * 0.15 + noise(0.07))
        set(.erythemaNose, measuredRed * 1.1 + noise(0.08))
        set(.erythemaCentralBias, 0.35 + latents.reactivity * 0.4 + noise(0.09))
        set(.erythemaPatchiness, 0.15 + latents.reactivity * 0.45 + latents.lesions * 0.2 + noise(0.08))
        set(.vesselDensity, latents.reactivity * 0.5 * latents.tone * sharp + noise(0.07))

        // Lesions
        set(.lesionDensityTZone, latents.lesions * 0.9 * sharp + noise(0.07))
        set(.lesionDensityUZone, latents.lesions * 0.55 * sharp + noise(0.07))
        set(.lesionSizeMean, 0.2 + latents.lesions * 0.45 + noise(0.08))

        // Structure
        set(.jawlineDefinition, 0.8 - latents.ageing * 0.5 + noise(0.08))
        set(.nasolabialDepth, 0.15 + latents.ageing * 0.7 + noise(0.08))

        // Capture quality
        set(.colourCast, latents.cast + noise(0.04))
        set(.landmarkConfidence, latents.landmarkQuality + noise(0.05))

        return vector.values
    }

    /// Generate a corpus.
    ///
    /// `dropout` is the probability that any one feature is set to the midpoint,
    /// standing in for a region the frame did not cover. Without it the model
    /// leans on features it will not always have.
    static func generate(size: Int, seed: UInt32, dropout: Double = 0.04) -> [Sample] {
        var random = SkinRandom(seed: seed)
        var samples: [Sample] = []
        samples.reserveCapacity(size)

        for _ in 0..<size {
            let latents = drawLatents(&random)
            // Labels from the underlying state, features from the day's state.
            var features = features(observe(latents, &random), &random)
            if dropout > 0 {
                for index in features.indices where random.next() < dropout {
                    features[index] = 0.5
                }
            }
            samples.append(Sample(features: features, labels: label(latents)))
        }
        return samples
    }

    /// Class counts per head, for the class weights and for the report.
    static func classCounts(_ samples: [Sample], head: SkinHead) -> [Int] {
        var counts = [Int](repeating: 0, count: head.classes.count)
        for sample in samples {
            guard let index = sample.labels[head], counts.indices.contains(index) else { continue }
            counts[index] += 1
        }
        return counts
    }

    /// Inverse-frequency class weights, normalised to mean 1.
    ///
    /// Without them a head learns the corpus prior and stops predicting
    /// whichever class is rarest — a real failure mode even on an evenly drawn
    /// corpus, once the label rule collapses several archetypes into "normal".
    static func classWeights(_ samples: [Sample], head: SkinHead) -> [Double] {
        let counts = classCounts(samples, head: head)
        let total = counts.reduce(0, +)
        guard total > 0 else { return counts.map { _ in 1 } }
        let raw = counts.map { $0 == 0 ? 0 : Double(total) / (Double(counts.count) * Double($0)) }
        let mean = raw.reduce(0, +) / Double(max(1, raw.count))
        return mean == 0 ? raw.map { _ in 1 } : raw.map { $0 / mean }
    }
}
