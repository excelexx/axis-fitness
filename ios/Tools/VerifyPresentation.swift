import Foundation

// Behaviour checks for difference magnification and reference distributions.
//
// One thing dominates here. The corpus's warning about magnification is that it
// "amplifies registration error and artefacts just as happily as it amplifies
// signal -- it must be gated on a passing negative-control check, or it becomes
// a hallucination engine". A hallucination engine is a fair description, and it
// would be a *convincing* one, which is worse than a wrong number. So the gate
// is driven from every direction: drifted control, no control, unusable frame,
// poor alignment, ephemeral target.

@main
struct VerifyPresentation {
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
        func section(_ title: String) { print("\n\(title)") }

        let epoch = Date(timeIntervalSince1970: 0)
        let clean = QualityReport(
            findings: [], statistics: [:], workingEdge: 448, assessedAt: epoch)
        let unusable = QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .noFace, severity: .disqualifying,
                value: 0, threshold: 1, metric: "synthetic")],
            statistics: [:], workingEdge: 448, assessedAt: epoch)

        let width = 32, height = 32
        let flat = [Double](repeating: 128, count: width * height)
        // A small, spatially coherent change -- the marginal case this exists for.
        var nudged = flat
        for index in 0..<nudged.count where index % 7 == 0 { nudged[index] += 1.2 }
        // A large one, standing in for gross misalignment.
        var wild = flat
        for index in 0..<wild.count { wild[index] += Double(index % 40) }

        func prepare(
            _ second: [Double],
            control: ControlDrift.Verdict = .stable(drift: 0.01),
            quality: QualityReport? = nil,
            stationarity: Stationarity = .globalShape,
            noiseFloor: Double = 0.5
        ) -> Result<DifferenceMagnification.Prepared, DifferenceMagnification.Refusal> {
            DifferenceMagnification.prepare(
                first: flat, second: second, width: width, height: height,
                stationarity: stationarity, quality: quality ?? clean,
                control: control, noiseFloor: noiseFloor)
        }

        // MARK: - The gate

        section("Magnification gate — without it this is a convincing hallucination engine")

        if case .success = prepare(nudged) {
            check("a well-controlled, well-aligned pair is magnified", true)
        } else {
            check("a well-controlled pair is magnified", false, "\(prepare(nudged))")
        }

        for (label, verdict, expected) in [
            ("a drifted control", ControlDrift.Verdict.drifted(by: 0.5, threshold: 0.15),
             DifferenceMagnification.Refusal.controlDrifted),
            ("no baseline", .noBaseline, .noControl),
            ("an unassessable control", .notAssessable, .noControl),
        ] {
            if case .failure(let refusal) = prepare(nudged, control: verdict) {
                check("\(label) produces no image at all", refusal == expected,
                      "\(refusal)")
            } else {
                check("\(label) produces no image at all", false)
            }
        }

        if case .failure(let refusal) = prepare(nudged, quality: unusable) {
            check("an unusable frame is refused", refusal == .frameUnusable)
        } else {
            check("an unusable frame is refused", false)
        }

        if case .failure(let refusal) = prepare(nudged, stationarity: .ephemeral) {
            check("an ephemeral target is refused", refusal == .ephemeralTarget)
        } else {
            check("an ephemeral target is refused", false)
        }

        if case .failure(let refusal) = prepare(wild, noiseFloor: 0.5) {
            check("a grossly misaligned pair is refused", refusal == .alignmentTooPoor,
                  "\(refusal)")
        } else {
            check("a grossly misaligned pair is refused", false)
        }

        if case .failure(let refusal) = DifferenceMagnification.prepare(
            first: flat, second: Array(flat.dropLast()), width: width, height: height,
            stationarity: .globalShape, quality: clean,
            control: .stable(drift: 0), noiseFloor: 0.5) {
            check("mismatched dimensions are refused", refusal == .dimensionMismatch)
        } else {
            check("mismatched dimensions are refused", false)
        }

        for refusal in [DifferenceMagnification.Refusal.controlDrifted, .noControl,
                        .frameUnusable, .alignmentTooPoor, .dimensionMismatch,
                        .ephemeralTarget] {
            check("\(refusal.rawValue) explains itself", refusal.explanation.count > 20)
        }

        // MARK: - Gain

        section("Gain — worse alignment earns less amplification, not more")

        // The instinct is the opposite: a subtle change wants more
        // amplification. It is exactly wrong -- a poorly aligned pair has more
        // artefact to amplify.
        let tight = DifferenceMagnification.Alignment(
            residual: 0.5, noiseFloor: 0.5, sampleCount: 1024)
        let loose = DifferenceMagnification.Alignment(
            residual: 2.5, noiseFloor: 0.5, sampleCount: 1024)
        check("a tightly aligned pair earns more gain than a loose one",
              DifferenceMagnification.gain(for: tight)
                > DifferenceMagnification.gain(for: loose),
              "\(DifferenceMagnification.gain(for: tight)) vs \(DifferenceMagnification.gain(for: loose))")
        check("gain never exceeds the cap",
              DifferenceMagnification.gain(for: tight)
                <= DifferenceMagnification.maximumGain)
        check("gain is never below 1 for a usable pair",
              DifferenceMagnification.gain(for: loose) >= 1)
        check("an unusable alignment earns zero gain",
              DifferenceMagnification.gain(for: DifferenceMagnification.Alignment(
                residual: 100, noiseFloor: 0.5, sampleCount: 1024)) == 0)

        if case .success(let prepared) = prepare(nudged) {
            check("the difference is actually amplified",
                  prepared.difference.map(abs).max() ?? 0 > 1.2)
            check("the gain is recorded", prepared.gain > 1)
            // No claim about direction or magnitude -- that is the entire point
            // of choosing an image over a number for a marginal effect.
            check("the caption says it is a picture, not a measurement",
                  prepared.caption.contains("not a measurement"))
            check("the caption states the exaggeration factor",
                  prepared.caption.contains("×"))
        }

        // MARK: - When to use it

        section("Appropriateness — the marginal set, and only that")

        let marginal = QuestionCorpus.all.filter {
            DifferenceMagnification.isAppropriate(for: $0)
        }
        check("magnification is offered for a substantial share of the corpus",
              marginal.count > 30, "\(marginal.count)")
        check("never for an undetectable question",
              !marginal.contains { $0.signalToNoise == .undetectable })
        check("never for a detectable one — that deserves the number",
              !marginal.contains { $0.signalToNoise == .detectable })
        check("never for an ephemeral target",
              !marginal.contains { $0.stationarity == .ephemeral })

        // MARK: - References

        section("Reference distributions — and the one that would be dishonest")

        // The finding, not an omission: the corpus catalogued no population
        // distribution for any measurand in this product.
        check("this build ships no population reference",
              ReferenceDistribution.available.isEmpty)

        let personal = ReferenceDistribution.personalReference(
            (0..<40).compactMap { index in
                Observation(
                    id: "o\(index)",
                    measurand: Measurand(
                        property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
                        unit: .ratio, stationarity: .globalShape),
                    quantity: Quantity(Double(index), .ratio, uncertainty: .standard(0.1)),
                    provenance: MeasurementProvenance(
                        deviceModel: "d", osVersion: "o", appVersion: "a",
                        weightsHash: "w", capturedAt: epoch, localHour: 10))
            },
            unit: .ratio)
        check("a person's own history is a valid reference", personal != nil)
        check("and it selects on nothing, because it is one person",
              personal?.isSelfSelected == false)

        if case .percentile(let p, _, _) = ReferenceDistribution.percentile(
            of: Quantity(20, .ratio, uncertainty: .unknown), in: personal) {
            check("a mid value lands near the middle", abs(p - 0.5) < 0.06,
                  String(format: "%.3f", p))
        } else {
            check("a percentile is computed", false)
        }
        if case .percentile(let p, _, _) = ReferenceDistribution.percentile(
            of: Quantity(0, .ratio, uncertainty: .unknown), in: personal) {
            check("the lowest value lands near zero", p < 0.05, String(format: "%.3f", p))
        }

        check("a small reference refuses rather than guessing",
              {
                  if case .referenceTooSmall = ReferenceDistribution.percentile(
                    of: Quantity(1, .ratio, uncertainty: .unknown),
                    in: ReferenceDistribution.Reference(
                        label: "tiny", values: [1, 2, 3], unit: .ratio,
                        isSelfSelected: false, source: "test")) { return true }
                  return false
              }())
        check("no reference gives noReference",
              ReferenceDistribution.percentile(
                of: Quantity(1, .ratio, uncertainty: .unknown), in: nil) == .noReference)
        check("mismatched units give incommensurable",
              ReferenceDistribution.percentile(
                of: Quantity(1, .millimetre, uncertainty: .unknown), in: personal)
                == .incommensurable)

        // Nothing is shown when a percentile cannot be computed. Saying "we do
        // not have enough to compare" on a results screen is noise.
        check("an uncomputable percentile shows nothing",
              ReferenceDistribution.Verdict.noReference.sentence == nil
                && ReferenceDistribution.Verdict.referenceTooSmall(have: 3, need: 20)
                    .sentence == nil)

        // A percentile against app users is a real number about the wrong
        // population, and the sentence has to say so.
        let selfSelected = ReferenceDistribution.Reference(
            label: "other Axis users", values: (0..<40).map(Double.init),
            unit: .ratio, isSelfSelected: true, source: "app users")
        check("a self-selected reference says so in the sentence",
              ReferenceDistribution.percentile(
                of: Quantity(35, .ratio, uncertainty: .unknown), in: selfSelected)
                .sentence?.contains("not a cross-section") == true)

        // MARK: - Buckets

        section("Buckets")

        check("bucketing needs one more label than bound",
              ReferenceDistribution.bucket(1, bounds: [2], labels: ["low", "high"]) == "low"
                && ReferenceDistribution.bucket(3, bounds: [2], labels: ["low", "high"]) == "high")
        check("a mismatched label count refuses",
              ReferenceDistribution.bucket(1, bounds: [2], labels: ["only"]) == nil)
        check("the photonumeric scale has five bands",
              ReferenceDistribution.photonumericLabels.count == 5)
        check("grade 0 is none",
              ReferenceDistribution.photonumericBucket(0) == "none")
        check("grade 4 is marked",
              ReferenceDistribution.photonumericBucket(4) == "marked")
        check("grade 2 is mild",
              ReferenceDistribution.photonumericBucket(2) == "mild",
              "\(String(describing: ReferenceDistribution.photonumericBucket(2)))")

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
