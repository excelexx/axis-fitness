import CoreGraphics
import Foundation
import Vision

/// Where the face is, and where its parts are.
///
/// The web build inferred eyes and mouth from horizontal projection profiles
/// inside a chrominance blob, because a landmark model was exactly the
/// dependency it could not take. On iOS that constraint does not exist: Vision
/// ships a landmark detector in the OS, it runs on device, it costs nothing to
/// distribute, and it is far better than the profile heuristic at every part of
/// the job. So this is a rewrite rather than a port, and three problems the web
/// version worked around simply do not arise here:
///
///   - The profile heuristic found the darkest band in the upper face, which on
///     most people contains the brow as well as the eye. The "eye line" it
///     returned therefore sat high by an amount that depended on the person's
///     brows, and the region map needed a second vertical scale to cancel it.
///     Vision gives pupils and eyebrows as separate features, so the forehead is
///     anchored on the brow it actually found.
///   - Lips pass a chrominance skin gate — they are skin-coloured, which is why
///     the gate finds faces — so the web build had to cut the mouth out by
///     assumed position. Here the lip outline is a measured polygon.
///   - There was no way to tell a confident wrong answer from a right one
///     beyond a hand-rolled plausibility check. Vision reports its own
///     confidence, and a face it is unsure about is treated as unsure.
///
/// What is kept from the web build is the shape of the output: a mask of skin
/// with the eyes, brows and lips removed, a face-local coordinate frame, and an
/// honest confidence that every landmark-dependent reading is scaled by.
struct SkinGeometry {
    /// The downscaled frame every mask and coordinate below refers to.
    ///
    /// Carried rather than left for the caller to rebuild, because getting it
    /// wrong is silent: masks built at this resolution indexed into a
    /// full-resolution raster read plausible nonsense rather than throwing.
    let raster: SkinRaster
    var width: Int { raster.width }
    var height: Int { raster.height }

    /// Everything inside the face, eyes and lips included.
    let faceMask: [UInt8]
    /// Skin only — eyes, brows, lips and nostrils removed. Every colour and
    /// texture measurement runs on this one.
    let skinMask: [UInt8]

    let leftPupil: CGPoint
    let rightPupil: CGPoint
    /// Midpoint of the two brows, measured rather than assumed.
    let browCentre: CGPoint
    let mouthCentre: CGPoint
    let chin: CGPoint
    /// The lowest point of Vision's nose crest.
    ///
    /// **This is not a midline reference and must not be used as one.**
    /// Measured over the nine faces Vision located in a real photo library, in
    /// the face-local frame where the midline is `u = 0`:
    ///
    /// | | mean \|u\| | median | worst |
    /// |---|---|---|---|
    /// | `noseTip` | 0.551 | 0.290 | 1.653 |
    /// | inner canthi | 0.036 | 0.026 | 0.082 |
    /// | brow centre | 0.062 | 0.049 | 0.183 |
    ///
    /// Vision's `noseCrest` is not a symmetric structure: it drifts steadily
    /// off-centre as it descends, from about 0.02–0.16 at the bridge to
    /// 0.17–0.35 at the tip, in the same direction on every near-frontal face.
    /// So no choice of point along it recovers a midline, and picking the
    /// lowest point — which is the right *anatomical* end — necessarily lands
    /// on the most off-centre one.
    ///
    /// It is a good estimate of the nose's *height*, which is all
    /// `SkinFrame.noseV` asks of it. Using its horizontal position as a
    /// midline is what broke two separate yaw estimators; see
    /// `Tools/InspectLandmarks.swift`, which measured the table above.
    let noseTip: CGPoint

    /// Distance between the pupils — the unit every facial measurement is in.
    let interocular: Double
    /// Roll of the pupil line, degrees; positive tilts the subject's right eye down.
    let roll: Double
    /// Bounding box of the face mask, in raster pixels.
    let box: CGRect
    /// Vision's own confidence in the face and its landmarks, 0..1.
    let confidence: Double
    /// Share of the frame the face occupies.
    let faceCoverage: Double
    /// Yaw as Vision itself reports it, in degrees, when it reports one.
    ///
    /// Coarsely quantised — observed values are 0, ±45 and ±90 — so it answers
    /// "near frontal or not" and nothing finer. That is exactly the question
    /// the capture gate asks, and it is a calibrated classifier rather than a
    /// geometric guess, which both landmark-derived alternatives were not.
    var visionYaw: Double?

    /// Below this there is no usable face in frame.
    static let minimumFaceCoverage = 0.035
}

enum SkinGeometryError: Error, LocalizedError {
    case undecodable
    case noFace
    case noLandmarks
    case tooSmall

    var errorDescription: String? {
        switch self {
        case .undecodable: return "That image could not be read."
        case .noFace: return "No face found in the frame."
        case .noLandmarks: return "A face was found but its features could not be located."
        case .tooSmall: return "The face fills too little of the frame to measure."
        }
    }
}

/// The landmarks the mask builder needs, independent of who found them.
///
/// This seam exists so the geometry is testable. Vision's detector is a CNN
/// trained on photographs: it will not fire on a drawn fixture, and there are no
/// photographs in this repository to give it. Testing mask construction through
/// it would therefore mean either shipping a face or not testing at all.
///
/// Splitting the two lets Vision do the job it is good at — finding a real face
/// — while everything downstream of "here are the points" is exercised against
/// known ground truth. It is also the honest division of labour: Apple's
/// detector is not the part of this that needs my test coverage.
struct SkinFacePoints {
    var leftPupil: CGPoint
    var rightPupil: CGPoint
    var browCentre: CGPoint
    var mouthCentre: CGPoint
    var chin: CGPoint
    var noseTip: CGPoint
    /// Jaw and lower cheeks. Vision's contour does not go over the forehead.
    var contour: [CGPoint]
    /// Eyes, brows and lips — cut out of the skin mask by position.
    var occluders: [[CGPoint]]
    /// How much to trust all of the above, 0..1.
    var confidence: Double
    /// Vision's own yaw in degrees, where the detector supplied one.
    ///
    /// Defaulted so hand-assembled landmark sets — fixtures, and the tests that
    /// drive mask construction directly — read as "no pose estimate here",
    /// which is what they are. A fixture cannot supply Vision's opinion.
    var visionYaw: Double?

    init(
        leftPupil: CGPoint,
        rightPupil: CGPoint,
        browCentre: CGPoint,
        mouthCentre: CGPoint,
        chin: CGPoint,
        noseTip: CGPoint,
        contour: [CGPoint],
        occluders: [[CGPoint]],
        confidence: Double,
        visionYaw: Double? = nil
    ) {
        self.leftPupil = leftPupil
        self.rightPupil = rightPupil
        self.browCentre = browCentre
        self.mouthCentre = mouthCentre
        self.chin = chin
        self.noseTip = noseTip
        self.contour = contour
        self.occluders = occluders
        self.confidence = confidence
        self.visionYaw = visionYaw
    }
}

enum SkinLandmarks {

    /// Locate the face and build its masks.
    ///
    /// Synchronous and pure once the pixels are in hand, so it is testable
    /// against a drawn fixture without a camera — the same property
    /// `BodyAnalysisEngine.analyzeSynchronously` keeps. `SkinRaster` normalises
    /// orientation when it decodes, so Vision is always handed an upright
    /// buffer and its points land in the same space as the masks built from
    /// them.
    static func locate(in raster: SkinRaster) throws -> SkinGeometry {
        let request = VNDetectFaceLandmarksRequest()
        guard let cgImage = makeCGImage(from: raster) else { throw SkinGeometryError.undecodable }

        try VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            .perform([request])

        let faces = request.results ?? []
        // The largest face, not the most confident: a confident detection of a
        // face in the background is not the subject.
        guard let face = faces.max(by: { area(of: $0.boundingBox) < area(of: $1.boundingBox) }) else {
            throw SkinGeometryError.noFace
        }
        guard let landmarks = face.landmarks else { throw SkinGeometryError.noLandmarks }

        let size = CGSize(width: raster.width, height: raster.height)
        // Vision's origin is bottom-left and the raster's is top-left, so every
        // point is flipped once, here, rather than at each use.
        func points(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
            guard let region else { return [] }
            return region.pointsInImage(imageSize: size).map {
                CGPoint(x: $0.x, y: size.height - $0.y)
            }
        }

        let leftEyePoints = points(landmarks.leftEye)
        let rightEyePoints = points(landmarks.rightEye)
        let leftBrowPoints = points(landmarks.leftEyebrow)
        let rightBrowPoints = points(landmarks.rightEyebrow)
        let outerLipPoints = points(landmarks.outerLips)
        let contourPoints = points(landmarks.faceContour)
        let nosePoints = points(landmarks.nose)
        let crestPoints = points(landmarks.noseCrest)

        // Pupils when Vision offers them, eye-outline centroids otherwise. The
        // pupil regions are a single point each and are occasionally absent.
        let leftPupil = points(landmarks.leftPupil).first ?? centroid(leftEyePoints)
        let rightPupil = points(landmarks.rightPupil).first ?? centroid(rightEyePoints)
        guard leftPupil != .zero, rightPupil != .zero else { throw SkinGeometryError.noLandmarks }

        let interocular = Double(hypot(rightPupil.x - leftPupil.x, rightPupil.y - leftPupil.y))
        guard interocular > 8 else { throw SkinGeometryError.tooSmall }

        let browCentre = centroid(leftBrowPoints + rightBrowPoints)
        let mouthCentre = centroid(outerLipPoints)
        let chin = contourPoints.max(by: { $0.y < $1.y })
            ?? CGPoint(x: mouthCentre.x, y: mouthCentre.y + CGFloat(interocular))
        let noseTip = crestPoints.max(by: { $0.y < $1.y })
            ?? centroid(nosePoints)

        let roll = Double(atan2(rightPupil.y - leftPupil.y, max(1, rightPupil.x - leftPupil.x)))
            * 180 / .pi

        let eyeMid = CGPoint(x: (leftPupil.x + rightPupil.x) / 2, y: (leftPupil.y + rightPupil.y) / 2)
        let points = SkinFacePoints(
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            browCentre: browCentre == .zero
                ? CGPoint(x: eyeMid.x, y: eyeMid.y - CGFloat(interocular) * 0.35)
                : browCentre,
            mouthCentre: mouthCentre == .zero
                ? CGPoint(x: eyeMid.x, y: eyeMid.y + CGFloat(interocular) * 1.12)
                : mouthCentre,
            chin: chin,
            noseTip: noseTip,
            contour: contourPoints,
            occluders: [leftEyePoints, rightEyePoints, leftBrowPoints, rightBrowPoints, outerLipPoints],
            confidence: Double(face.confidence),
            // Asked for rather than inferred. Vision has a pose estimate and
            // the app spent two attempts deriving a worse one from landmarks.
            visionYaw: face.yaw.map { $0.doubleValue * 180 / .pi }
        )
        _ = roll
        return try geometry(in: raster, points: points)
    }

    /// Build the masks and the frame from landmarks that have already been
    /// found. The Vision path above funnels into this, and so do the tests.
    static func geometry(in raster: SkinRaster, points: SkinFacePoints) throws -> SkinGeometry {
        let interocular = Double(hypot(
            points.rightPupil.x - points.leftPupil.x,
            points.rightPupil.y - points.leftPupil.y
        ))
        guard interocular > 8 else { throw SkinGeometryError.tooSmall }

        let roll = Double(atan2(
            points.rightPupil.y - points.leftPupil.y,
            max(1, points.rightPupil.x - points.leftPupil.x)
        )) * 180 / .pi

        let masks = buildMasks(
            raster: raster,
            interocular: interocular,
            leftPupil: points.leftPupil,
            rightPupil: points.rightPupil,
            browCentre: points.browCentre,
            chin: points.chin,
            contour: points.contour,
            occluders: points.occluders
        )

        let coverage = Double(count(of: masks.face)) / Double(max(1, raster.count))
        guard coverage >= SkinGeometry.minimumFaceCoverage else { throw SkinGeometryError.tooSmall }

        return SkinGeometry(
            raster: raster,
            faceMask: masks.face,
            skinMask: masks.skin,
            leftPupil: points.leftPupil,
            rightPupil: points.rightPupil,
            browCentre: points.browCentre,
            mouthCentre: points.mouthCentre,
            chin: points.chin,
            noseTip: points.noseTip,
            interocular: interocular,
            roll: roll,
            box: bounds(of: masks.face, width: raster.width, height: raster.height),
            confidence: points.confidence,
            faceCoverage: coverage,
            visionYaw: points.visionYaw
        )
    }

    // MARK: - Masks

    private struct Masks {
        let face: [UInt8]
        let skin: [UInt8]
    }

    /// Build the face and skin-only masks.
    ///
    /// The face region is the chrominance gate intersected with an ellipse
    /// anchored on the landmarks, then reduced to its largest connected
    /// component. Neither half is sufficient alone: the gate alone takes in a
    /// neck, a hand and any wooden furniture behind the subject, and the
    /// ellipse alone takes in hair and background wherever the head is not
    /// exactly elliptical.
    private static func buildMasks(
        raster: SkinRaster,
        interocular: Double,
        leftPupil: CGPoint,
        rightPupil: CGPoint,
        browCentre: CGPoint,
        chin: CGPoint,
        contour: [CGPoint],
        occluders: [[CGPoint]]
    ) -> Masks {
        let width = raster.width
        let height = raster.height

        let eyeMid = CGPoint(x: (leftPupil.x + rightPupil.x) / 2, y: (leftPupil.y + rightPupil.y) / 2)
        // Hairline is not a landmark Vision reports, so it is estimated from
        // the brow: the forehead is about one interocular unit tall.
        let browY = browCentre == .zero ? eyeMid.y - CGFloat(interocular) * 0.35 : browCentre.y
        let top = browY - CGFloat(interocular) * 1.05
        let bottom = chin.y + CGFloat(interocular) * 0.06
        let centreY = (top + bottom) / 2
        let semiMajor = Double(bottom - top) / 2
        // Half-width from the contour where there is one, since a wide jaw and
        // a narrow one differ by more than the interocular distance suggests.
        let contourHalfWidth = contour.isEmpty
            ? interocular * 1.35
            : Double((contour.map(\.x).max() ?? 0) - (contour.map(\.x).min() ?? 0)) / 2
        let semiMinor = max(interocular * 1.05, contourHalfWidth * 1.02)
        let centreX = contour.isEmpty
            ? eyeMid.x
            : ((contour.map(\.x).max() ?? 0) + (contour.map(\.x).min() ?? 0)) / 2

        let gate = chrominanceGate(raster)

        var candidate = [UInt8](repeating: 0, count: raster.count)
        for y in 0..<height {
            let dy = (Double(y) - Double(centreY)) / max(1, semiMajor)
            if abs(dy) > 1 { continue }
            for x in 0..<width {
                let dx = (Double(x) - Double(centreX)) / max(1, semiMinor)
                guard dx * dx + dy * dy <= 1 else { continue }
                let index = y * width + x
                if gate[index] == 1 { candidate[index] = 1 }
            }
        }

        // Close before taking the component: eyes, brows and lips are holes in
        // the gate, and without filling them the face can arrive as several
        // pieces and the largest is a cheek.
        let radius = max(2, Int((Double(min(width, height)) * 0.012).rounded()))
        let closed = SkinMorphology.close(candidate, width: width, height: height, radius: radius)
        let face = SkinMorphology.largestComponent(closed, width: width, height: height)

        // Skin only: the gate again inside the face, minus the features Vision
        // located. Dilating the occluders covers the lash line and the vermilion
        // border, where the transition is a hard edge that every derivative
        // operator downstream reads as enormous structure.
        var skin = [UInt8](repeating: 0, count: raster.count)
        for index in 0..<raster.count where face[index] == 1 && gate[index] == 1 {
            skin[index] = 1
        }

        var occluded = [UInt8](repeating: 0, count: raster.count)
        for polygon in occluders where polygon.count >= 3 {
            fill(polygon: polygon, into: &occluded, width: width, height: height)
        }
        let occluderRadius = max(2, Int((interocular * 0.09).rounded()))
        let grown = SkinMorphology.dilate(occluded, width: width, height: height, radius: occluderRadius)
        for index in 0..<raster.count where grown[index] == 1 {
            skin[index] = 0
        }

        return Masks(face: face, skin: skin)
    }

    /// YCbCr skin gate, with a fallback for tones the fixed rule misses.
    ///
    /// The strict window is the one `Comparability` uses. It fails at the dark
    /// end, where luma drops under the floor and Cr drifts below the window, so
    /// a face can vanish entirely. Rather than widen it for everyone — which
    /// pulls in wood, brick and warm walls — the wide rule is tried only when
    /// the strict one found too little to be a face.
    static func chrominanceGate(_ raster: SkinRaster) -> [UInt8] {
        let strict = gate(raster, minLuma: 40, cbMin: 77, cbMax: 130, crMin: 133, crMax: 180)
        let strictCount = count(of: strict)
        if Double(strictCount) / Double(max(1, raster.count)) >= 0.04 { return strict }

        let wide = gate(raster, minLuma: 18, cbMin: 72, cbMax: 138, crMin: 128, crMax: 190)
        return count(of: wide) > strictCount ? wide : strict
    }

    private static func gate(
        _ raster: SkinRaster,
        minLuma: Double,
        cbMin: Double,
        cbMax: Double,
        crMin: Double,
        crMax: Double
    ) -> [UInt8] {
        var mask = [UInt8](repeating: 0, count: raster.count)
        raster.pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<raster.count {
                let p = index * 4
                let r = Double(buffer[p])
                let g = Double(buffer[p + 1])
                let b = Double(buffer[p + 2])
                let y = 0.299 * r + 0.587 * g + 0.114 * b
                let cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b
                let cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b
                if y > minLuma, cb >= cbMin, cb <= cbMax, cr >= crMin, cr <= crMax {
                    mask[index] = 1
                }
            }
        }
        return mask
    }

    // MARK: - Geometry helpers

    /// Even-odd scanline fill of a closed polygon.
    static func fill(polygon: [CGPoint], into mask: inout [UInt8], width: Int, height: Int) {
        guard polygon.count >= 3 else { return }
        let minY = max(0, Int(polygon.map(\.y).min() ?? 0))
        let maxY = min(height - 1, Int((polygon.map(\.y).max() ?? 0).rounded(.up)))
        guard minY <= maxY else { return }

        for y in minY...maxY {
            let scan = Double(y) + 0.5
            var crossings: [Double] = []
            for index in polygon.indices {
                let a = polygon[index]
                let b = polygon[(index + 1) % polygon.count]
                let ay = Double(a.y)
                let by = Double(b.y)
                guard (ay <= scan && by > scan) || (by <= scan && ay > scan) else { continue }
                let t = (scan - ay) / (by - ay)
                crossings.append(Double(a.x) + t * Double(b.x - a.x))
            }
            guard crossings.count >= 2 else { continue }
            crossings.sort()
            var pair = 0
            while pair + 1 < crossings.count {
                let from = max(0, Int(crossings[pair].rounded()))
                let to = min(width - 1, Int(crossings[pair + 1].rounded()))
                if from <= to {
                    for x in from...to { mask[y * width + x] = 1 }
                }
                pair += 2
            }
        }
    }

    static func centroid(_ points: [CGPoint]) -> CGPoint {
        guard !points.isEmpty else { return .zero }
        let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(points.count), y: sum.y / CGFloat(points.count))
    }

    static func count(of mask: [UInt8]) -> Int {
        SkinMorphology.count(of: mask)
    }

    static func bounds(of mask: [UInt8], width: Int, height: Int) -> CGRect {
        let box = SkinMorphology.bounds(of: mask, width: width, height: height)
        return CGRect(x: box.x, y: box.y, width: box.width, height: box.height)
    }

    private static func area(of rect: CGRect) -> CGFloat {
        rect.width * rect.height
    }

    private static func makeCGImage(from raster: SkinRaster) -> CGImage? {
        var bytes = raster.pixels
        return bytes.withUnsafeMutableBytes { raw -> CGImage? in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: raster.width,
                      height: raster.height,
                      bitsPerComponent: 8,
                      bytesPerRow: raster.width * 4,
                      space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return nil }
            return context.makeImage()
        }
    }
}
