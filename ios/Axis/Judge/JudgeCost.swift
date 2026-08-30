import CoreGraphics
import Foundation
import ImageIO

/// What a comparison costs, in the only unit Axis can honestly compute.
///
/// `JudgeBudgetLedger` caps the number of calls, and that catches a runaway
/// loop. It does not answer the question people actually have, which is what
/// this is going to cost them — and a panel makes that worse, because three
/// members at three different price points is not three times one price.
///
/// **So why is there no price table here?**
///
/// Because Axis cannot know the price. The key belongs to the person, not to
/// this app, and what they are billed depends on their account: free tiers,
/// prepaid credits, negotiated rates, batch discounts, regional pricing, and a
/// published per-token rate that changes without notice. A hardcoded table
/// would be right for some people, wrong for others, and silently stale for
/// everyone within a quarter — and it would be *presented* with the authority
/// of a number the app computed.
///
/// A wrong number about money is worse than no number about money. Someone who
/// trusts an underestimate and gets a bill has been actively misled by a
/// feature that existed to reassure them.
///
/// What Axis **can** compute honestly is the token count, because that is a
/// property of the request it is about to make: the image dimensions are known,
/// each provider's tiling geometry is documented, and the prompt is a constant
/// in this repository. So this estimates tokens, states the arithmetic it used,
/// and lets the person supply the rate from their own billing page if they want
/// it turned into money.
enum JudgeCost {

    // MARK: - Tokens

    /// An estimate of one comparison's input tokens, with its working.
    struct Estimate: Equatable {
        let imageTokens: Int
        let promptTokens: Int
        /// The images, as sent. Two per comparison.
        let imageCount: Int

        var totalTokens: Int { imageTokens + promptTokens }

        /// How the image figure was reached, in the provider's own terms.
        let method: String
    }

    /// Output tokens are bounded by the schema, not estimated.
    ///
    /// Every provider is given a response schema with five fields, two of them
    /// short string arrays. A verdict is a few hundred tokens and cannot be
    /// more, because the schema does not permit prose. Stated as a constant
    /// rather than modelled, since modelling it would be modelling a bound the
    /// request already enforces.
    static let boundedOutputTokens = 300

    /// The prompt, measured rather than guessed.
    ///
    /// Roughly four characters to a token across every tokeniser in use here.
    /// Approximate on purpose — this is a estimate presented as an estimate,
    /// and shipping a tokeniser per provider to refine a figure nobody is
    /// billed on directly would be effort spent in the wrong place.
    static func promptTokens(for request: CompareRequest) -> Int {
        let text = JudgePrompt.text(for: request)
        return max(1, Int((Double(text.count) / 4).rounded(.up)))
    }

    // MARK: - Image tokens, per provider

    /// Gemini: images are tiled on a 768×768 grid.
    ///
    /// Anything at or below one tile is a flat cost; above it, the image is
    /// scaled and cut into tiles, each charged at the same flat rate.
    static func geminiImageTokens(width: Int, height: Int) -> Int {
        let tile = 768
        let perTile = 258
        guard width > tile || height > tile else { return perTile }
        let across = Int(ceil(Double(width) / Double(tile)))
        let down = Int(ceil(Double(height) / Double(tile)))
        return across * down * perTile
    }

    /// Anthropic: tokens scale with area, at roughly one per 750 pixels, with
    /// the long edge capped at 1568 before that is computed.
    static func anthropicImageTokens(width: Int, height: Int) -> Int {
        let cap = 1568
        var width = Double(width)
        var height = Double(height)
        let longEdge = max(width, height)
        if longEdge > Double(cap) {
            let scale = Double(cap) / longEdge
            width *= scale
            height *= scale
        }
        return max(1, Int((width * height / 750).rounded()))
    }

    /// OpenAI: a flat base plus a per-tile charge on a 512×512 grid, after
    /// fitting the image inside 2048 and then the short side to 768.
    static func openAIImageTokens(width: Int, height: Int) -> Int {
        let base = 85
        let perTile = 170
        var width = Double(width)
        var height = Double(height)

        let longEdge = max(width, height)
        if longEdge > 2048 {
            let scale = 2048 / longEdge
            width *= scale
            height *= scale
        }
        let shortEdge = min(width, height)
        if shortEdge > 768 {
            let scale = 768 / shortEdge
            width *= scale
            height *= scale
        }

        let across = Int(ceil(width / 512))
        let down = Int(ceil(height / 512))
        return base + across * down * perTile
    }

    static func imageTokens(width: Int, height: Int, provider: JudgeProvider) -> Int {
        switch provider {
        case .gemini: geminiImageTokens(width: width, height: height)
        case .anthropic: anthropicImageTokens(width: width, height: height)
        case .openAI: openAIImageTokens(width: width, height: height)
        }
    }

    private static func method(for provider: JudgeProvider, width: Int, height: Int) -> String {
        switch provider {
        case .gemini:
            let tiles = max(1, geminiImageTokens(width: width, height: height) / 258)
            return "\(tiles) tile\(tiles == 1 ? "" : "s") of 768×768, 258 tokens each"
        case .anthropic:
            return "area ÷ 750, capped at a 1568px long edge"
        case .openAI:
            let tiles = max(0, (openAIImageTokens(width: width, height: height) - 85) / 170)
            return "85 base plus \(tiles) tile\(tiles == 1 ? "" : "s") of 512×512 at 170 each"
        }
    }

    /// The whole request, per provider, from a prepared pair.
    ///
    /// Takes the prepared dimensions rather than the capture's, because the
    /// pipeline resizes before sending and estimating from the original would
    /// overstate the cost by an order of magnitude — which is the failure mode
    /// this whole file is trying to avoid, pointed the other way.
    static func estimate(
        pair: JudgeImagePipeline.PreparedPair,
        request: CompareRequest,
        provider: JudgeProvider
    ) -> Estimate {
        let perImage = imageTokens(
            width: pair.baseline.pixelWidth,
            height: pair.baseline.pixelHeight,
            provider: provider
        )
        return Estimate(
            imageTokens: perImage * 2,
            promptTokens: promptTokens(for: request),
            imageCount: 2,
            method: method(
                for: provider,
                width: pair.baseline.pixelWidth,
                height: pair.baseline.pixelHeight
            )
        )
    }

    /// The input estimate for a request whose images are already encoded.
    ///
    /// Reads the dimensions out of the JPEG headers rather than taking a
    /// `PreparedPair`, because the adapters see a `CompareRequest` and nothing
    /// upstream of it. `CGImageSource` reads only the header when asked for
    /// properties, so this does not decode either image.
    ///
    /// Returns nil rather than guessing when the dimensions cannot be read. A
    /// calibration figure derived from a zero is worse than no figure: it would
    /// score the estimator against an input it never had.
    static func estimatedInput(
        for request: CompareRequest,
        provider: JudgeProvider
    ) -> Int? {
        guard let size = pixelSize(of: request.baselineJPEG) else { return nil }
        return promptTokens(for: request)
            + 2 * imageTokens(width: size.width, height: size.height, provider: provider)
    }

    static func pixelSize(of jpeg: Data) -> (width: Int, height: Int)? {
        guard
            let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [String: Any],
            let width = properties[kCGImagePropertyPixelWidth as String] as? Int,
            let height = properties[kCGImagePropertyPixelHeight as String] as? Int
        else { return nil }
        return (width, height)
    }

    // MARK: - Turning tokens into money, if the person supplies a rate

    /// A rate the person entered from their own billing page.
    ///
    /// Stored per provider. Deliberately theirs to enter and theirs to correct:
    /// this app has no business asserting what somebody's account is charged.
    struct Rate: Codable, Equatable {
        /// Currency units per million input tokens.
        var inputPerMillion: Double
        /// Currency units per million output tokens.
        var outputPerMillion: Double
        /// When the person entered it, so a stale rate can be shown as stale
        /// rather than as current.
        var enteredAt: Date

        func cost(input: Int, output: Int) -> Double {
            (Double(input) / 1_000_000) * inputPerMillion
                + (Double(output) / 1_000_000) * outputPerMillion
        }

        /// Past this, the figure is presented as "based on a rate you entered
        /// N months ago" rather than as a current cost.
        static let stalenessInterval: TimeInterval = 90 * 86_400

        func isStale(now: Date = Date()) -> Bool {
            now.timeIntervalSince(enteredAt) > Self.stalenessInterval
        }
    }

    /// Where rates live. Same store as the rest of the judge preferences, and
    /// the same reason: a preference, not data.
    enum Rates {
        private static func key(_ provider: JudgeProvider) -> String {
            "axis.judge.rate.\(provider.rawValue)"
        }

        static func rate(for provider: JudgeProvider) -> Rate? {
            guard
                let data = JudgeSettings.store.data(forKey: key(provider)),
                let decoded = try? JSONDecoder().decode(Rate.self, from: data)
            else { return nil }
            return decoded
        }

        static func set(_ rate: Rate?, for provider: JudgeProvider) {
            guard let rate, let data = try? JSONEncoder().encode(rate) else {
                JudgeSettings.store.removeObject(forKey: key(provider))
                return
            }
            JudgeSettings.store.set(data, forKey: key(provider))
        }

        static var configured: Set<JudgeProvider> {
            Set(JudgeProvider.allCases.filter { rate(for: $0) != nil })
        }
    }

    // MARK: - Reporting

    /// What one comparison is expected to cost, stated at whatever precision is
    /// actually available.
    struct Projection: Equatable {
        let tokens: Int
        let method: String
        /// Nil when the person has not supplied a rate. The token figure stands
        /// on its own; the money figure does not exist rather than being
        /// guessed.
        let money: Double?
        let rateIsStale: Bool

        /// How many comparisons to quote when one of them is worth less than a
        /// cent.
        ///
        /// At a tenth of a dollar per million tokens, one comparison costs
        /// about fourteen hundredths of a cent — which a currency formatter
        /// renders as **$0.00**. That is not a rounding nicety, it is the
        /// misleading underestimate this whole file exists to avoid, arriving
        /// through the formatter instead of through a price table. Somebody
        /// reading "$0.00" concludes the feature is free.
        ///
        /// A hundred is chosen because it is a plausible amount of use — a
        /// daily check-in for three months — rather than a round number picked
        /// to make the arithmetic tidy.
        static let batchSize = 100

        /// True when one comparison costs less than the smallest unit the
        /// currency can express.
        var isSubCent: Bool {
            guard let money else { return false }
            return money > 0 && money < 0.01
        }

        private var currencyCode: String {
            Locale.current.currency?.identifier ?? "USD"
        }

        /// One sentence. Never presents a token count as a cost, never presents
        /// an entered rate as though Axis knew it, and never rounds a real cost
        /// down to nothing.
        var summary: String {
            let tokenText = "About \(tokens.formatted()) input tokens"
            guard let money else {
                return """
                    \(tokenText) per comparison. Axis does not know what your key is \
                    billed at — free tiers, credits and negotiated rates all differ — so \
                    it counts tokens rather than guessing at money.
                    """
            }

            let amount: String
            if isSubCent {
                let batch = (money * Double(Self.batchSize))
                    .formatted(.currency(code: currencyCode))
                amount = "about \(batch) per \(Self.batchSize) comparisons"
            } else {
                amount = money.formatted(.currency(code: currencyCode))
            }

            guard rateIsStale else {
                return "\(tokenText) per comparison — \(amount) at the rate you entered."
            }
            return """
                \(tokenText) per comparison — \(amount) at the rate you entered, which is \
                now more than three months old. Check it against your provider's billing \
                page.
                """
        }
    }

    static func project(
        _ estimate: Estimate,
        provider: JudgeProvider,
        now: Date = Date()
    ) -> Projection {
        let rate = Rates.rate(for: provider)
        return Projection(
            tokens: estimate.totalTokens,
            method: estimate.method,
            money: rate?.cost(input: estimate.totalTokens, output: boundedOutputTokens),
            rateIsStale: rate?.isStale(now: now) ?? false
        )
    }

    /// The same projection for a whole panel, summed across its members.
    ///
    /// Summed rather than multiplied. Three members at three price points is
    /// not three times one price, and presenting it as such is precisely the
    /// arithmetic error a panel makes easy to commit.
    static func project(
        panel models: [JudgeModel],
        pair: JudgeImagePipeline.PreparedPair,
        request: CompareRequest,
        now: Date = Date()
    ) -> Projection {
        var tokens = 0
        var money = 0.0
        var anyRate = false
        var stale = false

        for model in models {
            let estimate = estimate(pair: pair, request: request, provider: model.provider)
            tokens += estimate.totalTokens
            if let rate = Rates.rate(for: model.provider) {
                anyRate = true
                money += rate.cost(input: estimate.totalTokens, output: boundedOutputTokens)
                stale = stale || rate.isStale(now: now)
            }
        }

        return Projection(
            tokens: tokens,
            // Members can span providers with different geometry, so there is
            // no single method to quote. Naming the count is the honest
            // summary.
            method: "\(models.count) model\(models.count == 1 ? "" : "s"), two images each",
            // A partial total is worse than none: if only one of three members
            // has a rate, a figure covering one third of the spend would read
            // as the whole of it.
            money: anyRate && Rates.configured.isSuperset(of: Set(models.map(\.provider)))
                ? money : nil,
            rateIsStale: stale
        )
    }
}
