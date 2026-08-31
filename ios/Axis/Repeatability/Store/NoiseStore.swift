import Foundation

/// Where harvested pairs come from, and the only thing that puts one in the
/// vault.
///
/// ## Why this file is in a subdirectory
///
/// It is the only file in `Repeatability/` that depends on `AccountStore`.
/// Eleven no-Xcode gates compile `Axis/Repeatability/*.swift` to check the
/// arithmetic without the vault, and a flat glob would drag the vault into
/// every one of them. Excluding it by name in eleven places is the kind of
/// hand-maintained list this codebase has already watched drift. A
/// subdirectory is not matched by `*.swift`, so the default stays right and
/// the three gates that do want it name it.
///
/// ## Why this file had to exist before any of the rest meant anything
///
/// `NoiseHarvest`, `PersonalNoise` and `QualityCalibration` were built as pure
/// functions over a `[PersonalNoise.Pair]`, which is the right shape for them
/// and made all three testable without a device. Nothing produced that array.
/// Nothing called any of the three. `MeasurementTrustView` was written to
/// display their output and was presented by nothing either.
///
/// So the closing line of `brownfield/STATE.md` — that the highest-value work
/// left is to take a real reading, and that two of the three instruments "need
/// only ordinary use over a fortnight" — was not reachable as built. Ordinary
/// use produced no pairs, because nothing was harvesting. A fortnight would
/// have yielded the same `NOT MEASURED`.
///
/// ## The one rule this file exists to enforce
///
/// **A pair is only a pair if the app asked for it.**
///
/// It is tempting to harvest for free from readings that already sit close
/// together in time — the vault timestamps every one, so the pairs appear to be
/// lying there. They are not the same thing. A person rescans immediately when
/// they did not believe the first reading, which correlates with poor capture
/// quality, which inflates apparent noise by a factor nobody can estimate. That
/// number would be worse than none: it is exactly the kind of measurement this
/// codebase refuses elsewhere, and it would be indistinguishable from a real
/// one once it reached a screen.
///
/// So a second capture counts only while `awaitingSecondCaptureSince` is set,
/// which only `beginAsk` sets, which only fires when `NoiseHarvest.decide`
/// returns `.ask`.
enum NoiseStore {

    /// Pairs to keep. Twenty is the policy target; the extra room lets a person
    /// who opts back in after opting out rebuild an estimate without the oldest
    /// pairs falling off first.
    static let historyLimit = 64

    // MARK: - Reading

    static func pairs(in vault: AccountStore) async throws -> [PersonalNoise.Pair] {
        try await vault.loadData().measurements.pairs
    }

    static func state(in vault: AccountStore) async throws -> NoiseHarvestState {
        try await vault.loadData().measurements.harvest
    }

    /// Everything `NoiseHarvest.decide` needs, read in one turn.
    ///
    /// One load rather than four, because a context assembled from separate
    /// reads can describe a vault state that never existed at any instant.
    static func context(in vault: AccountStore) async throws -> NoiseHarvest.Context {
        let data = try await vault.loadData()
        return context(from: data)
    }

    static func context(from data: AccountStoreData) -> NoiseHarvest.Context {
        NoiseHarvest.Context(
            priorCaptureCount: data.skinProfiles.count,
            lastAskedAt: data.measurements.harvest.lastAskedAt,
            usablePairCount: usablePairCount(data.measurements.pairs),
            optedOut: data.measurements.harvest.optedOut)
    }

    /// Pairs that would actually contribute to an estimate.
    ///
    /// `decide` stops asking at the policy target, and counting pairs the
    /// estimator will discard would stop it early — the person would be left
    /// short of the pairs they were asked for, and nothing would say so.
    static func usablePairCount(
        _ pairs: [PersonalNoise.Pair],
        policy: NoiseHarvest.Policy = .standard
    ) -> Int {
        pairs.filter { $0.usable(maximumInterval: policy.maximumPairInterval) }.count
    }

    static func estimates(in vault: AccountStore) async throws -> [PersonalNoise.Estimate] {
        PersonalNoise.estimateAll(from: try await pairs(in: vault))
    }

    // MARK: - The ask

    /// Whether to ask for a duplicate right now, and record it if so.
    ///
    /// The roll is injected so the decision stays a pure function of state; the
    /// default draws it here.
    @discardableResult
    static func considerAsking(
        firstCaptureIsUsable: Bool,
        now: Date = Date(),
        roll: Double = Double.random(in: 0..<1),
        policy: NoiseHarvest.Policy = .standard,
        in vault: AccountStore
    ) async throws -> NoiseHarvest.Decision {
        try await vault.updateData { data in
            let decision = NoiseHarvest.decide(
                context: context(from: data),
                policy: policy,
                firstCaptureIsUsable: firstCaptureIsUsable,
                now: now,
                roll: roll)
            if decision.shouldAsk {
                data.measurements.harvest.lastAskedAt = now
                data.measurements.harvest.awaitingSecondCaptureSince = now
            }
            return decision
        }
    }

    /// The person declined this one. The cooldown already started when the ask
    /// was made, so declining costs nothing further; the pending pair is
    /// cleared so the next ordinary scan is not mistaken for the second half.
    static func declineAsk(in vault: AccountStore) async throws {
        try await vault.updateData { data in
            data.measurements.harvest.awaitingSecondCaptureSince = nil
        }
    }

    static func optOut(in vault: AccountStore) async throws {
        try await vault.updateData { data in
            data.measurements.harvest.optedOut = true
            data.measurements.harvest.awaitingSecondCaptureSince = nil
        }
    }

    static func optIn(in vault: AccountStore) async throws {
        try await vault.updateData { data in data.measurements.harvest.optedOut = false }
    }

    // MARK: - Forming a pair

    /// Readings per measurand, from a profile.
    ///
    /// The severities are the reported quantities — they are what a person sees
    /// change, so they are what the noise estimate has to be about. The raw
    /// feature vector is deliberately not used: its units are internal, an
    /// estimate over it could not be quoted next to anything, and it would
    /// change meaning whenever the extractor did.
    static func measurands(of profile: SkinProfile) -> [String: Double] {
        profile.severities.mapValues(Double.init)
    }

    /// Record the second capture of a pair, if one was actually asked for.
    ///
    /// Returns the pair it formed, or nil — and nil is the ordinary case. Every
    /// reason for nil is a reason this reading is not a test-retest pair, and
    /// each is checked rather than assumed:
    ///
    /// - no ask was outstanding, so this is an ordinary rescan;
    /// - the two captures are too far apart to be simultaneous, so something
    ///   really may have changed between them;
    /// - there is no earlier reading to pair with.
    @discardableResult
    static func recordSecondCapture(
        _ profile: SkinProfile,
        capturesAreClean: Bool,
        now: Date = Date(),
        policy: NoiseHarvest.Policy = .standard,
        in vault: AccountStore
    ) async throws -> PersonalNoise.Pair? {
        try await vault.updateData { data in
            guard data.measurements.harvest.awaitingSecondCaptureSince != nil else { return nil }
            // Cleared whatever happens below. A pending ask that survived a
            // failed pairing would silently capture the next ordinary scan.
            defer { data.measurements.harvest.awaitingSecondCaptureSince = nil }

            // The reading before this one. `record` has already appended and
            // sorted, so the previous reading is the second from the end.
            let history = data.skinProfiles.sorted { $0.measuredAt < $1.measuredAt }
            guard history.count >= 2 else { return nil }
            let first = history[history.count - 2]
            let second = history[history.count - 1]
            guard second.measuredAt == profile.measuredAt else { return nil }

            let interval = second.measuredAt.timeIntervalSince(first.measuredAt)
            guard interval >= 0, interval <= policy.maximumPairInterval else { return nil }

            let pair = PersonalNoise.Pair(
                firstAt: first.measuredAt,
                secondAt: second.measuredAt,
                first: measurands(of: first),
                second: measurands(of: second),
                bothCapturesClean: capturesAreClean)

            data.measurements.pairs.append(pair)
            data.measurements.pairs.sort { $0.firstAt < $1.firstAt }
            if data.measurements.pairs.count > historyLimit {
                data.measurements.pairs.removeFirst(data.measurements.pairs.count - historyLimit)
            }
            return pair
        }
    }
}
