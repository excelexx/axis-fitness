import Foundation

/// What the provider says the request actually cost, and how that compares to
/// what Axis predicted.
///
/// `JudgeCost` models each provider's billing geometry from their published
/// tiling rules. That model is a guess dressed as arithmetic: the rules change,
/// the documentation lags, and an image at a tile boundary can round either
/// way. A wrong estimate about money is the thing that whole file exists to
/// avoid, so leaving the estimate unchecked would be leaving the most important
/// number in it unverified.
///
/// **Every provider already tells the truth in every response.** Gemini returns
/// `usageMetadata`, OpenAI and Anthropic return `usage`. Reading it costs one
/// extra field in a decoder and turns the estimate from a claim into a
/// prediction that can be scored against the outcome.
///
/// Nothing here identifies anything. Token counts, a provider name, and a
/// timestamp — no images, no account, no prompt.
struct ReportedUsage: Equatable, Codable {
    let inputTokens: Int
    let outputTokens: Int

    var totalTokens: Int { inputTokens + outputTokens }
}

/// Reads the reported counts out of a raw response body.
///
/// Deliberately separate from the adapters' own decoders and deliberately
/// total: a provider that stops returning usage, or returns it under a new
/// name, produces `nil` rather than a thrown error. A comparison must never
/// fail because a calibration figure was missing.
enum JudgeUsageReader {

    static func read(_ data: Data, provider: JudgeProvider) -> ReportedUsage? {
        switch provider {
        case .gemini: gemini(data)
        case .openAI: openAI(data)
        case .anthropic: anthropic(data)
        }
    }

    private static func gemini(_ data: Data) -> ReportedUsage? {
        struct Body: Decodable {
            struct Usage: Decodable {
                let promptTokenCount: Int?
                let candidatesTokenCount: Int?
            }
            let usageMetadata: Usage?
        }
        guard
            let usage = (try? JSONDecoder().decode(Body.self, from: data))?.usageMetadata,
            let input = usage.promptTokenCount
        else { return nil }
        return ReportedUsage(
            inputTokens: input,
            outputTokens: usage.candidatesTokenCount ?? 0
        )
    }

    private static func openAI(_ data: Data) -> ReportedUsage? {
        struct Body: Decodable {
            struct Usage: Decodable {
                let prompt_tokens: Int?
                let completion_tokens: Int?
                // The responses API names them differently from chat
                // completions. Both are accepted rather than betting on which
                // endpoint a future adapter uses.
                let input_tokens: Int?
                let output_tokens: Int?
            }
            let usage: Usage?
        }
        guard let usage = (try? JSONDecoder().decode(Body.self, from: data))?.usage else {
            return nil
        }
        guard let input = usage.prompt_tokens ?? usage.input_tokens else { return nil }
        return ReportedUsage(
            inputTokens: input,
            outputTokens: usage.completion_tokens ?? usage.output_tokens ?? 0
        )
    }

    private static func anthropic(_ data: Data) -> ReportedUsage? {
        struct Body: Decodable {
            struct Usage: Decodable {
                let input_tokens: Int?
                let output_tokens: Int?
            }
            let usage: Usage?
        }
        guard
            let usage = (try? JSONDecoder().decode(Body.self, from: data))?.usage,
            let input = usage.input_tokens
        else { return nil }
        return ReportedUsage(
            inputTokens: input,
            outputTokens: usage.output_tokens ?? 0
        )
    }
}

/// One prediction, scored.
struct UsageObservation: Equatable, Codable, Identifiable {
    let id: UUID
    let at: Date
    let provider: JudgeProvider
    /// What `JudgeCost` predicted for the input side.
    let estimatedInput: Int
    /// What the provider said.
    let reported: ReportedUsage

    /// Signed error as a fraction of what was reported. Positive means Axis
    /// over-predicted, which is the safe direction — an overestimate makes
    /// something look more expensive than it is, and nobody is harmed by a
    /// pleasant surprise.
    var relativeError: Double? {
        guard reported.inputTokens > 0 else { return nil }
        return Double(estimatedInput - reported.inputTokens) / Double(reported.inputTokens)
    }

    init(
        id: UUID = UUID(),
        at: Date = Date(),
        provider: JudgeProvider,
        estimatedInput: Int,
        reported: ReportedUsage
    ) {
        self.id = id
        self.at = at
        self.provider = provider
        self.estimatedInput = estimatedInput
        self.reported = reported
    }
}

/// How well the estimate has been doing.
struct UsageCalibration: Equatable {
    let observations: Int
    /// Median signed error. Median rather than mean, for the same reason the
    /// diagnostics screen uses one: a single pathological response should not
    /// define the summary forever.
    let medianError: Double?
    /// The largest absolute error seen, so a summary that reads well on average
    /// cannot hide a case that was badly wrong.
    let worstError: Double?
    let totalReportedTokens: Int

    /// Below this, there is nothing to say about accuracy.
    static let minimumUsefulSample = 5

    /// Within this, the estimate is doing its job. A tenth is well inside the
    /// precision anyone needs from a figure quoted per hundred comparisons.
    static let acceptableError = 0.10

    var hasEnoughToJudge: Bool { observations >= Self.minimumUsefulSample }

    var isAccurate: Bool? {
        guard hasEnoughToJudge, let medianError else { return nil }
        return abs(medianError) <= Self.acceptableError
    }

    /// Stated so it can say the estimate is wrong.
    var summary: String {
        guard observations > 0 else {
            return "No comparisons yet, so the estimate has not been checked against anything."
        }
        guard hasEnoughToJudge, let medianError, let worstError else {
            return """
                \(observations) comparison\(observations == 1 ? "" : "s") measured so far. \
                \(Self.minimumUsefulSample - observations) more before the estimate can be \
                scored.
                """
        }

        let median = percentage(medianError)
        guard abs(medianError) > Self.acceptableError else {
            return """
                Checked against \(observations) real responses: the estimate is within \
                \(median) of what the providers reported, worst case \
                \(percentage(worstError)).
                """
        }
        let direction = medianError > 0 ? "over" : "under"
        return """
            Checked against \(observations) real responses: the estimate is running \
            \(median) \(direction) what the providers reported. The figures above are \
            \(direction)stated by about that much.
            """
    }

    private func percentage(_ value: Double) -> String {
        "\(Int((abs(value) * 100).rounded()))%"
    }
}

/// A bounded record of predictions and outcomes.
///
/// Not scoped per account, unlike everything else in this layer. This measures
/// the *estimator*, not the person: it holds token counts and provider names,
/// and two people on one device calibrating the same arithmetic against the
/// same providers are contributing to the same measurement rather than leaking
/// into each other's.
actor JudgeUsageMonitor {
    static let shared = JudgeUsageMonitor()
    static let capacity = 100
    static let storeKey = "axis.judge.usageObservations"

    private let defaults: UserDefaults
    private var observations: [UsageObservation]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if
            let data = defaults.data(forKey: Self.storeKey),
            let decoded = try? JSONDecoder().decode([UsageObservation].self, from: data)
        {
            observations = decoded
        } else {
            observations = []
        }
    }

    func record(_ observation: UsageObservation) {
        observations.insert(observation, at: 0)
        if observations.count > Self.capacity {
            observations.removeLast(observations.count - Self.capacity)
        }
        persist()
    }

    /// Convenience for the call site that has a response body rather than a
    /// parsed count. Silently does nothing when the provider reported no usage,
    /// because a missing calibration figure is not a failure.
    func record(
        responseBody: Data,
        provider: JudgeProvider,
        estimatedInput: Int,
        at: Date = Date()
    ) {
        guard let reported = JudgeUsageReader.read(responseBody, provider: provider) else {
            return
        }
        record(
            UsageObservation(
                at: at,
                provider: provider,
                estimatedInput: estimatedInput,
                reported: reported
            )
        )
    }

    func recent(limit: Int = capacity) -> [UsageObservation] {
        Array(observations.prefix(limit))
    }

    func clear() {
        observations = []
        defaults.removeObject(forKey: Self.storeKey)
    }

    /// Scored, optionally for one provider.
    ///
    /// Scoping matters here more than it looks: the three providers use
    /// completely different geometry, so an error in the Gemini tiling model
    /// pooled with two accurate ones reads as a small error everywhere rather
    /// than a large error in one place.
    func calibration(provider: JudgeProvider? = nil) -> UsageCalibration {
        let scoped =
            provider.map { wanted in observations.filter { $0.provider == wanted } }
            ?? observations
        let errors = scoped.compactMap(\.relativeError)

        return UsageCalibration(
            observations: scoped.count,
            medianError: Self.median(errors),
            worstError: errors.map(abs).max(),
            totalReportedTokens: scoped.reduce(0) { $0 + $1.reported.totalTokens }
        )
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        guard sorted.count % 2 == 0 else { return sorted[middle] }
        return (sorted[middle - 1] + sorted[middle]) / 2
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(observations) else { return }
        defaults.set(data, forKey: Self.storeKey)
    }
}
