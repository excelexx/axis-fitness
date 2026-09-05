import Foundation
import XCTest

@testable import Axis

/// What the app tells a person leaves their device.
///
/// These are the tests most worth having in this file, because the failure they
/// prevent is not a crash or a wrong number — it is the app making a true-
/// sounding claim about photographs of someone's face that has quietly stopped
/// being true.
final class JudgeRequestInspectorTests: XCTestCase {

    private func summary(for judge: VisualJudge) throws -> JudgeRequestSummary {
        try XCTUnwrap(JudgeRequestInspector.summarize(judge: judge))
    }

    // MARK: - The claim matches the request

    /// The whole design: the summary is derived from the request the adapter
    /// builds, so it cannot describe a destination the app does not use.
    func testTheReportedDestinationIsTheOneTheAdapterActuallyCalls() throws {
        let cases: [(VisualJudge, String)] = [
            (GeminiJudge(apiKey: "k"), "https://generativelanguage.googleapis.com"),
            (OpenAIJudge(apiKey: "k"), "https://api.openai.com"),
            (ClaudeJudge(apiKey: "k"), "https://api.anthropic.com"),
        ]
        for (judge, expected) in cases {
            let reported = try summary(for: judge).destination
            let actual = try XCTUnwrap(
                try judge.outboundRequest(for: JudgeFixture.request())?.url
            )
            XCTAssertEqual(reported, expected)
            XCTAssertEqual(
                reported,
                "\(actual.scheme!)://\(actual.host!)",
                "the screen must report where the request really goes"
            )
        }
    }

    /// A destination string carrying a query would carry a key on some
    /// providers, on a screen whose purpose is to be safe to show.
    func testTheDestinationIsHostOnlyAndCarriesNoPathOrQuery() throws {
        for judge in [GeminiJudge(apiKey: "secret"), OpenAIJudge(apiKey: "secret")] as [VisualJudge] {
            let destination = try summary(for: judge).destination
            XCTAssertFalse(destination.contains("?"))
            XCTAssertFalse(destination.contains("secret"))
            XCTAssertEqual(destination.components(separatedBy: "/").count, 3)
        }
    }

    // MARK: - Keys never appear

    func testTheKeyIsNeverRenderedAnywhereInTheSummary() throws {
        let key = "sk-super-secret-value-12345"
        for judge in [
            GeminiJudge(apiKey: key), OpenAIJudge(apiKey: key), ClaudeJudge(apiKey: key),
        ] as [VisualJudge] {
            let built = try summary(for: judge)
            let rendered = [
                built.destination,
                built.method,
                built.headers.map { "\($0.name)\($0.value)" }.joined(),
                built.payload.map { "\($0.label)\($0.detail)" }.joined(),
            ].joined()

            XCTAssertFalse(
                rendered.contains(key),
                "\(built.destination) leaked the key into the summary"
            )
        }
    }

    /// Every provider carries its key in a different header. Missing one would
    /// print a live credential on screen.
    func testEveryCredentialHeaderIsMarkedSecret() throws {
        let expected: [(VisualJudge, String)] = [
            (GeminiJudge(apiKey: "k"), "x-goog-api-key"),
            (OpenAIJudge(apiKey: "k"), "Authorization"),
            (ClaudeJudge(apiKey: "k"), "x-api-key"),
        ]
        for (judge, headerName) in expected {
            let headers = try summary(for: judge).headers
            let header = try XCTUnwrap(
                headers.first { $0.name.lowercased() == headerName.lowercased() },
                "\(headerName) was not present at all"
            )
            XCTAssertTrue(header.isSecret, "\(headerName) was rendered in the clear")
        }
    }

    /// Guards against a future provider being added with a credential header
    /// nobody remembered to add to the redaction list.
    func testNoHeaderValueLooksLikeACredential() throws {
        let key = "abcdefghijklmnopqrstuvwxyz0123456789"
        for judge in [
            GeminiJudge(apiKey: key), OpenAIJudge(apiKey: key), ClaudeJudge(apiKey: key),
        ] as [VisualJudge] {
            for header in try summary(for: judge).headers where !header.isSecret {
                XCTAssertFalse(
                    header.value.contains(key),
                    "\(header.name) carries the key but is not marked secret"
                )
            }
        }
    }

    // MARK: - The payload

    func testThePayloadNamesTheThingsThatActuallyGo() throws {
        let labels = try summary(for: GeminiJudge(apiKey: "k")).payload.map(\.label)
        XCTAssertTrue(labels.contains("Two photographs"))
        XCTAssertTrue(labels.contains("The question"))
    }

    /// The photographs dominate by two orders of magnitude, and someone
    /// scanning the list should see that immediately.
    func testPayloadItemsAreOrderedBySizeSoTheImagesLeadTheList() throws {
        let payload = try summary(for: GeminiJudge(apiKey: "k")).payload
        XCTAssertEqual(payload.first?.label, "Two photographs")
        XCTAssertEqual(payload, payload.sorted { $0.bytes > $1.bytes })
    }

    /// Base64 inflates by four thirds. Reporting the unencoded size would
    /// understate what is transmitted by a quarter.
    func testTheImageSizeReportedIsTheEncodedSize() throws {
        let built = try XCTUnwrap(
            JudgeRequestInspector.summarize(
                judge: GeminiJudge(apiKey: "k"),
                baselineBytes: 90_000,
                currentBytes: 90_000
            )
        )
        let images = try XCTUnwrap(built.payload.first { $0.label == "Two photographs" })
        XCTAssertEqual(images.bytes, 240_000, "180000 bytes encodes to 240000")
    }

    func testTheTotalIsTheRealBodySizeNotASumOfEstimates() throws {
        let judge = GeminiJudge(apiKey: "k")
        let built = try summary(for: judge)
        let body = try XCTUnwrap(
            try judge.outboundRequest(
                for: CompareRequest(
                    baselineJPEG: Data(repeating: 0, count: 180_000),
                    currentJPEG: Data(repeating: 0, count: 180_000),
                    target: "the thing you are tracking",
                    goal: .decrease,
                    daysApart: 14
                )
            )?.httpBody
        )
        XCTAssertEqual(built.totalBytes, body.count)
    }

    func testTheTargetAppearsInTheQuestionDescription() throws {
        let built = try XCTUnwrap(
            JudgeRequestInspector.summarize(
                judge: GeminiJudge(apiKey: "k"),
                target: "left cheek redness"
            )
        )
        let question = try XCTUnwrap(built.payload.first { $0.label == "The question" })
        XCTAssertTrue(question.detail.contains("left cheek redness"))
    }

    // MARK: - The exclusion list

    /// "We only send what is needed" means nothing without a list of what was
    /// available and left out.
    func testTheExclusionListNamesTheThingsAPersonWouldWorryAbout() {
        let joined = JudgeRequestInspector.excluded.joined(separator: " ").lowercased()
        for concern in ["name", "email", "account", "location", "photograph", "history", "camera tags"] {
            XCTAssertTrue(joined.contains(concern), "the list never mentions \(concern)")
        }
    }

    func testNothingInTheExclusionListIsEmpty() {
        XCTAssertFalse(JudgeRequestInspector.excluded.isEmpty)
        for item in JudgeRequestInspector.excluded {
            XCTAssertFalse(item.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    // MARK: - Judges that send nothing

    #if AXIS_MOCK_AUTH
    /// The offline judge makes no request, and the screen must say so rather
    /// than describing a request that does not exist.
    func testAJudgeThatSendsNothingProducesNoSummary() {
        XCTAssertNil(JudgeRequestInspector.summarize(judge: ScriptedJudge()))
    }
    #endif

    /// The trap this shape was renamed to avoid: an adapter whose own
    /// `makeURLRequest` returns a non-optional `URLRequest` does not witness a
    /// protocol requirement declared as `URLRequest?`, so the default `nil`
    /// implementation would win and this screen would report that nothing is
    /// sent. Asserted through the protocol, deliberately.
    func testEveryNetworkAdapterAnswersThroughTheProtocolNotTheDefault() throws {
        let judges: [VisualJudge] = [
            GeminiJudge(apiKey: "k"), OpenAIJudge(apiKey: "k"), ClaudeJudge(apiKey: "k"),
        ]
        for judge in judges {
            XCTAssertNotNil(
                try judge.outboundRequest(for: JudgeFixture.request()),
                "\(judge.id) fell through to the default implementation"
            )
        }
    }
}
