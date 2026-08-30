import CoreGraphics
import Foundation
import XCTest

@testable import Axis

/// What the camera actually measured, before anything interprets it.
///
/// Every case here is the same drawn face with one thing changed, so an
/// assertion that oiliness rises is an assertion about the operator rather than
/// about a picture. See `SkinFixture` for why the landmarks are handed in
/// rather than found by Vision.
final class SkinMeasurementTests: XCTestCase {

    // MARK: - Colour

    func testLabPutsWhiteAtFullLightnessWithNoChroma() {
        let lab = SkinColor.lab(from: .init(r: 255, g: 255, b: 255))
        XCTAssertEqual(lab.l, 100, accuracy: 0.1)
        XCTAssertLessThan(hypot(lab.a, lab.b), 0.1)
    }

    func testIndividualTypologyAngleFallsAsSkinDarkens() {
        func ita(_ r: Double, _ g: Double, _ b: Double) -> Double {
            SkinColor.individualTypologyAngle(SkinColor.lab(from: .init(r: r, g: g, b: b)))
        }
        XCTAssertGreaterThan(ita(245, 215, 195), ita(200, 150, 120))
        XCTAssertGreaterThan(ita(200, 150, 120), ita(96, 66, 52))
    }

    /// The reason the erythema index exists rather than "red minus green": on a
    /// deeply pigmented face the red channel is low everywhere, and a naive
    /// difference reads that as inflammation.
    func testErythemaIndexSeparatesRednessFromPigment() {
        let paleCalm = SkinColor.RGB(r: 226, g: 186, b: 166)
        let deepCalm = SkinColor.RGB(r: 120, g: 84, b: 68)
        func naive(_ c: SkinColor.RGB) -> Double { c.r - (c.g + c.b) / 2 }

        let naiveGap = abs(naive(deepCalm) - naive(paleCalm))
        let correctedGap = abs(SkinColor.erythemaIndex(deepCalm) - SkinColor.erythemaIndex(paleCalm))
        XCTAssertLessThan(correctedGap, naiveGap, "the corrected index must bring two calm faces closer together")
    }

    func testErythemaIndexRisesWhenTheSameSkinIsInflamed() {
        XCTAssertGreaterThan(
            SkinColor.erythemaIndex(.init(r: 236, g: 172, b: 158)),
            SkinColor.erythemaIndex(.init(r: 226, g: 190, b: 172))
        )
    }

    /// Skin is not grey, so a grey-world cast estimate reports a heavy cast on
    /// every correctly exposed photograph of a face.
    func testColourCastDoesNotFireOnSkinUnderWhiteLight() {
        XCTAssertLessThan(SkinColor.castDeviation(mean: .init(r: 218, g: 168, b: 140)), 0.35)
        XCTAssertGreaterThan(SkinColor.castDeviation(mean: .init(r: 240, g: 150, b: 96)), 0.6)
    }

    func testColourCastDoesNotCallADarkComplexionACast() {
        let pale = SkinColor.castDeviation(mean: .init(r: 232, g: 180, b: 152))
        let deep = SkinColor.castDeviation(mean: .init(r: 116, g: 90, b: 76))
        XCTAssertLessThan(abs(pale - deep), 0.3)
    }

    // MARK: - Morphology

    func testLargestComponentKeepsTheBigRegionAndDropsTheSpeck() {
        let width = 10
        var mask = [UInt8](repeating: 0, count: 100)
        for y in 1..<6 { for x in 1..<6 { mask[y * width + x] = 1 } }
        mask[9 * width + 9] = 1

        let blob = SkinMorphology.largestComponent(mask, width: width, height: 10)
        XCTAssertEqual(SkinMorphology.count(of: blob), 25)
        XCTAssertEqual(blob[9 * width + 9], 0)
    }

    func testCloseFillsAHoleWithoutChangingTheOutline() {
        let width = 9
        var mask = [UInt8](repeating: 1, count: 81)
        mask[4 * width + 4] = 0
        let closed = SkinMorphology.close(mask, width: width, height: 9, radius: 1)
        XCTAssertEqual(closed[4 * width + 4], 1)
        XCTAssertEqual(SkinMorphology.count(of: closed), 81)
    }

    /// A crease is long and thin; a mark is round; a band-pass run over the edge
    /// of something larger than its scale makes curved fragments that are
    /// neither. All three gates earn their place.
    func testBlobGatesRejectStrokesAndFragments() {
        let width = 40
        var line = [UInt8](repeating: 0, count: 1600)
        for x in 5..<35 { line[20 * width + x] = 1 }
        XCTAssertEqual(SkinMorphology.labelBlobs(line, width: width, height: 40, minArea: 4, maxArea: 400).count, 1)
        XCTAssertEqual(
            SkinMorphology.labelBlobs(line, width: width, height: 40, minArea: 4, maxArea: 400, maxElongation: 2.5).count,
            0
        )

        // An L-shape: squarish bounding box, barely occupied.
        var corner = [UInt8](repeating: 0, count: 1600)
        for i in 0..<12 {
            corner[(10 + i) * width + 10] = 1
            corner[10 * width + (10 + i)] = 1
        }
        XCTAssertEqual(
            SkinMorphology.labelBlobs(corner, width: width, height: 40, minArea: 4, maxArea: 400, maxElongation: 2.5).count,
            1
        )
        XCTAssertEqual(
            SkinMorphology.labelBlobs(
                corner, width: width, height: 40, minArea: 4, maxArea: 400,
                maxElongation: 2.5, minFill: 0.45
            ).count,
            0
        )
    }

    // MARK: - Texture

    /// The property that matters most: a smooth surface has to come back near
    /// zero. Frangi's own normalisation divides by the frame's largest
    /// response, which on a flat surface promotes the largest speck of noise to
    /// a strong ridge — so without the absolute floor every face measures as
    /// lined.
    func testRidgeFilterReturnsAlmostNothingOnASmoothSurface() {
        var random = SkinRandom(seed: 9)
        let field = (0..<(96 * 96)).map { _ in 180 + (random.next() - 0.5) * 4 }
        let ridges = SkinTexture.ridges(field, width: 96, height: 96, sigma: 2)
        XCTAssertLessThan(mean(ridges.strength), 0.05)
    }

    func testRidgeFilterRespondsToADarkCreaseAndMoreToADeeperOne() {
        let shallow = SkinTexture.ridges(horizontalLines(depth: 8), width: 96, height: 96, sigma: 2)
        let deep = SkinTexture.ridges(horizontalLines(depth: 45), width: 96, height: 96, sigma: 2)
        XCTAssertGreaterThan(mean(deep.strength), 0.05)
        XCTAssertGreaterThan(mean(deep.strength), mean(shallow.strength))
    }

    /// The rim of a bright patch has a positive principal curvature too, so
    /// curvature alone made an oily forehead grow a ring of apparent wrinkle.
    /// A valley has higher ground on both sides; a rim has it on one.
    func testARidgeNeedsHigherGroundOnBothSides() {
        var field = [Double](repeating: 140, count: 96 * 96)
        // A bright plateau occupying the left half, with a soft edge.
        for y in 0..<96 {
            for x in 0..<96 {
                let t = clamp01(Double(48 - x) / 6)
                field[y * 96 + x] = 140 + 50 * t
            }
        }
        let rim = SkinTexture.ridges(field, width: 96, height: 96, sigma: 2)
        XCTAssertLessThan(mean(rim.strength), 0.05, "a step edge is not a crease")

        let crease = SkinTexture.ridges(horizontalLines(depth: 45), width: 96, height: 96, sigma: 2)
        XCTAssertGreaterThan(mean(crease.strength), mean(rim.strength))
    }

    func testRidgeFilterIgnoresABrightRidge() {
        var field = [Double](repeating: 140, count: 96 * 96)
        for y in 20..<23 { for x in 0..<96 { field[y * 96 + x] = 210 } }
        let ridges = SkinTexture.ridges(field, width: 96, height: 96, sigma: 2)
        XCTAssertEqual(ridges.strength[21 * 96 + 48], 0)
    }

    func testHorizontalLinesReportAsHorizontal() {
        let field = SkinTexture.multiScaleRidges(
            horizontalLines(depth: 40), width: 96, height: 96, sigmas: [1.5, 2.5]
        )
        let mask = [UInt8](repeating: 1, count: 96 * 96)
        let along = SkinTexture.measureLines(field, mask: mask, width: 96, expectedAngle: 0, tolerance: .pi / 5, unit: 20)
        let across = SkinTexture.measureLines(field, mask: mask, width: 96, expectedAngle: .pi / 2, tolerance: .pi / 5, unit: 20)
        XCTAssertGreaterThan(along.alignment, across.alignment)
        XCTAssertGreaterThan(along.alignment, 0.6)
    }

    /// Skin grain lifts the minimum channel one pixel at a time and sebum lifts
    /// it over a patch. Telling those apart is the difference between "matte but
    /// textured" and "oily", which is the most consequential call this makes.
    func testGrainIsNotMistakenForASebumFilm() {
        var random = SkinRandom(seed: 3)
        var pixels = [UInt8](repeating: 255, count: 96 * 96 * 4)
        for index in 0..<(96 * 96) {
            let jitter = (random.next() - 0.5) * 26
            let p = index * 4
            pixels[p] = UInt8(clamp(218 + jitter, 0, 255))
            pixels[p + 1] = UInt8(clamp(168 + jitter, 0, 255))
            pixels[p + 2] = UInt8(clamp(140 + jitter, 0, 255))
        }
        let raster = SkinRaster(width: 96, height: 96, pixels: pixels)
        let measure = SkinTexture.measureSpecular(
            minimumChannel: raster.minimumChannel(), luma: raster.luma(),
            mask: [UInt8](repeating: 1, count: 96 * 96), width: 96, height: 96, unit: 40
        )
        XCTAssertLessThan(measure.coverage, 0.12)
    }

    // MARK: - Helpers

    private func horizontalLines(depth: Double, spacing: Int = 16, thickness: Int = 3) -> [Double] {
        var field = [Double](repeating: 180, count: 96 * 96)
        for y in 0..<96 where y % spacing < thickness {
            for x in 0..<96 { field[y * 96 + x] = 180 - depth }
        }
        return field
    }

    private func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }
}
