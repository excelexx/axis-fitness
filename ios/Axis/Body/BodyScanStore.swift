import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

enum BodyScanStoreError: Error, LocalizedError {
    case unavailable
    case noFrames
    case corruptIndex
    case invalidImage

    var errorDescription: String? {
        switch self {
        case .unavailable: "Body storage is unavailable on this device."
        case .noFrames: "Capture at least one view before saving."
        case .corruptIndex: "Your Body history could not be read."
        case .invalidImage: "One of the captured photos could not be saved."
        }
    }
}

private struct BodySessionIndex: Codable {
    static let currentSchemaVersion = 3

    var schemaVersion = currentSchemaVersion
    var sessions: [BodyScanSession] = []
}

/// Body has its own account-scoped index so its write cadence cannot overwrite
/// Face or You data. Every directory and file is protected while the phone is
/// locked, matching the rest of the signed-in account store.
actor BodyScanStore {
    private static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtection]

    private let bodyDirectoryURL: URL
    private let capturesDirectoryURL: URL
    private let indexURL: URL

    init(accountID: String) throws {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let accountDirectory = support
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: accountID), isDirectory: true)
        let bodyDirectory = accountDirectory.appendingPathComponent("Body", isDirectory: true)
        let capturesDirectory = bodyDirectory.appendingPathComponent("Captures", isDirectory: true)

        try Self.createProtectedDirectory(accountDirectory)
        try Self.createProtectedDirectory(bodyDirectory)
        try Self.createProtectedDirectory(capturesDirectory)
        try Self.excludeFromBackup(bodyDirectory)

        bodyDirectoryURL = bodyDirectory
        capturesDirectoryURL = capturesDirectory
        indexURL = bodyDirectory.appendingPathComponent("body-sessions.json")
    }

    func loadSessions() throws -> [BodyScanSession] {
        try loadIndex().sessions.sorted { $0.createdAt > $1.createdAt }
    }

    func saveCapture(_ draft: BodyCaptureDraft) throws -> BodyScanSession {
        guard !draft.frames.isEmpty else { throw BodyScanStoreError.noFrames }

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

                guard let thumbnailData = Self.thumbnailData(from: captured.jpegData) else {
                    throw BodyScanStoreError.invalidImage
                }

                try captured.jpegData.write(to: imageURL, options: Self.writeOptions)
                writtenURLs.append(imageURL)
                try thumbnailData.write(to: thumbnailURL, options: Self.writeOptions)
                writtenURLs.append(thumbnailURL)

                var depthName: String?
                if let depthData = captured.depthData {
                    let name = stem + ".depth-f32"
                    let url = capturesDirectoryURL.appendingPathComponent(name)
                    try depthData.write(to: url, options: Self.writeOptions)
                    writtenURLs.append(url)
                    depthName = name
                }

                var confidenceName: String?
                if let confidenceData = captured.depthConfidenceData {
                    let name = stem + ".confidence-u8"
                    let url = capturesDirectoryURL.appendingPathComponent(name)
                    try confidenceData.write(to: url, options: Self.writeOptions)
                    writtenURLs.append(url)
                    confidenceName = name
                }

                return BodyStoredFrame(
                    id: frameID,
                    orientation: captured.orientation,
                    imageFileName: imageName,
                    thumbnailFileName: thumbnailName,
                    pixelWidth: captured.pixelWidth,
                    pixelHeight: captured.pixelHeight,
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
                frames: storedFrames
            )

            var index = try loadIndex()
            index.schemaVersion = BodySessionIndex.currentSchemaVersion
            index.sessions.insert(session, at: 0)
            try Json.encoder.encode(index).write(to: indexURL, options: Self.writeOptions)
            return session
        } catch {
            for url in writtenURLs {
                try? FileManager.default.removeItem(at: url)
            }
            throw error
        }
    }

    func thumbnailData(for frame: BodyStoredFrame) throws -> Data? {
        try data(named: frame.thumbnailFileName)
    }

    func imageData(for frame: BodyStoredFrame) throws -> Data? {
        try data(named: frame.imageFileName)
    }

    private func loadIndex() throws -> BodySessionIndex {
        guard FileManager.default.fileExists(atPath: indexURL.path) else {
            return BodySessionIndex()
        }
        do {
            let index = try Json.decoder.decode(
                BodySessionIndex.self,
                from: Data(contentsOf: indexURL)
            )
            guard index.schemaVersion <= BodySessionIndex.currentSchemaVersion else {
                throw BodyScanStoreError.corruptIndex
            }
            return index
        } catch {
            throw BodyScanStoreError.corruptIndex
        }
    }

    private func data(named fileName: String) throws -> Data? {
        guard fileName == URL(fileURLWithPath: fileName).lastPathComponent else { return nil }
        let url = capturesDirectoryURL.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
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
    @Published private(set) var isLoaded = false
    @Published private(set) var isSaving = false
    @Published var errorMessage: String?

    private let store: BodyScanStore?
    private let initializationError: Error?
    private var loadingThumbnailIDs: Set<UUID> = []
    private var thumbnailOrder: [UUID] = []
    private let thumbnailCacheLimit = 90

    init(accountID: String) {
        do {
            store = try BodyScanStore(accountID: accountID)
            initializationError = nil
        } catch {
            store = nil
            initializationError = error
        }
    }

    func load() async {
        guard !isLoaded else { return }
        guard let store else {
            errorMessage = initializationError?.localizedDescription ?? BodyScanStoreError.unavailable.localizedDescription
            isLoaded = true
            return
        }

        do {
            let loadedSessions = try await store.loadSessions()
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
            thumbnailOrder = Array(loadedThumbnails.keys)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoaded = true
    }

    @discardableResult
    func save(_ draft: BodyCaptureDraft) async throws -> BodyScanSession {
        guard let store else {
            throw initializationError ?? BodyScanStoreError.unavailable
        }
        isSaving = true
        defer { isSaving = false }

        let session = try await store.saveCapture(draft)
        sessions.removeAll { $0.id == session.id }
        sessions.insert(session, at: 0)

        for frame in session.frames {
            if let data = try? await store.thumbnailData(for: frame),
               let image = UIImage(data: data) {
                cacheThumbnail(image, id: frame.id)
            }
        }
        isLoaded = true
        return session
    }

    func image(for frame: BodyStoredFrame?) -> UIImage? {
        guard let frame else { return nil }
        return thumbnails[frame.id]
    }

    func loadThumbnail(for frame: BodyStoredFrame) async {
        guard thumbnails[frame.id] == nil,
              !loadingThumbnailIDs.contains(frame.id),
              let store else { return }

        loadingThumbnailIDs.insert(frame.id)
        defer { loadingThumbnailIDs.remove(frame.id) }

        guard let data = try? await store.thumbnailData(for: frame),
              let image = UIImage(data: data) else { return }
        cacheThumbnail(image, id: frame.id)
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
