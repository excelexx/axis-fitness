import Foundation
import UIKit

enum TargetGoal: String, Codable {
    case increase, decrease, unspecified
}

/// A broad, user-selected kind of Face focus.
///
/// The stored raw values are deliberately stable and separate from the
/// user-facing labels so copy can evolve without changing persisted data.
enum FaceTrackingCategory: String, Codable, CaseIterable, Identifiable {
    case acne
    case inflammation
    case redness
    case texture
    case underEye
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .acne: return "Acne"
        case .inflammation: return "Inflammation"
        case .redness: return "Redness"
        case .texture: return "Texture"
        case .underEye: return "Under-eye"
        case .custom: return "Custom"
        }
    }
}

/// Where a photograph came from.
///
/// This is not bookkeeping. A camera capture and a library import travel
/// different image pipelines — different processing, different compression
/// history, often a different device entirely — and mixing them in one series
/// puts a step in the data that looks exactly like a change in the subject.
/// Recording it is what lets a later reader segment the series instead of
/// reporting straight through the step.
enum CaptureSource: String, Codable {
    case camera
    case photoLibrary
    case restored
}

/// What produced this capture, recorded at the moment it was taken.
///
/// None of this is used yet. It is here because it cannot be added
/// retroactively: an OS update, a new phone or a switched lens changes the
/// photometric output of the camera with no signal in the image itself, and
/// without a record of what the capture chain was, a step in the trend is
/// indistinguishable from a step in the subject. The corpus
/// (`brownfield/reports/RECOMMENDED_STACK.md` §8) is emphatic that these
/// fields must land before there is history to migrate, which is now.
struct CaptureProvenance: Codable, Equatable {
    /// Hardware identifier, e.g. `iPhone17,1` — not the marketing name, which
    /// is not stable and cannot be resolved offline.
    var deviceModel: String
    /// e.g. `18.4`.
    var systemVersion: String
    /// App marketing version and build, e.g. `0.1.0 (3)`.
    var appVersion: String
    var source: CaptureSource
    /// `front` or `back` when the camera took it; nil for an import.
    var cameraPosition: String?

    static func current(source: CaptureSource, cameraPosition: String? = nil) -> CaptureProvenance {
        CaptureProvenance(
            deviceModel: hardwareIdentifier,
            systemVersion: UIDevice.current.systemVersion,
            appVersion: bundleVersion,
            source: source,
            cameraPosition: cameraPosition
        )
    }

    /// `uname` rather than `UIDevice.model`, which returns a flat "iPhone" for
    /// every handset ever made and so cannot distinguish the phone change this
    /// field exists to catch. Under the Simulator the host reports its own
    /// architecture, so the simulated device is read from the environment.
    private static var hardwareIdentifier: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return "Simulator:\(simulated)"
        }
        var info = utsname()
        uname(&info)
        // Copied out first: taking a pointer to `info.machine` while also
        // reading its size is an overlapping access to the same stored
        // property, which Swift's exclusivity checking rejects.
        let machine = info.machine
        return withUnsafePointer(to: machine) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: machine)) {
                String(validatingCString: $0) ?? "unknown"
            }
        }
    }

    private static var bundleVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

/// What comparability measured about a check-in's pair, kept for calibration.
/// See `Comparability.swift` for why these thresholds are loose on purpose.
struct CaptureMetrics: Codable, Equatable {
    var framingRatio: Double
    var brightnessDelta: Double
    var blocked: Bool
    var warned: Bool
}

struct FaceTarget: Codable, Identifiable, Equatable {
    var id: String
    var label: String
    var goal: TargetGoal
    var createdAt: Date
    var cadenceDays: Int?
    /// Optional so targets saved by older builds continue to decode and can
    /// be categorized the next time the user edits them.
    var category: FaceTrackingCategory? = nil
}

struct FaceCheckIn: Codable, Identifiable, Equatable {
    var id: String
    var targetId: String
    var seq: Int
    var at: Date
    var blobId: String
    var metrics: CaptureMetrics?
    var verdict: Verdict?
    var judgeId: String?
    var error: String?

    /// What the capture chain was. See `CaptureProvenance`.
    var provenance: CaptureProvenance?

    /// Which check-in this one was actually judged against.
    ///
    /// Previously implicit — always the baseline — and therefore unrecorded,
    /// which made a verdict unattributable to the pair that produced it. See
    /// `Template.swift` for why the reference is no longer always the first
    /// photograph.
    var referenceId: String?

    /// Which reference era this verdict belongs to.
    ///
    /// Verdicts measured against different references are not on the same
    /// scale, so pooling them into one trend would compare distances from two
    /// different origins. The epoch increments whenever the reference changes,
    /// and the trend pools within an epoch. Nil on records written before this
    /// existed, which are all one implicit epoch.
    var referenceEpoch: Int?

    /// Fraction of this photograph that is skin, measured at capture.
    ///
    /// An absolute property of the single image, unlike `metrics.framingRatio`
    /// which is a ratio against whatever it was paired with. `Template` needs
    /// an absolute descriptor to pick a central capture, so this is recorded
    /// once rather than recomputed by decrypting every photograph on every
    /// check-in.
    var skinFraction: Double?

    /// Every field above is optional so a vault or backup written by an older
    /// build — or by the web app — still decodes. Codable maps a missing key
    /// to nil rather than failing.
}

func newId(_ prefix: String) -> String {
    "\(prefix)_\(UUID().uuidString)"
}

func daysBetween(_ a: Date, _ b: Date) -> Int {
    max(0, Int((abs(b.timeIntervalSince(a)) / 86_400).rounded()))
}

/// Buckets and direction only, matching `face/store.ts` `describe()` — no
/// numbers, because a decimal here would imply a precision the judge has not
/// earned.
func describeVerdict(_ verdict: Verdict, label: String) -> String {
    let subject = label.trimmingCharacters(in: .whitespaces).isEmpty ? "This" : label
    switch verdict.direction {
    case .unclear: return "Not enough to go on for \(subject) yet."
    case .unchanged: return "No clear change in \(subject) yet."
    case .improved, .worse:
        let size: String
        switch verdict.magnitude {
        case .major: size = "clearly"
        case .noticeable: size = "noticeably"
        default: size = "slightly"
        }
        let word = verdict.direction == .improved ? "better" : "worse"
        return "\(subject) looks \(size) \(word) than your baseline."
    }
}
