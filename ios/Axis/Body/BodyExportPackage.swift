import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// User-controlled choices for a Body export. Raw depth is deliberately off by
/// default because it is both sensitive and useful only to specialist tools.
struct BodyExportOptions: Hashable, Sendable {
    var includeDepthData = false
}

enum BodyExportError: Error, LocalizedError {
    case noSessionsSelected
    case historyUnavailable
    case unsupportedHistoryVersion
    case sessionNotFound
    case invalidMediaReference
    case mediaMissing
    case invalidImage
    case packageTooLarge
    case packageCreationFailed

    var errorDescription: String? {
        switch self {
        case .noSessionsSelected:
            "Select at least one Body check-in to export."
        case .historyUnavailable:
            "Your Body history could not be read for export."
        case .unsupportedHistoryVersion:
            "Update Axis before exporting this Body history."
        case .sessionNotFound:
            "One of the selected Body check-ins is no longer available."
        case .invalidMediaReference:
            "A Body check-in contains an unsafe media reference."
        case .mediaMissing:
            "Part of this Body check-in is missing, so Axis did not create a partial export."
        case .invalidImage:
            "One of the Body photos could not be prepared for export."
        case .packageTooLarge:
            "This selection is too large for one export. Select fewer check-ins and try again."
        case .packageCreationFailed:
            "Axis could not create the Body export package."
        }
    }
}

/// Exact media ownership for a persisted session. The store can reuse
/// `deletionFileNames` when it adds its index-coordinated deletion transaction;
/// callers outside the store must never delete these paths directly.
struct BodySessionMediaInventory: Hashable, Sendable {
    enum Role: String, Hashable, Sendable {
        case image
        case thumbnail
        case depth
        case depthConfidence
    }

    struct Item: Hashable, Sendable {
        let frameID: UUID
        let orientation: BodyOrientation
        let role: Role
        let fileName: String
    }

    let sessionID: UUID
    let items: [Item]

    init(session: BodyScanSession) throws {
        var items: [Item] = []
        for frame in session.frames {
            items.append(try Self.item(for: frame, role: .image, name: frame.imageFileName))
            items.append(try Self.item(for: frame, role: .thumbnail, name: frame.thumbnailFileName))
            if let name = frame.depthFileName {
                items.append(try Self.item(for: frame, role: .depth, name: name))
            }
            if let name = frame.depthConfidenceFileName {
                items.append(try Self.item(for: frame, role: .depthConfidence, name: name))
            }
        }

        guard Set(items.map(\.fileName)).count == items.count else {
            throw BodyExportError.invalidMediaReference
        }
        sessionID = session.id
        self.items = items
    }

    var deletionFileNames: Set<String> {
        Set(items.map(\.fileName))
    }

    func exportItems(includeDepthData: Bool) -> [Item] {
        items.filter { item in
            switch item.role {
            case .image:
                true
            case .depth, .depthConfidence:
                includeDepthData
            case .thumbnail:
                false
            }
        }
    }

    private static func item(
        for frame: BodyStoredFrame,
        role: Role,
        name: String
    ) throws -> Item {
        guard isSafeFileName(name) else {
            throw BodyExportError.invalidMediaReference
        }
        return Item(
            frameID: frame.id,
            orientation: frame.orientation,
            role: role,
            fileName: name
        )
    }

    static func isSafeFileName(_ name: String) -> Bool {
        guard !name.isEmpty,
              name != ".",
              name != "..",
              name == URL(fileURLWithPath: name).lastPathComponent,
              !name.contains("/"),
              !name.contains("\\") else { return false }
        return true
    }
}

/// A temporary package intended to be retained for the full lifetime of the
/// system share sheet. `cleanup()` is idempotent; deinit is a final safety net.
final class BodyExportArtifact: Identifiable, @unchecked Sendable {
    let id = UUID()
    let fileURL: URL

    private let workspaceURL: URL
    private let lock = NSLock()
    private var hasCleanedUp = false

    fileprivate init(fileURL: URL, workspaceURL: URL) {
        self.fileURL = fileURL
        self.workspaceURL = workspaceURL
    }

    func cleanup() {
        lock.lock()
        guard !hasCleanedUp else {
            lock.unlock()
            return
        }
        hasCleanedUp = true
        lock.unlock()
        try? FileManager.default.removeItem(at: workspaceURL)
    }

    deinit {
        cleanup()
    }
}

/// Produces an interoperable ZIP containing a JSON manifest and selected media.
/// The service reloads sessions from the signed-in account's canonical Body
/// index, rather than trusting UI-provided file names.
actor BodyExportPackageService {
    private static let supportedHistorySchemaVersion = 4
    private static let exportDirectoryPrefix = "axis-body-export-"
    private static let staleExportAge: TimeInterval = 24 * 60 * 60
    private static let protectedWriteOptions: Data.WritingOptions = [
        .atomic,
        .completeFileProtection
    ]

    private let capturesDirectoryURL: URL
    private let indexURL: URL
    private let backupIndexURL: URL
    private let temporaryExportsURL: URL
    nonisolated private let accessGate: AccountStoreAccessGate

    init(
        accountID: String,
        applicationSupportURL: URL? = nil,
        temporaryDirectoryURL: URL? = nil
    ) throws {
        let support = applicationSupportURL ?? FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let accountKey = AccountStore.accountKey(for: accountID)
        let body = support
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(accountKey, isDirectory: true)
            .appendingPathComponent("Body", isDirectory: true)

        capturesDirectoryURL = body.appendingPathComponent("Captures", isDirectory: true)
        indexURL = body.appendingPathComponent("body-sessions.json")
        backupIndexURL = body.appendingPathComponent("body-sessions.backup.json")
        temporaryExportsURL = (temporaryDirectoryURL ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("AxisBodyExports", isDirectory: true)
            .appendingPathComponent(accountKey, isDirectory: true)
        accessGate = AccountStore.accessGate(for: accountID)

        do {
            try Self.createProtectedDirectory(temporaryExportsURL)
            try Self.excludeFromBackup(temporaryExportsURL)
        } catch {
            throw BodyExportError.packageCreationFailed
        }
    }

    /// Creates one ZIP. Images are physically oriented and re-encoded without
    /// source EXIF/GPS metadata. Depth/confidence bytes are included only when
    /// the caller explicitly opts in.
    func makePackage(
        sessionIDs: [UUID],
        options: BodyExportOptions = BodyExportOptions()
    ) throws -> BodyExportArtifact {
        try accessGate.ensureActive()
        let selectedIDs = Self.uniqued(sessionIDs)
        guard !selectedIDs.isEmpty else { throw BodyExportError.noSessionsSelected }

        // A stale-artifact sweep is best effort and must not block a fresh,
        // explicitly requested export.
        try? removeExpiredArtifacts()
        try Task.checkCancellation()

        let sessions = try canonicalSessions(for: selectedIDs)
        let workspaceName = Self.exportDirectoryPrefix + UUID().uuidString.lowercased()
        let workspaceURL = temporaryExportsURL
            .appendingPathComponent(workspaceName, isDirectory: true)
        let contentsURL = workspaceURL.appendingPathComponent("Contents", isDirectory: true)

        do {
            try Self.createProtectedDirectory(workspaceURL)
            try Self.excludeFromBackup(workspaceURL)
            try Self.createProtectedDirectory(contentsURL)

            let manifest = try stageExport(
                sessions: sessions,
                options: options,
                contentsURL: contentsURL
            )
            try Task.checkCancellation()

            let manifestData = try Self.manifestEncoder.encode(manifest)
            try manifestData.write(
                to: contentsURL.appendingPathComponent("manifest.json"),
                options: Self.protectedWriteOptions
            )
            guard let readmeData = Self.readmeText(options: options).data(using: .utf8) else {
                throw BodyExportError.packageCreationFailed
            }
            try readmeData.write(
                to: contentsURL.appendingPathComponent("README.txt"),
                options: Self.protectedWriteOptions
            )

            let archiveURL = workspaceURL.appendingPathComponent(Self.archiveFileName())
            try BodyStoredZipWriter.createArchive(
                from: contentsURL,
                at: archiveURL
            )
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.complete],
                ofItemAtPath: archiveURL.path
            )
            try Task.checkCancellation()
            try accessGate.ensureActive()

            // The shareable archive is the only temporary copy that needs to
            // survive. If this best-effort removal fails, artifact cleanup still
            // removes the entire protected workspace after sharing.
            try? FileManager.default.removeItem(at: contentsURL)
            return BodyExportArtifact(fileURL: archiveURL, workspaceURL: workspaceURL)
        } catch is CancellationError {
            try? FileManager.default.removeItem(at: workspaceURL)
            throw CancellationError()
        } catch let error as BodyExportError {
            try? FileManager.default.removeItem(at: workspaceURL)
            throw error
        } catch let error as AccountStoreError {
            try? FileManager.default.removeItem(at: workspaceURL)
            throw error
        } catch {
            try? FileManager.default.removeItem(at: workspaceURL)
            // Do not surface sandbox paths or source media names through a raw
            // Cocoa error shown by the UI.
            throw BodyExportError.packageCreationFailed
        }
    }

    /// Removes abandoned artifacts from interrupted or terminated share flows.
    /// Active exports younger than a day are never touched.
    func removeExpiredArtifacts(now: Date = Date()) throws {
        try Self.createProtectedDirectory(temporaryExportsURL)
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .contentModificationDateKey,
            .creationDateKey
        ]
        let children = try FileManager.default.contentsOfDirectory(
            at: temporaryExportsURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )

        for child in children {
            guard child.deletingLastPathComponent().standardizedFileURL
                    == temporaryExportsURL.standardizedFileURL,
                  child.lastPathComponent.hasPrefix(Self.exportDirectoryPrefix),
                  let values = try? child.resourceValues(forKeys: keys),
                  values.isDirectory == true,
                  values.isSymbolicLink != true else { continue }
            let timestamp = values.contentModificationDate ?? values.creationDate ?? now
            if now.timeIntervalSince(timestamp) >= Self.staleExportAge {
                try? FileManager.default.removeItem(at: child)
            }
        }
    }

    /// Account deletion/sign-out integration can call this even when no service
    /// instance is retained. It removes only the hashed account's export root.
    nonisolated static func removeAllArtifacts(accountID: String) {
        removeAllArtifacts(accountKey: AccountStore.accountKey(for: accountID))
    }

    /// Used by the account access gate after it has intentionally discarded
    /// the raw account identifier. The key is still validated before any
    /// filesystem path is constructed.
    nonisolated static func removeAllArtifacts(accountKey: String) {
        guard accountKey.count == 64,
              accountKey.allSatisfy({ $0.isHexDigit && !$0.isUppercase }) else { return }
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("AxisBodyExports", isDirectory: true)
        let accountExports = parent.appendingPathComponent(accountKey, isDirectory: true)
        guard accountExports.deletingLastPathComponent().standardizedFileURL
                == parent.standardizedFileURL else { return }
        try? FileManager.default.removeItem(at: accountExports)
    }

    private func canonicalSessions(for selectedIDs: [UUID]) throws -> [BodyScanSession] {
        try accessGate.ensureActive()
        let decodedIndices = [indexURL, backupIndexURL].compactMap { url -> BodyExportSessionIndex? in
            guard FileManager.default.fileExists(atPath: url.path),
                  let data = try? Data(contentsOf: url),
                  let index = try? Json.decoder.decode(BodyExportSessionIndex.self, from: data)
            else { return nil }
            return index
        }
        try accessGate.ensureActive()
        guard !decodedIndices.isEmpty else {
            throw BodyExportError.historyUnavailable
        }
        let supportedIndices = decodedIndices.filter {
            $0.schemaVersion <= Self.supportedHistorySchemaVersion
        }
        guard let index = supportedIndices.max(by: { $0.updatedAt < $1.updatedAt }) else {
            throw BodyExportError.unsupportedHistoryVersion
        }

        var sessionsByID: [UUID: BodyScanSession] = [:]
        for session in index.sessions {
            guard sessionsByID.updateValue(session, forKey: session.id) == nil else {
                throw BodyExportError.historyUnavailable
            }
        }
        return try selectedIDs.map { id in
            guard let session = sessionsByID[id] else {
                throw BodyExportError.sessionNotFound
            }
            return session
        }
    }

    private func stageExport(
        sessions: [BodyScanSession],
        options: BodyExportOptions,
        contentsURL: URL
    ) throws -> BodyExportManifest {
        var sessionManifests: [BodyExportSessionManifest] = []
        for session in sessions {
            try Task.checkCancellation()
            try accessGate.ensureActive()
            let inventory = try BodySessionMediaInventory(session: session)
            let itemsByFrame = Dictionary(grouping: inventory.items, by: \.frameID)
            let sessionDirectoryName = session.id.uuidString.lowercased()
            let sessionDirectory = contentsURL
                .appendingPathComponent("sessions", isDirectory: true)
                .appendingPathComponent(sessionDirectoryName, isDirectory: true)
            try Self.createProtectedDirectory(sessionDirectory)

            var frameManifests: [BodyExportFrameManifest] = []
            for frame in session.frames {
                try Task.checkCancellation()
                try accessGate.ensureActive()
                guard let mediaItems = itemsByFrame[frame.id],
                      let imageItem = mediaItems.first(where: { $0.role == .image }) else {
                    throw BodyExportError.invalidMediaReference
                }

                let stem = "\(frame.orientation.label)-\(frame.id.uuidString.lowercased())"
                let imageRelativePath = "sessions/\(sessionDirectoryName)/\(stem).jpg"
                let imageDestination = contentsURL.appendingPathComponent(imageRelativePath)
                let imageSource = try sourceURL(for: imageItem.fileName)
                let imageData = try Self.privacyStrippedJPEG(from: imageSource)
                try imageData.write(to: imageDestination, options: Self.protectedWriteOptions)
                let imageDescriptor = Self.descriptor(
                    relativePath: imageRelativePath,
                    data: imageData,
                    mediaType: "image/jpeg",
                    encoding: "JPEG re-encoded with source metadata removed"
                )

                var depthDescriptor: BodyExportFileManifest?
                var confidenceDescriptor: BodyExportFileManifest?
                if options.includeDepthData {
                    if let item = mediaItems.first(where: { $0.role == .depth }) {
                        let relativePath = "sessions/\(sessionDirectoryName)/\(stem).depth-f32"
                        depthDescriptor = try stageBinaryMedia(
                            item: item,
                            relativePath: relativePath,
                            mediaType: "application/vnd.axis.depth-f32",
                            encoding: "little-endian Float32 metres, tightly packed row-major",
                            contentsURL: contentsURL
                        )
                    }
                    if let item = mediaItems.first(where: { $0.role == .depthConfidence }) {
                        let relativePath = "sessions/\(sessionDirectoryName)/\(stem).confidence-u8"
                        confidenceDescriptor = try stageBinaryMedia(
                            item: item,
                            relativePath: relativePath,
                            mediaType: "application/vnd.axis.depth-confidence-u8",
                            encoding: "ARKit UInt8 confidence levels, tightly packed row-major",
                            contentsURL: contentsURL
                        )
                    }
                }

                frameManifests.append(BodyExportFrameManifest(
                    id: frame.id,
                    orientation: frame.orientation.label,
                    capturedAt: frame.capturedAt,
                    displayedPixelWidth: frame.pixelWidth,
                    displayedPixelHeight: frame.pixelHeight,
                    nativePixelWidth: frame.nativePixelWidth,
                    nativePixelHeight: frame.nativePixelHeight,
                    displayRotationDegreesClockwise: frame.displayRotationDegreesClockwise,
                    arTimestamp: frame.arTimestamp,
                    trackingState: frame.trackingState,
                    captureQuality: frame.quality,
                    cameraIntrinsicsColumnMajor: frame.cameraIntrinsics,
                    cameraTransformColumnMajor: frame.cameraTransform,
                    depthWidth: frame.depthWidth,
                    depthHeight: frame.depthHeight,
                    image: imageDescriptor,
                    depth: depthDescriptor,
                    depthConfidence: confidenceDescriptor
                ))
            }

            sessionManifests.append(BodyExportSessionManifest(
                id: session.id,
                createdAt: session.createdAt,
                captureKind: session.kind.rawValue,
                acquisitionRoute: session.route.rawValue,
                heightCentimeters: session.heightCentimeters,
                captureDeviceIdentifier: session.captureDeviceIdentifier,
                analysis: session.analysis,
                frames: frameManifests
            ))
        }

        return BodyExportManifest(
            generatedAt: Date(),
            depthWasRequested: options.includeDepthData,
            imagesWereMetadataStripped: true,
            sessions: sessionManifests
        )
    }

    private func stageBinaryMedia(
        item: BodySessionMediaInventory.Item,
        relativePath: String,
        mediaType: String,
        encoding: String,
        contentsURL: URL
    ) throws -> BodyExportFileManifest {
        let source = try sourceURL(for: item.fileName)
        let data = try Data(contentsOf: source, options: .mappedIfSafe)
        let destination = contentsURL.appendingPathComponent(relativePath)
        try data.write(to: destination, options: Self.protectedWriteOptions)
        return Self.descriptor(
            relativePath: relativePath,
            data: data,
            mediaType: mediaType,
            encoding: encoding
        )
    }

    private func sourceURL(for fileName: String) throws -> URL {
        try accessGate.ensureActive()
        guard BodySessionMediaInventory.isSafeFileName(fileName) else {
            throw BodyExportError.invalidMediaReference
        }
        let url = capturesDirectoryURL.appendingPathComponent(fileName)
        guard url.deletingLastPathComponent().standardizedFileURL
                == capturesDirectoryURL.standardizedFileURL else {
            throw BodyExportError.invalidMediaReference
        }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        guard let values = try? url.resourceValues(forKeys: keys),
              values.isRegularFile == true,
              values.isSymbolicLink != true else {
            throw BodyExportError.mediaMissing
        }
        return url
    }

    private static func privacyStrippedJPEG(from url: URL) throws -> Data {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any] else {
            throw BodyExportError.invalidImage
        }
        let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        let maximumDimension = max(width, height)
        guard maximumDimension > 0 else { throw BodyExportError.invalidImage }

        // Thumbnail creation with transform physically applies EXIF orientation.
        // Using the source's full maximum dimension avoids intentional resizing.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumDimension,
            kCGImageSourceShouldCacheImmediately: false
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            options as CFDictionary
        ) else {
            throw BodyExportError.invalidImage
        }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw BodyExportError.invalidImage
        }
        let outputProperties: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.96
        ]
        CGImageDestinationAddImage(destination, image, outputProperties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw BodyExportError.invalidImage
        }
        return output as Data
    }

    private static func descriptor(
        relativePath: String,
        data: Data,
        mediaType: String,
        encoding: String
    ) -> BodyExportFileManifest {
        let digest = SHA256.hash(data: data)
            .map { String(format: "%02x", $0) }
            .joined()
        return BodyExportFileManifest(
            relativePath: relativePath,
            mediaType: mediaType,
            byteCount: Int64(data.count),
            sha256: digest,
            encoding: encoding
        )
    }

    private static var manifestEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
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
        var mutableURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try mutableURL.setResourceValues(values)
    }

    private static func archiveFileName(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "Axis-Body-Export-\(formatter.string(from: now)).zip"
    }

    private static func uniqued(_ ids: [UUID]) -> [UUID] {
        var seen: Set<UUID> = []
        return ids.filter { seen.insert($0).inserted }
    }

    private static func readmeText(options: BodyExportOptions) -> String {
        """
        Axis Body export

        This archive was created only after a user-requested export. It contains
        sensitive body photos and capture metadata. Store and share it carefully.

        manifest.json documents every included session and file. SHA-256 hashes
        can be used to verify media integrity. Exported JPEGs are physically
        oriented and re-encoded without source EXIF or location metadata.

        Raw LiDAR depth and confidence included: \(options.includeDepthData ? "yes" : "no")
        Depth is never included unless explicitly requested.
        """
    }
}

private struct BodyExportLossySession: Decodable {
    let value: BodyScanSession?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(BodyScanSession.self)
    }
}

private struct BodyExportSessionIndex: Decodable {
    let schemaVersion: Int
    let sessions: [BodyScanSession]
    let updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, sessions, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
        sessions = try container
            .decodeIfPresent([BodyExportLossySession].self, forKey: .sessions)?
            .compactMap(\.value) ?? []
    }
}

private struct BodyExportManifest: Encodable {
    let format = "com.axisfitness.body.export"
    let schemaVersion = 1
    let generatedAt: Date
    let depthWasRequested: Bool
    let imagesWereMetadataStripped: Bool
    let sessions: [BodyExportSessionManifest]
}

private struct BodyExportSessionManifest: Encodable {
    let id: UUID
    let createdAt: Date
    let captureKind: String
    let acquisitionRoute: String
    let heightCentimeters: Double?
    let captureDeviceIdentifier: String?
    let analysis: BodySessionAnalysisResult?
    let frames: [BodyExportFrameManifest]
}

private struct BodyExportFrameManifest: Encodable {
    let id: UUID
    let orientation: String
    let capturedAt: Date?
    let displayedPixelWidth: Int
    let displayedPixelHeight: Int
    let nativePixelWidth: Int?
    let nativePixelHeight: Int?
    let displayRotationDegreesClockwise: Int?
    let arTimestamp: TimeInterval?
    let trackingState: String?
    let captureQuality: BodyCaptureQualityResult?
    let cameraIntrinsicsColumnMajor: [Float]?
    let cameraTransformColumnMajor: [Float]?
    let depthWidth: Int?
    let depthHeight: Int?
    let image: BodyExportFileManifest
    let depth: BodyExportFileManifest?
    let depthConfidence: BodyExportFileManifest?
}

private struct BodyExportFileManifest: Encodable {
    let relativePath: String
    let mediaType: String
    let byteCount: Int64
    let sha256: String
    let encoding: String
}

/// A small ZIP32 writer using the "stored" method. Avoiding an archive
/// dependency keeps the package format portable and prevents temporary media
/// from being handed to a shell process or another framework.
private enum BodyStoredZipWriter {
    private struct CentralEntry {
        let nameData: Data
        let crc32: UInt32
        let byteCount: UInt32
        let localHeaderOffset: UInt32
        let modificationTime: UInt16
        let modificationDate: UInt16
    }

    static func createArchive(from directoryURL: URL, at archiveURL: URL) throws {
        let files = try regularFiles(in: directoryURL)
        guard files.count <= Int(UInt16.max) else {
            throw BodyExportError.packageTooLarge
        }

        guard FileManager.default.createFile(
            atPath: archiveURL.path,
            contents: nil,
            attributes: [.protectionKey: FileProtectionType.complete]
        ) else {
            throw BodyExportError.packageCreationFailed
        }

        let handle: FileHandle
        do {
            handle = try FileHandle(forWritingTo: archiveURL)
        } catch {
            throw BodyExportError.packageCreationFailed
        }
        defer { try? handle.close() }

        var offset: UInt64 = 0
        var centralEntries: [CentralEntry] = []
        let timestamp = dosTimestamp(for: Date())

        for file in files {
            try Task.checkCancellation()
            let relativePath = relativePath(of: file, under: directoryURL)
            guard let nameData = relativePath.data(using: .utf8),
                  nameData.count <= Int(UInt16.max) else {
                throw BodyExportError.packageTooLarge
            }
            let data = try Data(contentsOf: file, options: .mappedIfSafe)
            guard data.count <= Int(UInt32.max),
                  offset <= UInt64(UInt32.max) else {
                throw BodyExportError.packageTooLarge
            }
            let byteCount = UInt32(data.count)
            let crc = crc32(data)

            var localHeader = Data()
            localHeader.appendBodyLittleEndian(UInt32(0x04034b50))
            localHeader.appendBodyLittleEndian(UInt16(20))
            localHeader.appendBodyLittleEndian(UInt16(0x0800))
            localHeader.appendBodyLittleEndian(UInt16(0))
            localHeader.appendBodyLittleEndian(timestamp.time)
            localHeader.appendBodyLittleEndian(timestamp.date)
            localHeader.appendBodyLittleEndian(crc)
            localHeader.appendBodyLittleEndian(byteCount)
            localHeader.appendBodyLittleEndian(byteCount)
            localHeader.appendBodyLittleEndian(UInt16(nameData.count))
            localHeader.appendBodyLittleEndian(UInt16(0))
            localHeader.append(nameData)

            try handle.write(contentsOf: localHeader)
            try handle.write(contentsOf: data)
            centralEntries.append(CentralEntry(
                nameData: nameData,
                crc32: crc,
                byteCount: byteCount,
                localHeaderOffset: UInt32(offset),
                modificationTime: timestamp.time,
                modificationDate: timestamp.date
            ))
            offset += UInt64(localHeader.count + data.count)
        }

        let centralDirectoryOffset = offset
        for entry in centralEntries {
            var centralHeader = Data()
            centralHeader.appendBodyLittleEndian(UInt32(0x02014b50))
            centralHeader.appendBodyLittleEndian(UInt16(20))
            centralHeader.appendBodyLittleEndian(UInt16(20))
            centralHeader.appendBodyLittleEndian(UInt16(0x0800))
            centralHeader.appendBodyLittleEndian(UInt16(0))
            centralHeader.appendBodyLittleEndian(entry.modificationTime)
            centralHeader.appendBodyLittleEndian(entry.modificationDate)
            centralHeader.appendBodyLittleEndian(entry.crc32)
            centralHeader.appendBodyLittleEndian(entry.byteCount)
            centralHeader.appendBodyLittleEndian(entry.byteCount)
            centralHeader.appendBodyLittleEndian(UInt16(entry.nameData.count))
            centralHeader.appendBodyLittleEndian(UInt16(0))
            centralHeader.appendBodyLittleEndian(UInt16(0))
            centralHeader.appendBodyLittleEndian(UInt16(0))
            centralHeader.appendBodyLittleEndian(UInt16(0))
            centralHeader.appendBodyLittleEndian(UInt32(0))
            centralHeader.appendBodyLittleEndian(entry.localHeaderOffset)
            centralHeader.append(entry.nameData)
            try handle.write(contentsOf: centralHeader)
            offset += UInt64(centralHeader.count)
        }

        let centralDirectorySize = offset - centralDirectoryOffset
        guard centralDirectoryOffset <= UInt64(UInt32.max),
              centralDirectorySize <= UInt64(UInt32.max) else {
            throw BodyExportError.packageTooLarge
        }

        var end = Data()
        end.appendBodyLittleEndian(UInt32(0x06054b50))
        end.appendBodyLittleEndian(UInt16(0))
        end.appendBodyLittleEndian(UInt16(0))
        end.appendBodyLittleEndian(UInt16(centralEntries.count))
        end.appendBodyLittleEndian(UInt16(centralEntries.count))
        end.appendBodyLittleEndian(UInt32(centralDirectorySize))
        end.appendBodyLittleEndian(UInt32(centralDirectoryOffset))
        end.appendBodyLittleEndian(UInt16(0))
        try handle.write(contentsOf: end)
        try handle.synchronize()
    }

    private static func regularFiles(in directoryURL: URL) throws -> [URL] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        guard let enumerator = FileManager.default.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else {
            throw BodyExportError.packageCreationFailed
        }

        var result: [URL] = []
        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isSymbolicLink != true else { continue }
            if values.isRegularFile == true {
                result.append(url)
            }
        }
        return result.sorted {
            relativePath(of: $0, under: directoryURL)
                < relativePath(of: $1, under: directoryURL)
        }
    }

    private static func relativePath(of url: URL, under root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(rootPath + "/") else { return url.lastPathComponent }
        return String(path.dropFirst(rootPath.count + 1))
    }

    private static func dosTimestamp(for date: Date) -> (time: UInt16, date: UInt16) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = min(max(parts.year ?? 1980, 1980), 2107)
        let month = min(max(parts.month ?? 1, 1), 12)
        let day = min(max(parts.day ?? 1, 1), 31)
        let hour = min(max(parts.hour ?? 0, 0), 23)
        let minute = min(max(parts.minute ?? 0, 0), 59)
        let second = min(max(parts.second ?? 0, 0), 59)
        let dosTime = UInt16((hour << 11) | (minute << 5) | (second / 2))
        let dosDate = UInt16(((year - 1980) << 9) | (month << 5) | day)
        return (dosTime, dosDate)
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc = UInt32.max
        for byte in data {
            let index = Int((crc ^ UInt32(byte)) & 0xff)
            crc = (crc >> 8) ^ crcTable[index]
        }
        return crc ^ UInt32.max
    }

    private static let crcTable: [UInt32] = (0..<256).map { value in
        var entry = UInt32(value)
        for _ in 0..<8 {
            entry = (entry & 1) == 1
                ? (entry >> 1) ^ 0xedb88320
                : entry >> 1
        }
        return entry
    }
}

private extension Data {
    mutating func appendBodyLittleEndian<Integer: FixedWidthInteger>(_ value: Integer) {
        var littleEndian = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndian) { bytes in
            append(contentsOf: bytes)
        }
    }
}
