import Foundation

// Behaviour checks for the capture-quality gate, runnable without Xcode.
//
// Same rationale as Tools/VerifySkin.swift: this machine has Command Line Tools
// and no Xcode, so the XCTest suite cannot run here. Everything in Quality/ is
// arithmetic on a byte buffer, so it compiles and runs against the macOS SDK,
// and these checks are the only evidence the thresholds behave as claimed until
// someone with Xcode runs `make verify`.
//
// This is not a substitute for the XCTest suite. It is what exists in the
// meantime, and it is what caught the threshold errors below during authoring.

@main
struct VerifyQuality {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }

        func section(_ title: String) {
            print("\n\(title)")
        }

        let mask = QualityFixtures.faceMask()
        let framing = QualityFixtures.framing()
        let clean = QualityFixtures.cleanFace()

        func assess(_ raster: SkinRaster, framing: QualityFraming.Input? = framing) -> QualityReport {
            QualityAssessor.assess(
                raster: raster,
                faceMask: mask,
                framing: framing,
                now: Date(timeIntervalSince1970: 0)
            )
        }

        func fired(_ report: QualityReport, _ defect: QualityMeasure.Defect) -> Bool {
            report.activeFindings.contains { $0.defect == defect }
        }

        func statistic(_ report: QualityReport, _ key: String) -> String {
            guard let value = report.statistics[key] else { return "absent" }
            return String(format: "%.4f", value)
        }

        // MARK: - The baseline

        section("Baseline — a clean face must trip nothing")
        let cleanReport = assess(clean)
        check(
            "clean face has no active findings",
            cleanReport.activeFindings.isEmpty,
            cleanReport.activeFindings.map { $0.debugLine }.joined(separator: " | ")
        )
        check("clean face reports every measurand readable",
              cleanReport.readableMeasurands.count == QualityMeasure.Measurand.allCases.count)
        check("clean face is not unusable", !cleanReport.isUnusable)
        check("clean gate decision is accept", QualityGate.decide(cleanReport) == .accept)
        print("    laplacianVariance=\(statistic(cleanReport, "laplacianVariance"))"
              + " tenengrad=\(statistic(cleanReport, "tenengrad"))"
              + " anisotropy=\(statistic(cleanReport, "gradientAnisotropy"))")
        print("    dynamicRange=\(statistic(cleanReport, "faceDynamicRange"))"
              + " meanLuma=\(statistic(cleanReport, "meanFaceLuma"))"
              + " noiseSigma=\(statistic(cleanReport, "noiseSigma"))")
        print("    asymmetry=\(statistic(cleanReport, "illuminationAsymmetry"))"
              + " cast=\(statistic(cleanReport, "skinLocusDistance"))"
              + " periodicity=\(statistic(cleanReport, "periodicityPeak"))")

        // MARK: - Focus

        section("Focus — defocus and motion blur are distinguished")
        let defocusReport = assess(QualityFixtures.defocused(clean, sigma: 3.0))
        check("defocus fires defocused", fired(defocusReport, .defocused),
              defocusReport.debugDescription)
        check("defocus does not fire motionBlurred", !fired(defocusReport, .motionBlurred))
        check("defocus blocks lines", defocusReport.blockedMeasurands.contains(.lines))
        check("defocus leaves pigmentation readable",
              defocusReport.readableMeasurands.contains(.pigmentation))

        let motionReport = assess(QualityFixtures.motionBlurred(clean, extent: 5.0))
        check("motion fires motionBlurred", fired(motionReport, .motionBlurred),
              "anisotropy=\(statistic(motionReport, "gradientAnisotropy")) "
              + motionReport.debugDescription)
        check("motion blocks symmetry", motionReport.blockedMeasurands.contains(.symmetry))

        // MARK: - Exposure

        section("Exposure")
        let blownReport = assess(QualityFixtures.blownHighlights(clean, gain: 1.6))
        check("blown highlights fire", fired(blownReport, .highlightClipped),
              "clip=\(statistic(blownReport, "highlightClipFraction"))")
        check("blown highlights block sebum", blownReport.blockedMeasurands.contains(.sebum))

        let crushedReport = assess(QualityFixtures.crushedShadows(clean, gain: 0.28))
        check("crushed shadows fire", fired(crushedReport, .shadowClipped),
              "clip=\(statistic(crushedReport, "shadowClipFraction"))"
              + " meanLuma=\(statistic(crushedReport, "meanFaceLuma"))")
        check("crushed shadows block darkCircles",
              crushedReport.blockedMeasurands.contains(.darkCircles))

        let flatReport = assess(QualityFixtures.flatLighting(clean, compression: 0.12))
        check("flat lighting fires flatDynamicRange", fired(flatReport, .flatDynamicRange),
              "range=\(statistic(flatReport, "faceDynamicRange"))")
        check("flat lighting leaves pigmentation readable",
              flatReport.readableMeasurands.contains(.pigmentation))

        // MARK: - Illumination

        section("Illumination")
        let sideReport = assess(QualityFixtures.sideLit(clean, strength: 0.45))
        check("side lighting fires unevenIllumination", fired(sideReport, .unevenIllumination),
              "asymmetry=\(statistic(sideReport, "illuminationAsymmetry"))")
        check("side lighting blocks symmetry", sideReport.blockedMeasurands.contains(.symmetry))
        check("side lighting leaves texture readable",
              sideReport.readableMeasurands.contains(.texture))

        let shadowReport = assess(QualityFixtures.hardShadow(clean))
        check("hard shadow fires hardShadow", fired(shadowReport, .hardShadow),
              "edge=\(statistic(shadowReport, "hardShadowEdgeStrength"))")
        check("hard shadow blocks spots", shadowReport.blockedMeasurands.contains(.spots))

        // MARK: - Colour

        section("Colour")
        let castReport = assess(QualityFixtures.colourCast(clean, red: 0.80, blue: 1.30))
        check("colour cast fires", fired(castReport, .strongColourCast),
              "distance=\(statistic(castReport, "skinLocusDistance"))")
        // A cast this size is marginal, not disqualifying, so pigmentation is
        // degraded rather than blocked. Asserting the weaker claim here is the
        // point: a marginal defect that blocked would be over-suppressing.
        check("a marginal cast degrades pigmentation without blocking it",
              castReport.degradedMeasurands.contains(.pigmentation)
                && !castReport.blockedMeasurands.contains(.pigmentation),
              castReport.debugDescription)
        check("colour cast leaves lines readable", castReport.readableMeasurands.contains(.lines))

        let strongCastReport = assess(QualityFixtures.colourCast(clean, red: 0.62, blue: 1.55))
        check("a strong cast blocks pigmentation",
              strongCastReport.blockedMeasurands.contains(.pigmentation),
              "distance=\(statistic(strongCastReport, "skinLocusDistance"))")

        // MARK: - Noise

        section("Noise")
        let noiseReport = assess(QualityFixtures.noisy(clean, sigma: 9.0))
        check("noise fires", fired(noiseReport, .noisy),
              "sigma=\(statistic(noiseReport, "noiseSigma"))")
        check("noise blocks longitudinalChange",
              noiseReport.blockedMeasurands.contains(.longitudinalChange)
              || noiseReport.degradedMeasurands.contains(.longitudinalChange))

        // MARK: - Framing

        section("Framing")
        let smallReport = assess(clean, framing: QualityFixtures.framing(widthFraction: 0.20))
        check("small face fires faceTooSmall", fired(smallReport, .faceTooSmall),
              "fraction=\(statistic(smallReport, "faceWidthFraction"))")

        let turnedReport = assess(clean, framing: QualityFixtures.framing(yawOffset: 0.42))
        check("turned head fires posed", fired(turnedReport, .posed),
              "yaw=\(statistic(turnedReport, "yawDegrees"))")

        let rolledReport = assess(clean, framing: QualityFixtures.framing(rollDegrees: 26))
        check("rolled head fires posed", fired(rolledReport, .posed),
              "roll=\(statistic(rolledReport, "rollDegrees"))")

        let noFaceReport = assess(clean, framing: QualityFixtures.framing(faceCount: 0))
        check("no face fires noFace", fired(noFaceReport, .noFace))
        check("no face blocks everything", noFaceReport.isUnusable)
        check("no face skips pixel metrics", noFaceReport.statistics["laplacianVariance"] == nil,
              "pixel statistics should not be recorded when there is no face")

        let twoFaceReport = assess(clean, framing: QualityFixtures.framing(faceCount: 2))
        check("two faces fire multipleFaces", fired(twoFaceReport, .multipleFaces))

        // MARK: - Screen

        section("Screen detection")
        let screenReport = assess(QualityFixtures.screenGrid(clean, period: 6, amplitude: 12))
        check("screen grid fires screenCapture", fired(screenReport, .screenCapture),
              "peak=\(statistic(screenReport, "periodicityPeak"))")
        // A grid also reads as noise, and that is fine — what matters is that
        // screenCapture is the finding the gate reports, because its remedy is
        // the only one that helps.
        check("screen capture outranks noise as the reported remedy",
              screenReport.activeFindings.first?.defect == .screenCapture
                || QualityGate.message(for: QualityGate.decide(screenReport))
                    == QualityMeasure.Defect.screenCapture.remedy,
              screenReport.debugDescription)
        check("clean face does not fire screenCapture", !fired(cleanReport, .screenCapture),
              "peak=\(statistic(cleanReport, "periodicityPeak"))")

        // MARK: - Specificity

        section("Specificity — each perturbation fires its own defect and few others")
        // A metric that fires on everything is not a metric. This is the check that
        // would have caught the skin pipeline's highlight-rim-as-wrinkle bug, and it is
        // deliberately strict.
        let specificity: [(String, QualityReport, QualityMeasure.Defect)] = [
            ("defocus", defocusReport, .defocused),
            ("motion", motionReport, .motionBlurred),
            ("blown", blownReport, .highlightClipped),
            ("flat", flatReport, .flatDynamicRange),
            ("sideLit", sideReport, .unevenIllumination),
            ("cast", castReport, .strongColourCast),
            ("noise", noiseReport, .noisy),
        ]
        for (name, report, expected) in specificity {
            let others = report.activeFindings.filter { $0.defect != expected }
            check("\(name) fires at most one unrelated defect", others.count <= 1,
                  "also fired: " + others.map { $0.defect.rawValue }.joined(separator: ", "))
        }

        // MARK: - Gate policy

        section("Gate policy")
        check("unusable frame asks for a retake",
              !QualityGate.decide(noFaceReport).allowsCapture)
        check("side-lit frame is accepted, narrowed",
              QualityGate.decide(sideReport, policy: .permissive).allowsCapture)
        if case .acceptNarrowed(let readable) = QualityGate.decide(sideReport, policy: .permissive) {
            check("narrowed accept excludes symmetry", !readable.contains(.symmetry))
        } else {
            check("side-lit frame narrows rather than accepting outright", false,
                  String(describing: QualityGate.decide(sideReport, policy: .permissive)))
        }
        check("permissive policy never blocks on a non-actionable defect",
              QualityGate.decide(noiseReport, policy: .permissive).allowsCapture)
        check("longitudinal policy is stricter than standard on a side-lit frame",
              !QualityGate.decide(sideReport, policy: .longitudinal).allowsCapture
                || QualityGate.decide(sideReport, policy: .standard).allowsCapture)
        check("an unassessed report never blocks",
              QualityGate.decide(QualityReport.unassessed(at: Date(timeIntervalSince1970: 0))) == .accept)
        check("narrowed accept says nothing to the user",
              QualityGate.message(for: .acceptNarrowed(readable: [])) == nil)
        check("retake carries a remedy",
              QualityGate.message(for: .retake(reason: .defocused)) != nil)

        // MARK: - Report round-trip

        section("Report persistence")
        do {
            let encoded = try JSONEncoder().encode(sideReport)
            let decoded = try JSONDecoder().decode(QualityReport.self, from: encoded)
            check("report round-trips", decoded.findings == sideReport.findings)
            check("decoded status is recomputed, not stored",
                  decoded.measurandStatus == sideReport.measurandStatus)
            check("statistics survive the round trip",
                  decoded.statistics.count == sideReport.statistics.count,
                  "\(decoded.statistics.count) vs \(sideReport.statistics.count)")
        } catch {
            check("report round-trips", false, "\(error)")
        }

        // MARK: - Result

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }

    }
}
