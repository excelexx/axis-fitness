import Foundation

/// Reads the capture provenance that has been recorded since the beginning and
/// never consumed by anything.
///
/// `CaptureProvenance` records the hardware identifier, OS build, app version,
/// camera position and capture source on every check-in — deliberately, with a
/// doc comment explaining that a library import and a camera capture travel
/// different image pipelines, and that mixing them puts a step in the series
/// which looks exactly like a change in the subject. It has never been read.
///
/// **Why this is the strongest remaining defence.** Three runs of the bake-off
/// protocol measured eight acquisition confounds
/// (`brownfield/benchmarks/results/`). Two of them — device change (C6) and
/// time of day (C8) — could not be measured at all, because neither can be
/// rendered: both are properties of a real capture pipeline and a real clock.
///
/// And the third run showed the confound list will not catch them either. The
/// model's naming rate tracked visibility — 5/5 on a colour shift, 2/5 on a
/// JPEG-quality change — so it reports what it can see. A different phone is
/// not visible in the frame. **Provenance is the only signal that carries it.**
///
/// Deliberately advisory. A phone upgrade is not a reason to stop comparing
/// someone's face; it is a reason to say the series has a step in it.
enum JudgeProvenanceGuard {

    /// What differs between the reference capture and the new one.
    struct Difference: Equatable, Identifiable {
        enum Kind: String, Equatable {
            case device
            case captureSource
            case cameraPosition
            case systemVersion

            /// Ordered by how much the image pipeline actually changes. A
            /// different handset is a different sensor and a different
            /// processing stack; an OS update is a change to the same one.
            var severity: Int {
                switch self {
                case .device: 4
                case .captureSource: 3
                case .cameraPosition: 2
                case .systemVersion: 1
                }
            }
        }

        let kind: Kind
        let was: String
        let now: String

        var id: String { kind.rawValue }

        var sentence: String {
            switch kind {
            case .device:
                "These photos were taken on different phones (\(was) then \(now))."
            case .captureSource:
                "One was taken with the camera and one came from your photo library."
            case .cameraPosition:
                "One used the \(was) camera and one used the \(now) camera."
            case .systemVersion:
                "The phone's software changed between them (iOS \(was) then \(now))."
            }
        }
    }

    struct Assessment: Equatable {
        let differences: [Difference]

        var isEmpty: Bool { differences.isEmpty }

        /// The most consequential difference, which is what a one-line notice
        /// should lead with.
        var principal: Difference? {
            differences.max { $0.kind.severity < $1.kind.severity }
        }

        /// Whether the step is large enough that a verdict across it should be
        /// read as spanning two different instruments rather than one.
        ///
        /// A different handset or a switch between camera and library changes
        /// the image pipeline. An OS bump does not, on its own.
        var spansPipelines: Bool {
            differences.contains {
                $0.kind == .device || $0.kind == .captureSource || $0.kind == .cameraPosition
            }
        }

        var message: String? {
            guard let principal else { return nil }
            guard spansPipelines else {
                return principal.sentence
            }
            return """
                \(principal.sentence) Different pipelines process an image differently, \
                so part of any change you see here may be the phone rather than you.
                """
        }
    }

    /// Compares the reference capture against the new one.
    ///
    /// Returns an empty assessment when either is missing, rather than guessing.
    /// Records written before provenance existed have none, and treating their
    /// absence as a difference would flag every old series once.
    static func assess(
        reference: CaptureProvenance?,
        current: CaptureProvenance?
    ) -> Assessment {
        guard let reference, let current else { return Assessment(differences: []) }

        var differences: [Difference] = []

        if reference.deviceModel != current.deviceModel {
            differences.append(
                .init(kind: .device, was: reference.deviceModel, now: current.deviceModel)
            )
        }
        if reference.source != current.source {
            differences.append(
                .init(
                    kind: .captureSource,
                    was: reference.source.rawValue,
                    now: current.source.rawValue
                )
            )
        }
        // Only when both are known. An import has no camera position, and a
        // nil-versus-value comparison would double-report the source change
        // that has already been recorded above.
        if
            let was = reference.cameraPosition,
            let now = current.cameraPosition,
            was != now
        {
            differences.append(.init(kind: .cameraPosition, was: was, now: now))
        }
        if reference.systemVersion != current.systemVersion {
            differences.append(
                .init(
                    kind: .systemVersion,
                    was: reference.systemVersion,
                    now: current.systemVersion
                )
            )
        }

        return Assessment(differences: differences.sorted { $0.kind.severity > $1.kind.severity })
    }
}
