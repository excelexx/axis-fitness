import Foundation
import SwiftUI
import UIKit

/// Everything needed to diagnose a judge problem, in one shareable text file.
///
/// There is no Axis server, no crash reporter and no telemetry — deliberately,
/// and it is a load-bearing privacy claim. The cost of that is real: when
/// someone says comparisons stopped working, there is no way to find out
/// anything about their situation except by asking them questions they cannot
/// answer ("which provider?", "what did it say?", "how long did it take?").
///
/// This is the version of that which respects the constraint: the person
/// generates the bundle, reads it, and decides whether to send it. Nothing is
/// transmitted by the app.
///
/// **The redaction rules are the whole design.** A support bundle that leaks a
/// key or a photograph would be worse than having no support bundle, because
/// it would be shared by someone who trusted it — so this type never touches
/// image data, never reads a key, and states what it excluded rather than
/// silently omitting it.
enum JudgeSupportBundle {

    struct Contents {
        let text: String
        let generatedAt: Date

        var suggestedFilename: String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd-HHmm"
            return "axis-judge-\(formatter.string(from: generatedAt)).txt"
        }
    }

    /// Builds the bundle.
    ///
    /// Takes its inputs rather than reading them, so the redaction rules can be
    /// tested without a live account, a keychain, or a populated cache.
    static func build(
        selectedModel: JudgeModel,
        configuredProviders: Set<JudgeProvider>,
        usage: JudgeBudgetLedger.Snapshot?,
        diagnostics: [JudgeDiagnosticEntry],
        health: JudgeDiagnostics.Summary?,
        agreement: JudgeAgreementReport?,
        cachedVerdicts: Int,
        appVersion: String,
        systemVersion: String,
        deviceModel: String,
        generatedAt: Date = Date()
    ) -> Contents {
        var lines: [String] = []

        func section(_ title: String) {
            lines.append("")
            lines.append("## \(title)")
            lines.append("")
        }

        lines.append("Axis judge support bundle")
        lines.append("Generated \(ISO8601DateFormatter().string(from: generatedAt))")
        lines.append("")
        lines.append(
            """
            This file contains no photographs, no API keys, and no account \
            identifier. It is not sent anywhere by Axis — you generated it, and \
            sharing it is your choice.
            """
        )

        section("App")
        lines.append("Version:        \(appVersion)")
        lines.append("iOS:            \(systemVersion)")
        lines.append("Device:         \(deviceModel)")
        lines.append("Prompt version: \(JudgePrompt.version)")

        section("Configuration")
        lines.append("Selected model: \(selectedModel.id)")
        // Which providers hold a key, never the keys. Whether a key exists is
        // exactly the fact a diagnosis needs; its value never is.
        for provider in JudgeProvider.allCases {
            let configured = configuredProviders.contains(provider)
            lines.append(
                "\(provider.rawValue.padding(toLength: 15, withPad: " ", startingAt: 0))"
                    + (configured ? "key present" : "no key")
            )
        }
        lines.append("Cached verdicts: \(cachedVerdicts)")

        section("Usage")
        if let usage {
            lines.append("Today:           \(usage.usedToday) of \(usage.dailyLimit)")
            lines.append("Lifetime calls:  \(usage.lifetimeCalls)")
            lines.append("Cache hits:      \(usage.lifetimeCacheHits)")
            lines.append("Cache hit rate:  \(Int(usage.cacheHitRate * 100))%")
            if let until = usage.coolingDownUntil {
                lines.append("Cooling down until \(ISO8601DateFormatter().string(from: until))")
            }
        } else {
            lines.append("No usage recorded.")
        }

        section("Health")
        if let health {
            lines.append(health.headline)
            if let duration = health.durationLabel {
                lines.append("Typical response: \(duration)")
            }
            if let failure = health.mostCommonFailure {
                lines.append("Most common failure: \(failure.rawValue)")
                if let remedy = failure.remedy {
                    lines.append("Suggested: \(remedy)")
                }
            }
        } else {
            lines.append("No comparisons recorded.")
        }

        section("Recent activity")
        if diagnostics.isEmpty {
            lines.append("None.")
        } else {
            lines.append("time                 outcome          judge                 duration")
            for entry in diagnostics {
                let time = ISO8601DateFormatter().string(from: entry.at)
                let outcome = entry.outcome.rawValue
                    .padding(toLength: 16, withPad: " ", startingAt: 0)
                let judge = entry.judgeId.padding(toLength: 21, withPad: " ", startingAt: 0)
                let duration = entry.duration.map { String(format: "%.2fs", $0) } ?? "-"
                lines.append("\(time) \(outcome) \(judge) \(duration)")
                // The provider's own message, which is where a real cause
                // usually is. Truncated because some providers return a wall.
                if let detail = entry.detail, !detail.isEmpty {
                    lines.append("    \(detail.prefix(200))")
                }
            }
        }

        section("Agreement")
        if let agreement, agreement.total > 0 {
            lines.append(agreement.headline)
            lines.append("Claimed a change none was seen: \(agreement.falseChange)")
            lines.append("Missed a change that was seen:  \(agreement.missedChange)")
            lines.append("Disagreed about direction:      \(agreement.inverted)")
        } else {
            lines.append("No readings recorded.")
        }

        section("Deliberately excluded")
        for item in excluded {
            lines.append("- \(item)")
        }

        return Contents(text: lines.joined(separator: "\n"), generatedAt: generatedAt)
    }

    /// Stated in the bundle itself, so a reader knows what is absent rather
    /// than wondering whether it was collected and hidden.
    static let excluded: [String] = [
        "Photographs, and anything derived from them",
        "API keys, in full or in part",
        "Your account identifier, name, or email",
        "Verdict contents — evidence and confounds are the model quoting your photo",
        "Face targets, check-in history, and Body scans",
    ]

    /// Patterns that must never appear in a bundle. Used by the tests, and
    /// available to any future field added here.
    static func containsLikelySecret(_ text: String) -> Bool {
        // Long unbroken alphanumeric runs are what API keys look like, and what
        // base64 image data looks like. Either in a support bundle is a bug.
        let pattern = "[A-Za-z0-9_\\-]{32,}"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        let range = NSRange(text.startIndex..., in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }
}

/// Minimal share-sheet bridge for the support file.
///
/// Named with the `Judge` prefix because the Body module has its own
/// (`BodyExportShareSheet`) and two types called `ShareSheet` in one target is
/// a compile error.
struct JudgeShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension Bundle {
    var shortVersion: String {
        let short = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(short) (\(build))"
    }
}
