import Foundation

enum BodyComparisonReason: String, Codable, Hashable {
    case needsSecondSession
    case missingRequestedView
    case captureQualityUnavailable
    case captureQualityRejected
    case differentCaptureKind
    case differentAcquisitionRoute
    case differentDeviceClass
    case incompatibleAnalysisVersion
    case noValidatedMetrics
    case minimumDetectableChangeNotEstablished

    var guidance: String {
        switch self {
        case .needsSecondSession:
            "Add another check-in to compare with your baseline."
        case .missingRequestedView:
            "The same view was not captured in both check-ins."
        case .captureQualityUnavailable:
            "One check-in predates the current quality gate. Use the photos visually or make a new scan."
        case .captureQualityRejected:
            "One check-in did not pass its saved capture-quality gate."
        case .differentCaptureKind:
            "These check-ins used different capture sets. Numeric change is withheld."
        case .differentAcquisitionRoute:
            "These check-ins used different camera or depth routes. Photo comparison is still available."
        case .differentDeviceClass:
            "These check-ins came from different device classes. Photo comparison is still available."
        case .incompatibleAnalysisVersion:
            "The analysis versions are not directly comparable. Reanalysis is required before showing change."
        case .noValidatedMetrics:
            "No Body measurement has passed route-specific validation yet."
        case .minimumDetectableChangeNotEstablished:
            "Measurement noise has not been established, so Axis will not label a numeric change as progress."
        }
    }
}

enum BodyComparisonReleaseState: String, Codable, Hashable {
    /// Same-view source photos can be inspected without implying measurement.
    case visualOnly
    /// Reserved for metrics that pass validation and have an established MDC.
    case numericChangeEligible
    case unavailable
}

struct BodyComparableMetricPair: Codable, Hashable, Identifiable {
    let metricID: BodyAnalysisMetricID
    let baseline: BodyAnalyzedMetric
    let latest: BodyAnalyzedMetric

    var id: String { metricID.rawValue }
}

struct BodyComparisonSummary: Codable, Hashable {
    let baselineSessionID: UUID?
    let latestSessionID: UUID?
    let orientation: BodyOrientation
    let interval: TimeInterval?
    let releaseState: BodyComparisonReleaseState
    let reasons: [BodyComparisonReason]
    let compatibleMetrics: [BodyComparableMetricPair]

    var primaryGuidance: String {
        reasons.first?.guidance ?? "Photo comparison is ready."
    }
}

enum BodyComparisonEngine {
    /// Chooses a same-view baseline while preferring the same capture kind,
    /// acquisition route, and hardware class. It never treats the oldest and
    /// newest photos as numerically comparable by date alone.
    static func summary(
        sessions: [BodyScanSession],
        orientation: BodyOrientation
    ) -> BodyComparisonSummary {
        let available = sessions
            .filter { $0.frame(for: orientation) != nil }
            .sorted { $0.createdAt > $1.createdAt }

        guard let latest = available.first else {
            return BodyComparisonSummary(
                baselineSessionID: nil,
                latestSessionID: nil,
                orientation: orientation,
                interval: nil,
                releaseState: .unavailable,
                reasons: [.missingRequestedView],
                compatibleMetrics: []
            )
        }

        let earlier = Array(available.dropFirst())
        guard !earlier.isEmpty else {
            return BodyComparisonSummary(
                baselineSessionID: nil,
                latestSessionID: latest.id,
                orientation: orientation,
                interval: nil,
                releaseState: .visualOnly,
                reasons: [.needsSecondSession],
                compatibleMetrics: []
            )
        }

        let baseline = earlier.last(where: {
            $0.kind == latest.kind
                && $0.route == latest.route
                && deviceClassesMatch($0, latest)
        }) ?? earlier.last!

        var reasons = sourceCompatibilityReasons(
            baseline: baseline,
            latest: latest,
            orientation: orientation
        )
        let metricPairs = compatibleMetricPairs(baseline: baseline, latest: latest)

        if metricPairs.isEmpty {
            reasons.append(.noValidatedMetrics)
        } else {
            // A passed accuracy claim is not enough to label longitudinal
            // movement. The route-specific minimum detectable change must also
            // come from the validation study; the current registry has none.
            reasons.append(.minimumDetectableChangeNotEstablished)
        }

        reasons = deduplicated(reasons)
        return BodyComparisonSummary(
            baselineSessionID: baseline.id,
            latestSessionID: latest.id,
            orientation: orientation,
            interval: latest.createdAt.timeIntervalSince(baseline.createdAt),
            releaseState: .visualOnly,
            reasons: reasons,
            compatibleMetrics: metricPairs
        )
    }

    private static func sourceCompatibilityReasons(
        baseline: BodyScanSession,
        latest: BodyScanSession,
        orientation: BodyOrientation
    ) -> [BodyComparisonReason] {
        var reasons: [BodyComparisonReason] = []
        guard let baselineFrame = baseline.frame(for: orientation),
              let latestFrame = latest.frame(for: orientation) else {
            return [.missingRequestedView]
        }

        for quality in [baselineFrame.quality, latestFrame.quality] {
            guard let quality, quality.analysisSucceeded else {
                reasons.append(.captureQualityUnavailable)
                continue
            }
            if quality.blocksAcceptance {
                reasons.append(.captureQualityRejected)
            }
        }
        if baseline.kind != latest.kind { reasons.append(.differentCaptureKind) }
        if baseline.route != latest.route { reasons.append(.differentAcquisitionRoute) }
        if !deviceClassesMatch(baseline, latest) { reasons.append(.differentDeviceClass) }

        if let baselineVersion = baseline.analysis?.provenance.algorithmVersion,
           let latestVersion = latest.analysis?.provenance.algorithmVersion,
           baselineVersion != latestVersion {
            reasons.append(.incompatibleAnalysisVersion)
        }
        return reasons
    }

    private static func compatibleMetricPairs(
        baseline: BodyScanSession,
        latest: BodyScanSession
    ) -> [BodyComparableMetricPair] {
        guard baseline.route == latest.route,
              baseline.kind == latest.kind,
              let baselineAnalysis = baseline.analysis,
              let latestAnalysis = latest.analysis,
              baselineAnalysis.provenance.algorithmIdentifier
                == latestAnalysis.provenance.algorithmIdentifier,
              baselineAnalysis.provenance.algorithmVersion
                == latestAnalysis.provenance.algorithmVersion else { return [] }

        let latestByID = Dictionary(
            latestAnalysis.eligibleEstimates.map { ($0.metricID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return baselineAnalysis.eligibleEstimates.compactMap { baselineMetric in
            guard let latestMetric = latestByID[baselineMetric.metricID],
                  latestMetric.metricDefinitionVersion == baselineMetric.metricDefinitionVersion,
                  latestMetric.candidate?.unit == baselineMetric.candidate?.unit,
                  latestMetric.candidate?.estimateKind == baselineMetric.candidate?.estimateKind
            else { return nil }
            return BodyComparableMetricPair(
                metricID: baselineMetric.metricID,
                baseline: baselineMetric,
                latest: latestMetric
            )
        }
    }

    private static func deviceClassesMatch(
        _ lhs: BodyScanSession,
        _ rhs: BodyScanSession
    ) -> Bool {
        guard let left = lhs.captureDeviceIdentifier,
              let right = rhs.captureDeviceIdentifier else { return true }
        return left == right
    }

    private static func deduplicated(
        _ reasons: [BodyComparisonReason]
    ) -> [BodyComparisonReason] {
        var seen: Set<BodyComparisonReason> = []
        return reasons.filter { seen.insert($0).inserted }
    }
}
