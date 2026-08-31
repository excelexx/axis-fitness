import Foundation

/// Which measurands each defect invalidates.
///
/// This file is the reason the module produces defects instead of a score, and
/// it is the only place the mapping lives. If a reading is being suppressed and
/// it should not be, or is surviving and should not, the bug is here.
///
/// ## The rule the table follows
///
/// A defect invalidates a measurand when the defect can produce, on its own, a
/// change in that measurand comparable to a real one. That is a deliberately
/// strict test and it is not the same as "makes the image worse".
///
/// Worked example — highlight clipping and pigmentation. Blown highlights
/// obviously degrade a photograph. But `SkinColor` derives pigmentation from
/// the *median* of unclipped face pixels in Lab, so 3% of pixels pinned at 255
/// shifts the median by far less than a real tanning change. Pigmentation
/// therefore survives marginal highlight clipping, and the table says so.
/// Sebum does not survive it, because `SkinRaster.minimumChannel` measures the
/// specular lift directly and clipping *is* a specular lift the sensor could
/// not record.
///
/// Getting this wrong in the permissive direction reports numbers that are not
/// there. Getting it wrong in the strict direction refuses to report numbers
/// that are. The first is worse, so where the argument is genuinely balanced
/// the table suppresses.
///
/// ## Status
///
/// PROVENANCE: `[inference]` throughout. Each row is an argument from how the
/// corresponding detector works, and **no row has been validated against a
/// measured change in repeatability**. `QualityCalibration` is the instrument
/// for that and its reading is `NOT MEASURED`. The rows are written here rather
/// than scattered through the detectors precisely so that the study can correct
/// them in one place.
enum QualityImpact {

    typealias Measurand = QualityMeasure.Measurand
    typealias Defect = QualityMeasure.Defect

    /// Measurands a *disqualifying* instance of this defect makes unreadable.
    static func invalidated(by defect: Defect) -> Set<Measurand> {
        switch defect {

        case .noFace, .multipleFaces, .screenCapture:
            // Nothing was measured, or nothing was measured *of this person*.
            return Set(Measurand.allCases)

        case .faceCropped:
            // Region polygons run off the frame. Which ones is unknowable
            // without checking each, so everything regional goes.
            return Set(Measurand.allCases)

        case .defocused:
            // Everything that reads relief or a discrete feature. Colour
            // survives: an out-of-focus face still has the right average
            // colour, because defocus is a low-pass and a mean is too.
            return [.lines, .pores, .texture, .spots, .firmness,
                    .darkCircles, .longitudinalChange]

        case .motionBlurred:
            // As defocus, plus symmetry: directional blur removes detail on one
            // axis, so a left-right comparison sees an artefact aligned with
            // the motion rather than with the person.
            return [.lines, .pores, .texture, .spots, .firmness,
                    .darkCircles, .symmetry, .longitudinalChange]

        case .highlightClipped:
            // Sebum first — a clipped pixel is an unrecorded specular lift.
            // Erythema too, because it is a log-ratio with red on top and a
            // pinned red channel makes it a constant. Texture and lines go
            // because a clipped patch has zero gradient inside it, which reads
            // as perfectly smooth skin.
            return [.sebum, .erythema, .texture, .lines,
                    .spots, .longitudinalChange]

        case .shadowClipped:
            // Crushed shadows destroy everything that lives in the dark end:
            // under-eye darkness is *measured* there, and pores and lines are
            // read from micro-shadow.
            return [.darkCircles, .pores, .lines, .texture,
                    .pigmentation, .longitudinalChange]

        case .flatDynamicRange:
            // Relief measurement is shading measurement. No shading, no relief.
            // Colour is unaffected — flat light is good for colour, which is
            // why a ring-light selfie flatters and cannot be scored for lines.
            return [.lines, .pores, .texture, .firmness]

        case .unevenIllumination:
            // Symmetry dies outright: a left-right difference under side light
            // measures the lamp. Regional pigmentation and erythema comparisons
            // go with it. Local texture survives, since it is differential and
            // a smooth ramp has no high-frequency content.
            return [.symmetry, .pigmentation, .erythema,
                    .darkCircles, .longitudinalChange]

        case .hardShadow:
            // Worse than uneven light: a luminance step across skin is
            // indistinguishable from a pigment boundary, so the spot and
            // pigmentation detectors will find structure that is not there.
            return [.symmetry, .pigmentation, .erythema, .spots,
                    .darkCircles, .lines, .longitudinalChange]

        case .strongColourCast:
            // Everything chromatic. Relief is monochrome and survives.
            return [.pigmentation, .erythema, .spots,
                    .darkCircles, .longitudinalChange]

        case .noisy:
            // Noise is the repeatability defect. Every detector that thresholds
            // on a multiple of local noise returns an unstable count under it,
            // and comparing an unstable count to a previous one is the worst
            // case of all.
            return [.pores, .spots, .texture, .lines, .longitudinalChange]

        case .faceTooSmall:
            // Pixel-scale thresholds silently under-report. Colour is
            // scale-free and survives.
            return [.pores, .texture, .lines, .spots, .longitudinalChange]

        case .posed:
            // Region polygons sample the wrong anatomy, and any left-right
            // comparison is between a foreshortened side and a square-on one.
            return [.symmetry, .lines, .pores, .texture, .darkCircles,
                    .firmness, .longitudinalChange]
        }
    }

    /// Measurands a *marginal* instance widens uncertainty on without
    /// invalidating.
    ///
    /// Same set as the disqualifying case by default. Overridden only where a
    /// marginal instance genuinely has a smaller footprint rather than a
    /// weaker one — the distinction being whether the defect degrades a
    /// measurand gracefully or destroys it at some point.
    static func degraded(by defect: Defect) -> Set<Measurand> {
        switch defect {
        case .highlightClipped:
            // Below the disqualifying fraction the clipped area is a nose-tip
            // highlight, which the median-based colour statistics absorb.
            return [.sebum, .texture, .longitudinalChange]
        case .shadowClipped:
            return [.darkCircles, .pores, .longitudinalChange]
        case .unevenIllumination:
            return [.symmetry, .longitudinalChange]
        case .noisy:
            return [.pores, .spots, .longitudinalChange]
        case .faceTooSmall:
            return [.pores, .texture, .longitudinalChange]
        case .posed:
            return [.symmetry, .longitudinalChange]
        default:
            return invalidated(by: defect)
        }
    }

    /// Resolve a set of findings into per-measurand status.
    ///
    /// A measurand is unreadable if *any* finding invalidates it, and degraded
    /// if any degrades it. Worst case wins — there is no averaging here,
    /// because two independent defects do not cancel.
    static func resolve(
        _ findings: [QualityMeasure.Finding]
    ) -> [Measurand: QualityMeasure.Severity] {
        var status: [Measurand: QualityMeasure.Severity] = [:]
        for measurand in Measurand.allCases { status[measurand] = QualityMeasure.Severity.none }

        for finding in findings {
            switch finding.severity {
            case .none:
                continue
            case .marginal:
                for measurand in degraded(by: finding.defect) {
                    status[measurand] = max(status[measurand] ?? .none, .marginal)
                }
            case .disqualifying:
                for measurand in invalidated(by: finding.defect) {
                    status[measurand] = .disqualifying
                }
            }
        }
        return status
    }

    /// Measurands that survive a set of findings well enough to report.
    static func readable(_ findings: [QualityMeasure.Finding]) -> Set<Measurand> {
        let status = resolve(findings)
        return Set(status.filter { $0.value < .disqualifying }.map(\.key))
    }
}
