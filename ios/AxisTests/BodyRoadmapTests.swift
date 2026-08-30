import ImageIO
import UIKit
import XCTest
@testable import Axis

final class BodyRoadmapTests: XCTestCase {
    func testLegacyAccountWithoutBodyGoalsDecodesWithEmptyDefault() throws {
        let legacy = Data(#"""
        {
            "targets": [],
            "checkIns": [],
            "apiKey": ""
        }
        """#.utf8)

        let decoded = try Json.decoder.decode(AccountStoreData.self, from: legacy)

        XCTAssertTrue(decoded.bodyGoals.isEmpty)
    }

    func testBodyGoalCategoryAndCadenceRoundTripThroughAccountStore() async throws {
        let store = try AccountStore(accountID: "body-goal-test-\(UUID().uuidString)")
        addTeardownBlock {
            try await store.deleteAllData()
        }
        let goal = BodyGoalStore.create(
            label: "  Improve my standing posture  \n",
            category: .posture,
            cadence: .everyTwoWeeks
        )

        try await BodyGoalStore.save(goal, in: store)
        let loaded = try await BodyGoalStore.list(in: store)

        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.id, goal.id)
        XCTAssertEqual(loaded.first?.label, "Improve my standing posture")
        XCTAssertEqual(loaded.first?.category, .posture)
        XCTAssertEqual(loaded.first?.cadence, .everyTwoWeeks)
        XCTAssertEqual(loaded.first?.cadence.days, 14)
    }

    func testValidationGateRequiresEvidenceEvenWhenReleaseFlagIsForged() {
        let candidate = BodyMetricCandidateEstimate(
            value: 1.2,
            unit: .ratio,
            estimateKind: .observed2DGeometry,
            methodIdentifier: "fixture",
            sourceFrameIDs: [UUID()],
            inputConfidence: BodyAnalysisConfidence(
                value: 0.9,
                basis: .minimumVisionLandmarkConfidence
            ),
            uncertaintyLowerBound: nil,
            uncertaintyUpperBound: nil
        )
        let forged = BodyAnalyzedMetric(
            metricID: .observedShoulderToHipWidthRatio2D,
            metricDefinitionVersion: 1,
            candidate: candidate,
            releaseState: .eligibleEstimate,
            validationGate: BodyMetricValidationGate(
                status: .notValidated,
                evidenceReference: nil,
                minimumInputConfidence: nil
            ),
            withheldReasons: []
        )
        XCTAssertFalse(forged.isEligibleForPresentation)

        let evidenced = BodyAnalyzedMetric(
            metricID: .observedShoulderToHipWidthRatio2D,
            metricDefinitionVersion: 1,
            candidate: candidate,
            releaseState: .eligibleEstimate,
            validationGate: BodyMetricValidationGate(
                status: .passedForSourceRoute,
                evidenceReference: "axis-validation-report-v1",
                minimumInputConfidence: 0.8
            ),
            withheldReasons: []
        )
        XCTAssertTrue(evidenced.isEligibleForPresentation)
    }

    func testComparisonNeverPromotesDifferentRoutesToNumericChange() {
        let baseline = fixtureSession(route: .progressPhotos, createdAt: Date(timeIntervalSince1970: 1))
        let latest = fixtureSession(route: .cameraGuided, createdAt: Date(timeIntervalSince1970: 2))
        let result = BodyComparisonEngine.summary(
            sessions: [latest, baseline],
            orientation: .front
        )

        XCTAssertEqual(result.releaseState, .visualOnly)
        XCTAssertTrue(result.reasons.contains(.differentAcquisitionRoute))
        XCTAssertTrue(result.reasons.contains(.noValidatedMetrics))
    }

    func testValidationSyntheticAgreementFixtures() throws {
        let exact = BodyValidationStatisticsCalculator.calculate(pairs: [
            .init(estimate: 10, reference: 10),
            .init(estimate: 20, reference: 20)
        ])
        let exactMAE = try XCTUnwrap(exact.meanAbsoluteError.value)
        let exactRMSE = try XCTUnwrap(exact.rootMeanSquareError.value)
        let exactLowerLimit = try XCTUnwrap(exact.blandAltman95.lowerLimit)
        XCTAssertEqual(exactMAE, 0, accuracy: 1e-12)
        XCTAssertEqual(exactRMSE, 0, accuracy: 1e-12)
        XCTAssertEqual(exactLowerLimit, 0, accuracy: 1e-12)

        let symmetric = BodyValidationStatisticsCalculator.calculate(pairs: [
            .init(estimate: 9, reference: 10),
            .init(estimate: 11, reference: 10)
        ])
        let symmetricMAE = try XCTUnwrap(symmetric.meanAbsoluteError.value)
        let symmetricBias = try XCTUnwrap(symmetric.bias.value)
        let symmetricSD = try XCTUnwrap(
            symmetric.differenceSampleStandardDeviation.value
        )
        XCTAssertEqual(symmetricMAE, 1, accuracy: 1e-12)
        XCTAssertEqual(symmetricBias, 0, accuracy: 1e-12)
        XCTAssertEqual(
            symmetricSD,
            Double(2).squareRoot(),
            accuracy: 1e-12
        )
    }

    func testValidationRejectsNonFiniteInput() {
        let result = BodyValidationStatisticsCalculator.calculate(pairs: [
            .init(estimate: .nan, reference: 1)
        ])
        XCTAssertEqual(result.meanAbsoluteError.state, .invalidInput)
        XCTAssertNil(result.meanAbsoluteError.value)
    }

    func testMediaInventoryRejectsPathTraversal() {
        XCTAssertFalse(BodySessionMediaInventory.isSafeFileName("../capture.jpg"))
        XCTAssertFalse(BodySessionMediaInventory.isSafeFileName("folder/capture.jpg"))
        XCTAssertTrue(BodySessionMediaInventory.isSafeFileName("capture.jpg"))
    }

    func testStoreSavesCompleteCaptureAndStripsMetadata() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        let session = try await store.saveCapture(fixtureDraft())
        let loadedSessionIDs = try await store.loadSessions().map(\.id)
        XCTAssertEqual(loadedSessionIDs, [session.id])

        let frame = try XCTUnwrap(session.frame(for: .front))
        let storedImageData = try await store.imageData(for: frame)
        let imageData = try XCTUnwrap(storedImageData)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(imageData as CFData, nil))
        let properties = try XCTUnwrap(
            CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        )
        XCTAssertNil(properties[kCGImagePropertyGPSDictionary])
        XCTAssertNil(properties[kCGImagePropertyTIFFDictionary])
        XCTAssertNil(properties[kCGImagePropertyIPTCDictionary])
        XCTAssertNil(properties[kCGImagePropertyExifAuxDictionary])

        // ImageIO adds encoded pixel dimensions when it creates a JPEG. Those
        // structural fields are not source EXIF metadata; everything else from
        // the source capture must remain absent.
        let exif = properties[kCGImagePropertyExifDictionary]
            as? [CFString: Any] ?? [:]
        let permittedStructuralKeys = Set([
            kCGImagePropertyExifPixelXDimension as String,
            kCGImagePropertyExifPixelYDimension as String
        ])
        let unexpectedExifKeys = exif.keys
            .map { $0 as String }
            .filter { !permittedStructuralKeys.contains($0) }
        XCTAssertTrue(
            unexpectedExifKeys.isEmpty,
            "Unexpected persisted EXIF keys: \(unexpectedExifKeys)"
        )
    }

    func testPerSessionDeletionRemovesOwnedFilesAndJournal() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        let session = try await store.saveCapture(fixtureDraft())
        let captures = context.bodyURL.appendingPathComponent("Captures", isDirectory: true)
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: captures.path).isEmpty)

        let outcome = try await store.deleteSession(id: session.id)
        XCTAssertEqual(outcome, .completed)
        let remainingSessions = try await store.loadSessions()
        XCTAssertTrue(remainingSessions.isEmpty)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: captures.path).isEmpty)
        let journals = context.bodyURL.appendingPathComponent(
            "DeletionTransactions",
            isDirectory: true
        )
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: journals.path).isEmpty)
    }

    func testDeleteAllRemovesEveryOwnedFileAndRecreatesCaptureDirectory() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        _ = try await store.saveCapture(fixtureDraft())
        _ = try await store.saveCapture(fixtureDraft())

        try await store.deleteAllSessions()

        let remainingSessions = try await store.loadSessions()
        XCTAssertTrue(remainingSessions.isEmpty)
        let captures = context.bodyURL.appendingPathComponent("Captures", isDirectory: true)
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: captures.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: captures.path).isEmpty)
    }

    func testInterruptedDeletionJournalFinishesCleanupOnNextLoad() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        let session = try await store.saveCapture(fixtureDraft())
        let journal = try BodySessionDeletionJournal(session: session)
        let journals = context.bodyURL.appendingPathComponent(
            "DeletionTransactions",
            isDirectory: true
        )
        try Json.encoder.encode(journal).write(
            to: journals.appendingPathComponent(journal.fileName),
            options: .atomic
        )

        for name in ["body-sessions.json", "body-sessions.backup.json"] {
            let indexURL = context.bodyURL.appendingPathComponent(name)
            var object = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: indexURL))
                    as? [String: Any]
            )
            object["sessions"] = []
            object["updatedAt"] = Date().addingTimeInterval(60).timeIntervalSince1970 * 1_000
            try JSONSerialization.data(withJSONObject: object).write(to: indexURL, options: .atomic)
        }

        let remainingSessions = try await store.loadSessions()
        XCTAssertTrue(remainingSessions.isEmpty)
        let captures = context.bodyURL.appendingPathComponent("Captures", isDirectory: true)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: captures.path).isEmpty)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: journals.path).isEmpty)
    }

    func testExportCreatesPackageAndExplicitCleanupRemovesWorkspace() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        let session = try await store.saveCapture(fixtureDraft())
        let exportRoot = context.supportURL.appendingPathComponent("ExportTemp", isDirectory: true)
        let service = try BodyExportPackageService(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL,
            temporaryDirectoryURL: exportRoot
        )

        let artifact = try await service.makePackage(
            sessionIDs: [session.id],
            options: BodyExportOptions(includeDepthData: false)
        )
        let packageURL = artifact.fileURL
        XCTAssertEqual(packageURL.pathExtension, "zip")
        XCTAssertTrue(FileManager.default.fileExists(atPath: packageURL.path))

        artifact.cleanup()
        XCTAssertFalse(FileManager.default.fileExists(atPath: packageURL.path))
    }

    func testRawDepthIsExcludedFromDefaultExportInventory() throws {
        let now = Date()
        let frame = BodyStoredFrame(
            id: UUID(),
            orientation: .front,
            imageFileName: "front.jpg",
            thumbnailFileName: "front-thumb.jpg",
            pixelWidth: 100,
            pixelHeight: 200,
            nativePixelWidth: nil,
            nativePixelHeight: nil,
            displayRotationDegreesClockwise: nil,
            capturedAt: now,
            arTimestamp: nil,
            trackingState: nil,
            quality: acceptedQuality(),
            cameraIntrinsics: nil,
            cameraTransform: nil,
            depthFileName: "front.depth-f32",
            depthConfidenceFileName: "front.confidence-u8",
            depthWidth: 10,
            depthHeight: 20
        )
        let session = BodyScanSession(
            id: UUID(),
            createdAt: now,
            kind: .fullScan,
            route: .lidarDepth,
            heightCentimeters: 175,
            frames: [frame],
            captureDeviceIdentifier: "iPhone17,1",
            analysis: nil
        )
        let inventory = try BodySessionMediaInventory(session: session)

        XCTAssertEqual(inventory.exportItems(includeDepthData: false).map(\.role), [.image])
        XCTAssertEqual(
            Set(inventory.exportItems(includeDepthData: true).map(\.role)),
            Set([.image, .depth, .depthConfidence])
        )
    }

    func testCorruptPrimaryIndexRecoversFromProtectedBackup() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        let session = try await store.saveCapture(fixtureDraft())
        let primary = context.bodyURL.appendingPathComponent("body-sessions.json")
        try Data("{not-json".utf8).write(to: primary, options: .atomic)

        let report = try await store.loadSessionsWithRecoveryReport()
        XCTAssertEqual(report.sessions.map(\.id), [session.id])
        XCTAssertEqual(report.recoveredSessionLossCount, 0)
    }

    func testLossyIndexSkipsOneDamagedSession() async throws {
        let context = try makeStoreContext()
        let store = try BodyScanStore(
            accountID: context.accountID,
            applicationSupportURL: context.supportURL
        )
        let session = try await store.saveCapture(fixtureDraft())
        let primary = context.bodyURL.appendingPathComponent("body-sessions.json")
        let data = try Data(contentsOf: primary)
        var object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        var sessions = try XCTUnwrap(object["sessions"] as? [[String: Any]])
        sessions.append(["id": "broken-session"])
        object["sessions"] = sessions
        object["updatedAt"] = Date().addingTimeInterval(60).timeIntervalSince1970 * 1_000
        try JSONSerialization.data(withJSONObject: object).write(to: primary, options: .atomic)

        let report = try await store.loadSessionsWithRecoveryReport()
        XCTAssertEqual(report.sessions.map(\.id), [session.id])
        XCTAssertEqual(report.recoveredSessionLossCount, 1)
    }

    private func fixtureDraft() -> BodyCaptureDraft {
        let image = fixtureJPEG()
        return BodyCaptureDraft(
            kind: .photos,
            route: .progressPhotos,
            heightCentimeters: 175,
            frames: [BodyOrientation.front, .back].map { orientation in
                var frame = BodyCapturedFrame(
                    orientation: orientation,
                    jpegData: image,
                    pixelWidth: 48,
                    pixelHeight: 64
                )
                frame.quality = acceptedQuality()
                return frame
            }
        )
    }

    private func fixtureJPEG() -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 48, height: 64))
        return renderer.jpegData(withCompressionQuality: 0.9) { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 48, height: 64))
            UIColor.black.setFill()
            context.fill(CGRect(x: 17, y: 8, width: 14, height: 48))
        }
    }

    private func acceptedQuality() -> BodyCaptureQualityResult {
        BodyCaptureQualityResult(
            version: BodyCaptureQualityResult.analyzerVersion,
            checkedAt: Date(),
            analysisSucceeded: true,
            detectedPersonCount: 1,
            detectedJointCount: 12,
            meanLuminance: 0.5,
            issues: [],
            sharpnessScore: 0.1,
            shadowClippingFraction: 0,
            highlightClippingFraction: 0,
            personMaskCoverage: 0.3,
            requestedOrientationMatched: true,
            qualityScore: 1,
            sensorEvidence: .unavailable
        )
    }

    private func fixtureSession(
        route: BodyCaptureRoute,
        createdAt: Date
    ) -> BodyScanSession {
        let frame = BodyStoredFrame(
            id: UUID(),
            orientation: .front,
            imageFileName: UUID().uuidString + ".jpg",
            thumbnailFileName: UUID().uuidString + "-thumb.jpg",
            pixelWidth: 100,
            pixelHeight: 200,
            nativePixelWidth: nil,
            nativePixelHeight: nil,
            displayRotationDegreesClockwise: nil,
            capturedAt: createdAt,
            arTimestamp: nil,
            trackingState: nil,
            quality: acceptedQuality(),
            cameraIntrinsics: nil,
            cameraTransform: nil,
            depthFileName: nil,
            depthConfidenceFileName: nil,
            depthWidth: nil,
            depthHeight: nil
        )
        return BodyScanSession(
            id: UUID(),
            createdAt: createdAt,
            kind: route == .progressPhotos ? .photos : .fullScan,
            route: route,
            heightCentimeters: nil,
            frames: [frame],
            captureDeviceIdentifier: "iPhone14,7",
            analysis: nil
        )
    }

    private func makeStoreContext() throws -> StoreContext {
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent("AxisBodyTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: support,
            withIntermediateDirectories: true
        )
        addTeardownBlock {
            if FileManager.default.fileExists(atPath: support.path) {
                try FileManager.default.removeItem(at: support)
            }
        }
        let accountID = UUID().uuidString
        let body = support
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: accountID), isDirectory: true)
            .appendingPathComponent("Body", isDirectory: true)
        return StoreContext(accountID: accountID, supportURL: support, bodyURL: body)
    }

    private struct StoreContext {
        let accountID: String
        let supportURL: URL
        let bodyURL: URL
    }
}

final class AxisProfileHeightTests: XCTestCase {
    func testLegacyProfileWithoutHeightDecodesSafely() throws {
        let legacy = Data(#"""
        {
            "version": 1,
            "displayName": "Alex",
            "secondaryFocuses": [],
            "unitSystem": "metric",
            "routine": {"bodyCadenceDays": 14}
        }
        """#.utf8)

        let decoded = try JSONDecoder().decode(AxisProfile.self, from: legacy)

        XCTAssertNil(decoded.heightCentimeters)
        XCTAssertEqual(decoded.normalized().version, AxisProfile.currentVersion)
        XCTAssertEqual(decoded.displayName, "Alex")
    }

    func testConfiguredHeightRoundTripsInCanonicalCentimeters() throws {
        let profile = AxisProfile(
            displayName: "Alex",
            unitSystem: .imperial,
            heightCentimeters: 175.3
        ).normalized()

        let encoded = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(AxisProfile.self, from: encoded).normalized()

        XCTAssertEqual(decoded.version, 2)
        XCTAssertEqual(decoded.unitSystem, .imperial)
        XCTAssertEqual(try XCTUnwrap(decoded.heightCentimeters), 175.3, accuracy: 0.001)
    }

    func testInvalidProfileHeightNormalizesToUnset() {
        XCTAssertNil(AxisProfile(heightCentimeters: 79.9).normalized().heightCentimeters)
        XCTAssertNil(AxisProfile(heightCentimeters: 250.1).normalized().heightCentimeters)
        XCTAssertNil(AxisProfile(heightCentimeters: .nan).normalized().heightCentimeters)
        XCTAssertEqual(AxisProfile(heightCentimeters: 180).normalized().heightCentimeters, 180)
    }
}
