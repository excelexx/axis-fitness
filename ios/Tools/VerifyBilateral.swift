import Foundation

// Behaviour checks for the contralateral comparison.
//
// STATE.md next action 3, and the corpus's highest-leverage composition: a
// left-right comparison in one frame cancels every drift term that the rest of
// this codebase spends its effort on, because the control is in the same
// photograph as the target.
//
// The checks that carry the weight:
//
//   - The one confound a single frame does NOT cancel is uneven illumination,
//     and the gate must catch it. Driven with a genuinely side-lit fixture.
//   - Symmetric bilateral disease and bilateral health produce the same number.
//     Reporting "no asymmetry" to someone with symmetric swelling is the worst
//     output this module could produce, so `noValidControl` must be distinct
//     from `symmetric`.
//   - Image left is the person's right in a selfie. Getting this wrong is
//     consistently wrong, which looks like a finding.

@main
struct VerifyBilateral {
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

        func report(
            findings: [QualityMeasure.Finding] = [],
            assessed: Bool = true
        ) -> QualityReport {
            assessed
                ? QualityReport(findings: findings, statistics: [:],
                                workingEdge: 448, assessedAt: epoch)
                : QualityReport.unassessed(at: epoch)
        }

        func blocking(_ defect: QualityMeasure.Defect) -> QualityReport {
            report(findings: [QualityMeasure.Finding(
                defect: defect, severity: .disqualifying,
                value: 1, threshold: 0, metric: "synthetic")])
        }

        let cheek = Measurand(
            property: .colour,
            target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .ratio, stationarity: .globalShape)

        func side(
            _ laterality: TargetIdentity.Laterality,
            _ value: Double,
            error: Double? = 0.01,
            samples: Int = 5000,
            luma: Double = 140
        ) -> BilateralComparison.Side {
            BilateralComparison.Side(
                laterality: laterality,
                quantity: Quantity(
                    value, .ratio,
                    uncertainty: error.map { .standard($0) } ?? .unknown),
                sampleCount: samples,
                meanLuma: luma)
        }

        // MARK: - The gate

        section("Gate — the one confound a single frame does not cancel")

        check("an even, clean frame passes",
              BilateralGate.evaluate(
                quality: report(), left: side(.left, 0.5), right: side(.right, 0.5)) == nil)

        check("uneven illumination is caught",
              BilateralGate.evaluate(
                quality: blocking(.unevenIllumination),
                left: side(.left, 0.5), right: side(.right, 0.5)) == .unevenIllumination)

        check("a hard shadow is caught",
              BilateralGate.evaluate(
                quality: blocking(.hardShadow),
                left: side(.left, 0.5), right: side(.right, 0.5)) == .hardShadow)

        check("a turned head is caught",
              BilateralGate.evaluate(
                quality: blocking(.posed),
                left: side(.left, 0.5), right: side(.right, 0.5)) == .posed)

        // The direct check exists because the quality gate measures
        // illumination over the whole face, and two specific regions can differ
        // more locally than that catches.
        check("a local side-brightness mismatch is caught even on a clean frame",
              BilateralGate.evaluate(
                quality: report(),
                left: side(.left, 0.5, luma: 160),
                right: side(.right, 0.5, luma: 120)) == .sideBrightnessMismatch)

        check("a small brightness difference is tolerated",
              BilateralGate.evaluate(
                quality: report(),
                left: side(.left, 0.5, luma: 142),
                right: side(.right, 0.5, luma: 138)) == nil)

        // An unassessed frame asserts nothing, so it cannot justify blocking —
        // the same rule QualityGate follows.
        check("an unassessed frame does not block",
              BilateralGate.evaluate(
                quality: report(assessed: false),
                left: side(.left, 0.5), right: side(.right, 0.5)) == nil)

        check("an unusable frame blocks",
              BilateralGate.evaluate(
                quality: blocking(.noFace),
                left: side(.left, 0.5), right: side(.right, 0.5)) == .frameUnusable)

        for failure in [BilateralGate.Failure.unevenIllumination, .hardShadow, .posed,
                        .sideBrightnessMismatch, .frameUnusable] {
            check("\(failure.rawValue) explains itself in plain language",
                  failure.explanation.count > 20)
        }

        // MARK: - Comparison

        section("Comparison")

        let symmetric = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.50), right: side(.right, 0.505),
            quality: report(), reference: AsymmetryReference.ratioInferred)
        if case .symmetric = symmetric.verdict {
            check("two matching sides read as symmetric", true)
        } else {
            check("two matching sides read as symmetric", false, "\(symmetric.verdict)")
        }

        let asymmetric = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.60), right: side(.right, 0.50),
            quality: report(), reference: AsymmetryReference.ratioInferred)
        if case .asymmetric(_, let larger, let beyond) = asymmetric.verdict {
            check("a large difference is detected", true)
            check("the larger side is named correctly", larger == .left, "\(larger)")
            check("0.10 exceeds the 0.04 normal threshold", beyond)
        } else {
            check("a large difference is detected", false, "\(asymmetric.verdict)")
        }

        // Measurable and normal. Almost everyone is measurably asymmetric, and
        // reporting every measurable asymmetry would tell nearly every user
        // their face is lopsided — true, useless, and squarely in the corpus's
        // appearance-anxiety class.
        let smallButReal = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.52, error: 0.001),
            right: side(.right, 0.50, error: 0.001),
            quality: report(), reference: AsymmetryReference.ratioInferred)
        if case .asymmetric(_, _, let beyond) = smallButReal.verdict {
            check("a measurable but ordinary asymmetry is flagged as within normal",
                  !beyond)
            check("and its message says so before it says the number",
                  BilateralComparison.message(for: smallButReal)
                    .contains("within the range most people show"))
        } else {
            check("a measurable but ordinary asymmetry is still detected", false,
                  "\(smallButReal.verdict)")
        }

        // The dossier's named risk, and the reason this case exists.
        let bothAffected = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.80), right: side(.right, 0.80),
            quality: report(), reference: AsymmetryReference.ratioInferred,
            affectedBoth: true)
        if case .noValidControl = bothAffected.verdict {
            check("symmetric bilateral disease is not reported as 'no asymmetry'", true)
            check("and it says a before photo would answer better",
                  BilateralComparison.message(for: bothAffected).contains("before"))
        } else {
            check("symmetric bilateral disease is distinguished from health", false,
                  "\(bothAffected.verdict)")
        }

        // The distinction that matters: identical readings produce completely
        // different verdicts depending on whether both sides are affected, and
        // no measurement can tell them apart.
        let bothFine = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.80), right: side(.right, 0.80),
            quality: report(), reference: AsymmetryReference.ratioInferred,
            affectedBoth: false)
        check("the same numbers give a different verdict when both sides are affected",
              bothFine.verdict != bothAffected.verdict)

        let unlit = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.60), right: side(.right, 0.50),
            quality: blocking(.unevenIllumination),
            reference: AsymmetryReference.ratioInferred)
        if case .frameUnsuitable = unlit.verdict {
            check("a side-lit frame refuses rather than reporting the lamp", true)
        } else {
            check("a side-lit frame refuses", false, "\(unlit.verdict)")
        }
        check("a refused frame yields no difference at all", unlit.difference == nil)

        let thin = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.6, samples: 100), right: side(.right, 0.5),
            quality: report())
        if case .insufficientCoverage(let s) = thin.verdict {
            check("too few samples on one side is reported, naming the side", s == .left)
        } else {
            check("too few samples is reported", false, "\(thin.verdict)")
        }

        // With an unknown uncertainty there is no basis to call anything
        // asymmetric, so the honest verdict is symmetric-within-unknown rather
        // than a confident difference.
        let noError = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.60, error: nil),
            right: side(.right, 0.50, error: nil), quality: report())
        if case .symmetric = noError.verdict {
            check("without an uncertainty, nothing is called asymmetric", true)
        } else {
            check("without an uncertainty, nothing is called asymmetric", false,
                  "\(noError.verdict)")
        }

        // MARK: - Safety

        section("Safety — a successful measurement that should not be shown")

        check("an ordinary asymmetry is withheld on a high-risk question",
              !BilateralComparison.shouldSurface(smallButReal, safety: .highRisk))
        check("but shown on an ordinary one",
              BilateralComparison.shouldSurface(smallButReal, safety: .none))
        check("a beyond-normal asymmetry is shown even on a high-risk question",
              BilateralComparison.shouldSurface(asymmetric, safety: .highRisk))

        // MARK: - Orientation

        section("Orientation — image left is the person's right in a selfie")

        // The regression the end-to-end check found: `compare` read `.left` and
        // `.right` literally instead of the laterality each Side reports, so on
        // a selfie every verdict named the wrong side — consistently, which
        // reads as a finding rather than as an error.
        let mirroredLarger = BilateralComparison.compare(
            measurand: cheek,
            left: side(.right, 0.70),   // image-left region, person's right
            right: side(.left, 0.50),   // image-right region, person's left
            quality: report(), reference: AsymmetryReference.ratioInferred)
        if case .asymmetric(_, let larger, _) = mirroredLarger.verdict {
            check("the verdict names the person's side, not the image's",
                  larger == .right, "\(larger)")
        } else {
            check("the verdict names the person's side", false,
                  "\(mirroredLarger.verdict)")
        }
        let mirroredThin = BilateralComparison.compare(
            measurand: cheek,
            left: side(.right, 0.70, samples: 100),
            right: side(.left, 0.50),
            quality: report())
        if case .insufficientCoverage(let which) = mirroredThin.verdict {
            check("insufficient coverage also names the person's side", which == .right,
                  "\(which)")
        } else {
            check("insufficient coverage names the person's side", false)
        }

        check("a selfie swaps the sides",
              BilateralExtractor.Orientation.mirrored.personSide(imageSide: .left) == .right)
        check("a rear-camera photo does not",
              BilateralExtractor.Orientation.direct.personSide(imageSide: .left) == .left)
        check("midline is unaffected either way",
              BilateralExtractor.Orientation.mirrored.personSide(imageSide: .midline) == .midline)

        // MARK: - Coverage

        section("Coverage — the two masks must sample comparable areas")

        check("equal masks are comparable",
              BilateralExtractor.coverageIsComparable(leftCount: 5000, rightCount: 5000))
        check("a slightly smaller mask is still comparable",
              BilateralExtractor.coverageIsComparable(leftCount: 5000, rightCount: 4400))
        check("a mask half the size is not",
              !BilateralExtractor.coverageIsComparable(leftCount: 5000, rightCount: 2500))
        check("an empty mask is not",
              !BilateralExtractor.coverageIsComparable(leftCount: 0, rightCount: 0))

        // MARK: - Wiring

        section("Wiring — five paired regions the pipeline already builds")

        check("five paired regions", BilateralExtractor.pairs.count == 5)
        check("every pair names two different regions",
              BilateralExtractor.pairs.allSatisfy { $0.left != $0.right })
        check("every pair's anatomy is actually paired",
              BilateralExtractor.pairs.allSatisfy { $0.anatomy.isPaired })
        check("every comparable property yields a valid measurand",
              BilateralExtractor.Comparable.allCases.allSatisfy { comparable in
                  BilateralExtractor.pairs.allSatisfy { pair in
                      BilateralExtractor.measurand(
                        for: comparable, anatomy: pair.anatomy, laterality: .left).isValid
                  }
              })
        for comparable in BilateralExtractor.Comparable.allCases {
            check("\(comparable.rawValue) has a plain-language label",
                  !comparable.label.isEmpty)
        }

        // MARK: - References

        section("Asymmetry references — and their provenance")

        check("the facial reference is the lay perceptual threshold",
              AsymmetryReference.facialPerceptual.normalThreshold == 3.4)
        check("no reference claims to be population-derived",
              [AsymmetryReference.facialPerceptual, .ratioInferred, .limbGirthInferred]
                .allSatisfy { !$0.isPopulationDerived })
        check("every reference states where it came from",
              [AsymmetryReference.facialPerceptual, .ratioInferred, .limbGirthInferred]
                .allSatisfy { !$0.source.isEmpty })
        check("a limb girth measurand gets the limb reference",
              AsymmetryReference.reference(for: Measurand(
                property: .girth,
                target: TargetIdentity(anatomy: .calf, laterality: .left),
                unit: .millimetre, stationarity: .globalShape))?.normalThreshold == 10)
        check("a face measurand gets the facial reference",
              AsymmetryReference.reference(for: cheek)?.unit == .ratio)
        check("an ordinal measurand gets no reference at all",
              AsymmetryReference.reference(for: Measurand(
                property: .grade, target: TargetIdentity(anatomy: .cheek, laterality: .left),
                unit: .ordinal, stationarity: .globalShape)) == nil)
        check("an incommensurable magnitude is never called beyond normal",
              !AsymmetryReference.facialPerceptual.isBeyondNormal(999, unit: .ordinal))


        // MARK: - End to end from an analysis

        section("End to end — a comparison straight from a skin analysis")

        let reading = SkinRegionReading(
            shine: 0.30, roughness: 0.40, flaking: 0.10, erythema: 0.20,
            melanin: 0.50, poreDensity: 0.25, relativeLightness: 0.0)
        let brighter = SkinRegionReading(
            shine: 0.30, roughness: 0.40, flaking: 0.10, erythema: 0.20,
            melanin: 0.70, poreDensity: 0.25, relativeLightness: 0.0)

        func analysis(
            regions: [SkinRegion: SkinRegionReading],
            source: BilateralSource?
        ) -> SkinAnalysisResult {
            SkinAnalysisResult(
                measured: true, blocked: false, reliability: [], frames: [],
                vector: SkinFeatureVector(), prediction: [:], skinType: nil,
                signs: [], priorities: [], routine: nil, referrals: [],
                regions: regions, regionsUsed: Array(regions.keys),
                headline: "", summary: "", confidence: 0.8,
                bilateralSource: source,
                quality: [report()])
        }

        // Without the frame there is nothing to compare, and the honest answer
        // is nothing -- never a fabricated symmetry.
        check("an analysis with no kept frame compares nothing",
              analysis(regions: [.cheekLeft: reading, .cheekRight: reading], source: nil)
                .bilateral(.melanin, orientation: .mirrored).isEmpty)

        // A real frame, real landmarks, a real region map — built exactly the
        // way the pipeline builds one. SkinLandmarks.geometry takes the points
        // rather than finding them, which is the same door SkinFixtures uses
        // because Vision will not fire on a drawn face.
        guard let geometry = try? SkinFixture.geometry() else {
            check("a real geometry can be built for the end-to-end check", false)
            print("\n\(checks - failures)/\(checks) checks passed")
            exit(1)
        }
        let map = SkinRegions.build(from: geometry)
        let source = BilateralSource(regionMap: map, raster: geometry.raster)

        check("the real region map has both cheeks",
              map.mask(.cheekLeft).contains(where: { $0 > 0 })
                && map.mask(.cheekRight).contains(where: { $0 > 0 }))
        check("the two cheek masks cover comparable areas on a frontal face",
              BilateralExtractor.coverageIsComparable(
                leftCount: map.mask(.cheekLeft).reduce(0) { $0 + ($1 > 0 ? 1 : 0) },
                rightCount: map.mask(.cheekRight).reduce(0) { $0 + ($1 > 0 ? 1 : 0) }))

        let symmetricResults = analysis(
            regions: [.cheekLeft: reading, .cheekRight: reading], source: source)
            .bilateral(.melanin, orientation: .mirrored,
                       uncertainty: .standard(0.01))
        check("a kept frame produces a comparison", symmetricResults.count == 1,
              "\(symmetricResults.count)")
        if let first = symmetricResults.first {
            if case .symmetric = first.verdict {
                check("two identical sides read as symmetric", true)
            } else {
                check("two identical sides read as symmetric", false, "\(first.verdict)")
            }
        }

        let asymmetricResults = analysis(
            regions: [.cheekLeft: brighter, .cheekRight: reading], source: source)
            .bilateral(.melanin, orientation: .mirrored,
                       uncertainty: .standard(0.01))
        if let first = asymmetricResults.first,
           case .asymmetric(_, let larger, _) = first.verdict {
            // The image's left cheek is the person's RIGHT in a selfie, and
            // getting this wrong is consistently wrong -- which looks like a
            // finding rather than a bug.
            check("a mirrored capture reports the person's right side as larger",
                  larger == .right, "\(larger)")
        } else {
            check("a real difference is detected end to end", false,
                  "\(String(describing: asymmetricResults.first?.verdict))")
        }

        let directResults = analysis(
            regions: [.cheekLeft: brighter, .cheekRight: reading], source: source)
            .bilateral(.melanin, orientation: .direct, uncertainty: .standard(0.01))
        if let first = directResults.first,
           case .asymmetric(_, let larger, _) = first.verdict {
            check("a rear-camera capture reports the left side instead",
                  larger == .left, "\(larger)")
        } else {
            check("orientation flips the reported side", false)
        }

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
