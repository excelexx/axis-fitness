import Foundation

// Trains the skin-typing model and writes `Axis/Skin/SkinWeights.swift`.
//
//   ./ios/Tools/train-skin-model.sh
//   ./ios/Tools/train-skin-model.sh --size 12000 --folds 10 --seed 7
//
// The weights in the repository were produced by this script, from the corpus
// generator in `SkinCorpus.swift`, at the seed recorded in the generated file's
// header. It is deterministic: same flags, same weights, byte for byte. That is
// the point — a checked-in model nobody can reproduce is a magic constant, and
// the whole argument for training here rather than downloading a network is
// that every step is inspectable from inside the repository.
//
// To fine-tune on real labelled captures instead, replace `SkinCorpus.generate`
// below with your own loader. The shape is a feature array in `SkinFeature`
// order plus a class index per head; nothing else in the pipeline changes.

struct Flags {
    var size = 9000
    var seed: UInt32 = 20_260_830
    var folds = 5
    var epochs = 220
    var skipCrossValidation = false
}

func parseFlags() -> Flags {
    var flags = Flags()
    let argv = CommandLine.arguments
    func value(_ name: String) -> Double? {
        guard let index = argv.firstIndex(of: "--\(name)"), index + 1 < argv.count else { return nil }
        return Double(argv[index + 1])
    }
    if let size = value("size") { flags.size = Int(size) }
    if let seed = value("seed") { flags.seed = UInt32(seed) }
    if let folds = value("folds") { flags.folds = Int(folds) }
    if let epochs = value("epochs") { flags.epochs = Int(epochs) }
    flags.skipCrossValidation = argv.contains("--no-cv")
    return flags
}

func percent(_ value: Double) -> String {
    String(format: "%.1f%%", value * 100)
}

func padded(_ text: String, _ width: Int) -> String {
    text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
}


/// `@main` rather than top-level code: top-level statements are only allowed in
/// a file called `main.swift`, and this is compiled alongside the app's own
/// sources rather than as a lone script.
func log(_ line: String) {
    FileHandle.standardError.write((line + "\n").data(using: .utf8)!)
}

@main
struct TrainSkinModel {
    static func main() {
        let flags = parseFlags()
        var options = SkinTraining.Options.default
        options.seed = flags.seed
        options.epochs = flags.epochs

        FileHandle.standardError.write("Generating \(flags.size) samples (seed \(flags.seed))…\n".data(using: .utf8)!)
        let corpus = SkinCorpus.generate(size: flags.size, seed: flags.seed)


        log("Class balance:")
        for head in SkinHead.allCases {
            let counts = SkinCorpus.classCounts(corpus, head: head)
            let summary = zip(head.classes, counts).map { "\($0) \($1)" }.joined(separator: "  ")
            log("  \(padded(head.rawValue, 12)) \(summary)")
        }

        var crossValidationSummary = "skipped"
        if !flags.skipCrossValidation {
            log("\nCross-validating over \(flags.folds) folds…")
            let cv = SkinTraining.crossValidate(corpus, options: options, folds: flags.folds)
            var parts: [String] = []
            for head in SkinHead.allCases {
                let accuracy = cv.accuracy[head] ?? 0
                let spread = cv.spread[head] ?? 0
                let f1 = cv.macroF1[head] ?? 0
                log("  \(padded(head.rawValue, 12)) accuracy \(percent(accuracy)) ± \(percent(spread))  macro-F1 \(String(format: "%.3f", f1))")
                parts.append("\(head.rawValue) \(percent(accuracy)) ± \(percent(spread))")
            }
            crossValidationSummary = "\(flags.folds)-fold: " + parts.joined(separator: ", ")
        }

        log("\nTraining the final model on the full corpus…")
        let result = SkinTraining.train(corpus, options: options)

        log("\nHeld-out metrics (\(result.report.validationSize) samples):")
        for head in SkinHead.allCases {
            guard let metrics = result.report.metrics[head] else { continue }
            log("  \(padded(head.rawValue, 12)) accuracy \(percent(metrics.accuracy))  macro-F1 \(String(format: "%.3f", metrics.macroF1))  log-loss \(String(format: "%.3f", metrics.meanLogLoss))  ECE \(String(format: "%.3f", metrics.calibrationError))")
            log("    when it answers: \(percent(metrics.selectiveAccuracy)) correct over \(percent(metrics.coverage)) of frames")
            log("    confusion (rows = actual, cols = predicted): \(head.classes.joined(separator: ", "))")
            for (index, row) in metrics.confusion.enumerated() {
                let label = padded(head.classes[index], 12)
                let cells = row.map { String(format: "%5d", $0) }.joined()
                log("      \(label) \(cells)")
            }
        }

        // MARK: - Emit

        func literal(_ values: [Double]) -> String {
            guard !values.isEmpty else { return "[]" }
            let rounded = values.map { String(format: "%.5f", $0) }
            var lines: [String] = []
            var index = 0
            while index < rounded.count {
                let slice = rounded[index..<min(rounded.count, index + 6)]
                lines.append("                " + slice.joined(separator: ", "))
                index += 6
            }
            return "[\n" + lines.joined(separator: ",\n") + "\n            ]"
        }

        func network(_ head: SkinHead, _ network: SkinNetwork) -> String {
            """
                .\(head.rawValue): SkinNetwork(
                    inputs: \(network.inputs),
                    hidden: \(network.hidden),
                    outputs: \(network.outputs),
                    hiddenWeights: \(literal(network.hiddenWeights)),
                    hiddenBias: \(literal(network.hiddenBias)),
                    outputWeights: \(literal(network.outputWeights)),
                    outputBias: \(literal(network.outputBias)),
                    temperature: \(String(format: "%.5f", network.temperature)),
                    abstainEntropy: \(String(format: "%.5f", network.abstainEntropy))
                )
            """
        }

        let heldOut = SkinHead.allCases
            .map { "\($0.rawValue) \(percent(result.report.metrics[$0]?.accuracy ?? 0))" }
            .joined(separator: ", ")
        let calibration = SkinHead.allCases
            .map { head -> String in
                let t = result.report.temperature[head] ?? 1
                let ece = result.report.metrics[head]?.calibrationError ?? 0
                return "\(head.rawValue) T=\(String(format: "%.2f", t)) ECE=\(String(format: "%.3f", ece))"
            }
            .joined(separator: ", ")
        let selective = SkinHead.allCases
            .map { head -> String in
                let metrics = result.report.metrics[head]
                return "\(head.rawValue) \(percent(metrics?.selectiveAccuracy ?? 0)) over \(percent(metrics?.coverage ?? 0))"
            }
            .joined(separator: ", ")

        let body = SkinHead.allCases
            .compactMap { head in result.model[head].map { network(head, $0) } }
            .joined(separator: ",\n")

        let source = """
        import Foundation

        /// Trained model weights. GENERATED FILE — do not edit by hand.
        ///
        /// Produced by `Tools/train-skin-model.sh` from the corpus generator in
        /// `SkinCorpus.swift`, which is a simulator of the feature extractor and not a
        /// set of photographs. Read that file's header before trusting these numbers:
        /// they are a documented prior, and the model is meant to be fine-tuned on the
        /// user's own corrections through `SkinPersonalisation`.
        ///
        /// corpus            \(flags.size) samples, seed \(flags.seed)
        /// features          \(SkinFeature.count)
        /// cross validation  \(crossValidationSummary)
        /// held out          \(heldOut)
        /// calibration       \(calibration)
        /// selective         \(selective)
        enum SkinWeights {
            /// The feature count these weights were trained against. `SkinAnalysis`
            /// refuses to run on a mismatch rather than reading the wrong column.
            static let inputSize = \(SkinFeature.count)

            static let seed: SkinModelWeights = [
        \(body)
            ]
        }

        """

        print(source)
        log("\nWrote \(source.count / 1024) kB of weights to stdout.")

    }
}
