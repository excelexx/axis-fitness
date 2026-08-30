import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

enum BodyScanStoreError: Error, LocalizedError {
    case unavailable
    case noFrames
    case incompleteCapture
    case corruptIndex
    case invalidImage
    case sessionNotFound
    case unsafeFileName

    var errorDescription: String? {
        switch self {
        case .unavailable: "Body storage is unavailable on this device."
        case .noFrames: "Capture at least one view before saving."
        case .incompleteCapture: "The Body capture is incomplete or did not pass its saved quality gate."
        case .corruptIndex: "Your Body history could not be read."
        case .invalidImage: "One of the captured photos could not be saved."
        case .sessionNotFound: "That Body check-in is no longer available."
        case .unsafeFileName: "A Body file reference was invalid."
        }
    }
}

private struct LossyBodySession: Decodable {
    let value: BodyScanSession?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(BodyScanSession.self)
    }
}

private struct BodySessionIndex: Codable {
    static let currentSchemaVersion = 4

    var schemaVersion = currentSchemaVersion
    var sessions: [BodyScanSession] = []
    var updatedAt = Date.distantPast
    var recoveredSessionLossCount = 0
    private(set) var droppedEntriesDuringDecode = false

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, sessions, updatedAt, recoveredSessionLossCount
    }

    init(
        schemaVersion: Int = currentSchemaVersion,
        sessions: [BodyScanSession] = [],
        updatedAt: Date = .distantPast,
        recoveredSessionLossCount: Int = 0
    ) {
        self.schemaVersion = schemaVersion
        self.sessions = sessions
        self.updatedAt = updatedAt
        self.recoveredSessionLossCount = recoveredSessionLossCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
        let lossySessions = try container.decodeIfPresent(
            [LossyBodySession].self,
            forKey: .sessions
        ) ?? []
        sessions = lossySessions.compactMap(\.value)
        let newlyDropped = max(0, lossySessions.count - sessions.count)
        recoveredSessionLossCount = max(
            0,
            try container.decodeIfPresent(Int.self, forKey: .recoveredSessionLossCount) ?? 0
        ) + newlyDropped
        droppedEntriesDuringDecode = newlyDropped > 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(sessions, forKey: .sessions)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(recoveredSessionLossCount, forKey: .recoveredSessionLossCount)
    }
}

struct BodyScanLoadReport {
    let sessions: [BodyScanSession]
    let recoveredSessionLossCount: Int
}

/// Body has its own account-scoped index so its write cadence cannot overwrite
/// Face or You data. Every directory and file is protected while the phone is
/// locked, matching the rest of the signed-in account store.
actor BodyScanStore {
    private static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtection]

    private let bodyDirectoryURL: URL
    private let capturesDirectoryURL: URL
    private let deletionTransactionsURL: URL
    private let indexURL: URL
    private let backupIndexURL: URL
    nonisolated private let accessGate: AccountStoreAccessGate

    init(accountID: String, applicationSupportURL: URL? = nil) throws {
        let support = applicationSupportURL ?? FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let accountDirectory = support
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: accountID), isDirectory: true)
        let bodyDirectory = accountDirectory.appendingPathComponent("Body", isDirectory: true)
        let capturesDirectory = bodyDirectory.appendingPathComponent("Captures", isDirectory: true)
        let deletionTransactions = bodyDirectory
            .appendingPathComponent("DeletionTransactions", isDirectory: true)

        try Self.createProtectedDirectory(accountDirectory)
        try Self.createProtectedDirectory(bodyDirectory)
        try Self.createProtectedDirectory(capturesDirectory)
        try Self.createProtectedDirectory(deletionTransactions)
        try Self.excludeFromBackup(bodyDirectory)

        bodyDirectoryURL = bodyDirectory
        capturesDirectoryURL = capturesDirectory
        deletionTransactionsURL = deletionTransactions
        indexURL = bodyDirectory.appendingPathComponent("body-sessions.json")
        backupIndexURL = bodyDirectory.appendingPathComponent("body-sessions.backup.json")
        accessGate = AccountStore.accessGate(for: accountID)
    }

    func loadSessions() throws -> [BodyScanSession] {
        try loadSessionsWithRecoveryReport().sessions
    }

    func loadSessionsWithRecoveryReport() throws -> BodyScanLoadReport {
        try accessGate.ensureActive()
        var index = try loadIndex()
        try recoverDeletionTransactions(index: index)
        let recoverable = try repairAndFilterSessions(index.sessions)
        let missingMediaCount = max(0, index.sessions.count - recoverable.count)
        if missingMediaCount > 0 {
            index.recoveredSessionLossCount += missingMediaCount
        }
        if index.droppedEntriesDuringDecode || missingMediaCount > 0 {
            index.sessions = recoverable
            try writeIndex(&index)
        }
        return BodyScanLoadReport(
            sessions: recoverable.sorted { $0.createdAt > $1.createdAt },
            recoveredSessionLossCount: index.recoveredSessionLossCount
        )
    }

    func acknowledgeRecoveryWarning() throws {
        try accessGate.ensureActive()
        var index = try loadIndex()
        guard index.recoveredSessionLossCount > 0 else { return }
        index.recoveredSessionLossCount = 0
        try writeIndex(&index)
    }

    func saveCapture(_ draft: BodyCaptureDraft) throws -> BodyScanSession {
        try accessGate.ensureActive()
        guard !draft.frames.isEmpty else { throw BodyScanStoreError.noFrames }
        let requiredOrientations = draft.kind.orientations
        let capturedOrientations = draft.frames.map(\.orientation)
        guard draft.frames.count == requiredOrientations.count,
              Set(capturedOrientations).count == capturedOrientations.count,
              Set(capturedOrientations) == Set(requiredOrientations),
              !draft.frames.contains(where: { $0.quality?.blocksAcceptance == true })
        else { throw BodyScanStoreError.incompleteCapture }

        let sessionID = UUID()
        var writtenURLs: [URL] = []

        do {
            let storedFrames = try draft.frames.map { captured -> BodyStoredFrame in
                let frameID = UUID()
                let stem = "\(sessionID.uuidString)-\(captured.orientation.label)-\(frameID.uuidString)"
                let imageName = stem + ".jpg"
                let thumbnailName = stem + "-thumb.jpg"
                let imageURL = capturesDirectoryURL.appendingPathComponent(imageName)
                let thumbnailURL = capturesDirectoryURL.appendingPathComponent(thumbnailName)

                guard let normalized = Self.privacyNormalizedJPEGData(from: captured.jpegData),
                      let thumbnailData = Self.thumbnailData(from: normalized.data) else {
                    throw BodyScanStoreError.invalidImage
                }

                try accessGate.ensureActive()
                try normalized.data.write(to: imageURL, options: Self.writeOptions)
                writtenURLs.append(imageURL)
                try accessGate.ensureActive()
                try thumbnailData.write(to: thumbnailURL, options: Self.writeOptions)
                writtenURLs.append(thumbnailURL)

                var depthName: String?
                if let depthData = captured.depthData {
                    let name = stem + ".depth-f32"
                    let url = capturesDirectoryURL.appendingPathComponent(name)
                    try accessGate.ensureActive()
                    try depthData.write(to: url, options: Self.writeOptions)
                    writtenURLs.append(url)
                    depthName = name
                }

                var confidenceName: String?
                if let confidenceData = captured.depthConfidenceData {
                    let name = stem + ".confidence-u8"
                    let url = capturesDirectoryURL.appendingPathComponent(name)
                    try accessGate.ensureActive()
                    try confidenceData.write(to: url, options: Self.writeOptions)
                    writtenURLs.append(url)
                    confidenceName = name
                }

                return BodyStoredFrame(
                    id: frameID,
                    orientation: captured.orientation,
                    imageFileName: imageName,
                    thumbnailFileName: thumbnailName,
                    pixelWidth: normalized.width,
                    pixelHeight: normalized.height,
                    nativePixelWidth: captured.nativePixelWidth,
                    nativePixelHeight: captured.nativePixelHeight,
                    displayRotationDegreesClockwise: captured.displayRotationDegreesClockwise,
                    capturedAt: captured.capturedAt,
                    arTimestamp: captured.arTimestamp,
                    trackingState: captured.trackingState,
                    quality: captured.quality,
                    cameraIntrinsics: captured.cameraIntrinsics,
                    cameraTransform: captured.cameraTransform,
                    depthFileName: depthName,
                    depthConfidenceFileName: confidenceName,
                    depthWidth: captured.depthWidth,
                    depthHeight: captured.depthHeight
                )
            }

            let actualRoute: BodyCaptureRoute
            if draft.kind == .fullScan,
               !storedFrames.isEmpty,
               storedFrames.allSatisfy({ $0.depthFileName != nil }) {
                actualRoute = .lidarDepth
            } else if draft.kind == .fullScan {
                actualRoute = .cameraGuided
            } else {
                actualRoute = .progressPhotos
            }

            let session = BodyScanSession(
                id: sessionID,
                createdAt: Date(),
                kind: draft.kind,
                route: actualRoute,
                heightCentimeters: draft.heightCentimeters,
                frames: storedFrames,
                captureDeviceIdentifier: BodyCaptureDevice.hardwareIdentifier,
                analysis: nil
            )

            var index = try loadIndex()
            index.schemaVersion = BodySessionIndex.currentSchemaVersion
            index.sessions.insert(session, at: 0)
            try writeIndex(&index)
            return session
        } catch {
            for url in writtenURLs {
                try? FileManager.default.removeItem(at: url)
            }
            throw error
        }
    }

    func thumbnailData(for frame: BodyStoredFrame) throws -> Data? {
        try accessGate.ensureActive()
        if let thumbnail = try data(named: frame.thumbnailFileName) {
            return thumbnail
        }
        guard let image = try data(named: frame.imageFileName),
              let regenerated = Self.thumbnailData(from: image) else { return nil }
        try accessGate.ensureActive()
        let thumbnailURL = try safeCaptureURL(named: frame.thumbnailFileName)
        try regenerated.write(to: thumbnailURL, options: Self.writeOptions)
        return regenerated
    }

    func imageData(for frame: BodyStoredFrame) throws -> Data? {
        try accessGate.ensureActive()
        return try data(named: frame.imageFileName)
    }

    func analysisPayload(for session: BodyScanSession) throws -> BodySavedSessionAnalysisPayload {
        try accessGate.ensureActive()
        let frames = try session.frames.map { frame in
            guard let image = try data(named: frame.imageFileName) else {
                throw BodyScanStoreError.invalidImage
            }
            let depth = try frame.depthFileName.flatMap { try data(named: $0) }
            let confidence = try frame.depthConfidenceFileName.flatMap { try data(named: $0) }
            return BodySavedFrameAnalysisPayload(
                frameID: frame.id,
                jpegData: image,
                depthData: depth,
                depthConfidenceData: confidence
            )
        }
        return BodySavedSessionAnalysisPayload(
            session: session,
            frames: frames,
            captureDeviceIdentifier: session.captureDeviceIdentifier
        )
    }

    func attachAnalysis(
        _ analysis: BodySessionAnalysisResult,
        to sessionID: UUID
    ) throws -> BodyScanSession {
        try accessGate.ensureActive()
        guard analysis.sessionID == sessionID else {
            throw BodyScanStoreError.sessionNotFound
        }
        var index = try loadIndex()
        guard let position = index.sessions.firstIndex(where: { $0.id == sessionID }) else {
            throw BodyScanStoreError.sessionNotFound
        }
        index.sessions[position].analysis = analysis
        try writeIndex(&index)
        return index.sessions[position]
    }

    @discardableResult
    func deleteSession(id: UUID) throws -> BodySessionDeletionCleanupOutcome {
        try accessGate.ensureActive()
        var index = try loadIndex()
        guard let session = index.sessions.first(where: { $0.id == id }) else {
            throw BodyScanStoreError.sessionNotFound
        }
        let journal = try BodySessionDeletionJournal(session: session)
        let journalURL = deletionTransactionsURL.appendingPathComponent(journal.fileName)
        try Json.encoder.encode(journal).write(to: journalURL, options: Self.writeOptions)

        index.sessions.removeAll { $0.id == id }
        try writeIndex(&index)

        return try finishDeletion(journal: journal, journalURL: journalURL)
    }

    func deleteAllSessions() throws {
        try accessGate.ensureActive()
        var index = try loadIndex()
        for session in index.sessions {
            let journal = try BodySessionDeletionJournal(session: session)
            let url = deletionTransactionsURL.appendingPathComponent(journal.fileName)
            try Json.encoder.encode(journal).write(to: url, options: Self.writeOptions)
        }
        var empty = BodySessionIndex(updatedAt: Date())
        try writeIndex(&empty)
        index = empty
        try recoverDeletionTransactions(index: index)

        // Remove any unreferenced remnants left by a previously damaged index,
        // then recreate the protected directory for the next capture.
        if FileManager.default.fileExists(atPath: capturesDirectoryURL.path) {
            try FileManager.default.removeItem(at: capturesDirectoryURL)
        }
        try Self.createProtectedDirectory(capturesDirectoryURL)
    }

    private func recoverDeletionTransactions(index: BodySessionIndex) throws {
        try accessGate.ensureActive()
        let children = try FileManager.default.contentsOfDirectory(
            at: deletionTransactionsURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )
        let liveSessionIDs = Set(index.sessions.map(\.id))

        for journalURL in children where journalURL.pathExtension == "json" {
            guard journalURL.deletingLastPathComponent().standardizedFileURL
                    == deletionTransactionsURL.standardizedFileURL,
                  let values = try? journalURL.resourceValues(
                    forKeys: [.isRegularFileKey, .isSymbolicLinkKey]
                  ),
                  values.isRegularFile == true,
                  values.isSymbolicLink != true,
                  let data = try? Data(contentsOf: journalURL),
                  let journal = try? Json.decoder.decode(
                    BodySessionDeletionJournal.self,
                    from: data
                  ),
                  (try? journal.validatedMediaFileNames()) != nil else { continue }

            if liveSessionIDs.contains(journal.sessionID) {
                // The index commit never happened. Cancel this intent and leave
                // its still-owned media untouched.
                try? FileManager.default.removeItem(at: journalURL)
            } else {
                _ = try finishDeletion(journal: journal, journalURL: journalURL)
            }
        }
    }

    private func finishDeletion(
        journal: BodySessionDeletionJournal,
        journalURL: URL
    ) throws -> BodySessionDeletionCleanupOutcome {
        var cleanupPending = false
        for fileName in try journal.validatedMediaFileNames() {
            try accessGate.ensureActive()
            let url = try safeCaptureURL(named: fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                cleanupPending = true
            }
        }
        if cleanupPending {
            return .pendingFileCleanup
        }
        try? FileManager.default.removeItem(at: journalURL)
        return .completed
    }

    private func loadIndex() throws -> BodySessionIndex {
        try accessGate.ensureActive()
        let primaryExists = FileManager.default.fileExists(atPath: indexURL.path)
        let backupExists = FileManager.default.fileExists(atPath: backupIndexURL.path)
        guard primaryExists || backupExists else {
            return BodySessionIndex()
        }

        let candidates = [indexURL, backupIndexURL].compactMap { url -> BodySessionIndex? in
            guard FileManager.default.fileExists(atPath: url.path),
                  let data = try? Data(contentsOf: url),
                  let index = try? Json.decoder.decode(BodySessionIndex.self, from: data),
                  index.schemaVersion <= BodySessionIndex.currentSchemaVersion else { return nil }
            return index
        }
        guard let newest = candidates.max(by: { $0.updatedAt < $1.updatedAt }) else {
            throw BodyScanStoreError.corruptIndex
        }
        return newest
    }

    private func writeIndex(_ index: inout BodySessionIndex) throws {
        try accessGate.ensureActive()
        index.schemaVersion = BodySessionIndex.currentSchemaVersion
        index.updatedAt = Date()
        let encoded = try Json.encoder.encode(index)

        // Both protected copies carry a revision timestamp. Recovery chooses
        // the newest valid copy, so interruption between these atomic writes
        // does not resurrect an older manifest.
        try encoded.write(to: backupIndexURL, options: Self.writeOptions)
        try accessGate.ensureActive()
        try encoded.write(to: indexURL, options: Self.writeOptions)
    }

    private func repairAndFilterSessions(
        _ sessions: [BodyScanSession]
    ) throws -> [BodyScanSession] {
        var recovered: [BodyScanSession] = []
        for session in sessions {
            guard (try? BodySessionMediaInventory(session: session)) != nil,
                  session.kind.orientations.allSatisfy({ session.frame(for: $0) != nil })
            else { continue }

            var complete = true
            for frame in session.frames {
                guard let imageURL = try? safeCaptureURL(named: frame.imageFileName),
                      FileManager.default.fileExists(atPath: imageURL.path) else {
                    complete = false
                    break
                }
                let thumbnailURL = try safeCaptureURL(named: frame.thumbnailFileName)
                if !FileManager.default.fileExists(atPath: thumbnailURL.path),
                   let image = try? Data(contentsOf: imageURL),
                   let thumbnail = Self.thumbnailData(from: image) {
                    try? thumbnail.write(to: thumbnailURL, options: Self.writeOptions)
                }
            }
            if complete { recovered.append(session) }
        }
        return recovered
    }

    private func data(named fileName: String) throws -> Data? {
        try accessGate.ensureActive()
        let url = try safeCaptureURL(named: fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
    }

    private func safeCaptureURL(named fileName: String) throws -> URL {
        guard BodySessionMediaInventory.isSafeFileName(fileName) else {
            throw BodyScanStoreError.unsafeFileName
        }
        let url = capturesDirectoryURL.appendingPathComponent(fileName).standardizedFileURL
        guard url.deletingLastPathComponent() == capturesDirectoryURL.standardizedFileURL else {
            throw BodyScanStoreError.unsafeFileName
        }
        if FileManager.default.fileExists(atPath: url.path),
           (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true {
            throw BodyScanStoreError.unsafeFileName
        }
        return url
    }

    /// Physically orients pixels and re-encodes without EXIF, GPS, camera, or
    /// other source metadata before a Body image enters durable storage.
    private static func privacyNormalizedJPEGData(
        from data: Data
    ) -> (data: Data, width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any],
              let sourceWidth = properties[kCGImagePropertyPixelWidth] as? Int,
              let sourceHeight = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(sourceWidth, sourceHeight),
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }

        let result = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            result,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else { return nil }
        CGImageDestinationAddImage(
            destination,
            image,
            [kCGImageDestinationLossyCompressionQuality: 0.96] as CFDictionary
        )
        guard CGImageDestinationFinalize(destination) else { return nil }
        return (result as Data, image.width, image.height)
    }

    private static func thumbnailData(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 720
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }

        let result = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            result,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else { return nil }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.84]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return result as Data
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

    private static func excludeFromBackup(_ url: URL) throws {
        var protectedURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try protectedURL.setResourceValues(values)
    }
}

@MainActor
final class BodyLibrary: ObservableObject {
    @Published private(set) var sessions: [BodyScanSession] = []
    @Published private(set) var thumbnails: [UUID: UIImage] = [:]
    @Published private(set) var thumbnailLoadFailures: Set<UUID> = []
    @Published private(set) var fullImages: [UUID: UIImage] = [:]
    @Published private(set) var fullImageLoadFailures: Set<UUID> = []
    @Published private(set) var isLoaded = false
    @Published private(set) var loadFailed = false
    @Published private(set) var recoveryWarning: String?
    @Published private(set) var recoveredSessionLossCount = 0
    @Published private(set) var isSaving = false
    @Published private(set) var isAnalyzing = false
    @Published private(set) var isDeleting = false
    @Published private(set) var isExporting = false
    @Published var errorMessage: String?

    private let accountID: String
    private let store: BodyScanStore?
    private var exportService: BodyExportPackageService?
    private let initializationError: Error?
    private var loadingThumbnailIDs: Set<UUID> = []
    private var loadingFullImageIDs: Set<UUID> = []
    private var analysisInFlightIDs: Set<UUID> = []
    private var thumbnailOrder: [UUID] = []
    private var fullImageOrder: [UUID] = []
    private var activeLoad: (id: UUID, refreshesData: Bool, task: Task<Void, Never>)?
    private let thumbnailCacheLimit = 90
    private let fullImageCacheLimit = 6

    init(accountID: String) {
        self.accountID = accountID
        // A new Body library represents a new ownership session. No share
        // sheet from a terminated/previous tree can still legitimately own a
        // package, so remove abandoned artifacts before creating the service.
        BodyExportPackageService.removeAllArtifacts(accountID: accountID)
        do {
            store = try BodyScanStore(accountID: accountID)
            exportService = try? BodyExportPackageService(accountID: accountID)
            initializationError = nil
        } catch {
            store = nil
            exportService = nil
            initializationError = error
        }
    }

    deinit {
        BodyExportPackageService.removeAllArtifacts(accountID: accountID)
    }

    func load(force: Bool = false) async {
        while let currentLoad = activeLoad {
            await currentLoad.task.value
            clearActiveLoad(id: currentLoad.id)

            // A force request can share any load that was already refreshing
            // the index. A cleanup-only load still needs a follow-up refresh.
            if !force || currentLoad.refreshesData {
                return
            }
        }

        let loadID = UUID()
        let refreshesData = force || !isLoaded
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.performLoad(force: force)
        }
        activeLoad = (loadID, refreshesData, task)

        await task.value
        clearActiveLoad(id: loadID)
    }

    private func clearActiveLoad(id: UUID) {
        guard activeLoad?.id == id else { return }
        activeLoad = nil
    }

    private func performLoad(force: Bool) async {
        // Sweep abandoned, protected ZIP workspaces on normal Body startup,
        // not only when the user revisits the data-management screen.
        await removeExpiredExports()
        if force {
            isLoaded = false
            loadFailed = false
            errorMessage = nil
        }
        guard !isLoaded else { return }
        guard let store else {
            errorMessage = initializationError?.localizedDescription ?? BodyScanStoreError.unavailable.localizedDescription
            loadFailed = true
            isLoaded = true
            return
        }

        do {
            let report = try await store.loadSessionsWithRecoveryReport()
            let loadedSessions = report.sessions
            var loadedThumbnails: [UUID: UIImage] = [:]
            // Warm only the newest and baseline sessions. The timeline requests
            // everything else lazily so a long history cannot balloon memory.
            var eagerSessions = Array(loadedSessions.prefix(1))
            if let baseline = loadedSessions.last,
               eagerSessions.first?.id != baseline.id {
                eagerSessions.append(baseline)
            }
            for session in eagerSessions {
                for frame in session.frames {
                    if let data = try? await store.thumbnailData(for: frame),
                       let image = UIImage(data: data) {
                        loadedThumbnails[frame.id] = image
                    }
                }
            }
            sessions = loadedSessions
            thumbnails = loadedThumbnails
            thumbnailLoadFailures.subtract(loadedThumbnails.keys)
            thumbnailOrder = Array(loadedThumbnails.keys)
            recoveryWarning = Self.recoveryCopy(
                droppedSessionCount: report.recoveredSessionLossCount
            )
            recoveredSessionLossCount = report.recoveredSessionLossCount
            errorMessage = nil
            loadFailed = false
            isLoaded = true
            await backfillAnalysesIfNeeded()
        } catch {
            errorMessage = error.localizedDescription
            loadFailed = true
            isLoaded = true
        }
    }

    @discardableResult
    func save(_ draft: BodyCaptureDraft) async throws -> BodyScanSession {
        guard let store else {
            throw initializationError ?? BodyScanStoreError.unavailable
        }
        isSaving = true
        defer { isSaving = false }

        var session = try await store.saveCapture(draft)
        sessions.removeAll { $0.id == session.id }
        sessions.insert(session, at: 0)

        for frame in session.frames {
            if let data = try? await store.thumbnailData(for: frame),
               let image = UIImage(data: data) {
                cacheThumbnail(image, id: frame.id)
            }
        }
        if let analyzed = await analyzeAndPersist(session: session) {
            session = analyzed
            replaceSession(analyzed)
        }
        isLoaded = true
        return session
    }

    func image(for frame: BodyStoredFrame?) -> UIImage? {
        guard let frame else { return nil }
        return thumbnails[frame.id]
    }

    func loadThumbnail(for frame: BodyStoredFrame) async {
        if thumbnails[frame.id] != nil {
            thumbnailLoadFailures.remove(frame.id)
            return
        }
        guard !loadingThumbnailIDs.contains(frame.id) else { return }
        guard let store else {
            thumbnailLoadFailures.insert(frame.id)
            return
        }

        thumbnailLoadFailures.remove(frame.id)
        loadingThumbnailIDs.insert(frame.id)
        defer { loadingThumbnailIDs.remove(frame.id) }

        guard let data = try? await store.thumbnailData(for: frame),
              let image = UIImage(data: data) else {
            thumbnailLoadFailures.insert(frame.id)
            return
        }
        thumbnailLoadFailures.remove(frame.id)
        cacheThumbnail(image, id: frame.id)
    }

    func loadFullImage(for frame: BodyStoredFrame) async {
        if fullImages[frame.id] != nil {
            fullImageLoadFailures.remove(frame.id)
            return
        }
        guard !loadingFullImageIDs.contains(frame.id) else { return }
        guard let store else {
            fullImageLoadFailures.insert(frame.id)
            return
        }
        fullImageLoadFailures.remove(frame.id)
        loadingFullImageIDs.insert(frame.id)
        defer { loadingFullImageIDs.remove(frame.id) }

        guard let data = try? await store.imageData(for: frame),
              let image = UIImage(data: data) else {
            fullImageLoadFailures.insert(frame.id)
            return
        }
        fullImages[frame.id] = image
        fullImageLoadFailures.remove(frame.id)
        fullImageOrder.removeAll { $0 == frame.id }
        fullImageOrder.append(frame.id)
        while fullImageOrder.count > fullImageCacheLimit {
            let expired = fullImageOrder.removeFirst()
            fullImages.removeValue(forKey: expired)
        }
    }

    func deleteSession(id: UUID) async throws {
        guard let store else {
            throw initializationError ?? BodyScanStoreError.unavailable
        }
        isDeleting = true
        defer { isDeleting = false }
        _ = try await store.deleteSession(id: id)
        guard let removed = sessions.first(where: { $0.id == id }) else { return }
        let frameIDs = Set(removed.frames.map(\.id))
        sessions.removeAll { $0.id == id }
        thumbnails = thumbnails.filter { !frameIDs.contains($0.key) }
        thumbnailLoadFailures.subtract(frameIDs)
        fullImages = fullImages.filter { !frameIDs.contains($0.key) }
        fullImageLoadFailures.subtract(frameIDs)
        thumbnailOrder.removeAll { frameIDs.contains($0) }
        fullImageOrder.removeAll { frameIDs.contains($0) }
    }

    func deleteAllSessions() async throws {
        guard let store else {
            throw initializationError ?? BodyScanStoreError.unavailable
        }
        isDeleting = true
        defer { isDeleting = false }
        try await store.deleteAllSessions()
        sessions = []
        thumbnails = [:]
        thumbnailLoadFailures = []
        fullImages = [:]
        fullImageLoadFailures = []
        thumbnailOrder = []
        fullImageOrder = []
    }

    func makeExport(
        sessionIDs: [UUID],
        includeDepthData: Bool
    ) async throws -> BodyExportArtifact {
        let exportService = try exportServiceForUse()
        isExporting = true
        defer { isExporting = false }
        return try await exportService.makePackage(
            sessionIDs: sessionIDs,
            options: BodyExportOptions(includeDepthData: includeDepthData)
        )
    }

    func removeExpiredExports() async {
        guard let service = try? exportServiceForUse() else { return }
        try? await service.removeExpiredArtifacts()
    }

    func acknowledgeRecoveryWarning() async {
        guard let store else { return }
        do {
            try await store.acknowledgeRecoveryWarning()
            recoveryWarning = nil
            recoveredSessionLossCount = 0
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func exportServiceForUse() throws -> BodyExportPackageService {
        if let exportService { return exportService }
        do {
            let service = try BodyExportPackageService(accountID: accountID)
            exportService = service
            return service
        } catch {
            // Creation is retried on the next cleanup/export attempt instead
            // of leaving a permanently dead service captured at initialization.
            throw BodyExportError.packageCreationFailed
        }
    }

    private static func recoveryCopy(droppedSessionCount: Int) -> String? {
        guard droppedSessionCount > 0 else { return nil }
        let noun = droppedSessionCount == 1 ? "check-in" : "check-ins"
        return "Axis found \(droppedSessionCount) damaged Body \(noun) and kept only records whose required protected media could be recovered. No missing record was replaced with a blank scan."
    }

    private func backfillAnalysesIfNeeded() async {
        let pending = sessions.filter { session in
            guard let analysis = session.analysis else { return true }
            return analysis.provenance.algorithmIdentifier != BodyAnalysisEngine.algorithmIdentifier
                || analysis.provenance.algorithmVersion != BodyAnalysisEngine.algorithmVersion
        }
        guard !pending.isEmpty else { return }
        isAnalyzing = true
        defer { isAnalyzing = false }
        for session in pending {
            guard sessions.contains(where: { $0.id == session.id }),
                  let analyzed = await analyzeAndPersist(session: session) else { continue }
            replaceSession(analyzed)
        }
    }

    private func analyzeAndPersist(session: BodyScanSession) async -> BodyScanSession? {
        guard let store, analysisInFlightIDs.insert(session.id).inserted else { return nil }
        defer { analysisInFlightIDs.remove(session.id) }
        do {
            let payload = try await store.analysisPayload(for: session)
            let analysis = await BodyAnalysisEngine.analyze(payload: payload)
            return try await store.attachAnalysis(analysis, to: session.id)
        } catch {
            // Capture/photo history stays usable when analysis cannot run. The
            // absent record remains a visible "analysis pending" state and is
            // retried on the next library load.
            return nil
        }
    }

    private func replaceSession(_ updated: BodyScanSession) {
        guard let index = sessions.firstIndex(where: { $0.id == updated.id }) else { return }
        sessions[index] = updated
        sessions.sort { $0.createdAt > $1.createdAt }
    }

    private func cacheThumbnail(_ image: UIImage, id: UUID) {
        thumbnails[id] = image
        thumbnailOrder.removeAll { $0 == id }
        thumbnailOrder.append(id)

        while thumbnailOrder.count > thumbnailCacheLimit {
            let expiredID = thumbnailOrder.removeFirst()
            thumbnails.removeValue(forKey: expiredID)
        }
    }
}
