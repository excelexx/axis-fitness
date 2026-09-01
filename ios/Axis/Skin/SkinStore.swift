import Foundation
import UIKit

/// A coarse, truthful checkpoint from the skin pipeline.
///
/// The most expensive step is a single analysis pass, so this is deliberately
/// not presented as an estimated time remaining. It gives the UI enough state
/// for a persistent progress bar without inventing frame-by-frame precision
/// the pipeline cannot actually know.
struct SkinAnalysisProgress: Equatable, Sendable {
    let fraction: Double
    let label: String

    static let preparing = SkinAnalysisProgress(
        fraction: 0.05,
        label: "Preparing skin scan"
    )
}

/// Reading and writing skin analyses, against the signed-in account's protected
/// local store — the same read-modify-write shape `FaceStore` uses.
///
/// What is persisted is deliberately small: the feature vector and the type,
/// not the routine or the prose. Everything downstream of the vector is
/// deterministic, so it is rebuilt on demand — which also means an improvement
/// to the routine builder applies to every reading already recorded rather than
/// only to the next one.
enum SkinStore {

    /// How many readings to keep. A year of weekly scans, and the trend is what
    /// the older ones are for.
    static let historyLimit = 64

    // MARK: - Readings

    static func latest(in vault: AccountStore) async throws -> SkinProfile? {
        try await vault.loadData().skinProfiles.max { $0.measuredAt < $1.measuredAt }
    }

    static func history(in vault: AccountStore) async throws -> [SkinProfile] {
        try await vault.loadData().skinProfiles.sorted { $0.measuredAt < $1.measuredAt }
    }

    static func record(_ profile: SkinProfile, in vault: AccountStore) async throws {
        try await vault.updateData { data in
            data.skinProfiles.append(profile)
            data.skinProfiles.sort { $0.measuredAt < $1.measuredAt }
            if data.skinProfiles.count > historyLimit {
                data.skinProfiles.removeFirst(data.skinProfiles.count - historyLimit)
            }
        }
    }

    // MARK: - Corrections

    static func corrections(in vault: AccountStore) async throws -> [SkinCorrection] {
        try await vault.loadData().skinCorrections.filter(\.isValid)
    }

    /// Record that a reading was wrong.
    ///
    /// The correction is attached to the stored feature vector rather than to a
    /// photograph, so it survives the photograph being discarded and stays
    /// meaningful afterwards — the vector is what the model was actually shown.
    static func correct(
        head: SkinHead,
        label: Int,
        against profile: SkinProfile,
        in vault: AccountStore
    ) async throws {
        let correction = SkinCorrection(
            id: newId("skin"),
            head: head,
            label: label,
            features: profile.features,
            createdAt: Date()
        )
        guard correction.isValid else { throw SkinStoreError.invalidCorrection }

        try await vault.updateData { data in
            // One correction per head per reading: correcting the same axis
            // twice on one photograph is a change of mind, not two data points,
            // and counting it twice would let a single scan pass the threshold.
            data.skinCorrections.removeAll {
                $0.head == head && $0.features == profile.features
            }
            data.skinCorrections.append(correction)
        }
    }

    static func resetPersonalisation(in vault: AccountStore) async throws {
        try await vault.updateData { data in data.skinCorrections.removeAll() }
    }

    // MARK: - Preferences

    static func preferences(in vault: AccountStore) async throws -> SkinPreferences {
        try await vault.loadData().skinPreferences
    }

    static func setPreferences(_ preferences: SkinPreferences, in vault: AccountStore) async throws {
        try await vault.updateData { data in data.skinPreferences = preferences }
    }

    // MARK: - The model this device uses

    /// Below the correction threshold this is the seed model unchanged; above
    /// it, the seed fine-tuned on what the user has corrected.
    ///
    /// Fine-tuning is milliseconds rather than microseconds, so callers should
    /// hold the result rather than asking per render.
    static func model(in vault: AccountStore) async throws -> SkinModelWeights {
        let corrections = try await self.corrections(in: vault)
        guard corrections.count >= SkinPersonalisation.minimumCorrections else {
            return SkinAnalysis.seedModel
        }
        return SkinPersonalisation.personalise(seed: SkinAnalysis.seedModel, corrections: corrections).model
    }

    // MARK: - Running a scan

    /// Analyse a set of captures and record the result.
    ///
    /// Off the main actor: the pipeline walks a few hundred thousand pixels per
    /// frame through several convolutions, which is far too much to do while
    /// something is trying to draw.
    static func analyse(
        images: [(pose: String, image: UIImage)],
        in vault: AccountStore,
        progress: @Sendable (SkinAnalysisProgress) async -> Void = { _ in }
    ) async throws -> SkinAnalysisResult {
        await progress(.preparing)
        try Task.checkCancellation()

        let preferences = try await self.preferences(in: vault)
        await progress(SkinAnalysisProgress(
            fraction: 0.12,
            label: "Loading your skin profile"
        ))
        try Task.checkCancellation()

        let model = try await self.model(in: vault)

        await progress(SkinAnalysisProgress(
            fraction: 0.22,
            label: "Preparing three angles"
        ))
        let frames = await Task.detached(priority: .userInitiated) { () -> [SkinAnalysis.Frame] in
            images.compactMap { entry -> SkinAnalysis.Frame? in
                guard let raster = SkinRaster(image: entry.image) else { return nil }
                return SkinAnalysis.Frame(pose: entry.pose, raster: raster)
            }
        }.value
        try Task.checkCancellation()

        await progress(SkinAnalysisProgress(
            fraction: 0.42,
            label: "Measuring your skin"
        ))

        let result = await Task.detached(priority: .userInitiated) { () -> SkinAnalysisResult in
            return SkinAnalysis.analyse(frames: frames, preferences: preferences, model: model)
        }.value
        try Task.checkCancellation()

        await progress(SkinAnalysisProgress(
            fraction: 0.86,
            label: result.profile == nil ? "Finishing skin scan" : "Saving your reading"
        ))

        guard let profile = result.profile else {
            await progress(SkinAnalysisProgress(fraction: 1, label: "Skin scan finished"))
            return result
        }
        try Task.checkCancellation()
        try await record(profile, in: vault)
        try Task.checkCancellation()

        // Harvesting, in the one place that sees a completed reading and the
        // vault at the same time. See NoiseStore for why a pair only counts
        // when the app asked for it.
        //
        // A reading is usable material if it was actually measured and the
        // reliability gate did not refuse it. A duplicate of a frame that
        // measured nothing measures nothing twice.
        let usable = result.measured && !result.blocked

        var enriched = result
        // Order matters: closing an outstanding ask comes first, so the second
        // capture of a pair can never also be treated as the first capture of
        // the next one. Asking again immediately would also mean asking twice
        // in a row, which the policy exists to prevent.
        let paired = try await NoiseStore.recordSecondCapture(
            profile, capturesAreClean: usable, in: vault)
        if paired == nil {
            let decision = try await NoiseStore.considerAsking(
                firstCaptureIsUsable: usable, in: vault)
            enriched.harvestAsk = decision.shouldAsk
        }
        await progress(SkinAnalysisProgress(fraction: 1, label: "Skin scan finished"))
        return enriched
    }
}

enum SkinStoreError: Error, LocalizedError {
    case invalidCorrection
    case noReading

    var errorDescription: String? {
        switch self {
        case .invalidCorrection:
            return "That correction does not match the current model."
        case .noReading:
            return "There is no skin reading yet. Run a scan first."
        }
    }
}
