import CryptoKit
import Foundation

/// Verdicts already paid for.
///
/// Every provider is asked at `temperature: 0`, so the same two photographs
/// judged twice under the same prompt should give the same answer. That makes
/// caching honest rather than a guess: a hit returns the answer the provider
/// would have returned, not an approximation of it.
///
/// The cache key covers everything that can change the answer — both images,
/// the target, the goal, the days apart, the prompt version and the judge
/// identifier. A prompt edit or a model switch therefore misses rather than
/// serving an answer measured with a different instrument, which is the same
/// rule the reference epochs in `Template.swift` apply to the baseline photo.
actor JudgeCache {
    struct Entry: Codable {
        let verdict: Verdict
        let judgeId: String
        let promptVersion: Int
        let storedAt: Date
    }

    /// Enough to cover re-opening a check-in repeatedly without the account
    /// directory growing without bound. Entries are small; the images are not
    /// stored, only their digests.
    private let capacity: Int
    private let directory: URL
    private var index: [String: Entry] = [:]
    private var loaded = false

    init(accountID: String, capacity: Int = 200) {
        self.capacity = capacity
        // Built from AccountStore's own key derivation rather than a new
        // accessor on it, so the cache lands inside the account partition
        // without this file needing to change a shared type.
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        self.directory = support
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: accountID), isDirectory: true)
            .appendingPathComponent("JudgeCache", isDirectory: true)
    }

    /// One cache per account, reused across check-ins so the in-memory index
    /// survives between comparisons.
    private static let registry = Registry()

    private actor Registry {
        private var caches: [String: JudgeCache] = [:]
        func cache(for accountID: String) -> JudgeCache {
            if let existing = caches[accountID] { return existing }
            let made = JudgeCache(accountID: accountID)
            caches[accountID] = made
            return made
        }
    }

    static func shared(for accountID: String) async -> JudgeCache {
        await registry.cache(for: accountID)
    }

    // MARK: - Keying

    /// Digests the images rather than holding them: the cache index is written
    /// to disk, and a file of base64 photographs would undo the point of
    /// keeping captures in one protected place.
    static func key(
        request: CompareRequest,
        judgeId: String,
        promptVersion: Int = JudgePrompt.version
    ) -> String {
        var hasher = SHA256()
        hasher.update(data: Data(SHA256.hash(data: request.baselineJPEG)))
        hasher.update(data: Data(SHA256.hash(data: request.currentJPEG)))
        for field in [
            request.target,
            request.goal.rawValue,
            request.daysApart.map(String.init) ?? "-",
            judgeId,
            String(promptVersion),
        ] {
            hasher.update(data: Data(field.utf8))
        }
        return Data(hasher.finalize()).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Lookup

    func verdict(for key: String) async -> Verdict? {
        await loadIfNeeded()
        return index[key]?.verdict
    }

    func store(_ verdict: Verdict, judgeId: String, for key: String) async {
        await loadIfNeeded()
        index[key] = Entry(
            verdict: verdict,
            judgeId: judgeId,
            promptVersion: JudgePrompt.version,
            storedAt: Date()
        )
        evictIfNeeded()
        persist()
    }

    func count() async -> Int {
        await loadIfNeeded()
        return index.count
    }

    func clear() {
        index = [:]
        loaded = true
        try? FileManager.default.removeItem(at: indexURL)
    }

    // MARK: - Persistence

    private var indexURL: URL {
        directory.appendingPathComponent("verdicts.json")
    }

    private func loadIfNeeded() async {
        guard !loaded else { return }
        loaded = true
        guard
            let data = try? Data(contentsOf: indexURL),
            let decoded = try? Json.decoder.decode([String: Entry].self, from: data)
        else { return }
        // Answers measured under an older prompt are not comparable to answers
        // measured under this one, so they are dropped rather than served.
        index = decoded.filter { $0.value.promptVersion == JudgePrompt.version }
    }

    /// Oldest first. A strict LRU would need a read timestamp written on every
    /// hit; for a cache this size, insertion order is close enough and costs
    /// one field instead of a write per read.
    private func evictIfNeeded() {
        guard index.count > capacity else { return }
        let ordered = index.sorted { $0.value.storedAt < $1.value.storedAt }
        for (key, _) in ordered.prefix(index.count - capacity) {
            index.removeValue(forKey: key)
        }
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete]
            )
            let data = try Json.encoder.encode(index)
            // Same protection class as the rest of the account: a verdict says
            // what changed about someone's body, which is not less sensitive
            // than the photograph it was derived from.
            try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
        } catch {
            // A cache that cannot write is still a working cache in memory.
            // Losing it costs a repeated call, not a check-in.
        }
    }
}
