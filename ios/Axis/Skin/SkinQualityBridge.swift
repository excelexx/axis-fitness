import Foundation

/// Which skin sign depends on which measurand.
///
/// Lives in `Skin/` rather than `Quality/` deliberately. `Quality/` knows about
/// rasters and defects and nothing about what this product measures — it would
/// work unchanged for a body or a hair surface — and giving it a dependency on
/// `SkinSign` would invert that. The join belongs on the side that owns the
/// domain vocabulary.
///
/// `QualityImpact` reasons in measurands — pigmentation, erythema, lines — and
/// the skin pipeline reports in `SkinSign`s, which are product-facing and
/// coarser: "Reactivity" is not one measurement, it is an inference over
/// several. This file is the join, and it is a separate file so the join is
/// visible and arguable rather than buried in a switch inside the pipeline.
///
/// ## The rule for reading this
///
/// A sign is suppressed when **every** measurand it depends on was blocked. Not
/// when any was — several signs draw on three or four measurands and degrade
/// gracefully when one is missing, and suppressing on `any` would blank most of
/// the screen for a single hard shadow.
///
/// That is the permissive choice, and it is the right one here for the same
/// reason `QualityGate` is permissive: `brownfield/reports/CONSUMER_REFRAME.md`
/// puts a partial answer above a friction event. The protection against
/// over-reporting is not this file — it is `SkinSigns`' coverage term, which
/// multiplies rather than averages, so a sign measured from one of four inputs
/// already carries a low confidence and is already withheld by the floor.
///
/// This file is the coarser backstop for the case coverage cannot see: a
/// measurand that *was* measured, from a frame that could not support it.
enum SkinQualityBridge {

    /// The measurands each sign is read from.
    ///
    /// PROVENANCE: `[inference]` throughout, from reading what each sign's
    /// drivers are in `SkinSigns`. Not validated against anything.
    static func measurands(for sign: SkinSign) -> Set<QualityMeasure.Measurand> {
        switch sign {
        case .oiliness:
            return [.sebum]
        case .dryness:
            return [.texture, .sebum]
        case .dehydration:
            return [.texture, .lines]
        case .redness:
            return [.erythema]
        case .sensitivity:
            // Reactivity is read from *patchiness* of colour rather than its
            // level, so it needs both the colour channels and the spatial
            // structure to be trustworthy.
            return [.erythema, .pigmentation, .spots]
        case .breakouts:
            return [.spots, .erythema]
        case .pores:
            return [.pores]
        case .unevenTone:
            return [.pigmentation, .spots]
        case .darkCircles:
            return [.darkCircles, .pigmentation]
        case .eyeBags:
            // Under-eye swelling is a shading measurement, so it needs relief
            // as well as tone.
            return [.darkCircles, .texture, .lines]
        case .foreheadLines, .crowsFeet, .smileLines:
            return [.lines]
        case .firmness:
            return [.firmness, .lines, .texture]
        }
    }

    /// Signs that cannot be reported from a set of quality reports.
    ///
    /// Takes every frame in a capture set, because the pipeline merges across
    /// frames: a measurand blocked in the front frame but readable in a
    /// three-quarter one was still measured. Union, not intersection.
    static func blockedSigns(given reports: [QualityReport]) -> Set<SkinSign> {
        let assessed = reports.filter { !$0.isUnassessed }
        // No assessment is not the same as everything blocked. An unassessed
        // capture asserts nothing, and treating it as a block would blank the
        // screen for every reading taken before this gate existed.
        guard !assessed.isEmpty else { return [] }

        var readable = Set<QualityMeasure.Measurand>()
        for report in assessed { readable.formUnion(report.readableMeasurands) }

        return Set(SkinSign.allCases.filter { sign in
            let needed = measurands(for: sign)
            guard !needed.isEmpty else { return false }
            return needed.isDisjoint(with: readable)
        })
    }

    /// The defect most responsible for a suppression, for the explanation shown
    /// beside the gap.
    ///
    /// The worst finding across the set rather than a per-sign attribution: a
    /// person needs one sentence about their photo, not a per-measurement
    /// forensic account, and the finding ordering in `QualityReport` already
    /// puts the most specific and most actionable defect first.
    static func primaryCause(in reports: [QualityReport]) -> QualityMeasure.Defect? {
        reports
            .filter { !$0.isUnassessed }
            .flatMap(\.activeFindings)
            .filter { $0.severity == .disqualifying }
            .sorted { $0.defect.remedyPriority < $1.defect.remedyPriority }
            .first?
            .defect
    }
}
