import Foundation

/// Deterministic PRNG.
///
/// Used only where reproducibility is the point: generating the training
/// corpus, initialising weights, and shuffling batches. It is not cryptographic
/// and must never be used for identifiers or keys — those come from
/// `UUID`/`SecRandomCopyBytes` as they do everywhere else in the app.
struct SkinRandom {
    private var state: UInt32

    init(seed: UInt32) { state = seed }

    /// mulberry32: small, well distributed, and identical across runs for a
    /// seed, which is what makes a training run repeatable.
    mutating func next() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double((t ^ (t >> 14))) / 4_294_967_296
    }

    mutating func uniform(_ low: Double, _ high: Double) -> Double {
        low + next() * (high - low)
    }

    /// Box-Muller, for weight initialisation and corpus noise.
    mutating func gaussian(sigma: Double) -> Double {
        let u = max(1e-9, next())
        let v = next()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v) * sigma
    }

    /// Sum of three uniforms — a cheap bounded stand-in for a normal.
    mutating func bump(centre: Double, spread: Double) -> Double {
        let noise = (next() + next() + next() - 1.5) / 1.5
        return clamp01(centre + noise * spread)
    }
}

/// The four axes the model predicts.
///
/// These are the axes of the Baumann skin-type framework, and splitting the
/// question this way is the reason four small models work where one sixteen-way
/// model would not: the axes are close to independent, so each needs far less
/// data, and one axis being unmeasurable in a frame does not take the others
/// down with it.
enum SkinHead: String, CaseIterable, Codable, Sendable {
    case type, sensitivity, pigment, ageing

    var classes: [String] {
        switch self {
        case .type: return ["oily", "dry", "combination", "normal"]
        case .sensitivity: return ["sensitive", "resistant"]
        case .pigment: return ["pigmented", "even"]
        case .ageing: return ["lined", "firm"]
        }
    }

    /// Hidden units. Only the type head is nonlinear, and for a specific
    /// reason: combination skin is not "medium oiliness", it is high T-zone
    /// shine *and* U-zone dryness at the same time, which no linear function of
    /// those two features can express. The other three axes are monotone in
    /// their features, so a linear model is both sufficient and readable — its
    /// weights are the explanation.
    var hiddenUnits: Int {
        self == .type ? 6 : 0
    }
}

/// One head's parameters.
struct SkinNetwork: Codable, Sendable {
    let inputs: Int
    let hidden: Int
    let outputs: Int
    /// Row-major, `hidden` x `inputs`. Empty when the head is linear.
    var hiddenWeights: [Double]
    var hiddenBias: [Double]
    /// Row-major, `outputs` x (`hidden` when nonlinear, `inputs` when not).
    var outputWeights: [Double]
    var outputBias: [Double]

    /// Divides the logits before the softmax.
    ///
    /// Fitted after training on held-out data. A network trained to convergence
    /// is famously over-confident, and a probability this app shows to a person
    /// should mean what it says. It cannot change which class wins, so it costs
    /// nothing in accuracy.
    var temperature: Double

    /// Normalised entropy above which this head declines to answer, fitted per
    /// head rather than fixed.
    ///
    /// A single constant cannot serve a four-class head and a two-class one:
    /// the same entropy that means "genuinely torn" across four means "85/15,
    /// and right nearly every time" across two. One constant made the binary
    /// heads refuse a third of the frames they would have got right.
    var abstainEntropy: Double

    var outputColumns: Int { hidden > 0 ? hidden : inputs }

    static func random(inputs: Int, hidden: Int, outputs: Int, random: inout SkinRandom) -> SkinNetwork {
        // Xavier: variance 1/fanIn keeps the initial logits inside the range
        // where the softmax gradient has not already vanished.
        let inputScale = (1.0 / Double(max(1, inputs))).squareRoot()
        let hiddenScale = (1.0 / Double(max(1, hidden))).squareRoot()

        var hiddenWeights: [Double] = []
        if hidden > 0 {
            hiddenWeights = (0..<(hidden * inputs)).map { _ in random.gaussian(sigma: inputScale) }
        }
        let columns = hidden > 0 ? hidden : inputs
        let scale = hidden > 0 ? hiddenScale : inputScale
        let outputWeights = (0..<(outputs * columns)).map { _ in random.gaussian(sigma: scale) }

        return SkinNetwork(
            inputs: inputs,
            hidden: hidden,
            outputs: outputs,
            hiddenWeights: hiddenWeights,
            hiddenBias: [Double](repeating: 0, count: hidden),
            outputWeights: outputWeights,
            outputBias: [Double](repeating: 0, count: outputs),
            temperature: 1,
            abstainEntropy: SkinModel.defaultAbstainEntropy
        )
    }
}

typealias SkinModelWeights = [SkinHead: SkinNetwork]

struct SkinPrediction: Equatable, Sendable {
    let label: String
    let index: Int
    let probabilities: [Double]
    let confidence: Double
    /// True when the distribution is too flat to name a winner.
    let abstained: Bool
    /// Normalised entropy, 0 = certain, 1 = uniform.
    let entropy: Double
}

/// Forward pass, prediction and the pieces training needs.
enum SkinModel {

    /// Starting point for the fitted abstention threshold, and the value a
    /// network that has not been through the fit uses. Two-thirds of maximum
    /// entropy: for four classes that is roughly a 0.45 top probability, which
    /// is a coin toss.
    static let defaultAbstainEntropy = 0.67

    struct Forward {
        var hidden: [Double]
        var logits: [Double]
    }

    static func forward(_ network: SkinNetwork, input: [Double]) -> Forward {
        if network.hidden > 0 {
            var hidden = [Double](repeating: 0, count: network.hidden)
            for row in 0..<network.hidden {
                var sum = network.hiddenBias[row]
                let offset = row * network.inputs
                for column in 0..<network.inputs {
                    sum += network.hiddenWeights[offset + column] * input[column]
                }
                hidden[row] = tanh(sum)
            }
            return Forward(hidden: hidden, logits: affine(network, input: hidden))
        }
        return Forward(hidden: [], logits: affine(network, input: input))
    }

    private static func affine(_ network: SkinNetwork, input: [Double]) -> [Double] {
        var out = [Double](repeating: 0, count: network.outputs)
        let columns = network.outputColumns
        for row in 0..<network.outputs {
            var sum = network.outputBias[row]
            let offset = row * columns
            for column in 0..<columns {
                sum += network.outputWeights[offset + column] * input[column]
            }
            out[row] = sum
        }
        return out
    }

    /// Softmax with the maximum subtracted first.
    ///
    /// Without that shift a logit of 800 — which a diverging training run will
    /// produce — overflows to infinity and the whole vector silently becomes
    /// NaN.
    static func softmax(_ logits: [Double], temperature: Double = 1) -> [Double] {
        let t = max(0.05, temperature)
        let scaled = logits.map { $0 / t }
        let highest = scaled.max() ?? 0
        let exponentials = scaled.map { exp($0 - highest) }
        let total = exponentials.reduce(0, +)
        guard total > 0 else {
            return [Double](repeating: 1 / Double(max(1, logits.count)), count: logits.count)
        }
        return exponentials.map { $0 / total }
    }

    /// Shannon entropy, normalised so 1 means "no idea at all".
    ///
    /// Abstention is judged on this rather than on the top probability, because
    /// 0.45/0.44/0.06/0.05 and 0.45/0.20/0.20/0.15 have the same winner and
    /// very different meanings.
    static func normalisedEntropy(_ probabilities: [Double]) -> Double {
        guard probabilities.count > 1 else { return 0 }
        var entropy = 0.0
        for p in probabilities where p > 0 { entropy -= p * log(p) }
        return entropy / log(Double(probabilities.count))
    }

    static func argmax(_ values: [Double]) -> Int {
        var best = 0
        var bestValue = -Double.infinity
        for (index, value) in values.enumerated() where value > bestValue {
            bestValue = value
            best = index
        }
        return best
    }

    static func predict(_ network: SkinNetwork, classes: [String], input: [Double]) -> SkinPrediction {
        let probabilities = softmax(forward(network, input: input).logits, temperature: network.temperature)
        let index = argmax(probabilities)
        let entropy = normalisedEntropy(probabilities)
        return SkinPrediction(
            label: classes.indices.contains(index) ? classes[index] : (classes.first ?? "unknown"),
            index: index,
            probabilities: probabilities,
            confidence: probabilities.indices.contains(index) ? probabilities[index] : 0,
            abstained: entropy > network.abstainEntropy,
            entropy: entropy
        )
    }

    static func predictAll(_ weights: SkinModelWeights, input: [Double]) -> [SkinHead: SkinPrediction] {
        var out: [SkinHead: SkinPrediction] = [:]
        for head in SkinHead.allCases {
            guard let network = weights[head] else { continue }
            out[head] = predict(network, classes: head.classes, input: input)
        }
        return out
    }

    /// Which features moved this decision, most first.
    ///
    /// For a linear head this is exact: the contribution is weight times
    /// feature. For the hidden-layer head it is the gradient of the winning
    /// logit with respect to each input, times the input — a first-order
    /// attribution, which is what "this reading is mostly about your T-zone
    /// shine" should rest on.
    static func attribute(_ network: SkinNetwork, input: [Double], classIndex: Int) -> [Double] {
        var contributions = [Double](repeating: 0, count: network.inputs)

        guard network.hidden > 0 else {
            let offset = classIndex * network.outputColumns
            for index in 0..<network.inputs {
                contributions[index] = network.outputWeights[offset + index] * input[index]
            }
            return contributions
        }

        let pass = forward(network, input: input)
        let slope = pass.hidden.map { 1 - $0 * $0 }
        let columns = network.outputColumns

        for index in 0..<network.inputs {
            var sum = 0.0
            for h in 0..<network.hidden {
                let outWeight = network.outputWeights[classIndex * columns + h]
                let inWeight = network.hiddenWeights[h * network.inputs + index]
                sum += outWeight * slope[h] * inWeight
            }
            contributions[index] = sum * input[index]
        }
        return contributions
    }

    static func newModel(inputs: Int, random: inout SkinRandom) -> SkinModelWeights {
        var model: SkinModelWeights = [:]
        for head in SkinHead.allCases {
            model[head] = SkinNetwork.random(
                inputs: inputs,
                hidden: head.hiddenUnits,
                outputs: head.classes.count,
                random: &random
            )
        }
        return model
    }
}

// MARK: - Gradients

/// Accumulated gradients for one head.
struct SkinGradients {
    var hiddenWeights: [Double]
    var hiddenBias: [Double]
    var outputWeights: [Double]
    var outputBias: [Double]

    init(like network: SkinNetwork) {
        hiddenWeights = [Double](repeating: 0, count: network.hiddenWeights.count)
        hiddenBias = [Double](repeating: 0, count: network.hiddenBias.count)
        outputWeights = [Double](repeating: 0, count: network.outputWeights.count)
        outputBias = [Double](repeating: 0, count: network.outputBias.count)
    }
}

extension SkinModel {
    /// Cross-entropy gradient for one example, accumulated into `gradients`.
    ///
    /// Returns the example's loss. `weight` lets the trainer up-weight rare
    /// classes, which matters here: an unweighted model learns the corpus prior
    /// and stops predicting whichever class is rarest.
    ///
    /// Gradients are taken on the raw logits. Temperature is a post-hoc fit and
    /// must not participate in training, or it would simply rescale the weights.
    @discardableResult
    static func accumulate(
        _ network: SkinNetwork,
        input: [Double],
        target: Int,
        weight: Double,
        into gradients: inout SkinGradients
    ) -> Double {
        let pass = forward(network, input: input)
        let probabilities = softmax(pass.logits)
        let loss = -log(max(1e-12, probabilities[target])) * weight

        var dLogits = [Double](repeating: 0, count: probabilities.count)
        for k in probabilities.indices {
            dLogits[k] = (probabilities[k] - (k == target ? 1 : 0)) * weight
        }

        let outputInput = network.hidden > 0 ? pass.hidden : input
        let columns = network.outputColumns
        for row in 0..<network.outputs {
            let g = dLogits[row]
            gradients.outputBias[row] += g
            let offset = row * columns
            for column in 0..<columns {
                gradients.outputWeights[offset + column] += g * outputInput[column]
            }
        }

        guard network.hidden > 0 else { return loss }

        var dHidden = [Double](repeating: 0, count: network.hidden)
        for h in 0..<network.hidden {
            var sum = 0.0
            for row in 0..<network.outputs {
                sum += dLogits[row] * network.outputWeights[row * columns + h]
            }
            dHidden[h] = sum
        }
        for h in 0..<network.hidden {
            let slope = 1 - pass.hidden[h] * pass.hidden[h]
            let g = dHidden[h] * slope
            gradients.hiddenBias[h] += g
            let offset = h * network.inputs
            for column in 0..<network.inputs {
                gradients.hiddenWeights[offset + column] += g * input[column]
            }
        }
        return loss
    }
}

/// Adam, one instance per parameter tensor.
///
/// Plain SGD would need its learning rate tuned per feature here, because the
/// features have very different variances — landmark confidence barely moves
/// while shine ratio uses its whole range. Adam's per-parameter scaling removes
/// that tuning, which matters because this trainer is meant to be re-run by
/// someone with their own labels and no appetite for hyperparameter search.
struct SkinAdam {
    private var firstMoment: [Double]
    private var secondMoment: [Double]
    private var step = 0
    private let learningRate: Double
    private let beta1: Double
    private let beta2: Double
    private let epsilon: Double

    init(size: Int, learningRate: Double = 0.05, beta1: Double = 0.9, beta2: Double = 0.999, epsilon: Double = 1e-8) {
        firstMoment = [Double](repeating: 0, count: size)
        secondMoment = [Double](repeating: 0, count: size)
        self.learningRate = learningRate
        self.beta1 = beta1
        self.beta2 = beta2
        self.epsilon = epsilon
    }

    mutating func apply(to parameters: inout [Double], gradients: [Double]) {
        guard !parameters.isEmpty else { return }
        step += 1
        let correction1 = 1 - pow(beta1, Double(step))
        let correction2 = 1 - pow(beta2, Double(step))

        for index in parameters.indices {
            let gradient = gradients[index]
            let m = beta1 * firstMoment[index] + (1 - beta1) * gradient
            let v = beta2 * secondMoment[index] + (1 - beta2) * gradient * gradient
            firstMoment[index] = m
            secondMoment[index] = v
            parameters[index] -= learningRate * (m / correction1) / ((v / correction2).squareRoot() + epsilon)
        }
    }
}

/// The four optimisers one head needs.
struct SkinOptimisers {
    var hiddenWeights: SkinAdam
    var hiddenBias: SkinAdam
    var outputWeights: SkinAdam
    var outputBias: SkinAdam

    init(network: SkinNetwork, learningRate: Double) {
        hiddenWeights = SkinAdam(size: network.hiddenWeights.count, learningRate: learningRate)
        hiddenBias = SkinAdam(size: network.hiddenBias.count, learningRate: learningRate)
        outputWeights = SkinAdam(size: network.outputWeights.count, learningRate: learningRate)
        outputBias = SkinAdam(size: network.outputBias.count, learningRate: learningRate)
    }
}

extension SkinModel {
    /// One optimiser step.
    ///
    /// L2 is applied to weights and not to biases — penalising a bias just
    /// fights the class prior, which is information worth keeping.
    static func step(
        _ network: inout SkinNetwork,
        gradients: SkinGradients,
        optimisers: inout SkinOptimisers,
        batchSize: Int,
        l2: Double,
        freezeHidden: Bool = false
    ) {
        let scale = 1 / Double(max(1, batchSize))

        var outputWeightGradients = gradients.outputWeights.map { $0 * scale }
        if l2 > 0 {
            for index in outputWeightGradients.indices {
                outputWeightGradients[index] += l2 * network.outputWeights[index]
            }
        }
        optimisers.outputWeights.apply(to: &network.outputWeights, gradients: outputWeightGradients)
        optimisers.outputBias.apply(
            to: &network.outputBias,
            gradients: gradients.outputBias.map { $0 * scale }
        )

        guard network.hidden > 0, !freezeHidden else { return }

        var hiddenWeightGradients = gradients.hiddenWeights.map { $0 * scale }
        if l2 > 0 {
            for index in hiddenWeightGradients.indices {
                hiddenWeightGradients[index] += l2 * network.hiddenWeights[index]
            }
        }
        optimisers.hiddenWeights.apply(to: &network.hiddenWeights, gradients: hiddenWeightGradients)
        optimisers.hiddenBias.apply(
            to: &network.hiddenBias,
            gradients: gradients.hiddenBias.map { $0 * scale }
        )
    }

    static func l2Penalty(_ network: SkinNetwork, l2: Double) -> Double {
        guard l2 > 0 else { return 0 }
        let hidden = network.hiddenWeights.reduce(0) { $0 + $1 * $1 }
        let output = network.outputWeights.reduce(0) { $0 + $1 * $1 }
        return (l2 / 2) * (hidden + output)
    }
}
