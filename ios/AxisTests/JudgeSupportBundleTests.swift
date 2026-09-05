import Foundation
import XCTest

@testable import Axis

/// The support bundle, and specifically what must never be in one.
///
/// A bundle that leaked a key or a photograph would be worse than having no
/// bundle at all, because it would be shared by someone who trusted it. These
/// tests are the redaction contract.
final class JudgeSupportBundleTests: XCTestCase {

    private func build(
        configured: Set<JudgeProvider> = [.gemini],
        diagnostics: [JudgeDiagnosticEntry] = [],
        usage: JudgeBudgetLedger.Snapshot? = nil,
        agreement: JudgeAgreementReport? = nil,
        cached: Int = 0
    ) -> JudgeSupportBundle.Contents {
        JudgeSupportBundle.build(
            selectedModel: JudgeProvider.gemini.defaultModel,
            configuredProviders: configured,
            usage: usage,
            diagnostics: diagnostics,
            health: nil,
            agreement: agreement,
            cachedVerdicts: cached,
            appVersion: "1.0 (1)",
            systemVersion: "26.5",
            deviceModel: "iPhone17,2",
            generatedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
    }

    // MARK: - Redaction

    /// The whole point. A long unbroken alphanumeric run is what both an API
    /// key and base64 image data look like; either in a bundle is a bug.
    func testABundleContainsNothingThatLooksLikeASecret() {
        let bundle = build(
            configured: Set(JudgeProvider.allCases),
            diagnostics: [
                .init(judgeId: "gemini:gemini-3.5-flash-lite", outcome: .answered, duration: 1.2),
                .init(
                    judgeId: "openai:gpt-5.2", outcome: .refused,
                    duration: 0.8, detail: "The provider declined to analyse this photo."
                ),
            ],
            usage: .init(
                usedToday: 4, dailyLimit: 120, lifetimeCalls: 40,
                lifetimeCacheHits: 12, coolingDownUntil: nil
            ),
            cached: 12
        )

        XCTAssertFalse(
            JudgeSupportBundle.containsLikelySecret(bundle.text),
            "the bundle contains a long alphanumeric run:\n\(bundle.text)"
        )
    }

    /// Whether a key exists is exactly what a diagnosis needs. Its value never
    /// is, and the two are easy to conflate when writing this kind of report.
    func testTheBundleReportsWhetherAKeyExistsAndNeverItsValue() {
        let bundle = build(configured: [.gemini, .anthropic])

        XCTAssertTrue(bundle.text.contains("key present"))
        XCTAssertTrue(bundle.text.contains("no key"))
        // openAI has no key in this fixture.
        let lines = bundle.text.components(separatedBy: "\n")
        let openAI = lines.first { $0.hasPrefix("openAI") }
        XCTAssertNotNil(openAI)
        XCTAssertTrue(openAI!.contains("no key"))
    }

    /// A provider's own error message is where the real cause usually is, but
    /// some return a wall of text.
    func testAProviderMessageIsIncludedButTruncated() {
        let long = String(repeating: "detail ", count: 200)
        let bundle = build(
            diagnostics: [
                .init(judgeId: "gemini:x", outcome: .malformed, duration: 1, detail: long)
            ]
        )

        XCTAssertTrue(bundle.text.contains("detail"))
        XCTAssertLessThan(bundle.text.count, 3_000, "the bundle grew unbounded on one entry")
    }

    /// Stated rather than silently omitted, so a reader knows what is absent
    /// rather than wondering whether it was collected and hidden.
    func testTheBundleStatesWhatItExcluded() {
        let bundle = build()

        XCTAssertTrue(bundle.text.contains("Deliberately excluded"))
        let joined = JudgeSupportBundle.excluded.joined(separator: " ").lowercased()
        for concern in ["photograph", "api key", "account identifier", "skin scans", "skin goals"] {
            XCTAssertTrue(joined.contains(concern), "the exclusion list never mentions \(concern)")
        }
    }

    func testTheBundleSaysItIsNotTransmitted() {
        let bundle = build()
        XCTAssertTrue(bundle.text.lowercased().contains("not sent anywhere"))
    }

    // MARK: - The secret detector itself

    func testTheSecretDetectorCatchesAKeyShapedString() {
        XCTAssertTrue(
            JudgeSupportBundle.containsLikelySecret("key=AIzaSyDEMOnotarealkey000000000000000")
        )
        XCTAssertTrue(
            JudgeSupportBundle.containsLikelySecret(
                "sk-proj-abcdefghijklmnopqrstuvwxyz0123456789"
            )
        )
    }

    func testTheSecretDetectorCatchesBase64ImageData() {
        let base64ish = String(repeating: "QUJDREVGR0hJSktMTU5PUFFSU1RVVldYWVo", count: 3)
        XCTAssertTrue(JudgeSupportBundle.containsLikelySecret(base64ish))
    }

    /// It must not fire on ordinary prose, or it would be ignored.
    func testTheSecretDetectorDoesNotFireOnOrdinaryText() {
        XCTAssertFalse(
            JudgeSupportBundle.containsLikelySecret(
                "The provider declined to analyse this photo. Try a different provider."
            )
        )
        XCTAssertFalse(JudgeSupportBundle.containsLikelySecret("gemini:gemini-3.5-flash-lite"))
        XCTAssertFalse(JudgeSupportBundle.containsLikelySecret(""))
    }

    // MARK: - Content

    func testTheBundleRecordsThePromptVersion() {
        let bundle = build()
        XCTAssertTrue(bundle.text.contains("Prompt version: \(JudgePrompt.version)"))
    }

    func testTheBundleRecordsTheSelectedModel() {
        let bundle = build()
        XCTAssertTrue(bundle.text.contains(JudgeProvider.gemini.defaultModel.id))
    }

    func testUsageIsSummarisedWhenPresentAndSaidToBeAbsentWhenNot() {
        let without = build()
        XCTAssertTrue(without.text.contains("No usage recorded."))

        let with = build(
            usage: .init(
                usedToday: 7, dailyLimit: 120, lifetimeCalls: 50,
                lifetimeCacheHits: 50, coolingDownUntil: nil
            )
        )
        XCTAssertTrue(with.text.contains("7 of 120"))
        XCTAssertTrue(with.text.contains("50%"), "the cache hit rate should be reported")
    }

    func testAgreementIsSummarisedByErrorModeRatherThanAsOneNumber() {
        let report = JudgeAgreement.report(for: [
            JudgeLabel(
                checkInID: "a", direction: .unchanged, judgedDirection: .improved,
                judgeId: "g", promptVersion: 1, at: Date()
            )
        ])
        let bundle = build(agreement: report)

        XCTAssertTrue(bundle.text.contains("Claimed a change none was seen: 1"))
        XCTAssertTrue(bundle.text.contains("Missed a change that was seen:  0"))
    }

    func testAnEmptyBundleIsStillWellFormed() {
        let bundle = build()

        XCTAssertTrue(bundle.text.contains("## App"))
        XCTAssertTrue(bundle.text.contains("## Configuration"))
        XCTAssertTrue(bundle.text.contains("## Recent activity"))
        XCTAssertTrue(bundle.text.contains("None."))
        XCTAssertFalse(bundle.text.isEmpty)
    }

    // MARK: - Filename

    func testTheFilenameIsSortableAndCarriesNoIdentity() {
        let bundle = build()

        XCTAssertTrue(bundle.suggestedFilename.hasPrefix("axis-judge-"))
        XCTAssertTrue(bundle.suggestedFilename.hasSuffix(".txt"))
        XCTAssertFalse(
            JudgeSupportBundle.containsLikelySecret(bundle.suggestedFilename),
            "the filename itself must not carry anything identifying"
        )
    }
}
