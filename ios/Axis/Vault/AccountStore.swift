import CryptoKit
import Foundation

/// Retains a profile payload written by a newer app without letting that
/// optional payload make Face or Body history unreadable. It is intentionally
/// private to the account-file compatibility boundary.
enum PreservedJSONValue: Codable, Equatable {
    case object([String: PreservedJSONValue])
    case array([PreservedJSONValue])
    case string(String)
    case number(Double)
    case boolean(Bool)
    case null

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() { self = .null }
        else if let decoded = try? value.decode(Bool.self) { self = .boolean(decoded) }
        else if let decoded = try? value.decode(Double.self) { self = .number(decoded) }
        else if let decoded = try? value.decode(String.self) { self = .string(decoded) }
        else if let decoded = try? value.decode([PreservedJSONValue].self) { self = .array(decoded) }
        else if let decoded = try? value.decode([String: PreservedJSONValue].self) { self = .object(decoded) }
        else {
            throw DecodingError.dataCorruptedError(in: value, debugDescription: "Unsupported JSON value")
        }
    }

    var id: String {
        if case .object(let fields) = self, case .string(let id) = fields["id"] { return id }
        return "legacy-" + SHA256.hash(data: (try? Json.encoder.encode(self)) ?? Data()).map { String(format: "%02x", $0) }.joined()
    }

    func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .object(let object): try value.encode(object)
        case .array(let array): try value.encode(array)
        case .string(let string): try value.encode(string)
        case .number(let number): try value.encode(number)
        case .boolean(let boolean): try value.encode(boolean)
        case .null: try value.encodeNil()
        }
    }
}

struct AccountStoreData: Codable {
    var targets: [FaceTarget] = []
    var checkIns: [FaceCheckIn] = []
    /// Retired data is retained only for lossless legacy backup compatibility.
    var legacyGoals: [PreservedJSONValue] = []
    var skinRoutineChecks: [String: Date] = [:]
    var skinScanPhotos: [SkinScanPhoto] = []
    var skinCaptureSetup: SkinCaptureSetup?
    var apiKey: String = ""
    /// Optional so account records written before the You profile existed
    /// continue to decode. `AxisProfile` carries its own schema version.
    private(set) var profile: AxisProfile?
    private var preservedProfile: PreservedJSONValue?

    /// True when `profile` is nil only because the stored payload was written
    /// by a newer build and is being held verbatim.
    ///
    /// Exists so a backup can say that out loud. Without it an export of this
    /// record is indistinguishable from an export of a person who has no
    /// profile, and the restore silently drops one.
    var isPreservingNewerProfile: Bool { profile == nil && preservedProfile != nil }

    /// Skin readings, newest last. One per scan.
    var skinProfiles: [SkinProfile] = []
    /// Corrections the user has made to a skin reading.
    ///
    /// The only ground truth the skin model ever sees, and the only thing that
    /// personalises it. Kept here rather than beside the readings because they
    /// outlive any single scan.
    var skinCorrections: [SkinCorrection] = []
    /// How the routine builder should treat this person.
    var skinPreferences: SkinPreferences = .default

    /// Observations, noise estimates, harvested pairs and control history.
    ///
    /// One field rather than four, and one list rather than a list per surface.
    /// Every surface that has touched `AccountStoreData` so far added its own
    /// array, which works until two of them want the same thing — and
    /// measurements are exactly that case: skin, face and body would each keep
    /// their own history and none would be comparable with another, which is
    /// the situation the measurand schema exists to end.
    ///
    /// See `MeasurementStore` for the rules that govern reading it back.
    var measurements: MeasurementStore.Record = MeasurementStore.Record()

    private enum CodingKeys: String, CodingKey {
        case targets, checkIns, apiKey, profile
        case legacyGoals = "bodyGoals"
        case skinRoutineChecks, skinScanPhotos, skinCaptureSetup
        case skinProfiles, skinCorrections, skinPreferences
        case measurements
    }

    init(
        targets: [FaceTarget] = [],
        checkIns: [FaceCheckIn] = [],
        legacyGoals: [PreservedJSONValue] = [],
        skinRoutineChecks: [String: Date] = [:],
        skinScanPhotos: [SkinScanPhoto] = [],
        skinCaptureSetup: SkinCaptureSetup? = nil,
        apiKey: String = "",
        profile: AxisProfile? = nil,
        skinProfiles: [SkinProfile] = [],
        skinCorrections: [SkinCorrection] = [],
        skinPreferences: SkinPreferences = .default,
        measurements: MeasurementStore.Record = MeasurementStore.Record()
    ) {
        self.targets = targets
        self.checkIns = checkIns
        self.legacyGoals = legacyGoals
        self.skinRoutineChecks = skinRoutineChecks
        self.skinScanPhotos = skinScanPhotos
        self.skinCaptureSetup = skinCaptureSetup
        self.apiKey = apiKey
        self.profile = profile
        self.skinProfiles = skinProfiles
        self.skinCorrections = skinCorrections
        self.skinPreferences = skinPreferences
        self.measurements = measurements
        preservedProfile = nil
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        targets = try values.decodeIfPresent([FaceTarget].self, forKey: .targets) ?? []
        checkIns = try values.decodeIfPresent([FaceCheckIn].self, forKey: .checkIns) ?? []
        legacyGoals = try values.decodeIfPresent([PreservedJSONValue].self, forKey: .legacyGoals) ?? []
        skinRoutineChecks = try values.decodeIfPresent([String: Date].self, forKey: .skinRoutineChecks) ?? [:]
        skinScanPhotos = try values.decodeIfPresent([SkinScanPhoto].self, forKey: .skinScanPhotos) ?? []
        // Optional guidance must never make a user's scan history unreadable.
        skinCaptureSetup = try? values.decodeIfPresent(SkinCaptureSetup.self, forKey: .skinCaptureSetup)
        apiKey = try values.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        // Absent in every record written before the skin analysis existed, and
        // `decodeIfPresent` maps that to the empty case rather than failing the
        // whole account.
        skinProfiles = try values.decodeIfPresent([SkinProfile].self, forKey: .skinProfiles) ?? []
        skinCorrections = try values.decodeIfPresent([SkinCorrection].self, forKey: .skinCorrections) ?? []
        skinPreferences = try values.decodeIfPresent(SkinPreferences.self, forKey: .skinPreferences) ?? .default
        // decodeIfPresent throughout: a vault written by an older build has
        // no measurements key, and a missing key must decode to an empty
        // record rather than failing the whole load.
        measurements = try values.decodeIfPresent(
            MeasurementStore.Record.self, forKey: .measurements)
            ?? MeasurementStore.Record()

        profile = nil
        preservedProfile = nil
        guard values.contains(.profile), try !values.decodeNil(forKey: .profile) else { return }

        let raw = try values.decode(PreservedJSONValue.self, forKey: .profile)
        if let decoded = try? values.decode(AxisProfile.self, forKey: .profile),
           decoded.version <= AxisProfile.currentVersion {
            profile = decoded
        } else {
            preservedProfile = raw
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(targets, forKey: .targets)
        try values.encode(checkIns, forKey: .checkIns)
        try values.encode(legacyGoals, forKey: .legacyGoals)
        try values.encode(skinRoutineChecks, forKey: .skinRoutineChecks)
        try values.encode(skinScanPhotos, forKey: .skinScanPhotos)
        try values.encodeIfPresent(skinCaptureSetup, forKey: .skinCaptureSetup)
        try values.encode(apiKey, forKey: .apiKey)
        try values.encode(skinProfiles, forKey: .skinProfiles)
        try values.encode(skinCorrections, forKey: .skinCorrections)
        try values.encode(skinPreferences, forKey: .skinPreferences)
        try values.encode(measurements, forKey: .measurements)
        if let profile {
            try values.encode(profile, forKey: .profile)
        } else if let preservedProfile {
            try values.encode(preservedProfile, forKey: .profile)
        }
    }

    mutating func setProfile(_ profile: AxisProfile) {
        self.profile = profile
        preservedProfile = nil
    }
}

enum AccountStoreError: Error, LocalizedError {
    case corrupt
    case invalidBlobIdentifier
    case inactive

    var errorDescription: String? {
        switch self {
        case .corrupt:
            return "This account's local record could not be read."
        case .invalidBlobIdentifier:
            return "A photo identifier in this record is not safe to use."
        case .inactive:
            return "This account's local record is no longer active."
        }
    }
}

/// Sign-out must invalidate captured store references synchronously. Actor
/// messages alone are not enough because a long-running comparison can enqueue
/// a write after the model has already switched accounts.
final class AccountStoreAccessGate: @unchecked Sendable {
    private let lock = NSLock()
    private var active = true

    func invalidate() {
        lock.lock()
        active = false
        lock.unlock()
    }

    func ensureActive() throws {
        lock.lock()
        let currentlyActive = active
        lock.unlock()
        if !currentlyActive { throw AccountStoreError.inactive }
    }

    var isActive: Bool {
        lock.lock()
        let currentlyActive = active
        lock.unlock()
        return currentlyActive
    }
}

/// Protected stores share one gate for a signed-in session. Once
/// invalidated, that exact gate is never reused: a later sign-in receives a new
/// instance, so work captured by an older UI tree stays unable to write.
private enum AccountStoreAccessRegistry {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var gates: [String: AccountStoreAccessGate] = [:]

    static func gate(for accountKey: String) -> AccountStoreAccessGate {
        lock.lock()
        defer { lock.unlock() }
        if let current = gates[accountKey] { return current }
        let replacement = AccountStoreAccessGate()
        gates[accountKey] = replacement
        return replacement
    }

    static func invalidate(_ gate: AccountStoreAccessGate, for accountKey: String) {
        lock.lock()
        if gates[accountKey] === gate { gates.removeValue(forKey: accountKey) }
        lock.unlock()
        gate.invalidate()
    }
}

/// A signed-in user's local record. The Firebase UID is hashed before it is
/// used as a directory name, and every directory and write uses iOS complete
/// file protection. There is intentionally no app-level passphrase or key.
///
/// This lives under `Accounts/`; it never reads, moves, or deletes the old
/// global `axis.vault` or legacy `Photos/` directory.
actor AccountStore {
    static let protection: Data.WritingOptions = [.atomic, .completeFileProtection]
    private static let pendingDeletionDefaultsKey = "Axis.PendingAccountDirectoryDeletions"

    private let directoryURL: URL
    private let dataURL: URL
    private let photosDirectoryURL: URL
    private let snapshotsDirectoryURL: URL

    /// Set when `loadData` had to fall back to a snapshot, so the app can tell
    /// the person what was lost. Read once through `takeRecoveryNotice`.
    private var pendingRecovery: VaultSnapshot.Recovery?
    nonisolated private let accountKey: String
    nonisolated private let accessGate: AccountStoreAccessGate

    init(accountID: String) throws {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let accounts = support.appendingPathComponent("Accounts", isDirectory: true)
        let key = Self.accountKey(for: accountID)
        let account = accounts.appendingPathComponent(key, isDirectory: true)
        let photos = account.appendingPathComponent("Photos", isDirectory: true)

        try Self.createProtectedDirectory(accounts)
        try Self.createProtectedDirectory(account)
        try Self.createProtectedDirectory(photos)

        directoryURL = account
        dataURL = account.appendingPathComponent("axis.json")
        photosDirectoryURL = photos
        snapshotsDirectoryURL = account.appendingPathComponent(
            VaultSnapshot.directoryName, isDirectory: true)
        accountKey = key
        accessGate = AccountStoreAccessRegistry.gate(for: key)
    }

    static func accountKey(for accountID: String) -> String {
        SHA256.hash(data: Data(accountID.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    nonisolated static func accessGate(for accountID: String) -> AccountStoreAccessGate {
        AccountStoreAccessRegistry.gate(for: accountKey(for: accountID))
    }

    /// Retries local cleanup that could not finish after a remote account was
    /// already deleted. Only validated SHA-256 directory names under Accounts
    /// can ever be removed by this sweep.
    static func retryPendingDeletions() {
        let defaults = UserDefaults.standard
        let pending = defaults.stringArray(forKey: pendingDeletionDefaultsKey) ?? []
        guard !pending.isEmpty else { return }

        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let accounts = support.appendingPathComponent("Accounts", isDirectory: true)
        var remaining: [String] = []

        for key in Set(pending) where isValidAccountKey(key) {
            let directory = accounts.appendingPathComponent(key, isDirectory: true)
            guard FileManager.default.fileExists(atPath: directory.path) else { continue }
            do {
                try FileManager.default.removeItem(at: directory)
            } catch {
                remaining.append(key)
            }
        }

        defaults.set(remaining, forKey: pendingDeletionDefaultsKey)
    }

    /// Makes every previously captured reference fail closed immediately.
    /// Account deletion can still remove the directory after invalidation.
    nonisolated func invalidate() {
        AccountStoreAccessRegistry.invalidate(accessGate, for: accountKey)
        // Clean up temporary exports created by older app versions on sign-out.
        if Self.isValidAccountKey(accountKey) {
            let legacyExports = FileManager.default.temporaryDirectory
                .appendingPathComponent("AxisBodyExports", isDirectory: true)
                .appendingPathComponent(accountKey, isDirectory: true)
            try? FileManager.default.removeItem(at: legacyExports)
        }
    }

    func loadData() throws -> AccountStoreData {
        try accessGate.ensureActive()
        guard FileManager.default.fileExists(atPath: dataURL.path) else {
            return AccountStoreData()
        }
        if let bytes = try? Data(contentsOf: dataURL),
           let decoded = try? Json.decoder.decode(AccountStoreData.self, from: bytes) {
            return decoded
        }

        // The live file is unreadable. Before this existed that was the end of
        // the history -- one bad write, or one release that broke decoding of
        // an existing field, took every reading the person had ever recorded.
        // Walk back through the snapshot ring instead.
        let (recovered, outcome) = VaultSnapshot.recover(
            in: snapshotsDirectoryURL,
            now: Date()
        ) { bytes in
            try? Json.decoder.decode(AccountStoreData.self, from: bytes)
        }
        guard let recovered else { throw AccountStoreError.corrupt }

        pendingRecovery = outcome
        // Promote the recovered copy so the next load is a normal one. If this
        // write fails the recovery still stands for this session; it just has
        // to happen again next launch, which is strictly better than throwing.
        try? Json.encoder.encode(recovered).write(to: dataURL, options: Self.protection)
        return recovered
    }

    /// Whether the last load had to fall back to a snapshot, cleared on read.
    ///
    /// Consumed once so the notice is shown once. Silently recovering would be
    /// worse than not recovering: anything written after the snapshot is gone,
    /// and someone who is not told will notice later and conclude the app loses
    /// data at random.
    func takeRecoveryNotice() -> VaultSnapshot.Recovery? {
        defer { pendingRecovery = nil }
        return pendingRecovery
    }

    /// How the local snapshot ring is doing.
    ///
    /// A best-effort mechanism that has quietly failed for months looks exactly
    /// like one that works, right up until it is needed.
    func snapshotHealth(now: Date = Date()) -> VaultSnapshot.Health {
        VaultSnapshot.health(in: snapshotsDirectoryURL, now: now)
    }

    func saveData(_ data: AccountStoreData) throws {
        try accessGate.ensureActive()
        let encoded = try Json.encoder.encode(data)

        // Snapshot the copy that is about to be replaced, not the new one. The
        // point of the ring is to hold versions known to have loaded, and the
        // outgoing file is the only one that qualifies -- the incoming one has
        // never been read back.
        //
        // Rate-limited, and the `isDue` check comes first so an ordinary save
        // does not read the whole file back for nothing.
        if VaultSnapshot.isDue(in: snapshotsDirectoryURL, at: Date()),
           let previous = try? Data(contentsOf: dataURL), !previous.isEmpty {
            VaultSnapshot.write(
                previous,
                into: snapshotsDirectoryURL,
                at: Date(),
                protection: Self.protection)
        }

        try encoded.write(to: dataURL, options: Self.protection)
    }

    /// Keeps a read-modify-write inside one actor turn. Without this, a Face
    /// write and a You preference write can each save an older snapshot over
    /// the other's change.
    @discardableResult
    func updateData<Result>(_ update: (inout AccountStoreData) throws -> Result) throws -> Result {
        try accessGate.ensureActive()
        var data = try loadData()
        let result = try update(&data)
        try saveData(data)
        return result
    }

    /// Stages missing photo bytes before committing the metadata that points at
    /// them, while keeping the entire merge inside one actor turn. Existing
    /// photos are never overwritten by an imported file. A failed metadata
    /// write can leave an invisible orphan photo, never a visible broken row.
    @discardableResult
    func updateDataAndPutBlobs<Result>(
        _ update: (inout AccountStoreData) throws -> (result: Result, blobs: [String: Data])
    ) throws -> Result {
        try accessGate.ensureActive()
        var data = try loadData()
        let change = try update(&data)
        let writes = try change.blobs.map { identifier, bytes in
            (try photoURL(identifier), bytes)
        }
        for (url, bytes) in writes {
            if !FileManager.default.fileExists(atPath: url.path) {
                try bytes.write(to: url, options: Self.protection)
            }
        }
        try saveData(data)
        return change.result
    }

    func putBlob(id: String, jpegData: Data) throws {
        try accessGate.ensureActive()
        try jpegData.write(to: photoURL(id), options: Self.protection)
    }

    func getBlob(id: String) throws -> Data? {
        try accessGate.ensureActive()
        let url = try photoURL(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
    }

    func deleteBlob(id: String) {
        guard accessGate.isActive else { return }
        guard let url = try? photoURL(id) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    func diskUsage() -> Int64 {
        guard accessGate.isActive else { return 0 }
        var total: Int64 = 0
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
        guard let files = FileManager.default.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        for case let fileURL as URL in files {
            if let values = try? fileURL.resourceValues(forKeys: keys),
               values.isRegularFile == true,
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    /// Removes only the current signed-in account's directory. The legacy
    /// global vault and every other account directory remain untouched.
    func deleteAllData() throws {
        if FileManager.default.fileExists(atPath: directoryURL.path) {
            try FileManager.default.removeItem(at: directoryURL)
        }
        Self.removePendingDeletion(directoryURL.lastPathComponent)
    }

    func scheduleDeletionRetry() {
        let key = directoryURL.lastPathComponent
        guard Self.isValidAccountKey(key) else { return }
        let defaults = UserDefaults.standard
        var pending = Set(defaults.stringArray(forKey: Self.pendingDeletionDefaultsKey) ?? [])
        pending.insert(key)
        defaults.set(Array(pending).sorted(), forKey: Self.pendingDeletionDefaultsKey)
    }

    static func isValidBlobIdentifier(_ blobID: String) -> Bool {
        guard (1...128).contains(blobID.utf8.count) else { return false }
        return blobID.utf8.allSatisfy { byte in
            (48...57).contains(byte) ||
            (65...90).contains(byte) ||
            (97...122).contains(byte) ||
            byte == 45 || byte == 95
        }
    }

    private static func isValidAccountKey(_ key: String) -> Bool {
        key.utf8.count == 64 && key.utf8.allSatisfy { byte in
            (48...57).contains(byte) || (97...102).contains(byte)
        }
    }

    private static func removePendingDeletion(_ key: String) {
        let defaults = UserDefaults.standard
        let pending = defaults.stringArray(forKey: pendingDeletionDefaultsKey) ?? []
        defaults.set(pending.filter { $0 != key }, forKey: pendingDeletionDefaultsKey)
    }

    private func photoURL(_ blobID: String) throws -> URL {
        guard Self.isValidBlobIdentifier(blobID) else {
            throw AccountStoreError.invalidBlobIdentifier
        }
        return photosDirectoryURL.appendingPathComponent(blobID + ".jpg")
    }

    private static func createProtectedDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
    }
}
