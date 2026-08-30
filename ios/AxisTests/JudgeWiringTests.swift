import Foundation
import XCTest

@testable import Axis

/// The seams between the judge layer's pieces.
///
/// Every individual module here is well covered. What is not covered — and what
/// broke today — is the arithmetic *between* them: an identifier written by one
/// module and read by another, a policy chosen from one list and applied to a
/// different one, a cost charged against one count and spent against another.
///
/// These failures share a shape. They produce no error, no crash and no failing
/// unit test; they produce a screen that quietly shows nothing, or a ledger that
/// quietly undercounts. The `openai:` / `openAI:` mismatch was exactly this and
/// two of three providers spelled it identically, so a test over one provider
/// would have passed.
final class JudgeWiringTests: XCTestCase {

    private var suiteName: String!
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "judge-wiring-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
        JudgeSettings.store = suite
    }

    override func tearDown() {
        JudgeSettings.store = .standard
        suite.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private var request: CompareRequest {
        CompareRequest(
            baselineJPEG: Data("baseline".utf8),
            currentJPEG: Data("current".utf8),
            target: "Left cheek",
            goal: .decrease,
            daysApart: 21
        )
    }

    // MARK: - The image policy reaches every provider that will be sent to

    /// The runner prepares one pair using `providersInUse`. If that list ever
    /// omits a provider the panel will actually reach, that provider receives
    /// an image above its own ceiling and resamples it — silently reintroducing
    /// the asymmetry the pipeline exists to remove.
    func testEveryPanelMemberIsRepresentedInTheProvidersUsedForPreparation() {
        JudgeSettings.panelMembers = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.openAI.defaultModel,
            JudgeProvider.anthropic.defaultModel,
        ]

        let used = Set(JudgeSettings.providersInUse)
        for model in JudgeSettings.panelMembers {
            XCTAssertTrue(
                used.contains(model.provider),
                "\(model.displayName) will be sent to but was not considered when preparing")
        }
    }

    /// And the policy derived from that list satisfies each of them
    /// individually.
    func testThePreparedPolicySatisfiesEveryMemberSeparately() {
        JudgeSettings.panelMembers = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.anthropic.defaultModel,
        ]
        let shared = JudgeImagePipeline.Policy.satisfying(JudgeSettings.providersInUse)

        for model in JudgeSettings.panelMembers {
            let own = JudgeImagePipeline.Policy.forProvider(model.provider)
            XCTAssertLessThanOrEqual(
                shared.maxDimension, own.maxDimension,
                "\(model.displayName) would receive an image above its own ceiling")
            XCTAssertLessThanOrEqual(
                shared.maxBytes ?? .max, own.maxBytes ?? .max,
                "\(model.displayName) would receive a payload above its own ceiling")
        }
    }

    /// A single model must not be silently narrowed by machinery meant for
    /// panels — the tightest-of-one is itself.
    func testASingleModelIsNotNarrowedByThePanelMachinery() {
        JudgeSettings.selectedModel = JudgeProvider.anthropic.defaultModel

        XCTAssertFalse(JudgeSettings.usesPanel)
        XCTAssertEqual(
            JudgeImagePipeline.Policy.satisfying(JudgeSettings.providersInUse),
            JudgeImagePipeline.Policy.anthropic
        )
    }

    // MARK: - Cache keys separate what must stay separate

    /// A panel's verdict must never be served to a single model, or vice versa.
    /// The key carries the judge id, and a panel's id names its members — so
    /// this holds only as long as those two agree, which is the thing that
    /// broke.
    func testAPanelsCachedVerdictIsNeverServedToASingleModel() {
        let panel = EnsembleJudge(members: [
            GeminiJudge(apiKey: "k", model: "gemini-3.5-flash-lite"),
            OpenAIJudge(apiKey: "k", model: "gpt-5.2"),
        ])
        let solo = GeminiJudge(apiKey: "k", model: "gemini-3.5-flash-lite")

        XCTAssertNotEqual(
            JudgeCache.key(request: request, judgeId: panel.id),
            JudgeCache.key(request: request, judgeId: solo.id)
        )
    }

    /// Adding a member changes the instrument, so it must change the key.
    func testChangingPanelMembershipChangesTheCacheKey() {
        let two = EnsembleJudge(members: [
            GeminiJudge(apiKey: "k", model: "gemini-3.5-flash-lite"),
            OpenAIJudge(apiKey: "k", model: "gpt-5.2"),
        ])
        let three = EnsembleJudge(members: [
            GeminiJudge(apiKey: "k", model: "gemini-3.5-flash-lite"),
            OpenAIJudge(apiKey: "k", model: "gpt-5.2"),
            ClaudeJudge(apiKey: "k", model: "claude-sonnet-5"),
        ])

        XCTAssertNotEqual(
            JudgeCache.key(request: request, judgeId: two.id),
            JudgeCache.key(request: request, judgeId: three.id)
        )
    }

    /// Reordering it does not, because the order members were configured in is
    /// not part of what the panel is — and a cache miss on every reorder would
    /// charge someone for an answer already paid for.
    func testReorderingPanelMembershipDoesNotChangeTheCacheKey() {
        let a = GeminiJudge(apiKey: "k", model: "gemini-3.5-flash-lite")
        let b = OpenAIJudge(apiKey: "k", model: "gpt-5.2")

        XCTAssertEqual(
            JudgeCache.key(request: request, judgeId: EnsembleJudge(members: [a, b]).id),
            JudgeCache.key(request: request, judgeId: EnsembleJudge(members: [b, a]).id)
        )
    }

    // MARK: - The disagreement record is filed under a readable name

    /// The bug, as a test. A panel writes its record under `EnsembleJudge.id`
    /// and the settings screen reads it back under `panelIdentifier(for:)`. If
    /// those disagree the screen shows an empty history forever, with nothing
    /// on it to indicate why.
    func testTheRecordIsWrittenAndReadUnderTheSameName() {
        let models = JudgeProvider.allCases.map(\.defaultModel)
        let built = EnsembleJudge(members: models.map { model -> VisualJudge in
            switch model.provider {
            case .gemini: GeminiJudge(apiKey: "k", model: model.identifier)
            case .openAI: OpenAIJudge(apiKey: "k", model: model.identifier)
            case .anthropic: ClaudeJudge(apiKey: "k", model: model.identifier)
            }
        })

        XCTAssertEqual(EnsembleJudge.panelIdentifier(for: models), built.id)
    }

    // MARK: - Cost and budget count the same calls

    /// The ledger charges per member and the projection sums per member. If
    /// those ever disagree, one of the two screens is lying about the same
    /// comparison.
    func testTheBudgetChargeAndTheCostProjectionCountTheSameMembers() {
        let models = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.anthropic.defaultModel,
        ]
        JudgeSettings.panelMembers = models

        let panel = EnsembleJudge(members: [
            GeminiJudge(apiKey: "k", model: models[0].identifier),
            ClaudeJudge(apiKey: "k", model: models[1].identifier),
        ])

        // What `FaceJudgeRunner` charges.
        let charged = (panel as VisualJudge as? EnsembleJudge)?.members.count ?? 1

        // What the projection sums over.
        let image = JudgeImagePipeline.Prepared(
            data: Data(), pixelWidth: 768, pixelHeight: 1024,
            originalByteCount: 0, originalPixelWidth: 768, originalPixelHeight: 1024,
            quality: 0.85)
        let pair = JudgeImagePipeline.PreparedPair(
            baseline: image, current: image, policy: .gemini)
        let projected = JudgeCost.project(panel: models, pair: pair, request: request)

        XCTAssertEqual(charged, models.count)
        XCTAssertTrue(
            projected.method.contains("\(models.count) models"),
            projected.method)
    }

    // MARK: - Every provider is reachable through every seam

    /// A provider added to the enum and forgotten in one of these switches
    /// would compile and then behave as some other provider. Each of these is a
    /// separate exhaustive mapping and none of them is checked by the compiler
    /// against the others.
    func testEveryProviderHasAPolicyAJudgeIdPrefixAndACostGeometry() {
        for provider in JudgeProvider.allCases {
            XCTAssertGreaterThan(
                JudgeImagePipeline.Policy.forProvider(provider).maxDimension, 0,
                "\(provider) has no image policy")
            XCTAssertFalse(
                provider.judgeIdPrefix.isEmpty, "\(provider) has no judge id prefix")
            XCTAssertGreaterThan(
                JudgeCost.imageTokens(width: 768, height: 1024, provider: provider), 0,
                "\(provider) has no cost geometry")
            XCTAssertFalse(
                provider.models.isEmpty, "\(provider) has no models in the catalogue")
            XCTAssertNotNil(
                JudgeUsageReader.read(
                    Data(#"{"usage":{"input_tokens":1,"output_tokens":1},"usageMetadata":{"promptTokenCount":1}}"#.utf8),
                    provider: provider
                ),
                "\(provider) cannot read its own usage block")
        }
    }
}
