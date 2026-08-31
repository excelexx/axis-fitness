import Foundation

/// The policy: given a report, what should happen to the capture?
///
/// Separated from `QualityReport` because the report is a *measurement* and
/// this is a *product decision*. They change for different reasons and at
/// different rates — a threshold moves when the study reports, this file moves
/// when someone decides how much friction the app will spend.
///
/// ## The reframe this file is written under
///
/// `brownfield/reports/CONSUMER_REFRAME.md` vetoed the scientific-rigour
/// ordering: low friction beats directional correctness beats believability
/// beats exact accuracy. A gate that blocks captures is friction, and friction
/// is the thing the reframe protects most jealously.
///
/// So the default policy is **not** "reject bad captures". It is:
///
/// 1. Accept almost everything.
/// 2. Report only what the frame can support, silently narrowing scope.
/// 3. Ask for a retake only when *nothing* is readable, or when one small,
///    obviously-fixable thing is wrong.
///
/// Point 2 is the one that needs the impact map. Without it the only available
/// policies are "accept and report nonsense" or "reject", and the reframe
/// forbids the second while honesty forbids the first.
enum QualityGate {

    /// What to do with the frame.
    enum Decision: Equatable, Sendable {
        /// Use it, report everything.
        case accept
        /// Use it, but report only the listed measurands.
        case acceptNarrowed(readable: Set<QualityMeasure.Measurand>)
        /// Ask for another, with one specific reason.
        case retake(reason: QualityMeasure.Defect)

        var allowsCapture: Bool {
            if case .retake = self { return false }
            return true
        }
    }

    /// How aggressive the gate is.
    struct Policy: Sendable, Equatable {
        /// Ask for a retake when nothing at all is readable.
        var retakeWhenUnusable: Bool
        /// Ask for a retake when a *disqualifying* defect has a remedy the
        /// person can act on immediately, even if some measurands survive.
        var retakeOnActionableDisqualifier: Bool
        /// Measurands the product refuses to narrow away silently. If one of
        /// these is blocked, the gate asks for a retake rather than quietly
        /// dropping it.
        var protected: Set<QualityMeasure.Measurand>

        /// The shipping default.
        ///
        /// `protected` is empty on purpose. Every candidate for it —
        /// pigmentation is the obvious one — would convert a narrowing into a
        /// retake, and the reframe's whole point is that a partial answer beats
        /// a friction event. The field exists because that is a product call
        /// someone may want to make later, not because it should be made now.
        static let standard = Policy(
            retakeWhenUnusable: true,
            retakeOnActionableDisqualifier: true,
            protected: []
        )

        /// Never blocks. For a first capture, where any friction is likely to
        /// lose the person entirely and a narrow reading is better than none.
        static let permissive = Policy(
            retakeWhenUnusable: true,
            retakeOnActionableDisqualifier: false,
            protected: []
        )

        /// For the longitudinal path, where a bad frame contaminates a series
        /// rather than a single reading.
        ///
        /// This is the one place stricter is right: `longitudinalChange` is
        /// invalidated by nearly every defect in the impact map, so protecting
        /// it means a re-measurement capture is held to a real standard while a
        /// casual one is not.
        static let longitudinal = Policy(
            retakeWhenUnusable: true,
            retakeOnActionableDisqualifier: true,
            protected: [.longitudinalChange]
        )
    }

    /// Defects whose remedy a person can act on in the next few seconds.
    ///
    /// Asking for a retake is only reasonable when the retake is likely to be
    /// better. "Move somewhere brighter" qualifies. Sensor noise on an old
    /// phone in a dim room does not — the next frame will be just as noisy, and
    /// asking again is a loop the person can only escape by giving up.
    static let actionable: Set<QualityMeasure.Defect> = [
        .noFace, .multipleFaces, .faceCropped, .faceTooSmall, .posed,
        .defocused, .motionBlurred, .highlightClipped, .hardShadow,
        .screenCapture,
    ]

    static func decide(
        _ report: QualityReport,
        policy: Policy = .standard
    ) -> Decision {
        // An unassessed report asserts nothing, so it cannot justify blocking.
        if report.isUnassessed { return .accept }

        let active = report.activeFindings

        if policy.retakeWhenUnusable && report.isUnusable {
            if let worst = active.first {
                return .retake(reason: worst.defect)
            }
            return .accept
        }

        let blocked = report.blockedMeasurands

        if !policy.protected.isEmpty && !policy.protected.isDisjoint(with: blocked) {
            if let culprit = active.first(where: { finding in
                finding.severity == .disqualifying
                    && !QualityImpact.invalidated(by: finding.defect)
                        .isDisjoint(with: policy.protected)
            }) {
                return .retake(reason: culprit.defect)
            }
        }

        if policy.retakeOnActionableDisqualifier {
            if let culprit = active.first(where: {
                $0.severity == .disqualifying && actionable.contains($0.defect)
            }) {
                return .retake(reason: culprit.defect)
            }
        }

        if blocked.isEmpty { return .accept }
        return .acceptNarrowed(readable: report.readableMeasurands)
    }

    /// The sentence shown to the person, or nil when nothing needs saying.
    ///
    /// A narrowed accept says nothing at capture time. The person did not do
    /// anything wrong and there is nothing for them to fix; the place to
    /// disclose a narrowed reading is next to the reading itself, where the
    /// absence is visible and the explanation is relevant. Saying it here would
    /// be friction that buys nothing.
    static func message(for decision: Decision) -> String? {
        switch decision {
        case .accept, .acceptNarrowed:
            return nil
        case .retake(let reason):
            return reason.remedy
        }
    }
}
