import Foundation

/// Focus and motion blur.
///
/// Two questions that look like one: *is there high-frequency energy?* and
/// *is what energy there is spread evenly across directions?* Defocus fails
/// the first. Motion blur passes the first and fails the second, because a
/// moving camera removes detail along the direction of travel and leaves it
/// intact across that direction.
///
/// Separating them matters for the user-facing half. "Hold still" and "let it
/// focus" are different instructions, and a gate that says only "too blurry"
/// sends half the people who see it to do the wrong thing.
enum QualityFocus {

    /// What the focus pass measured.
    struct Reading: Sendable, Equatable {
        /// Variance of the Laplacian over face pixels.
        let laplacianVariance: Double
        /// Mean squared gradient magnitude over face pixels (Tenengrad).
        let tenengrad: Double
        /// 0 = energy equal in all directions, 1 = energy on one axis only.
        let anisotropy: Double
        /// Direction of the dominant gradient axis, radians, 0..<pi.
        let dominantAxis: Double
        /// Face pixels the reading is over. Below a few thousand the variance
        /// estimate is too unstable to threshold.
        let sampleCount: Int
    }

    /// Measure focus over the masked region.
    ///
    /// - Parameters:
    ///   - luma: 0...255 luma at the working resolution.
    ///   - mask: true for pixels belonging to the face.
    static func measure(
        luma: [Double],
        mask: [Bool],
        width: Int,
        height: Int
    ) -> Reading {
        let sampleCount = QualitySignal.maskedCount(mask)
        guard sampleCount > 0, width > 2, height > 2 else {
            return Reading(
                laplacianVariance: 0,
                tenengrad: 0,
                anisotropy: 0,
                dominantAxis: 0,
                sampleCount: sampleCount
            )
        }

        // The Laplacian is computed over the whole frame and only then masked.
        // Computing it over a masked copy would put a huge artificial step at
        // the mask boundary — the same failure `SkinMorphology` hit when a
        // Gaussian at sigma 5 reached the hairline, and the reason that file
        // inpaints outward ring by ring before filtering.
        let lap = QualitySignal.laplacian(luma, width: width, height: height)
        let interior = QualityFocus.erode(mask, width: width, height: height, radius: 2)
        let maskedLaplacian = QualitySignal.masked(lap, mask: interior)
        let laplacianVariance = QualitySignal.variance(maskedLaplacian)

        let (dx, dy) = QualitySignal.gradient(luma, width: width, height: height)

        var gradientEnergy = 0.0
        var sumXX = 0.0
        var sumYY = 0.0
        var sumXY = 0.0
        var counted = 0
        for index in 0..<min(interior.count, dx.count) where interior[index] {
            let gx = dx[index]
            let gy = dy[index]
            gradientEnergy += gx * gx + gy * gy
            sumXX += gx * gx
            sumYY += gy * gy
            sumXY += gx * gy
            counted += 1
        }
        let tenengrad = counted > 0 ? gradientEnergy / Double(counted) : 0

        // The gradient structure tensor's eigenvalues give the energy along and
        // across the dominant axis. Coherence — their normalised difference —
        // is the standard anisotropy measure and is exactly the discriminator
        // wanted here.
        var anisotropy = 0.0
        var dominantAxis = 0.0
        if counted > 0 {
            let xx = sumXX / Double(counted)
            let yy = sumYY / Double(counted)
            let xy = sumXY / Double(counted)
            let trace = xx + yy
            let diff = xx - yy
            let root = sqrt(diff * diff + 4 * xy * xy)
            if trace > 1e-9 {
                anisotropy = QualitySignal.clamp01(root / trace)
            }
            dominantAxis = 0.5 * atan2(2 * xy, diff)
            if dominantAxis < 0 { dominantAxis += Double.pi }
        }

        return Reading(
            laplacianVariance: laplacianVariance,
            tenengrad: tenengrad,
            anisotropy: anisotropy,
            dominantAxis: dominantAxis,
            sampleCount: counted
        )
    }

    /// Turn a reading into findings.
    ///
    /// Note the ordering: a frame that is both soft *and* directional is
    /// reported as motion blur, not defocus, because that is the actionable
    /// diagnosis. A frame that is soft and isotropic is defocus.
    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        var out: [QualityMeasure.Finding] = []

        // Too few samples to say anything. Report nothing rather than a
        // confident reading from noise — the same principle as the coverage
        // fix in SkinSigns.
        guard reading.sampleCount >= 2000 else { return out }

        let soft = reading.laplacianVariance < QualityThresholds.laplacianVarianceFloor
            || reading.tenengrad < QualityThresholds.tenengradFloor
        let directional = reading.anisotropy > QualityThresholds.motionAnisotropyCeiling

        if soft && directional {
            out.append(QualityMeasure.Finding(
                defect: .motionBlurred,
                severity: reading.laplacianVariance < QualityThresholds.laplacianVarianceHardFloor
                    ? .disqualifying : .marginal,
                value: reading.anisotropy,
                threshold: QualityThresholds.motionAnisotropyCeiling,
                metric: "gradientAnisotropy"
            ))
        } else if soft {
            let severity: QualityMeasure.Severity =
                reading.laplacianVariance < QualityThresholds.laplacianVarianceHardFloor
                ? .disqualifying : .marginal
            out.append(QualityMeasure.Finding(
                defect: .defocused,
                severity: severity,
                value: reading.laplacianVariance,
                threshold: QualityThresholds.laplacianVarianceFloor,
                metric: "laplacianVariance"
            ))
        }

        return out
    }

    // MARK: - Helpers

    /// Shrink a mask by `radius`, so metrics never sample the boundary.
    ///
    /// A derivative taken at the edge of a face mask reads the silhouette,
    /// which is an enormous edge that has nothing to do with focus. Eroding
    /// costs a ring of pixels and removes the artefact entirely.
    static func erode(
        _ mask: [Bool],
        width: Int,
        height: Int,
        radius: Int
    ) -> [Bool] {
        guard radius > 0 else { return mask }
        var output = [Bool](repeating: false, count: mask.count)
        for y in 0..<height {
            for x in 0..<width {
                let index = y * width + x
                guard mask[index] else { continue }
                var keep = true
                var dy = -radius
                while dy <= radius && keep {
                    var dx = -radius
                    while dx <= radius && keep {
                        let sx = x + dx
                        let sy = y + dy
                        if sx < 0 || sy < 0 || sx >= width || sy >= height {
                            keep = false
                        } else if !mask[sy * width + sx] {
                            keep = false
                        }
                        dx += 1
                    }
                    dy += 1
                }
                output[index] = keep
            }
        }
        return output
    }
}
