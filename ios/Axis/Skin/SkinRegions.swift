import CoreGraphics
import Foundation

/// Anatomical regions of the face.
///
/// Every region is defined in a face-local frame rather than in pixels: the
/// origin is the midpoint between the pupils, the u axis runs along the pupil
/// line, and one unit is the interocular distance. That makes the definitions
/// independent of camera distance and cancels head roll for free.
///
/// The vertical placement is where this differs most from the web build. There,
/// the only vertical reference was an inferred "eye line" that actually sat
/// somewhere between the eye and the brow, so the forehead had to be placed by
/// a second scale factor fitted to cancel an error nobody could measure. Here
/// Vision reports the brow, the nose crest, the lips and the chin separately,
/// so each region is placed between the two landmarks that actually bound it:
/// the forehead between the brow and the hairline, the cheek between the eye
/// and the mouth, the jaw between the mouth and the chin. A long face moves
/// those landmarks and the regions move with them.
///
/// The one estimate left is the hairline, which Vision does not report. A
/// forehead is about one interocular unit tall, and the region is placed inside
/// that with margin to spare — and then intersected with the skin mask, so hair
/// is excluded by colour even where the estimate is generous.
enum SkinRegion: String, CaseIterable, Codable, Sendable {
    case forehead
    case glabella
    case periorbitalLeft
    case periorbitalRight
    case crowsFeetLeft
    case crowsFeetRight
    case cheekLeft
    case cheekRight
    case nose
    case nasolabialLeft
    case nasolabialRight
    case perioral
    case chin
    case jawLeft
    case jawRight

    var label: String {
        switch self {
        case .forehead: return "Forehead"
        case .glabella: return "Between brows"
        case .periorbitalLeft: return "Under eye · left"
        case .periorbitalRight: return "Under eye · right"
        case .crowsFeetLeft: return "Eye corner · left"
        case .crowsFeetRight: return "Eye corner · right"
        case .cheekLeft: return "Cheek · left"
        case .cheekRight: return "Cheek · right"
        case .nose: return "Nose"
        case .nasolabialLeft: return "Smile line · left"
        case .nasolabialRight: return "Smile line · right"
        case .perioral: return "Around the mouth"
        case .chin: return "Chin"
        case .jawLeft: return "Jaw · left"
        case .jawRight: return "Jaw · right"
        }
    }

    /// The oily belt. Sebaceous gland density is highest here on almost everyone.
    static let tZone: [SkinRegion] = [.forehead, .glabella, .nose]

    /// The dry belt, and the one that shows dehydration first.
    static let uZone: [SkinRegion] = [.cheekLeft, .cheekRight, .jawLeft, .jawRight, .chin]

    /// Regions whose position depends on the eyes, so their readings are only
    /// as good as the landmark confidence.
    static let periorbital: Set<SkinRegion> = [
        .periorbitalLeft, .periorbitalRight, .crowsFeetLeft, .crowsFeetRight
    ]
}

/// The transform between image pixels and face-local coordinates.
struct SkinFrame {
    let origin: CGPoint
    /// Interocular distance in pixels.
    let unit: Double
    let cos: Double
    let sin: Double

    /// Landmark positions in the local frame, all measured.
    let browV: Double
    let noseV: Double
    let mouthV: Double
    let chinV: Double

    init(geometry: SkinGeometry) {
        // Computed into locals first: a closure over `self` before every stored
        // property is assigned is not allowed, and the helper below needs the
        // frame it is about to define.
        let centre = CGPoint(
            x: (geometry.leftPupil.x + geometry.rightPupil.x) / 2,
            y: (geometry.leftPupil.y + geometry.rightPupil.y) / 2
        )
        let scale = max(4, geometry.interocular)
        let radians = geometry.roll * .pi / 180
        let cosine = Foundation.cos(radians)
        let sine = Foundation.sin(radians)

        func localV(_ point: CGPoint) -> Double {
            let dx = Double(point.x - centre.x)
            let dy = Double(point.y - centre.y)
            return (-dx * sine + dy * cosine) / scale
        }

        // Clamped to ranges a face can actually have. A landmark Vision placed
        // badly should degrade the region map, not invert it.
        let mouth = clamp(localV(geometry.mouthCentre), 0.70, 1.70)

        origin = centre
        unit = scale
        cos = cosine
        sin = sine
        browV = clamp(localV(geometry.browCentre), -0.85, -0.08)
        noseV = clamp(localV(geometry.noseTip), 0.35, 1.25)
        mouthV = mouth
        chinV = clamp(localV(geometry.chin), mouth + 0.25, mouth + 1.40)
    }

    /// A frame with no face behind it, for the schematic the readout draws.
    ///
    /// The map is built through the same `SkinRegions.shape` the measurement
    /// uses, so it cannot drift out of step with where a region actually is —
    /// but it has to draw the same picture whoever is looking at it, so the
    /// vertical anchors are the anthropometric means rather than the last
    /// face's.
    init(schematic: (browV: Double, mouthV: Double, chinV: Double, noseV: Double)) {
        origin = .zero
        unit = 1
        cos = 1
        sin = 0
        browV = schematic.browV
        noseV = schematic.noseV
        mouthV = schematic.mouthV
        chinV = schematic.chinV
    }

    func toLocal(x: Int, y: Int) -> (u: Double, v: Double) {
        let dx = Double(x) - Double(origin.x)
        let dy = Double(y) - Double(origin.y)
        return ((dx * cos + dy * sin) / unit, (-dx * sin + dy * cos) / unit)
    }

    func toImage(u: Double, v: Double) -> CGPoint {
        let su = u * unit
        let sv = v * unit
        return CGPoint(
            x: Double(origin.x) + su * cos - sv * sin,
            y: Double(origin.y) + su * sin + sv * cos
        )
    }

    /// Distance from the brow to the estimated hairline, in interocular units.
    /// The one vertical span Vision cannot give, so it is named as an estimate.
    var foreheadHeight: Double { 0.95 }

    var eyeToMouth: Double { mouthV }
    var mouthToChin: Double { chinV - mouthV }
}

/// An ellipse in the face-local frame.
struct SkinRegionShape {
    let u: Double
    let v: Double
    let ru: Double
    let rv: Double
}

struct SkinRegionMap {
    let frame: SkinFrame
    let masks: [SkinRegion: [UInt8]]
    let areas: [SkinRegion: Int]
    /// Every region unioned — the face surface actually being measured.
    let all: [UInt8]
    let width: Int
    let height: Int

    func mask(_ region: SkinRegion) -> [UInt8] {
        masks[region] ?? [UInt8](repeating: 0, count: width * height)
    }

    func area(_ region: SkinRegion) -> Int { areas[region] ?? 0 }

    /// Whether a region has enough pixels to say anything about.
    ///
    /// Three-quarter shots lose a whole cheek, and a region with forty
    /// surviving pixels will happily produce a confident number out of noise.
    /// The floor is relative to the face, so it does not depend on capture
    /// resolution.
    func isUsable(_ region: SkinRegion) -> Bool {
        Double(area(region)) >= max(24, frame.unit * frame.unit * 0.05)
    }

    var usable: [SkinRegion] { SkinRegion.allCases.filter(isUsable) }

    func union(_ regions: [SkinRegion]) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: width * height)
        for region in regions {
            let mask = self.mask(region)
            for index in 0..<out.count where mask[index] == 1 { out[index] = 1 }
        }
        return out
    }
}

enum SkinRegions {

    /// Where each region sits, given the landmarks that bound it.
    ///
    /// Written as a function of the frame rather than as a constant table,
    /// because every vertical extent is a fraction of a *measured* span. The
    /// numbers are the published anthropometric proportions; what they are
    /// multiplied by is this face.
    static func shape(_ region: SkinRegion, frame: SkinFrame) -> SkinRegionShape {
        let brow = frame.browV
        let hair = brow - frame.foreheadHeight
        let em = frame.eyeToMouth
        let mc = frame.mouthToChin

        switch region {
        case .forehead:
            return SkinRegionShape(
                u: 0, v: (brow + hair) / 2 - 0.02,
                ru: 1.00, rv: (brow - hair) * 0.40
            )
        case .glabella:
            return SkinRegionShape(u: 0, v: brow + 0.05, ru: 0.28, rv: 0.18)
        case .periorbitalLeft:
            return SkinRegionShape(u: -0.50, v: em * 0.27, ru: 0.40, rv: em * 0.17)
        case .periorbitalRight:
            return SkinRegionShape(u: 0.50, v: em * 0.27, ru: 0.40, rv: em * 0.17)
        case .crowsFeetLeft:
            // At the outer canthus, not on the temple. The pupil sits half a
            // unit from centre and the eye is about a quarter of a unit wide, so
            // the outer corner is near 0.85 — pushing this out to 1.02 put the
            // region on the curve of the temple, where the falloff of the face
            // itself reads as line structure on everyone.
            return SkinRegionShape(u: -0.88, v: em * 0.04, ru: 0.26, rv: 0.24)
        case .crowsFeetRight:
            return SkinRegionShape(u: 0.88, v: em * 0.04, ru: 0.26, rv: 0.24)
        case .cheekLeft:
            return SkinRegionShape(u: -0.78, v: em * 0.68, ru: 0.42, rv: em * 0.32)
        case .cheekRight:
            return SkinRegionShape(u: 0.78, v: em * 0.68, ru: 0.42, rv: em * 0.32)
        case .nose:
            return SkinRegionShape(
                u: 0, v: frame.noseV * 0.58,
                ru: 0.28, rv: frame.noseV * 0.44
            )
        case .nasolabialLeft:
            return SkinRegionShape(u: -0.46, v: em * 0.92, ru: 0.20, rv: em * 0.22)
        case .nasolabialRight:
            return SkinRegionShape(u: 0.46, v: em * 0.92, ru: 0.20, rv: em * 0.22)
        case .perioral:
            return SkinRegionShape(u: 0, v: em + mc * 0.10, ru: 0.58, rv: mc * 0.34)
        case .chin:
            return SkinRegionShape(u: 0, v: em + mc * 0.62, ru: 0.42, rv: mc * 0.32)
        case .jawLeft:
            return SkinRegionShape(u: -0.92, v: em + mc * 0.32, ru: 0.32, rv: mc * 0.52)
        case .jawRight:
            return SkinRegionShape(u: 0.92, v: em + mc * 0.32, ru: 0.32, rv: mc * 0.52)
        }
    }

    /// Build every region mask in one pass over the pixels.
    ///
    /// One pass rather than fifteen matters: this runs on a phone, on up to
    /// three frames, and the naive version walks two hundred thousand pixels
    /// per region.
    static func build(from geometry: SkinGeometry) -> SkinRegionMap {
        let width = geometry.width
        let height = geometry.height
        let frame = SkinFrame(geometry: geometry)

        /*
         * Pull every region a few pixels inside the skin.
         *
         * The skin mask's boundary is the silhouette and the edge of the
         * features Vision cut out, and across both the luma steps sharply.
         * Every derivative operator downstream reads that step as enormous
         * structure, so a perfectly smooth forehead measures as heavily lined
         * purely because the region touches the hairline.
         */
        let inset = max(2, Int((frame.unit / 25).rounded()))
        let skin = SkinMorphology.erode(geometry.skinMask, width: width, height: height, radius: inset)

        var masks: [SkinRegion: [UInt8]] = [:]
        var areas: [SkinRegion: Int] = [:]
        for region in SkinRegion.allCases {
            masks[region] = [UInt8](repeating: 0, count: width * height)
            areas[region] = 0
        }
        var all = [UInt8](repeating: 0, count: width * height)

        let shapes = SkinRegion.allCases.map { ($0, shape($0, frame: frame)) }

        for y in 0..<height {
            for x in 0..<width {
                let index = y * width + x
                guard skin[index] == 1 else { continue }
                let local = frame.toLocal(x: x, y: y)

                var inAny = false
                for (region, shape) in shapes {
                    let du = (local.u - shape.u) / max(0.01, shape.ru)
                    let dv = (local.v - shape.v) / max(0.01, shape.rv)
                    guard du * du + dv * dv <= 1 else { continue }
                    masks[region]?[index] = 1
                    areas[region, default: 0] += 1
                    inAny = true
                }
                if inAny { all[index] = 1 }
            }
        }

        return SkinRegionMap(
            frame: frame,
            masks: masks,
            areas: areas,
            all: all,
            width: width,
            height: height
        )
    }
}

/// Per-region readings, kept for the readout's face map.
///
/// The model does not see these — it sees the assembled vector — but a person
/// looking at their own face wants to know *where*, and "shine 0.7 on the nose,
/// 0.2 on the cheeks" is the answer to that question.
struct SkinRegionReading: Equatable, Codable, Sendable {
    var shine: Double
    var roughness: Double
    var flaking: Double
    var erythema: Double
    var melanin: Double
    var poreDensity: Double
    /// Lightness relative to the whole face; negative where it is darker.
    var relativeLightness: Double
}

struct SkinFeatureExtraction {
    var vector: SkinFeatureVector
    var regionsUsed: [SkinRegion]
    var readings: [SkinRegion: SkinRegionReading]
    /// Interocular distance in working pixels — the scale everything is in.
    var unit: Double
}
