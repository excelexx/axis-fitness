import Foundation

/// A correction the user made to a reading.
///
/// This is the only ground truth the model ever sees. The features are stored
/// alongside because a correction is meaningless without the measurement it
/// corrects, and because fine-tuning needs the input vector, not the
/// photograph — which the user may have chosen not to keep.
///
/// Every field is written by the app and read back through `AccountStore`, so
/// like every other persisted record it decodes from an older build's vault.
struct SkinCorrection: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var head: SkinHead
    /// Index into the head's class list.
    var label: Int
    var features: [Double]
    var createdAt: Date

    /// Validates a correction before it is allowed near the model.
    ///
    /// This guards the most sensitive path in the subsystem: the contents go to
    /// a training loop and then to a recommendation. A label past the end of the
    /// output layer would index off it; a feature outside 0..1 would dominate
    /// every gradient. Both are rejected here rather than defended against
    /// downstream.
    var isValid: Bool {
        guard label >= 0, label < head.classes.count else { return false }
        guard features.count == SkinFeature.count else { return false }
        return features.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1 }
    }
}

/// On-device fine-tuning from the user's own corrections.
///
/// The seed weights come from a simulator. This is where real information
/// enters the model, and the only place it does: when the readout says
/// "combination" and the person says "no, I'm dry", that correction is a
/// genuine label for a genuine face — theirs — and it is worth more than any
/// amount of synthetic prior for that one person.
///
/// Fine-tuning on a handful of examples is a good way to destroy a model, so
/// the three guards below are the substance of this file:
///
///   elastic anchoring   the loss includes a penalty on moving away from the
///                       seed weights, not just on being large. Five corrections
///                       nudge the boundary; they cannot relocate it.
///   last layer only     the hidden layer is frozen. The features it composes
///                       were learned from thousands of samples; the corrections
///                       adjust how those compositions are weighed, not what
///                       they are.
///   replay              each correction trains alongside a sample of the
///                       original corpus, so the model keeps working for the
///                       cases the user has never corrected.
///
/// Everything stays on the device. Corrections live in the account's protected
/// store with everything else, and none of it is transmitted — the judge
/// endpoint elsewhere in the app sends photographs, not this.
enum SkinPersonalisation {

    struct Options {
        /// Steps over the correction set. Small: this is a nudge, not a retrain.
        var epochs = 40
        var learningRate = 0.012
        /// Pull back towards the seed weights. Higher is more conservative.
        var anchorStrength = 0.06
        /// Corpus samples replayed per correction, to prevent forgetting.
        var replayPerCorrection = 24
        var seed: UInt32 = 991
        /// How much more a correction counts than a replayed sample.
        var correctionWeight = 6.0

        static let `default` = Options()
    }

    /// Below this many corrections for a head, the seed weights are left alone.
    static let minimumCorrections = 3

    struct Result {
        var model: SkinModelWeights
        /// Heads that were actually adjusted.
        var adjusted: [SkinHead]
        var agreementBefore: [SkinHead: Double]
        var agreementAfter: [SkinHead: Double]
    }

    /// Fine-tune the seed model on a set of corrections.
    ///
    /// Returns a new model; the seed is never mutated, so the app can always
    /// fall back to it and the user can always reset personalisation.
    static func personalise(
        seed: SkinModelWeights,
        corrections: [SkinCorrection],
        options: Options = .default
    ) -> Result {
        var model = seed
        var adjusted: [SkinHead] = []
        var before: [SkinHead: Double] = [:]
        var after: [SkinHead: Double] = [:]

        for head in SkinHead.allCases {
            guard let network = seed[head] else { continue }
            let forHead = corrections.filter { $0.head == head && $0.isValid }
            before[head] = agreement(network, corrections: forHead)
            after[head] = before[head]

            guard forHead.count >= minimumCorrections else { continue }

            let tuned = tune(network, head: head, corrections: forHead, options: options)
            model[head] = tuned
            after[head] = agreement(tuned, corrections: forHead)
            adjusted.append(head)
        }

        return Result(model: model, adjusted: adjusted, agreementBefore: before, agreementAfter: after)
    }

    private static func tune(
        _ seed: SkinNetwork,
        head: SkinHead,
        corrections: [SkinCorrection],
        options: Options
    ) -> SkinNetwork {
        var network = seed
        var optimisers = SkinOptimisers(network: network, learningRate: options.learningRate)
        var random = SkinRandom(seed: options.seed &+ UInt32(corrections.count))

        // Replay is drawn once and reused, so the run is deterministic — the
        // same corrections always produce the same model, which is what makes
        // "reset personalisation" trustworthy.
        let replay = SkinCorpus.generate(
            size: corrections.count * options.replayPerCorrection,
            seed: options.seed
        )

        var batch: [(features: [Double], label: Int, weight: Double)] = corrections.map {
            ($0.features, $0.label, options.correctionWeight)
        }
        batch += replay.compactMap { sample in
            guard let label = sample.labels[head] else { return nil }
            return (sample.features, label, 1.0)
        }

        for _ in 0..<options.epochs {
            let order = SkinTraining.shuffled(batch, &random)
            var start = 0
            while start < order.count {
                let end = min(order.count, start + 32)
                var gradients = SkinGradients(like: network)
                for item in order[start..<end] {
                    SkinModel.accumulate(
                        network,
                        input: item.features,
                        target: item.label,
                        weight: item.weight,
                        into: &gradients
                    )
                }

                anchor(&gradients.outputWeights, current: network.outputWeights,
                       reference: seed.outputWeights, strength: options.anchorStrength)
                anchor(&gradients.outputBias, current: network.outputBias,
                       reference: seed.outputBias, strength: options.anchorStrength)

                SkinModel.step(
                    &network,
                    gradients: gradients,
                    optimisers: &optimisers,
                    batchSize: end - start,
                    l2: 0,
                    // The hidden layer is frozen: the gradients still flow
                    // through it so there is one code path, and the step
                    // declines to apply them.
                    freezeHidden: true
                )
                start = end
            }
        }

        // Calibration is not re-fitted: there is no held-out set to fit it on,
        // and a temperature fitted on the same handful of corrections would be
        // meaningless.
        return network
    }

    /// Gradient of the anchoring penalty: pull each weight back towards the seed.
    private static func anchor(
        _ gradients: inout [Double],
        current: [Double],
        reference: [Double],
        strength: Double
    ) {
        guard strength > 0 else { return }
        for index in gradients.indices where index < current.count && index < reference.count {
            gradients[index] += strength * (current[index] - reference[index])
        }
    }

    private static func agreement(_ network: SkinNetwork, corrections: [SkinCorrection]) -> Double {
        guard !corrections.isEmpty else { return 1 }
        var correct = 0
        for correction in corrections {
            let probabilities = SkinModel.softmax(
                SkinModel.forward(network, input: correction.features).logits
            )
            if SkinModel.argmax(probabilities) == correction.label { correct += 1 }
        }
        return Double(correct) / Double(corrections.count)
    }

    /// How much personalisation is in effect, for the settings screen.
    ///
    /// Reported as a count per head rather than a single "trained" flag: a user
    /// who has corrected the type axis four times and never touched pigment
    /// should see exactly that, not a claim that the whole model is personal to
    /// them.
    static func summary(_ corrections: [SkinCorrection]) -> [SkinHead: (count: Int, active: Bool)] {
        var summary: [SkinHead: (count: Int, active: Bool)] = [:]
        for head in SkinHead.allCases {
            let count = corrections.filter { $0.head == head }.count
            summary[head] = (count, count >= minimumCorrections)
        }
        return summary
    }
}
