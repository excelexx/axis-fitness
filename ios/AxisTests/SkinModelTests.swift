import Foundation
import XCTest

@testable import Axis

/// The classifier, its calibration, and the fine-tuning that is the only route
/// real labels have into it.
final class SkinModelTests: XCTestCase {

    private let midpoint = [Double](repeating: 0.5, count: SkinFeature.count)

    // MARK: - Arithmetic

    /// Without subtracting the maximum first, a logit a diverging run will
    /// genuinely produce overflows to infinity and the whole vector silently
    /// becomes NaN.
    func testSoftmaxSurvivesLogitsThatWouldOverflowANaiveImplementation() {
        let probabilities = SkinModel.softmax([800, 799, 1])
        XCTAssertTrue(probabilities.allSatisfy(\.isFinite))
        XCTAssertGreaterThan(probabilities[0], 0.6)
        XCTAssertEqual(probabilities.reduce(0, +), 1, accuracy: 1e-9)
    }

    /// Abstention is judged on entropy rather than on the top probability
    /// because these two have the same winner and very different meanings.
    func testEntropyDistinguishesATieFromASpreadTheTopValueHides() {
        let tie = SkinModel.normalisedEntropy([0.45, 0.44, 0.06, 0.05])
        let spread = SkinModel.normalisedEntropy([0.45, 0.2, 0.2, 0.15])
        XCTAssertGreaterThan(spread, tie)
        XCTAssertEqual(SkinModel.normalisedEntropy([0.25, 0.25, 0.25, 0.25]), 1, accuracy: 1e-9)
        XCTAssertEqual(SkinModel.normalisedEntropy([1, 0, 0, 0]), 0, accuracy: 1e-9)
    }

    /// Adam is here rather than plain SGD because the features have very
    /// different variances, and one learning rate that suits one starves the
    /// other.
    func testAdamMovesParametersWithVeryDifferentGradientScalesTogether() {
        var parameters = [0.0, 0.0]
        var adam = SkinAdam(size: 2, learningRate: 0.05)
        for _ in 0..<200 {
            adam.apply(
                to: &parameters,
                gradients: [2 * (parameters[0] - 1), 200 * (parameters[1] - 1)]
            )
        }
        XCTAssertEqual(parameters[0], 1, accuracy: 0.1)
        XCTAssertEqual(parameters[1], 1, accuracy: 0.1)
    }

    // MARK: - Learning

    /// The check that the gradients are right: a network that cannot learn a
    /// linearly separable problem has a sign error somewhere.
    func testANetworkLearnsALinearlySeparableRule() {
        var random = SkinRandom(seed: 2)
        var network = SkinNetwork.random(inputs: 2, hidden: 0, outputs: 2, random: &random)
        var optimisers = SkinOptimisers(network: network, learningRate: 0.1)
        let samples: [(x: [Double], y: Int)] = [
            ([0.9, 0.1], 0), ([0.8, 0.2], 0), ([0.1, 0.9], 1), ([0.2, 0.8], 1)
        ]

        for _ in 0..<300 {
            var gradients = SkinGradients(like: network)
            for sample in samples {
                SkinModel.accumulate(network, input: sample.x, target: sample.y, weight: 1, into: &gradients)
            }
            SkinModel.step(&network, gradients: gradients, optimisers: &optimisers, batchSize: samples.count, l2: 0)
        }

        XCTAssertGreaterThan(SkinModel.softmax(SkinModel.forward(network, input: [0.95, 0.05]).logits)[0], 0.9)
        XCTAssertGreaterThan(SkinModel.softmax(SkinModel.forward(network, input: [0.05, 0.95]).logits)[1], 0.9)
    }

    /// XOR is why the type head has a hidden layer at all: combination skin is
    /// high T-zone shine *and* U-zone dryness at once, which no linear function
    /// of those two can express.
    func testOnlyAHiddenLayerLearnsARuleNoLinearModelCanExpress() {
        func train(hidden: Int) -> Int {
            var random = SkinRandom(seed: 7)
            var network = SkinNetwork.random(inputs: 2, hidden: hidden, outputs: 2, random: &random)
            var optimisers = SkinOptimisers(network: network, learningRate: 0.08)
            let samples: [(x: [Double], y: Int)] = [
                ([0, 0], 0), ([1, 1], 0), ([1, 0], 1), ([0, 1], 1)
            ]
            for _ in 0..<3000 {
                var gradients = SkinGradients(like: network)
                for sample in samples {
                    SkinModel.accumulate(network, input: sample.x, target: sample.y, weight: 1, into: &gradients)
                }
                SkinModel.step(&network, gradients: gradients, optimisers: &optimisers, batchSize: 4, l2: 0)
            }
            return samples.filter {
                SkinModel.softmax(SkinModel.forward(network, input: $0.x).logits)[$0.y] > 0.5
            }.count
        }
        XCTAssertEqual(train(hidden: 6), 4)
        XCTAssertLessThan(train(hidden: 0), 4)
    }

    // MARK: - The shipped weights

    func testTheShippedWeightsMatchTheExtractorAndPredictEveryHead() {
        XCTAssertEqual(SkinWeights.inputSize, SkinFeature.count)
        let prediction = SkinModel.predictAll(SkinAnalysis.seedModel, input: midpoint)
        for head in SkinHead.allCases {
            let entry = prediction[head]
            XCTAssertEqual(entry?.probabilities.count, head.classes.count)
            XCTAssertTrue(head.classes.contains(entry?.label ?? ""))
        }
    }

    func testOnlyTheTypeHeadIsNonlinear() {
        XCTAssertGreaterThan(SkinAnalysis.seedModel[.type]?.hidden ?? 0, 0)
        XCTAssertEqual(SkinAnalysis.seedModel[.sensitivity]?.hidden, 0)
    }

    /// A single entropy constant cannot serve a four-class head and a two-class
    /// one: the same entropy that means "genuinely torn" across four means
    /// "85/15, and right nearly every time" across two.
    func testEachHeadCarriesItsOwnFittedThresholds() {
        var thresholds: Set<Double> = []
        for head in SkinHead.allCases {
            guard let network = SkinAnalysis.seedModel[head] else { continue }
            XCTAssertGreaterThan(network.temperature, 0)
            XCTAssertGreaterThan(network.abstainEntropy, 0)
            XCTAssertLessThanOrEqual(network.abstainEntropy, 1)
            thresholds.insert(network.abstainEntropy)
        }
        XCTAssertGreaterThan(thresholds.count, 1, "one constant would not fit every head")
    }

    /// Temperature cannot change which class wins — dividing by a positive
    /// constant preserves the ordering — so it costs nothing in accuracy.
    func testTemperaturePreservesTheWinnerAndOnlyFlattensTheDistribution() {
        guard var sharp = SkinAnalysis.seedModel[.type], var soft = SkinAnalysis.seedModel[.type] else {
            return XCTFail("no type head")
        }
        sharp.temperature = 0.5
        soft.temperature = 4

        let a = SkinModel.predict(sharp, classes: SkinHead.type.classes, input: midpoint)
        let b = SkinModel.predict(soft, classes: SkinHead.type.classes, input: midpoint)
        XCTAssertEqual(a.index, b.index)
        XCTAssertLessThan(b.confidence, a.confidence)
    }

    /// A recommendation nobody can interrogate is indistinguishable from a
    /// guess, so every reading has to be able to say which features moved it.
    func testALinearHeadAttributesItsDecisionExactly() {
        guard let network = SkinAnalysis.seedModel[.sensitivity] else { return XCTFail("no head") }
        let contributions = SkinModel.attribute(network, input: midpoint, classIndex: 0)
        XCTAssertEqual(contributions.count, SkinFeature.count)
        let total = contributions.reduce(0, +) + network.outputBias[0]
        XCTAssertEqual(total, SkinModel.forward(network, input: midpoint).logits[0], accuracy: 1e-6)
    }

    // MARK: - Corpus

    /// A model trained without this learns "darker skin is calmer skin", which
    /// is the exact failure this app must not have.
    func testTheCorpusSuppressesMeasuredRednessOnPigmentedSkinAtEqualReactivity() {
        var base = SkinCorpus.Latents(
            sebumT: 0.4, sebumU: 0.4, dryness: 0.3, reactivity: 0.9, pigmentBurden: 0.3,
            ageing: 0.3, tone: 0.05, lesions: 0.2, fatigue: 0.3,
            lighting: 0.5, softness: 0.2, cast: 0.1, landmarkQuality: 0.85
        )
        var deepRandom = SkinRandom(seed: 4)
        let deep = SkinCorpus.features(base, &deepRandom)
        base.tone = 0.95
        var paleRandom = SkinRandom(seed: 4)
        let pale = SkinCorpus.features(base, &paleRandom)

        XCTAssertLessThan(deep[SkinFeature.erythemaGlobal.offset], pale[SkinFeature.erythemaGlobal.offset])
        XCTAssertGreaterThan(deep[SkinFeature.melaninGlobal.offset], pale[SkinFeature.melaninGlobal.offset])
    }

    /// The confound the simulator exists to model: a brighter room raises every
    /// specular reading at once, and only the T:U ratio survives it.
    func testBrighterLightLooksLikeMoreOilButNotMoreTZoneBias() {
        var base = SkinCorpus.Latents(
            sebumT: 0.6, sebumU: 0.3, dryness: 0.3, reactivity: 0.4, pigmentBurden: 0.3,
            ageing: 0.3, tone: 0.5, lesions: 0.2, fatigue: 0.3,
            lighting: 0.1, softness: 0.2, cast: 0.1, landmarkQuality: 0.85
        )
        var dimRandom = SkinRandom(seed: 3)
        let dim = SkinCorpus.features(base, &dimRandom)
        base.lighting = 0.95
        var brightRandom = SkinRandom(seed: 3)
        let bright = SkinCorpus.features(base, &brightRandom)

        XCTAssertGreaterThan(bright[SkinFeature.shineTZone.offset], dim[SkinFeature.shineTZone.offset])
        XCTAssertLessThan(
            abs(bright[SkinFeature.shineRatio.offset] - dim[SkinFeature.shineRatio.offset]),
            0.2
        )
    }

    func testTheCorpusIsReproducibleFromItsSeed() {
        XCTAssertEqual(
            SkinCorpus.generate(size: 20, seed: 42).first?.features,
            SkinCorpus.generate(size: 20, seed: 42).first?.features
        )
        XCTAssertNotEqual(
            SkinCorpus.generate(size: 20, seed: 42).first?.features,
            SkinCorpus.generate(size: 20, seed: 43).first?.features
        )
    }

    /// Without class weights a head learns the corpus prior and stops predicting
    /// whichever class is rarest.
    func testClassWeightsFavourTheRareClassAndAverageToOne() {
        let corpus = SkinCorpus.generate(size: 600, seed: 11)
        let weights = SkinCorpus.classWeights(corpus, head: .sensitivity)
        XCTAssertEqual(weights.reduce(0, +) / Double(weights.count), 1, accuracy: 1e-9)

        let counts = SkinCorpus.classCounts(corpus, head: .sensitivity)
        let rare = counts[0] < counts[1] ? 0 : 1
        XCTAssertGreaterThan(weights[rare], weights[1 - rare])
    }

    // MARK: - Personalisation

    private func corrections(_ count: Int, head: SkinHead, label: Int) -> [SkinCorrection] {
        (0..<count).map { index in
            var random = SkinRandom(seed: UInt32(100 + index))
            let latents = SkinCorpus.drawLatents(&random)
            return SkinCorrection(
                id: "correction\(index)",
                head: head,
                label: label,
                features: SkinCorpus.features(latents, &random),
                createdAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(index))
            )
        }
    }

    /// These values go to a training loop and then to a recommendation, so a
    /// label past the end of the output layer or a feature outside the
    /// extractor's range is rejected here rather than defended against
    /// downstream.
    func testACorrectionIsValidatedBeforeItGoesNearTheModel() {
        let good = corrections(1, head: .type, label: 2)[0]
        XCTAssertTrue(good.isValid)

        var badLabel = good
        badLabel.label = 9
        XCTAssertFalse(badLabel.isValid)

        var badWidth = good
        badWidth.features = [0.5, 0.5]
        XCTAssertFalse(badWidth.isValid)

        var badRange = good
        badRange.features = good.features.map { _ in 4 }
        XCTAssertFalse(badRange.isValid)
    }

    func testTheModelIsLeftAloneBelowTheCorrectionThreshold() {
        let result = SkinPersonalisation.personalise(
            seed: SkinAnalysis.seedModel, corrections: corrections(2, head: .type, label: 1)
        )
        XCTAssertTrue(result.adjusted.isEmpty)
        XCTAssertEqual(result.model[.type]?.outputWeights, SkinAnalysis.seedModel[.type]?.outputWeights)
    }

    func testOnlyTheCorrectedHeadMovesAndTheSeedIsNeverMutated() {
        let before = SkinAnalysis.seedModel[.type]?.outputWeights
        let result = SkinPersonalisation.personalise(
            seed: SkinAnalysis.seedModel, corrections: corrections(8, head: .pigment, label: 0)
        )
        XCTAssertEqual(result.adjusted, [.pigment])
        XCTAssertEqual(result.model[.type]?.outputWeights, before)
        XCTAssertEqual(SkinAnalysis.seedModel[.type]?.outputWeights, before)
    }

    /// The hidden layer composed its features from thousands of samples. Five
    /// corrections adjust how those compositions are weighed, not what they are.
    func testTheHiddenLayerIsFrozen() {
        let result = SkinPersonalisation.personalise(
            seed: SkinAnalysis.seedModel, corrections: corrections(10, head: .type, label: 1)
        )
        XCTAssertEqual(result.model[.type]?.hiddenWeights, SkinAnalysis.seedModel[.type]?.hiddenWeights)
    }

    /// Anchoring is what stops a handful of corrections from relocating the
    /// decision boundary rather than nudging it.
    func testLooseningTheAnchorMovesTheWeightsFurther() {
        func distance(anchorStrength: Double) -> Double {
            var options = SkinPersonalisation.Options.default
            options.anchorStrength = anchorStrength
            let tuned = SkinPersonalisation.personalise(
                seed: SkinAnalysis.seedModel,
                corrections: corrections(10, head: .ageing, label: 0),
                options: options
            )
            guard let after = tuned.model[.ageing]?.outputWeights,
                  let before = SkinAnalysis.seedModel[.ageing]?.outputWeights else { return 0 }
            return zip(after, before).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }.squareRoot()
        }
        XCTAssertGreaterThan(distance(anchorStrength: 0.001), distance(anchorStrength: 0.5))
    }

    /// Replay is what keeps the model working for everything the user has never
    /// corrected. Without it, ten corrections turn the head into a constant.
    func testBothClassesSurviveBeingCorrectedTowardsOne() {
        let tuned = SkinPersonalisation.personalise(
            seed: SkinAnalysis.seedModel, corrections: corrections(10, head: .pigment, label: 0)
        ).model

        var random = SkinRandom(seed: 9)
        var even = SkinCorpus.drawLatents(&random)
        even.pigmentBurden = 0.02
        var marked = even
        marked.pigmentBurden = 0.98

        var a = SkinRandom(seed: 5)
        var b = SkinRandom(seed: 5)
        guard let network = tuned[.pigment] else { return XCTFail("no head") }
        let evenProbability = SkinModel.softmax(
            SkinModel.forward(network, input: SkinCorpus.features(even, &a)).logits
        )[0]
        let markedProbability = SkinModel.softmax(
            SkinModel.forward(network, input: SkinCorpus.features(marked, &b)).logits
        )[0]
        XCTAssertGreaterThan(markedProbability, evenProbability)
    }

    /// Determinism is what makes "reset personalisation" trustworthy.
    func testFineTuningIsDeterministic() {
        let set = corrections(6, head: .type, label: 3)
        XCTAssertEqual(
            SkinPersonalisation.personalise(seed: SkinAnalysis.seedModel, corrections: set).model[.type]?.outputWeights,
            SkinPersonalisation.personalise(seed: SkinAnalysis.seedModel, corrections: set).model[.type]?.outputWeights
        )
    }

    /// A user who has corrected the type axis four times and never touched
    /// pigment should see exactly that, not a claim that the whole model is
    /// personal to them.
    func testTheSummaryReportsPerHeadRatherThanAsOneFlag() {
        let summary = SkinPersonalisation.summary(
            corrections(4, head: .type, label: 1) + corrections(1, head: .pigment, label: 0)
        )
        XCTAssertEqual(summary[.type]?.count, 4)
        XCTAssertEqual(summary[.type]?.active, true)
        XCTAssertEqual(summary[.pigment]?.active, false)
        XCTAssertEqual(summary[.ageing]?.count, 0)
    }
}
