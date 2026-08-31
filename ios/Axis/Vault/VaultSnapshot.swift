import Foundation

/// Rolling local copies of the vault, so one bad write is not the end of the
/// history.
///
/// ## The failure this addresses
///
/// `AccountStore.loadData` reads `axis.json`, and on any decode failure throws
/// `AccountStoreError.corrupt`. There is no second copy. A truncated write
/// during a crash, a disk error, or a bug in a `Codable` conformance takes
/// every reading the person has ever recorded, and the app's only response is
/// to report that the file is corrupt.
///
/// The write itself is atomic — `AccountStore.protection` includes `.atomic`,
/// so a partial file is not the likely mechanism — but atomicity does not
/// protect against a *successfully written* file that cannot be read back. A
/// model change that breaks decoding of an existing field produces exactly that,
/// and it is the more likely failure in practice because it ships in a release
/// and hits everyone at once.
///
/// So: keep a small number of previous versions, and fall back through them.
///
/// ## Why not iCloud, and why this is not a backup
///
/// This is *local* resilience only. It sits in the same directory, on the same
/// device, and it does nothing at all if the phone is lost or the app is
/// deleted. `VaultArchive` is the answer to those, and the two are not
/// substitutes for each other — this one runs automatically and cannot survive
/// the device, that one survives anything and requires a person to act.
///
/// Naming them differently matters: a "backup" that vanishes with the app is
/// the kind of thing someone relies on once.
enum VaultSnapshot {

    /// How many previous versions to keep.
    ///
    /// Three. One is enough for the common case — the last write was bad, take
    /// the one before — and three covers a bad *release*, where several writes
    /// happen before anyone notices. Beyond that the older copies are stale
    /// enough that restoring one silently loses recent history, which is its
    /// own kind of data loss.
    static let keep = 3

    /// Shortest gap between two snapshots.
    ///
    /// Without this the ring is worthless in exactly the case it exists for.
    /// The vault is saved on every mutation, so opening the app and changing
    /// three preferences writes three times in a few seconds — and with
    /// `keep` at 3 that evicts every older copy, leaving a ring whose oldest
    /// member is ten seconds old. The failure this is meant to survive is a bad
    /// *release*, which is discovered hours or days later, so the ring has to
    /// span hours or days rather than seconds.
    ///
    /// Six hours with three kept gives roughly an 18-hour window at worst and
    /// an unbounded one for someone who uses the app rarely, which is the right
    /// shape: the ring should be deepest for the people who write to it least.
    static let minimumInterval: TimeInterval = 6 * 60 * 60

    static let directoryName = "Snapshots"
    static let filePrefix = "axis-"
    static let fileSuffix = ".json"

    /// Snapshot filenames, newest first.
    ///
    /// Sorted by the timestamp embedded in the name rather than by a filesystem
    /// modification date, which is not reliable across a restore-from-backup
    /// and can be identical for files written in the same second.
    static func snapshotURLs(in directory: URL) -> [URL] {
        let manager = FileManager.default
        guard let entries = try? manager.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil) else { return [] }
        return entries
            .filter {
                $0.lastPathComponent.hasPrefix(filePrefix)
                    && $0.lastPathComponent.hasSuffix(fileSuffix)
            }
            .sorted { lhs, rhs in
                timestamp(of: lhs) > timestamp(of: rhs)
            }
    }

    /// The epoch-millisecond stamp encoded in a snapshot's filename, or 0.
    static func timestamp(of url: URL) -> Int {
        let name = url.lastPathComponent
        guard name.hasPrefix(filePrefix), name.hasSuffix(fileSuffix) else { return 0 }
        let start = name.index(name.startIndex, offsetBy: filePrefix.count)
        let end = name.index(name.endIndex, offsetBy: -fileSuffix.count)
        return Int(name[start..<end]) ?? 0
    }

    static func filename(at date: Date) -> String {
        let millis = Int(date.timeIntervalSince1970 * 1000)
        return "\(filePrefix)\(millis)\(fileSuffix)"
    }

    /// Write a snapshot and prune old ones.
    ///
    /// Failures are swallowed deliberately. A snapshot is a best-effort safety
    /// net, and a full disk must not turn a successful save into a reported
    /// error — the user's data was written, which is the thing that matters.
    /// The trade-off is that a persistently failing snapshot is silent, so
    /// `health` exists to be able to say so.
    /// Whether a snapshot is due.
    ///
    /// Exposed separately so a caller can avoid reading the outgoing file at
    /// all when one is not, and so the rule is testable on its own.
    static func isDue(in directory: URL, at date: Date) -> Bool {
        guard let newest = snapshotURLs(in: directory).first else { return true }
        let stamp = Date(timeIntervalSince1970: Double(timestamp(of: newest)) / 1000)
        return date.timeIntervalSince(stamp) >= minimumInterval
    }

    @discardableResult
    static func write(
        _ bytes: Data,
        into directory: URL,
        at date: Date,
        protection: Data.WritingOptions,
        force: Bool = false
    ) -> Bool {
        if !force && !isDue(in: directory, at: date) { return false }
        let manager = FileManager.default
        if !manager.fileExists(atPath: directory.path) {
            guard (try? manager.createDirectory(
                at: directory, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete])) != nil else {
                return false
            }
        }
        let url = directory.appendingPathComponent(filename(at: date))
        guard (try? bytes.write(to: url, options: protection)) != nil else { return false }
        prune(in: directory)
        return true
    }

    static func prune(in directory: URL) {
        let urls = snapshotURLs(in: directory)
        guard urls.count > keep else { return }
        for url in urls.dropFirst(keep) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// The outcome of trying to recover.
    enum Recovery: Equatable {
        /// The live file read fine; nothing was recovered.
        case notNeeded
        /// A snapshot was used. `age` is how far behind the live file it is.
        case recovered(from: String, age: TimeInterval)
        /// Every snapshot was also unreadable.
        case failed(triedCount: Int)
    }

    /// Try each snapshot, newest first, until one decodes.
    ///
    /// The caller supplies the decode so this file stays free of any knowledge
    /// of what a vault contains — which keeps it testable with a decoder that
    /// fails on demand, and that is the only way to test a recovery path
    /// without corrupting a real file.
    static func recover<T>(
        in directory: URL,
        now: Date,
        decode: (Data) -> T?
    ) -> (value: T?, recovery: Recovery) {
        let urls = snapshotURLs(in: directory)
        for url in urls {
            guard let bytes = try? Data(contentsOf: url), let value = decode(bytes) else {
                continue
            }
            let stamp = Date(timeIntervalSince1970: Double(timestamp(of: url)) / 1000)
            return (value, .recovered(
                from: url.lastPathComponent,
                age: now.timeIntervalSince(stamp)))
        }
        return (nil, .failed(triedCount: urls.count))
    }

    /// What to tell someone after a recovery.
    ///
    /// It says how much time was lost, because that is the question a person
    /// will actually have, and it does not apologise or explain the mechanism.
    /// Silently recovering would be worse: readings taken after the snapshot
    /// are gone, and someone who is not told will notice later and conclude the
    /// app loses data at random.
    static func message(for recovery: Recovery) -> String? {
        switch recovery {
        case .notNeeded:
            return nil
        case .recovered(_, let age):
            let hours = Int((age / 3600).rounded())
            if hours < 1 {
                return "Axis recovered your history from a recent copy. "
                    + "Anything from the last few minutes may be missing."
            }
            if hours < 48 {
                return "Axis recovered your history from a copy about "
                    + "\(hours) hours old. Anything more recent may be missing."
            }
            let days = Int((age / 86_400).rounded())
            return "Axis recovered your history from a copy about \(days) days old. "
                + "Anything more recent may be missing."
        case .failed:
            return "Axis could not read your saved history. If you have an "
                + "exported backup file, you can restore it from Settings."
        }
    }

    /// Whether snapshots are actually being kept.
    ///
    /// A silent best-effort mechanism that has quietly failed for months looks
    /// identical to one that is working, right up until it is needed. This is
    /// the reading that distinguishes them.
    struct Health: Equatable {
        let snapshotCount: Int
        let newestAge: TimeInterval?

        var isHealthy: Bool {
            guard let newestAge else { return false }
            return snapshotCount > 0 && newestAge < 30 * 86_400
        }

        var summary: String {
            guard let newestAge else { return "No local copies exist." }
            let days = Int(newestAge / 86_400)
            return "\(snapshotCount) local copies, newest \(days) days old."
        }
    }

    static func health(in directory: URL, now: Date) -> Health {
        let urls = snapshotURLs(in: directory)
        guard let newest = urls.first else {
            return Health(snapshotCount: 0, newestAge: nil)
        }
        let stamp = Date(timeIntervalSince1970: Double(timestamp(of: newest)) / 1000)
        return Health(
            snapshotCount: urls.count,
            newestAge: now.timeIntervalSince(stamp))
    }
}
