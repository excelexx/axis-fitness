import CoreGraphics
import Foundation
import ImageIO
import Vision

// A diagnostic harness for the facial landmarks, run against real photographs.
//
// WHY THIS EXISTS
//
// `SkinFixture` draws a face that is symmetric to the pixel: the nose tip sits
// exactly on the midline and the two pupils sit at exactly the same height. Any
// defect in a midline reference, or in a roll calculation, is invisible to it —
// not because the fixture is bad, but because a fixture cannot falsify an
// assumption it was built from.
//
// Two shipped defects were found this way and neither could have been caught by
// the suite:
//
//   - `noseTip` is not on the midline. It is out by up to a third of an
//     interocular distance on front-on faces, which broke the yaw estimator
//     built on top of it.
//   - `SkinAnalysis` converts `geometry.roll` from radians to degrees a second
//     time, and `roll` is already in degrees.
//
// Vision's face landmarker cannot run in the iOS Simulator at all — every
// request fails with `com.apple.Vision` code 9, "Could not create inference
// context" — but it runs fine on macOS, which is why this is a command-line
// tool rather than a test.
//
//   swiftc -O -o /tmp/inspect ios/Tools/InspectLandmarks.swift
//   /tmp/inspect <directory-of-photographs>
//
// It takes a directory and prints one row per located face. No image is copied,
// written or transmitted; only derived numbers are printed.

@main
struct InspectLandmarks {

    /// Everything measured from one face, in the face-local frame: origin at
    /// the pupil midpoint, `u` along the pupil line, one unit = interocular.
    struct Row {
        let name: String
        let interocular: Double
        let rollDegrees: Double
        let crestCount: Int
        let crestFirstU: Double
        let crestLastU: Double
        let crestSpanV: Double
        /// What `SkinLandmarks.locate` currently picks.
        let currentNoseU: Double
        let currentNoseV: Double
        /// The other end of the crest, after the y-flip.
        let crestOtherEndU: Double
        /// Mean `u` of every crest point — is the crest itself off-centre?
        let crestMeanU: Double
        let noseCentroidU: Double
        let browU: Double
        let mouthU: Double
        let chinU: Double
        let innerCanthiU: Double
        /// Least-squares midline through brow, mouth and chin, evaluated at
        /// the nose's height.
        let fittedMidlineU: Double

        // --- yaw cues, measured against the inner-canthi midline ------------
        /// Projected width of each eye outline along the pupil axis.
        let leftEyeWidth: Double
        let rightEyeWidth: Double
        /// Wider over narrower. 1.0 on a frontal face; grows with yaw.
        var eyeWidthRatio: Double {
            let low = Swift.min(leftEyeWidth, rightEyeWidth)
            let high = Swift.max(leftEyeWidth, rightEyeWidth)
            return low > 1e-6 ? high / low : .nan
        }
        /// Each pupil's distance from the canthi midline, and their ratio.
        let leftPupilFromMidline: Double
        let rightPupilFromMidline: Double
        var pupilRatio: Double {
            let low = Swift.min(leftPupilFromMidline, rightPupilFromMidline)
            let high = Swift.max(leftPupilFromMidline, rightPupilFromMidline)
            return low > 1e-6 ? high / low : .nan
        }
        /// Half-widths of the face contour either side of the canthi midline.
        let contourRatio: Double

        // --- what Vision reports about pose, without being asked twice ------
        let visionYaw: Double?
        let visionRoll: Double?
        let visionPitch: Double?
    }

    static func main() {
        let arguments = CommandLine.arguments
        guard arguments.count > 1 else {
            print("usage: inspect <directory-of-photographs>")
            exit(2)
        }
        let directory = URL(fileURLWithPath: arguments[1])
        let files = ((try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil)) ?? [])
            .filter { ["jpg", "jpeg", "png", "heic"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        var rows: [Row] = []
        for file in files {
            if let row = inspect(file) { rows.append(row) }
        }

        guard !rows.isEmpty else {
            print("No faces located in \(files.count) file(s).")
            exit(1)
        }

        print("Located \(rows.count) face(s) in \(files.count) file(s).\n")

        print("NOSE CREST STRUCTURE  (u in interocular units; 0 = midline)")
        print("file            n  firstU   lastU  spanV  meanU  | picked u   otherEnd")
        for row in rows {
            print(String(
                format: "%-14@ %2d %7.3f %7.3f %6.2f %6.3f  | %8.3f %10.3f",
                row.name as NSString, row.crestCount, row.crestFirstU, row.crestLastU,
                row.crestSpanV, row.crestMeanU, row.currentNoseU, row.crestOtherEndU))
        }

        print("\nMIDLINE CANDIDATES  (|u|, smaller is better)")
        print("file            noseTip  crestMean  noseCent   brow  mouth   chin  canthi  fitted")
        for row in rows {
            print(String(
                format: "%-14@ %7.3f %10.3f %9.3f %6.3f %6.3f %6.3f %7.3f %7.3f",
                row.name as NSString, abs(row.currentNoseU), abs(row.crestMeanU),
                abs(row.noseCentroidU), abs(row.browU), abs(row.mouthU),
                abs(row.chinU), abs(row.innerCanthiU), abs(row.fittedMidlineU)))
        }

        func summarise(_ label: String, _ values: [Double]) {
            let magnitudes = values.map(abs).sorted()
            let mean = magnitudes.reduce(0, +) / Double(magnitudes.count)
            let worst = magnitudes.last ?? 0
            let median = magnitudes[magnitudes.count / 2]
            print(String(format: "  %-12@ mean %.4f   median %.4f   worst %.4f",
                         label as NSString, mean, median, worst))
        }

        print("\nSUMMARY OF |u| BY CANDIDATE")
        summarise("noseTip", rows.map(\.currentNoseU))
        summarise("crestMean", rows.map(\.crestMeanU))
        summarise("noseCentroid", rows.map(\.noseCentroidU))
        summarise("brow", rows.map(\.browU))
        summarise("mouth", rows.map(\.mouthU))
        summarise("chin", rows.map(\.chinU))
        summarise("innerCanthi", rows.map(\.innerCanthiU))
        summarise("fitted", rows.map(\.fittedMidlineU))

        print("\nYAW CUES  (1.000 on a frontal face; all measured against the canthi midline)")
        print("file            eyeWidth  pupilDist  contour   | eyeL   eyeR")
        for row in rows {
            print(String(format: "%-14@ %8.3f %10.3f %8.3f   | %.3f %.3f",
                         row.name as NSString, row.eyeWidthRatio, row.pupilRatio,
                         row.contourRatio, row.leftEyeWidth, row.rightEyeWidth))
        }

        print("\nWHAT VISION ITSELF REPORTS  (degrees)")
        print("file            vYaw   vRoll  vPitch  | ourRoll  noseYawEstimate")
        for row in rows {
            func show(_ value: Double?) -> String {
                value.map { String(format: "%6.1f", $0) } ?? "     -"
            }
            // The estimator QualityFraming ships today: nose offset from the
            // pupil midpoint, normalised by interocular, times 78.
            let noseYaw = abs(row.currentNoseU * 78.0)
            print(String(format: "%-14@ %@ %@ %@  | %7.1f %14.1f",
                         row.name as NSString, show(row.visionYaw),
                         show(row.visionRoll), show(row.visionPitch),
                         row.rollDegrees, noseYaw))
        }

        print("\nROLL, AND THE SECOND CONVERSION")
        print("file            roll°   roll*180/pi  disqualifying(>22)?")
        for row in rows {
            let doubled = row.rollDegrees * 180 / .pi
            print(String(format: "%-14@ %6.1f %12.1f  %@",
                         row.name as NSString, row.rollDegrees, doubled,
                         abs(doubled) > 22 ? "YES" : "no"))
        }
    }

    // MARK: - One image

    static func inspect(_ url: URL) -> Row? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }

        let request = VNDetectFaceLandmarksRequest()
        try? VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            .perform([request])

        guard let face = (request.results ?? []).max(by: {
            $0.boundingBox.width * $0.boundingBox.height
                < $1.boundingBox.width * $1.boundingBox.height
        }), let landmarks = face.landmarks else { return nil }

        let size = CGSize(width: cgImage.width, height: cgImage.height)

        // The same y-flip `SkinLandmarks.locate` applies, so anything measured
        // here is measured in the space the app works in.
        func points(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
            guard let region else { return [] }
            return region.pointsInImage(imageSize: size).map {
                CGPoint(x: $0.x, y: size.height - $0.y)
            }
        }
        func centroid(_ list: [CGPoint]) -> CGPoint {
            guard !list.isEmpty else { return .zero }
            let x = list.reduce(0.0) { $0 + Double($1.x) } / Double(list.count)
            let y = list.reduce(0.0) { $0 + Double($1.y) } / Double(list.count)
            return CGPoint(x: x, y: y)
        }

        let leftEye = points(landmarks.leftEye)
        let rightEye = points(landmarks.rightEye)
        let leftPupil = points(landmarks.leftPupil).first ?? centroid(leftEye)
        let rightPupil = points(landmarks.rightPupil).first ?? centroid(rightEye)
        guard leftPupil != .zero, rightPupil != .zero else { return nil }

        let interocular = Double(hypot(
            rightPupil.x - leftPupil.x, rightPupil.y - leftPupil.y))
        guard interocular > 8 else { return nil }

        let crest = points(landmarks.noseCrest)
        let nose = points(landmarks.nose)
        let outerLips = points(landmarks.outerLips)
        let contour = points(landmarks.faceContour)
        let brows = points(landmarks.leftEyebrow) + points(landmarks.rightEyebrow)

        let rollDegrees = Double(atan2(
            rightPupil.y - leftPupil.y,
            max(1, rightPupil.x - leftPupil.x))) * 180 / .pi

        // Face-local frame, matching SkinFrame.
        let origin = CGPoint(
            x: (leftPupil.x + rightPupil.x) / 2, y: (leftPupil.y + rightPupil.y) / 2)
        let radians = rollDegrees * .pi / 180
        let cosine = cos(radians)
        let sine = sin(radians)
        func local(_ point: CGPoint) -> (u: Double, v: Double) {
            let dx = Double(point.x - origin.x)
            let dy = Double(point.y - origin.y)
            return ((dx * cosine + dy * sine) / interocular,
                    (-dx * sine + dy * cosine) / interocular)
        }

        // What the app picks today: the largest y after the flip, i.e. the
        // lowest point on screen.
        let picked = crest.max(by: { $0.y < $1.y }) ?? centroid(nose)
        let otherEnd = crest.min(by: { $0.y < $1.y }) ?? .zero

        let browCentre = centroid(brows)
        let mouthCentre = centroid(outerLips)
        let chin = contour.max(by: { $0.y < $1.y }) ?? .zero

        // Inner canthi: the point of each eye outline nearest the other eye.
        // Their midpoint is a midline reference that does not depend on the
        // nose at all.
        let leftInner = leftEye.min(by: { abs(local($0).u) < abs(local($1).u) })
        let rightInner = rightEye.min(by: { abs(local($0).u) < abs(local($1).u) })
        let canthiU: Double
        if let leftInner, let rightInner {
            canthiU = (local(leftInner).u + local(rightInner).u) / 2
        } else {
            canthiU = .nan
        }

        // Least-squares line u = a + b·v through brow, mouth and chin, read at
        // the nose's height. Three points that already sit near the midline;
        // fitting a line lets it tilt with a face that is not perfectly
        // upright rather than assuming u = 0.
        let anchors = [browCentre, mouthCentre, chin].map(local)
        let fitted = fitMidline(anchors, at: local(picked).v)

        // Eye widths, projected onto the pupil axis so roll does not leak in.
        func spanU(_ list: [CGPoint]) -> Double {
            let us = list.map { local($0).u }
            guard let low = us.min(), let high = us.max() else { return 0 }
            return high - low
        }

        // Distances from the canthi midline, which is the reference this run
        // is establishing.
        let midlineU = canthiU.isNaN ? 0 : canthiU
        let leftFrom = abs(local(leftPupil).u - midlineU)
        let rightFrom = abs(local(rightPupil).u - midlineU)

        let contourUs = contour.map { local($0).u - midlineU }
        let negativeHalf = abs(contourUs.filter { $0 < 0 }.min() ?? 0)
        let positiveHalf = contourUs.filter { $0 > 0 }.max() ?? 0
        let contourRatio = min(negativeHalf, positiveHalf) > 1e-6
            ? max(negativeHalf, positiveHalf) / min(negativeHalf, positiveHalf)
            : .nan

        return Row(
            name: url.lastPathComponent,
            interocular: interocular,
            rollDegrees: rollDegrees,
            crestCount: crest.count,
            crestFirstU: crest.first.map { local($0).u } ?? .nan,
            crestLastU: crest.last.map { local($0).u } ?? .nan,
            crestSpanV: (crest.map { local($0).v }.max() ?? 0)
                - (crest.map { local($0).v }.min() ?? 0),
            currentNoseU: local(picked).u,
            currentNoseV: local(picked).v,
            crestOtherEndU: local(otherEnd).u,
            crestMeanU: crest.isEmpty ? .nan
                : crest.map { local($0).u }.reduce(0, +) / Double(crest.count),
            noseCentroidU: local(centroid(nose)).u,
            browU: local(browCentre).u,
            mouthU: local(mouthCentre).u,
            chinU: local(chin).u,
            innerCanthiU: canthiU,
            fittedMidlineU: fitted,
            leftEyeWidth: spanU(leftEye),
            rightEyeWidth: spanU(rightEye),
            leftPupilFromMidline: leftFrom,
            rightPupilFromMidline: rightFrom,
            contourRatio: contourRatio,
            visionYaw: face.yaw.map { $0.doubleValue * 180 / .pi },
            visionRoll: face.roll.map { $0.doubleValue * 180 / .pi },
            visionPitch: face.pitch.map { $0.doubleValue * 180 / .pi })
    }

    /// Least-squares `u = a + b·v` through the anchors, evaluated at `v`.
    static func fitMidline(_ anchors: [(u: Double, v: Double)], at v: Double) -> Double {
        guard anchors.count >= 2 else { return anchors.first?.u ?? 0 }
        let n = Double(anchors.count)
        let meanV = anchors.reduce(0) { $0 + $1.v } / n
        let meanU = anchors.reduce(0) { $0 + $1.u } / n
        let covariance = anchors.reduce(0) { $0 + ($1.v - meanV) * ($1.u - meanU) }
        let variance = anchors.reduce(0) { $0 + ($1.v - meanV) * ($1.v - meanV) }
        guard variance > 1e-9 else { return meanU }
        let slope = covariance / variance
        return meanU + slope * (v - meanV)
    }
}
