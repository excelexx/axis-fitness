import Foundation
import XCTest

@testable import Axis

/// Turning a stored preference plus a stored key into the judge that answers.
///
/// This is the seam where a person's choice becomes the instrument that
/// measures them, so the failure that matters is not a crash — it is answering
/// with a model they did not select, or with a key belonging to a different
/// account.
@MainActor
final class JudgeFactoryTests: XCTestCase {
    private var account = ""

    override func setUp() {
        super.setUp()
        account = "factory-\(UUID().uuidString)"
        JudgeSettings.selectedModel = JudgeProvider.gemini.defaultModel
        #if AXIS_MOCK_AUTH
        JudgeSettings.useScriptedJudge = false
        #endif
    }

    override func tearDown() {
        JudgeCredentials.removeAll(accountID: account)
        JudgeSettings.selectedModel = JudgeProvider.gemini.defaultModel
        #if AXIS_MOCK_AUTH
        JudgeSettings.useScriptedJudge = false
        #endif
        super.tearDown()
    }

    // MARK: - No key

    func testWithoutAKeyTheFactoryRefusesAndNamesTheProvider() {
        JudgeSettings.selectedModel = JudgeProvider.anthropic.defaultModel

        switch JudgeFactory.make(accountID: account) {
        case .success:
            XCTFail("a judge was built with no key")
        case .failure(let reason):
            XCTAssertEqual(reason, .noKey(.anthropic))
            XCTAssertTrue(
                reason.message.contains("Anthropic"),
                "the message must say which provider needs a key: \(reason.message)"
            )
        }
    }

    /// The message reaches a check-in record, so it has to say the photograph
    /// survived. A person reading "no key" on a check-in should not think the
    /// capture was lost.
    func testTheNoKeyMessageSaysThePhotoWasStillSaved() {
        guard case .failure(let reason) = JudgeFactory.make(accountID: account) else {
            return XCTFail("expected a failure")
        }
        XCTAssertTrue(reason.message.lowercased().contains("saved"))
    }

    /// A key for a provider that is not selected must not satisfy the one that
    /// is. Otherwise choosing Claude and holding only a Gemini key would build
    /// a Claude judge that authenticates with the wrong credential.
    func testAKeyForAnotherProviderDoesNotSatisfyTheSelectedOne() {
        JudgeCredentials.save("gemini-key", for: .gemini, accountID: account)
        JudgeSettings.selectedModel = JudgeProvider.openAI.defaultModel

        guard case .failure(let reason) = JudgeFactory.make(accountID: account) else {
            return XCTFail("expected a failure for the unkeyed provider")
        }
        XCTAssertEqual(reason, .noKey(.openAI))
    }

    /// A key stored under one account must not build a judge for another.
    func testAKeyFromAnotherAccountIsNotVisible() {
        let other = "other-\(UUID().uuidString)"
        defer { JudgeCredentials.removeAll(accountID: other) }
        JudgeCredentials.save("someone-elses-key", for: .gemini, accountID: other)

        guard case .failure = JudgeFactory.make(accountID: account) else {
            return XCTFail("another account's key satisfied this one")
        }
    }

    // MARK: - Selection

    func testEachProviderBuildsItsOwnAdapter() {
        let expected: [(JudgeProvider, String)] = [
            (.gemini, "gemini:"), (.openAI, "openai:"), (.anthropic, "anthropic:"),
        ]
        for (provider, prefix) in expected {
            JudgeCredentials.save("key", for: provider, accountID: account)
            JudgeSettings.selectedModel = provider.defaultModel

            guard case .success(let judge) = JudgeFactory.make(accountID: account) else {
                XCTFail("\(provider.rawValue) had a key but built nothing")
                continue
            }
            XCTAssertTrue(
                judge.id.hasPrefix(prefix),
                "expected \(prefix)…, got \(judge.id)"
            )
        }
    }

    /// The selected model, not merely the selected provider, has to reach the
    /// judge — the model is recorded on every verdict and keys the cache.
    func testTheSelectedModelReachesTheJudgeIdentifier() {
        JudgeCredentials.save("key", for: .gemini, accountID: account)
        let alternate = try! XCTUnwrap(
            JudgeProvider.gemini.models.first { !$0.isDefault }
        )
        JudgeSettings.selectedModel = alternate

        guard case .success(let judge) = JudgeFactory.make(accountID: account) else {
            return XCTFail("expected a judge")
        }
        XCTAssertEqual(judge.id, "gemini:\(alternate.identifier)")
    }

    // MARK: - Persisted settings

    func testTheSelectedModelSurvivesARoundTrip() {
        for model in JudgeModel.catalogue {
            JudgeSettings.selectedModel = model
            XCTAssertEqual(JudgeSettings.selectedModel.id, model.id)
            XCTAssertEqual(JudgeSettings.selectedProvider, model.provider)
        }
    }

    /// A model removed from the catalogue in a later build must not leave the
    /// app with a selection it cannot resolve.
    func testAnUnknownStoredModelFallsBackToTheDefault() {
        UserDefaults.standard.set("retired:model-that-no-longer-exists", forKey: "axis.judge.selectedModel")

        XCTAssertEqual(JudgeSettings.selectedModel.id, JudgeProvider.gemini.defaultModel.id)
    }

    func testTheProviderAlwaysMatchesTheSelectedModel() {
        for model in JudgeModel.catalogue {
            JudgeSettings.selectedModel = model
            XCTAssertEqual(
                JudgeSettings.selectedProvider,
                model.provider,
                "\(model.id) reported a provider that does not own it"
            )
        }
    }

    // MARK: - The offline judge

    #if AXIS_MOCK_AUTH
    /// It must win over a configured provider, or turning it on while holding a
    /// real key would quietly keep spending that key.
    func testTheScriptedJudgeOverridesAConfiguredProvider() {
        JudgeCredentials.save("a-real-key", for: .gemini, accountID: account)
        JudgeSettings.useScriptedJudge = true

        guard case .success(let judge) = JudgeFactory.make(accountID: account) else {
            return XCTFail("expected the scripted judge")
        }
        XCTAssertEqual(judge.id, "scripted:v1")
    }

    /// And it must work with no key at all — that is its entire purpose.
    func testTheScriptedJudgeNeedsNoKey() {
        JudgeSettings.useScriptedJudge = true

        guard case .success(let judge) = JudgeFactory.make(accountID: account) else {
            return XCTFail("the scripted judge should not require a key")
        }
        XCTAssertEqual(judge.id, "scripted:v1")
    }

    func testTheScriptedBehaviourSurvivesARoundTrip() {
        for behaviour in ScriptedJudge.Behaviour.allCases {
            JudgeSettings.scriptedBehaviour = behaviour
            XCTAssertEqual(JudgeSettings.scriptedBehaviour, behaviour)
            XCTAssertFalse(behaviour.displayName.isEmpty)
        }
    }

    /// It answers offline, so it makes no request and the transparency screen
    /// must have nothing to describe.
    func testTheScriptedJudgeMakesNoOutboundRequest() throws {
        JudgeSettings.useScriptedJudge = true
        guard case .success(let judge) = JudgeFactory.make(accountID: account) else {
            return XCTFail("expected the scripted judge")
        }
        XCTAssertNil(try judge.outboundRequest(for: JudgeFixture.request()))
    }
    #endif

    // MARK: - Available judges

    func testOnlyProvidersWithAKeyAreOfferedForComparison() {
        XCTAssertTrue(JudgeEvaluation.availableJudges(accountID: account).isEmpty)

        JudgeCredentials.save("key", for: .gemini, accountID: account)
        JudgeCredentials.save("key", for: .anthropic, accountID: account)

        let available = JudgeEvaluation.availableJudges(accountID: account)
        XCTAssertEqual(available.count, 2)
        XCTAssertEqual(
            Set(available.map { $0.id.components(separatedBy: ":")[0] }),
            ["gemini", "anthropic"]
        )
    }

    func testAvailableJudgesUseEachProvidersDefaultModel() {
        for provider in JudgeProvider.allCases {
            JudgeCredentials.save("key", for: provider, accountID: account)
        }

        let available = JudgeEvaluation.availableJudges(accountID: account)
        XCTAssertEqual(available.count, 3)
        for provider in JudgeProvider.allCases {
            let expected = "\(provider == .anthropic ? "anthropic" : provider == .openAI ? "openai" : "gemini"):\(provider.defaultModel.identifier)"
            XCTAssertTrue(
                available.contains { $0.id == expected },
                "missing \(expected)"
            )
        }
    }
}
