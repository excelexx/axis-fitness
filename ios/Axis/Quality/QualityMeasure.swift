import Foundation

/// The vocabulary the capture-quality gate is written in.
///
/// This file imports Foundation and nothing else, for the reason `SkinRaster`
/// does: everything in `Quality/` below the camera is arithmetic on a byte
/// buffer, so it compiles and runs on a machine with no iOS SDK.
///
/// ## Why this module exists
///
/// `brownfield/STATE.md` has listed a capture-quality gate as unstarted work
/// through three revisions, and `brownfield/capabilities/skin/SKIN_ECOSYSTEM_2026.md`
/// §5 arrived at the same place from the literature: Gijsenij et al. 2011 finds
/// no colour-constancy algorithm wins across datasets, and the 2001 wrinkle
/// survey records that image-analysis wrinkle scores are exquisitely sensitive
/// to illumination *angle*. The synthetic fixture found the same thing
/// empirically when a specular rim was read as a wrinkle valley.
///
/// Three independent directions, one conclusion: **the quality of the capture
/// is upstream of every number the skin surface produces.**
///
/// ## The acceptance criterion, which is the whole design
///
/// From `STATE.md` item 3, and it is OFIQ's: *quality must predict measurement
/// repeatability, not image prettiness.*
///
/// That single sentence rules out the obvious implementation. A scalar
/// "quality: 82/100" is an aesthetic judgement wearing a number's clothes — it
/// cannot say which reading to distrust, so in practice it either blocks
/// captures that would have measured fine or passes captures that will not.
///
/// So this module does not produce a score. It produces **defects**, and every
/// defect names the measurands it invalidates. A frame with a hard shadow down
/// one cheek is a perfectly good frame for measuring pigmentation on the other
/// cheek, and a useless one for measuring skin tone symmetry. The gate is
/// allowed to say *"take this capture, but do not report firmness from it"*,
/// which a scalar cannot express.
///
/// This mirrors the fix already made in `SkinSigns`: coverage must **multiply**
/// the quality terms rather than sit beside them, because coverage is *whether*
/// there was a measurement and the rest is *how good*. A defect here is the
/// upstream half of the same idea — it is the reason coverage would be zero.
enum QualityMeasure {

    // MARK: - Measurands

    /// The things this app claims to measure, named so a defect can point at
    /// one. Kept deliberately close to `SkinSigns`' vocabulary; where the two
    /// drift apart, `QualityImpact` is the file that has to be corrected.
    enum Measurand: String, CaseIterable, Codable, Sendable {
        /// Constitutional pigmentation — ITA°, melanin index.
        case pigmentation
        /// Redness, vascular signs.
        case erythema
        /// Fine lines and wrinkle depth.
        case lines
        /// Pore visibility and count.
        case pores
        /// Sebum, shine, the specular film.
        case sebum
        /// Discrete spots, marks and blemishes.
        case spots
        /// Surface roughness and micro-relief.
        case texture
        /// Peri-orbital darkness.
        case darkCircles
        /// Apparent firmness, which is inferred rather than measured directly.
        case firmness
        /// Left-vs-right comparisons of any of the above.
        case symmetry
        /// Anything compared against a previous capture.
        case longitudinalChange

        var label: String {
            switch self {
            case .pigmentation:       return "Skin tone"
            case .erythema:           return "Redness"
            case .lines:              return "Fine lines"
            case .pores:              return "Pores"
            case .sebum:              return "Shine"
            case .spots:              return "Spots"
            case .texture:            return "Texture"
            case .darkCircles:        return "Under-eye"
            case .firmness:           return "Firmness"
            case .symmetry:           return "Left/right balance"
            case .longitudinalChange: return "Change over time"
            }
        }
    }

    // MARK: - Defects

    /// A named way a capture can be wrong.
    ///
    /// Each case is a *physical* description of the frame, never a verdict.
    /// "The frame is 40% clipped in the red channel" is a fact; "this photo is
    /// bad" is not, and the distinction is what lets `QualityImpact` reason
    /// about consequences instead of hard-coding them.
    enum Defect: String, CaseIterable, Codable, Sendable {
        /// Not enough high-frequency energy anywhere. Out of focus.
        case defocused
        /// High-frequency energy present but strongly directional. Camera shake
        /// or subject movement during exposure.
        case motionBlurred
        /// A meaningful fraction of pixels sit at 255 in one or more channels.
        case highlightClipped
        /// A meaningful fraction sit at 0.
        case shadowClipped
        /// Total dynamic range across the face is too small to resolve relief.
        case flatDynamicRange
        /// Illumination varies strongly and smoothly across the face — one side
        /// lit, one side not.
        case unevenIllumination
        /// A hard-edged shadow crosses the face.
        case hardShadow
        /// The illuminant is strongly coloured, beyond what the skin-locus
        /// correction is trusted to undo.
        case strongColourCast
        /// Sensor or ISP noise is high relative to the signal being measured.
        case noisy
        /// The face is too small in frame for the pixel-scale thresholds to hold.
        case faceTooSmall
        /// The face is clipped by the frame edge.
        case faceCropped
        /// Head rotation is beyond what the region geometry tolerates.
        case posed
        /// No face was found at all.
        case noFace
        /// More than one face was found and the subject is ambiguous.
        case multipleFaces
        /// The frame appears to be a photograph of a screen — moiré and a
        /// regular high-frequency grid.
        case screenCapture

        var label: String {
            switch self {
            case .defocused:          return "Out of focus"
            case .motionBlurred:      return "Motion blur"
            case .highlightClipped:   return "Blown highlights"
            case .shadowClipped:      return "Crushed shadows"
            case .flatDynamicRange:   return "Flat lighting"
            case .unevenIllumination: return "Uneven lighting"
            case .hardShadow:         return "Hard shadow"
            case .strongColourCast:   return "Colour cast"
            case .noisy:              return "Noisy"
            case .faceTooSmall:       return "Too far away"
            case .faceCropped:        return "Face cut off"
            case .posed:              return "Head turned"
            case .noFace:             return "No face found"
            case .multipleFaces:      return "More than one face"
            case .screenCapture:      return "Photo of a screen"
            }
        }

        /// Which remedy to show when several defects fire at once.
        ///
        /// Lower sorts first. Alphabetical order was the original behaviour and
        /// the fixture caught it: a photographed display fires both `noisy`
        /// (its pixel grid reads as 8.1 sigma of noise) and `screenCapture`,
        /// both disqualifying, and `"noisy" < "screenCapture"` — so the person
        /// was told *"it's quite dark here"* about a screenshot.
        ///
        /// The ordering below is by **how specific the diagnosis is and how
        /// well its remedy works**, not by how severe the defect is — severity
        /// is already the primary sort key. A defect whose remedy names the
        /// actual physical problem comes first; one whose remedy is a guess
        /// comes last. `noisy` is deliberately last of all: on an old phone in
        /// a dim room, the next frame will be just as noisy, so showing that
        /// remedy when any other applies sends the person into a loop.
        var remedyPriority: Int {
            switch self {
            case .noFace:            return 0
            case .multipleFaces:     return 1
            case .screenCapture:     return 2
            case .faceCropped:       return 3
            case .faceTooSmall:      return 4
            case .posed:             return 5
            case .hardShadow:        return 6
            case .highlightClipped:  return 7
            case .shadowClipped:     return 8
            case .unevenIllumination: return 9
            case .motionBlurred:     return 10
            case .defocused:         return 11
            case .strongColourCast:  return 12
            case .flatDynamicRange:  return 13
            case .noisy:             return 14
            }
        }

        /// What the person should physically do about it.
        ///
        /// Phrased as a redirect rather than a rejection, per `STATE.md` item 5.
        /// "Move somewhere brighter" is actionable; "quality too low" is not,
        /// and a person told the second thing will retake the identical frame.
        var remedy: String {
            switch self {
            case .defocused:          return "Hold still for a moment and let the camera focus."
            case .motionBlurred:      return "Rest your elbows on something and try again."
            case .highlightClipped:   return "Turn away from the bright light or move out of direct sun."
            case .shadowClipped:      return "Find somewhere brighter — a window works well."
            case .flatDynamicRange:   return "Face a window rather than a ceiling light."
            case .unevenIllumination: return "Turn so the light falls on both sides of your face."
            case .hardShadow:         return "Step out of direct sun into open shade."
            case .strongColourCast:   return "Daylight reads truest — coloured bulbs shift skin tone."
            case .noisy:              return "It's quite dark here. Somewhere brighter will read better."
            case .faceTooSmall:       return "Bring the phone a little closer."
            case .faceCropped:        return "Fit your whole face in the frame."
            case .posed:              return "Look straight at the camera."
            case .noFace:             return "Point the camera at your face."
            case .multipleFaces:      return "Just you in frame, please."
            case .screenCapture:      return "Take a photo of your face, not of a screen."
            }
        }
    }

    // MARK: - Severity

    /// How badly a defect is present.
    ///
    /// Three levels rather than a continuous score, because the gate's decision
    /// is discrete and an ordinal that maps onto it directly is easier to
    /// threshold honestly than a float that has to be binned later anyway.
    enum Severity: Int, Comparable, Codable, Sendable {
        /// Within the range the measurements were calibrated over.
        case none = 0
        /// Outside nominal, but the affected measurands remain readable with
        /// widened uncertainty.
        case marginal = 1
        /// The affected measurands cannot be read from this frame.
        case disqualifying = 2

        static func < (lhs: Severity, rhs: Severity) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    // MARK: - Findings

    /// One defect, its severity, and the number that produced it.
    ///
    /// `value` and `threshold` are carried so a finding can be argued with. A
    /// gate that reports only "marginal" is unfalsifiable; one that reports
    /// "Laplacian variance 41.2 against a floor of 90.0" can be checked against
    /// the frame, and a wrong threshold can be found and corrected.
    struct Finding: Codable, Sendable, Equatable {
        let defect: Defect
        let severity: Severity
        /// The measured statistic, in the units of `metric`.
        let value: Double
        /// The boundary this value was compared against.
        let threshold: Double
        /// A short identifier for the statistic, e.g. `laplacianVariance`.
        let metric: String

        init(
            defect: Defect,
            severity: Severity,
            value: Double,
            threshold: Double,
            metric: String
        ) {
            self.defect = defect
            self.severity = severity
            self.value = value
            self.threshold = threshold
            self.metric = metric
        }

        /// One line, for a diagnostics dump. Not user-facing.
        var debugLine: String {
            let sev: String
            switch severity {
            case .none:          sev = "ok        "
            case .marginal:      sev = "marginal  "
            case .disqualifying: sev = "disqualify"
            }
            return "\(sev) \(defect.rawValue) — \(metric) "
                + String(format: "%.3f", value)
                + " vs " + String(format: "%.3f", threshold)
        }
    }
}
