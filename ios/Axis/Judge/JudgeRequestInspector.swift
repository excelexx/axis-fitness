import Foundation

/// What a comparison actually transmits, derived from the request that would be
/// sent rather than from a description written beside it.
///
/// Axis asks people to photograph their own face and body. The one question
/// that deserves a real answer is what leaves the device, and the honest way to
/// answer it is to build the outgoing request and read it — not to maintain a
/// paragraph next to the code and hope the two stay in step. A description
/// maintained alongside the thing it describes is a description that eventually
/// lies, and this is not a subject to be wrong about.
struct JudgeRequestSummary: Equatable {
    /// Scheme and host only. A full URL with a key in it would defeat the point.
    var destination: String
    var method: String
    /// Header names, and a redacted note for the ones carrying the key.
    var headers: [HeaderSummary]
    /// Every distinct kind of thing in the body, with a size.
    var payload: [PayloadItem]
    var totalBytes: Int

    struct HeaderSummary: Equatable, Identifiable {
        var name: String
        var value: String
        var isSecret: Bool
        var id: String { name }
    }

    struct PayloadItem: Equatable, Identifiable {
        var label: String
        var detail: String
        var bytes: Int
        var id: String { label }
    }

    var totalBytesLabel: String {
        ByteCountFormatter.string(fromByteCount: Int64(totalBytes), countStyle: .file)
    }
}

enum JudgeRequestInspector {
    /// Header names whose value is a credential. Matched case-insensitively,
    /// because providers disagree about capitalisation.
    private static let secretHeaders: Set<String> = [
        "authorization", "x-goog-api-key", "x-api-key",
    ]

    /// Builds a real request with placeholder images and reports what it
    /// contains. The images are stand-ins so this costs nothing and needs no
    /// capture, but everything else — endpoint, headers, prompt, schema — is
    /// exactly what a real comparison sends.
    static func summarize(
        judge: VisualJudge,
        target: String = "the thing you are tracking",
        goal: TargetGoal = .decrease,
        daysApart: Int? = 14,
        baselineBytes: Int = 180_000,
        currentBytes: Int = 180_000
    ) -> JudgeRequestSummary? {
        let request = CompareRequest(
            baselineJPEG: Data(repeating: 0, count: baselineBytes),
            currentJPEG: Data(repeating: 0, count: currentBytes),
            target: target,
            goal: goal,
            daysApart: daysApart
        )

        // `try?` flattens the double optional, so a throw and a judge that
        // makes no request both arrive here as nil -- which is the same answer
        // for this screen either way.
        guard
            let urlRequest = try? judge.outboundRequest(for: request),
            let url = urlRequest.url
        else { return nil }

        let headers = (urlRequest.allHTTPHeaderFields ?? [:])
            .map { name, value -> JudgeRequestSummary.HeaderSummary in
                let secret = secretHeaders.contains(name.lowercased())
                return JudgeRequestSummary.HeaderSummary(
                    name: name,
                    value: secret ? "your key, redacted here" : value,
                    isSecret: secret
                )
            }
            .sorted { $0.name < $1.name }

        let body = urlRequest.httpBody ?? Data()
        let promptText = JudgePrompt.text(for: request)

        // Base64 inflates by 4/3. Reporting the encoded size is the honest
        // number, because that is what is actually transmitted.
        let encodedImageBytes = ((baselineBytes + currentBytes) + 2) / 3 * 4

        var payload: [JudgeRequestSummary.PayloadItem] = [
            .init(
                label: "Two photographs",
                detail: "The reference and the new one, as JPEG, base64 encoded",
                bytes: encodedImageBytes
            ),
            .init(
                label: "The question",
                detail: "\"\(target)\", the goal, and how many days apart the photos are",
                bytes: promptText.utf8.count
            ),
            .init(
                label: "The answer format",
                detail: "The five fields a verdict must contain, so the reply can be read",
                bytes: (try? JSONSerialization.data(withJSONObject: JudgePrompt.responseSchema).count) ?? 0
            ),
        ]
        payload.sort { $0.bytes > $1.bytes }

        return JudgeRequestSummary(
            destination: "\(url.scheme ?? "https")://\(url.host ?? "unknown")",
            method: urlRequest.httpMethod ?? "POST",
            headers: headers,
            payload: payload,
            totalBytes: body.count
        )
    }

    /// The things a comparison deliberately does **not** carry. Stated
    /// explicitly because "we only send what is needed" means nothing without
    /// a list of what was available and left out.
    static let excluded: [String] = [
        "Your name, email, or account identifier",
        "Any other photograph, or anything about your history",
        "Previous verdicts, trends, or how long you have been tracking",
        "Your device identifier, location, or any advertising identifier",
        // Enforced rather than asserted. `JudgeImagePipeline` re-encodes every
        // image through an explicit property set, and a test reads the outgoing
        // bytes back to confirm no GPS, timestamp or camera model survived.
        "The camera tags inside the photo — where it was taken, when, and on what",
        "Body scans — those never leave the device at all",
    ]
}
