import Foundation

/// Everything the gate learned about one frame.
///
/// `Codable` because a report is worth storing alongside the capture it
/// describes. `brownfield/STATE.md` has repeatedly found the same failure in
/// this repository — an instrument that ships and never has its reading taken —
/// and the defence is that the readings persist by default rather than on
/// request. A stored report is what makes `QualityCalibration` possible later
/// without asking anyone to run anything at capture time.
struct QualityReport: Codable, Sendable, Equatable {

    /// Every finding, including the clean ones that were checked and passed.
    let findings: [QualityMeasure.Finding]

    /// Per-measurand status after resolving all findings through `QualityImpact`.
    let measurandStatus: [QualityMeasure.Measurand: QualityMeasure.Severity]

    /// The raw statistics, kept so a report can be re-thresholded later.
    ///
    /// This is the field that makes the thresholds correctable. When the
    /// repeatability study finally reports, it needs the *statistics* from past
    /// captures, not the verdicts those statistics produced under the old
    /// thresholds. Storing only the verdict would make every historical capture
    /// useless for calibration.
    let statistics: [String: Double]

    /// Working resolution the measurements were taken at, since almost every
    /// threshold is scale-dependent.
    let workingEdge: Int

    /// When the frame was assessed.
    let assessedAt: Date

    init(
        findings: [QualityMeasure.Finding],
        statistics: [String: Double],
        workingEdge: Int,
        assessedAt: Date
    ) {
        self.findings = findings
        self.measurandStatus = QualityImpact.resolve(findings)
        self.statistics = statistics
        self.workingEdge = workingEdge
        self.assessedAt = assessedAt
    }

    // MARK: - Derived

    /// Findings that actually fired, worst first.
    var activeFindings: [QualityMeasure.Finding] {
        findings
            .filter { $0.severity > .none }
            .sorted { lhs, rhs in
                // Severity first — a disqualifying defect always outranks a
                // marginal one. Within a severity, the most specific and most
                // actionable remedy wins; see `Defect.remedyPriority`.
                if lhs.severity != rhs.severity { return lhs.severity > rhs.severity }
                if lhs.defect.remedyPriority != rhs.defect.remedyPriority {
                    return lhs.defect.remedyPriority < rhs.defect.remedyPriority
                }
                return lhs.defect.rawValue < rhs.defect.rawValue
            }
    }

    var worstSeverity: QualityMeasure.Severity {
        activeFindings.first?.severity ?? .none
    }

    /// Measurands that can be reported from this frame.
    var readableMeasurands: Set<QualityMeasure.Measurand> {
        Set(measurandStatus.filter { $0.value < .disqualifying }.map(\.key))
    }

    /// Measurands that can be reported but with widened uncertainty.
    var degradedMeasurands: Set<QualityMeasure.Measurand> {
        Set(measurandStatus.filter { $0.value == .marginal }.map(\.key))
    }

    var blockedMeasurands: Set<QualityMeasure.Measurand> {
        Set(measurandStatus.filter { $0.value == .disqualifying }.map(\.key))
    }

    /// True when nothing at all can be reported.
    var isUnusable: Bool {
        readableMeasurands.isEmpty
    }

    /// The single most important thing to tell the person, if anything.
    ///
    /// One message, not a list. A person handed four simultaneous complaints
    /// fixes none of them; handed the worst one, they fix it and the next
    /// capture either passes or surfaces the next problem.
    var primaryRemedy: String? {
        activeFindings.first.map(\.defect.remedy)
    }

    /// A multi-line diagnostics dump. Not user-facing.
    var debugDescription: String {
        var lines = ["QualityReport @\(workingEdge)px"]
        if activeFindings.isEmpty {
            lines.append("  no defects")
        } else {
            for finding in activeFindings { lines.append("  " + finding.debugLine) }
        }
        let blocked = blockedMeasurands.map(\.rawValue).sorted()
        let degraded = degradedMeasurands.map(\.rawValue).sorted()
        lines.append("  blocked:  " + (blocked.isEmpty ? "none" : blocked.joined(separator: ", ")))
        lines.append("  degraded: " + (degraded.isEmpty ? "none" : degraded.joined(separator: ", ")))
        return lines.joined(separator: "\n")
    }

    // MARK: - Codable

    /// `measurandStatus` is derived, so it is not encoded — it is recomputed
    /// from `findings` on decode. Encoding it would let a decoded report
    /// disagree with `QualityImpact` after the table is corrected, which is
    /// exactly the drift this design is meant to prevent.
    private enum CodingKeys: String, CodingKey {
        case findings, statistics, workingEdge, assessedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let findings = try container.decode([QualityMeasure.Finding].self, forKey: .findings)
        self.findings = findings
        self.measurandStatus = QualityImpact.resolve(findings)
        self.statistics = try container.decodeIfPresent(
            [String: Double].self, forKey: .statistics) ?? [:]
        self.workingEdge = try container.decodeIfPresent(
            Int.self, forKey: .workingEdge) ?? SkinRaster.workingEdge
        self.assessedAt = try container.decodeIfPresent(
            Date.self, forKey: .assessedAt) ?? Date(timeIntervalSince1970: 0)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(findings, forKey: .findings)
        try container.encode(statistics, forKey: .statistics)
        try container.encode(workingEdge, forKey: .workingEdge)
        try container.encode(assessedAt, forKey: .assessedAt)
    }

    /// An empty report, for a frame that was never assessed.
    ///
    /// Distinct from a clean one: this asserts nothing. Callers must not read
    /// it as "no defects found", and `isUnassessed` is how they tell.
    static func unassessed(at date: Date) -> QualityReport {
        QualityReport(findings: [], statistics: [:], workingEdge: 0, assessedAt: date)
    }

    var isUnassessed: Bool { workingEdge == 0 }
}
