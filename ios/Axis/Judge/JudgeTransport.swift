import Foundation

/// One HTTP round trip.
///
/// `GeminiJudge` took an injectable `URLSession`, which is a real seam but an
/// awkward one: exercising it means registering a `URLProtocol` subclass on a
/// custom configuration and reasoning about a global registry. A protocol with
/// one method is the same seam without the ceremony, and it lets a test say
/// what the provider returned in two lines.
protocol JudgeTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// The real one.
struct URLSessionJudgeTransport: JudgeTransport {
    let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw JudgeError.network(.init(message: "Not an HTTP response"))
        }
        return (data, http)
    }
}

/// Retry policy shared by every provider.
///
/// This was duplicated inside `GeminiJudge` and would have been duplicated
/// again in each new provider, which is how three copies of a backoff loop
/// quietly drift apart. The rules are provider-independent: the same statuses
/// mean "busy" everywhere, and the same exponential backoff is appropriate.
struct JudgeRetryPolicy: Sendable {
    var maxAttempts: Int = 3
    var baseDelay: TimeInterval = 0.4
    /// A provider asking us to wait is obeyed, but not indefinitely — a long
    /// `Retry-After` should surface as "busy" rather than hang the check-in
    /// behind a sleep the person cannot see.
    var maximumHonouredRetryAfter: TimeInterval = 8

    static let retryableStatuses: Set<Int> = [429, 500, 502, 503, 504]

    static let `default` = JudgeRetryPolicy()

    /// Test policy: same shape, no waiting.
    static let immediate = JudgeRetryPolicy(maxAttempts: 3, baseDelay: 0)

    func delay(forAttempt attempt: Int, retryAfter: TimeInterval?) -> TimeInterval {
        if let retryAfter, retryAfter > 0 {
            return min(retryAfter, maximumHonouredRetryAfter)
        }
        return baseDelay * pow(2, Double(attempt - 1))
    }
}

/// Runs one request under the retry policy and hands the successful body back
/// to the caller's parser.
///
/// The provider adapters differ in how they build a request and read a
/// response. They do not differ in what a 503 means, so that lives here.
enum JudgeRequestRunner {
    static func perform(
        _ request: URLRequest,
        transport: JudgeTransport,
        policy: JudgeRetryPolicy = .default,
        classify: (Int, String) -> JudgeError
    ) async throws -> Data {
        var lastStatus: Int?
        var lastBody = ""

        for attempt in 1...max(1, policy.maxAttempts) {
            do {
                let (data, http) = try await transport.send(request)
                if http.statusCode == 200 { return data }

                lastStatus = http.statusCode
                lastBody = String(data: data, encoding: .utf8) ?? ""

                guard
                    JudgeRetryPolicy.retryableStatuses.contains(http.statusCode),
                    attempt < policy.maxAttempts
                else { break }

                try await sleep(
                    policy.delay(
                        forAttempt: attempt,
                        retryAfter: retryAfterSeconds(http)
                    )
                )
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as JudgeError {
                throw error
            } catch {
                if attempt == policy.maxAttempts {
                    throw JudgeError.network(.init(message: error.localizedDescription))
                }
                try await sleep(policy.delay(forAttempt: attempt, retryAfter: nil))
            }
        }

        guard let status = lastStatus else {
            throw JudgeError.network(.init(message: "No response"))
        }
        throw classify(status, lastBody)
    }

    /// `Retry-After` is either seconds or an HTTP date. Both are in the wild.
    static func retryAfterSeconds(_ response: HTTPURLResponse) -> TimeInterval? {
        guard let raw = response.value(forHTTPHeaderField: "Retry-After")?
            .trimmingCharacters(in: .whitespaces), !raw.isEmpty
        else { return nil }

        if let seconds = TimeInterval(raw) { return seconds }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = formatter.date(from: raw) else { return nil }
        return max(0, date.timeIntervalSinceNow)
    }

    private static func sleep(_ seconds: TimeInterval) async throws {
        guard seconds > 0 else { return }
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

/// The status-code reading shared by every provider.
///
/// Providers disagree about the body they send with a refusal, but they agree
/// about the codes, so each adapter passes its own body test and gets the rest.
extension JudgeError {
    static func fromStatus(
        _ status: Int,
        body: String,
        indicatesRefusal: (String) -> Bool
    ) -> JudgeError {
        if status == 400 || status == 403, indicatesRefusal(body.lowercased()) {
            return .refused("The provider declined to analyse this photo.")
        }
        if status == 401 || status == 403 {
            return .malformed("That key was rejected. Check it under You.")
        }
        if JudgeRetryPolicy.retryableStatuses.contains(status) {
            return .busy("The judge is busy right now. Your photo was saved — try again.")
        }
        return .malformed("Judge request failed (\(status)). \(body.prefix(200))")
    }
}
