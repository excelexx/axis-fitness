import Foundation

/// Training, evaluation and calibration.
///
/// A real training loop, not a fitting of constants: mini-batch Adam, L2, class
/// weights, early stopping on a held-out split, k-fold cross validation for the
/// numbers that get reported, and a temperature fitted afterwards so the
/// probabilities the app shows a person are calibrated rather than merely
/// ordered.
///
/// It ships in the app rather than living only in the tool, because the same
/// code fine-tunes on the user's own corrections. That is why it is here and
/// written against no platform API.
enum SkinTraining {

    struct Options {
        var epochs = 220
        var batchSize = 32
        var learningRate = 0.045
        var l2 = 6e-4
        var seed: UInt32 = 20_260_830
        /// Share of the training set held out for early stopping and calibration.
        var validationSplit = 0.2
        /// Stop when validation loss has not improved for this many epochs.
        var patience = 25
        var useClassWeights = true
        /// Accuracy a head must reach on the frames it answers. The abstention
        /// threshold is the loosest one that still meets it, so the model
        /// answers as often as it can while keeping the promise the readout
        /// makes.
        var targetAccuracy = 0.90

        static let `default` = Options()
    }

    struct HeadMetrics {
        var accuracy = 0.0
        var macroF1 = 0.0
        var perClassF1: [Double] = []
        /// `confusion[actual][predicted]`.
        var confusion: [[Int]] = []
        var meanLogLoss = 0.0
        /// Expected calibration error over ten bins.
        var calibrationError = 0.0
        var abstentionRate = 0.0
        /// Accuracy over the frames the head was willing to answer.
        var selectiveAccuracy = 0.0
        /// Share of frames it was willing to answer.
        var coverage = 0.0
    }

    struct Report {
        var metrics: [SkinHead: HeadMetrics] = [:]
        var epochsRun: [SkinHead: Int] = [:]
        var temperature: [SkinHead: Double] = [:]
        var abstainEntropy: [SkinHead: Double] = [:]
        var trainSize = 0
        var validationSize = 0
    }

    struct Result {
        var model: SkinModelWeights
        var report: Report
    }

    /// Deterministic Fisher-Yates, so a run is repeatable.
    static func shuffled<T>(_ items: [T], _ random: inout SkinRandom) -> [T] {
        var out = items
        guard out.count > 1 else { return out }
        for i in stride(from: out.count - 1, to: 0, by: -1) {
            let j = Int(random.next() * Double(i + 1))
            out.swapAt(i, min(i, j))
        }
        return out
    }

    static func train(
        _ samples: [SkinCorpus.Sample],
        options: Options = .default
    ) -> Result {
        var random = SkinRandom(seed: options.seed)
        let ordered = shuffled(samples, &random)
        let cut = max(1, Int(Double(ordered.count) * (1 - options.validationSplit)))
        let training = Array(ordered[0..<cut])
        let validation = Array(ordered[cut...])

        var model = SkinModel.newModel(inputs: SkinFeature.count, random: &random)
        var report = Report(trainSize: training.count, validationSize: validation.count)

        for head in SkinHead.allCases {
            guard let initial = model[head] else { continue }
            let weights = options.useClassWeights
                ? SkinCorpus.classWeights(training, head: head)
                : head.classes.map { _ in 1.0 }

            let trained = trainHead(
                initial,
                head: head,
                training: training,
                validation: validation,
                options: options,
                classWeights: weights,
                random: &random
            )

            var calibrated = trained.network
            calibrated.temperature = fitTemperature(calibrated, head: head, samples: validation)
            calibrated.abstainEntropy = fitAbstention(
                calibrated, head: head, samples: validation, targetAccuracy: options.targetAccuracy
            )

            model[head] = calibrated
            report.epochsRun[head] = trained.epochs
            report.temperature[head] = calibrated.temperature
            report.abstainEntropy[head] = calibrated.abstainEntropy
            report.metrics[head] = evaluate(calibrated, head: head, samples: validation)
        }

        return Result(model: model, report: report)
    }

    private struct HeadResult {
        var network: SkinNetwork
        var epochs: Int
    }

    private static func trainHead(
        _ initial: SkinNetwork,
        head: SkinHead,
        training: [SkinCorpus.Sample],
        validation: [SkinCorpus.Sample],
        options: Options,
        classWeights: [Double],
        random: inout SkinRandom
    ) -> HeadResult {
        var network = initial
        var optimisers = SkinOptimisers(network: network, learningRate: options.learningRate)
        var best = network
        var bestLoss = Double.infinity
        var sinceImprovement = 0
        var epoch = 0

        while epoch < options.epochs {
            let order = shuffled(training, &random)
            var start = 0
            while start < order.count {
                let end = min(order.count, start + options.batchSize)
                var gradients = SkinGradients(like: network)
                for sample in order[start..<end] {
                    guard let target = sample.labels[head] else { continue }
                    SkinModel.accumulate(
                        network,
                        input: sample.features,
                        target: target,
                        weight: classWeights.indices.contains(target) ? classWeights[target] : 1,
                        into: &gradients
                    )
                }
                SkinModel.step(
                    &network,
                    gradients: gradients,
                    optimisers: &optimisers,
                    batchSize: end - start,
                    l2: options.l2
                )
                start = end
            }

            let loss = meanLoss(network, head: head, samples: validation)
                + SkinModel.l2Penalty(network, l2: options.l2)
            if loss < bestLoss - 1e-5 {
                bestLoss = loss
                best = network
                sinceImprovement = 0
            } else {
                sinceImprovement += 1
                // Early stopping restores the best weights rather than keeping
                // the last ones, which is the difference between it helping and
                // it doing nothing at all.
                if sinceImprovement >= options.patience { break }
            }
            epoch += 1
        }

        return HeadResult(network: best, epochs: epoch + 1)
    }

    /// Mean cross-entropy on the raw logits — temperature is fitted separately.
    static func meanLoss(_ network: SkinNetwork, head: SkinHead, samples: [SkinCorpus.Sample]) -> Double {
        guard !samples.isEmpty else { return 0 }
        var total = 0.0
        for sample in samples {
            guard let target = sample.labels[head] else { continue }
            let probabilities = SkinModel.softmax(SkinModel.forward(network, input: sample.features).logits)
            total += -log(max(1e-12, probabilities[target]))
        }
        return total / Double(samples.count)
    }

    /// Temperature scaling (Guo et al.).
    ///
    /// A single scalar dividing the logits, chosen to minimise held-out negative
    /// log likelihood. It cannot change any prediction — dividing by a positive
    /// constant preserves the ordering — so it costs nothing in accuracy and
    /// buys probabilities that mean what they say. That matters more here than
    /// usual: the app shows the number to a person and abstains on it.
    ///
    /// Searched by golden section over [0.4, 6], which is ample and needs no
    /// gradient.
    static func fitTemperature(
        _ network: SkinNetwork,
        head: SkinHead,
        samples: [SkinCorpus.Sample]
    ) -> Double {
        guard samples.count >= 8 else { return 1 }

        func objective(_ temperature: Double) -> Double {
            var total = 0.0
            for sample in samples {
                guard let target = sample.labels[head] else { continue }
                let logits = SkinModel.forward(network, input: sample.features).logits
                let probabilities = SkinModel.softmax(logits, temperature: temperature)
                total += -log(max(1e-12, probabilities[target]))
            }
            return total / Double(samples.count)
        }

        let phi = (5.0.squareRoot() - 1) / 2
        var low = 0.4
        var high = 6.0
        var c = high - phi * (high - low)
        var d = low + phi * (high - low)
        var fc = objective(c)
        var fd = objective(d)

        var iteration = 0
        while iteration < 40 && high - low > 1e-3 {
            if fc < fd {
                high = d
                d = c
                fd = fc
                c = high - phi * (high - low)
                fc = objective(c)
            } else {
                low = c
                c = d
                fc = fd
                d = low + phi * (high - low)
                fd = objective(d)
            }
            iteration += 1
        }
        return ((low + high) / 2 * 10_000).rounded() / 10_000
    }

    /// Fit the abstention threshold: selective prediction, done by search.
    ///
    /// Sort the held-out frames by how uncertain the model was, walk down the
    /// list, and take the largest entropy at which accuracy over everything more
    /// confident still clears the target. That is the loosest gate that keeps
    /// the promise, which matters because every abstention is a frame the user
    /// photographed for nothing.
    ///
    /// If even the most confident decile misses the target, the head is not good
    /// enough to answer and the threshold collapses to zero — the readout then
    /// reports the axis as unmeasured, which is the honest outcome.
    static func fitAbstention(
        _ network: SkinNetwork,
        head: SkinHead,
        samples: [SkinCorpus.Sample],
        targetAccuracy: Double
    ) -> Double {
        guard samples.count >= 20 else { return network.abstainEntropy }

        let scored = samples.compactMap { sample -> (entropy: Double, correct: Bool)? in
            guard let target = sample.labels[head] else { return nil }
            let probabilities = SkinModel.softmax(
                SkinModel.forward(network, input: sample.features).logits,
                temperature: network.temperature
            )
            return (
                SkinModel.normalisedEntropy(probabilities),
                SkinModel.argmax(probabilities) == target
            )
        }.sorted { $0.entropy < $1.entropy }

        // A floor on coverage: below this the head answers so rarely that a
        // high selective accuracy is meaningless.
        let minimumAnswered = max(10, Int(Double(scored.count) * 0.15))
        var correct = 0
        var best = 0.0

        for (index, entry) in scored.enumerated() {
            if entry.correct { correct += 1 }
            let answered = index + 1
            guard answered >= minimumAnswered else { continue }
            if Double(correct) / Double(answered) >= targetAccuracy { best = entry.entropy }
        }

        return (min(1, max(0, best)) * 10_000).rounded() / 10_000
    }

    static func evaluate(
        _ network: SkinNetwork,
        head: SkinHead,
        samples: [SkinCorpus.Sample]
    ) -> HeadMetrics {
        let classCount = head.classes.count
        var confusion = [[Int]](repeating: [Int](repeating: 0, count: classCount), count: classCount)
        var correct = 0
        var logLoss = 0.0
        var abstained = 0
        var answered = 0
        var answeredCorrect = 0

        let bins = 10
        var binHits = [Int](repeating: 0, count: bins)
        var binCounts = [Int](repeating: 0, count: bins)
        var binConfidence = [Double](repeating: 0, count: bins)

        for sample in samples {
            guard let actual = sample.labels[head] else { continue }
            let probabilities = SkinModel.softmax(
                SkinModel.forward(network, input: sample.features).logits,
                temperature: network.temperature
            )
            let predicted = SkinModel.argmax(probabilities)
            confusion[actual][predicted] += 1
            if predicted == actual { correct += 1 }
            logLoss += -log(max(1e-12, probabilities[actual]))

            let confidence = probabilities[predicted]
            if SkinModel.normalisedEntropy(probabilities) > network.abstainEntropy {
                abstained += 1
            } else {
                answered += 1
                if predicted == actual { answeredCorrect += 1 }
            }

            let bin = min(bins - 1, Int(confidence * Double(bins)))
            binCounts[bin] += 1
            binConfidence[bin] += confidence
            if predicted == actual { binHits[bin] += 1 }
        }

        let total = max(1, samples.count)
        var calibrationError = 0.0
        for bin in 0..<bins where binCounts[bin] > 0 {
            let accuracy = Double(binHits[bin]) / Double(binCounts[bin])
            let confidence = binConfidence[bin] / Double(binCounts[bin])
            calibrationError += Double(binCounts[bin]) / Double(total) * abs(accuracy - confidence)
        }

        let perClassF1 = f1Scores(confusion)
        return HeadMetrics(
            accuracy: Double(correct) / Double(total),
            macroF1: perClassF1.reduce(0, +) / Double(max(1, perClassF1.count)),
            perClassF1: perClassF1,
            confusion: confusion,
            meanLogLoss: logLoss / Double(total),
            calibrationError: calibrationError,
            abstentionRate: Double(abstained) / Double(total),
            selectiveAccuracy: answered == 0 ? 0 : Double(answeredCorrect) / Double(answered),
            coverage: Double(answered) / Double(total)
        )
    }

    private static func f1Scores(_ confusion: [[Int]]) -> [Double] {
        let classes = confusion.count
        var scores: [Double] = []
        for k in 0..<classes {
            let truePositive = confusion[k][k]
            var predicted = 0
            var actual = 0
            for i in 0..<classes {
                predicted += confusion[i][k]
                actual += confusion[k][i]
            }
            let precision = predicted == 0 ? 0 : Double(truePositive) / Double(predicted)
            let recall = actual == 0 ? 0 : Double(truePositive) / Double(actual)
            scores.append(precision + recall == 0 ? 0 : 2 * precision * recall / (precision + recall))
        }
        return scores
    }

    struct CrossValidation {
        var folds: Int
        var accuracy: [SkinHead: Double] = [:]
        var macroF1: [SkinHead: Double] = [:]
        var spread: [SkinHead: Double] = [:]
    }

    /// K-fold cross validation.
    ///
    /// The single held-out split inside `train` is used for early stopping, so
    /// its metrics are optimistic by construction. These are the numbers worth
    /// quoting, and the spread across folds is quoted with them — a mean
    /// accuracy without a spread hides whether the model is stable or lucky.
    static func crossValidate(
        _ samples: [SkinCorpus.Sample],
        options: Options = .default,
        folds: Int = 5
    ) -> CrossValidation {
        var random = SkinRandom(seed: options.seed ^ 0x5F37_59DF)
        let ordered = shuffled(samples, &random)
        let foldSize = ordered.count / max(1, folds)

        var accuracies: [SkinHead: [Double]] = [:]
        var f1s: [SkinHead: [Double]] = [:]
        for head in SkinHead.allCases {
            accuracies[head] = []
            f1s[head] = []
        }

        for fold in 0..<folds {
            let start = fold * foldSize
            let end = fold == folds - 1 ? ordered.count : start + foldSize
            guard start < end else { continue }
            let test = Array(ordered[start..<end])
            let train = Array(ordered[0..<start]) + Array(ordered[end...])
            guard !test.isEmpty, !train.isEmpty else { continue }

            var foldOptions = options
            foldOptions.seed = options.seed &+ UInt32(fold)
            let result = self.train(train, options: foldOptions)

            for head in SkinHead.allCases {
                guard let network = result.model[head] else { continue }
                let metrics = evaluate(network, head: head, samples: test)
                accuracies[head]?.append(metrics.accuracy)
                f1s[head]?.append(metrics.macroF1)
            }
        }

        var report = CrossValidation(folds: folds)
        for head in SkinHead.allCases {
            let values = accuracies[head] ?? []
            let mean = values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
            report.accuracy[head] = mean
            let scores = f1s[head] ?? []
            report.macroF1[head] = scores.isEmpty ? 0 : scores.reduce(0, +) / Double(scores.count)
            report.spread[head] = values.count < 2
                ? 0
                : (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)).squareRoot()
        }
        return report
    }
}
