import CoreGraphics
import Foundation

/// Region masks in which every pixel belongs to exactly one region.
///
/// ## Why this exists rather than a change to `SkinRegions`
///
/// `SkinRegions.build` assigns a pixel to **every** region whose ellipse
/// contains it. That is deliberate and correct for what it was built for: the
/// skin readout wants each anatomical area measured over all of the skin that
/// belongs to it, and a cheek that shades into a jaw is genuinely both.
///
/// It is wrong for a control. `BilateralControl` judges one region pair against
/// the spread of the others on the premise that they *share the frame but not
/// the condition*. Overlapping masks break that premise exactly where it
/// matters: a flush confined to one cheek also lands in the smile line and the
/// jaw, so the pairs meant to be unaffected are affected, and the effect
/// inflates the floor it then has to clear.
///
/// Measured. Injecting a flush into one cheek of a real photograph raised the
/// leave-one-out spread from 0.55 to 2.20 index points — a fourfold rise in the
/// floor, caused by the injection leaking into its own controls.
///
/// **`SkinRegions` is not changed**, because `SkinWeights` is trained on a
/// simulator of `SkinFeatureExtractor` and that extractor measures over those
/// masks. Narrowing them would shift every feature the model was fitted to and
/// silently decalibrate the whole skin readout. So the disjoint version lives
/// here, is used only by the bilateral comparison, and leaves the readout
/// exactly as it was.
///
/// ## How overlaps are resolved
///
/// Each pixel goes to the region whose ellipse it sits furthest inside,
/// measured as normalised radius — `(du/ru)² + (dv/rv)²`, the same quantity
/// `SkinRegions` thresholds at 1. Nearest-centre would be wrong: the regions
/// have very different sizes, and a pixel deep inside a large cheek can be
/// closer to the centre of a small crow's-feet patch than to the cheek's.
///
/// Midline regions take part in the competition and are then discarded. A pixel
/// shared between a cheek and the nose belongs to the nose and must not be
/// measured as cheek; dropping the midline regions before resolving would hand
/// that pixel to the cheek instead of excluding it.
struct BilateralRegions {

    /// Disjoint masks for the paired regions, keyed by region.
    let masks: [SkinRegion: [UInt8]]
    let areas: [SkinRegion: Int]
    let width: Int
    let height: Int
    /// How many pixels were claimed by more than one region before resolution.
    ///
    /// Kept because it is the size of the problem this type exists for, and a
    /// build in which it is zero means either a very unusual face or a
    /// `SkinRegions` that has quietly stopped overlapping.
    let contestedPixels: Int

    func mask(_ region: SkinRegion) -> [UInt8] {
        masks[region] ?? [UInt8](repeating: 0, count: width * height)
    }

    func area(_ region: SkinRegion) -> Int { areas[region] ?? 0 }

    /// Whether a region kept enough pixels to say anything about.
    ///
    /// The same floor `SkinRegionMap.isUsable` applies, re-checked here because
    /// resolution only ever removes pixels: a region that was usable while
    /// sharing its edges with two neighbours may not be usable alone.
    func isUsable(_ region: SkinRegion, unit: Double) -> Bool {
        Double(area(region)) >= max(24, unit * unit * 0.05)
    }

    /// Resolve a region map into disjoint masks.
    static func build(from map: SkinRegionMap) -> BilateralRegions {
        let frame = map.frame
        let paired = Set(BilateralRegionPair.all.flatMap { [$0.negative, $0.positive] })

        // Every region competes, including the midline ones, so that a pixel
        // belonging to the nose is removed from the cheek rather than handed
        // to it.
        let shapes = SkinRegion.allCases.map { region in
            (region: region, shape: SkinRegions.shape(region, frame: frame))
        }

        var masks: [SkinRegion: [UInt8]] = [:]
        var areas: [SkinRegion: Int] = [:]
        for region in paired {
            masks[region] = [UInt8](repeating: 0, count: map.width * map.height)
            areas[region] = 0
        }

        var contested = 0

        for y in 0..<map.height {
            for x in 0..<map.width {
                let index = y * map.width + x
                // Only pixels the region map already accepted: this narrows an
                // existing mask and never widens it, so nothing outside the
                // measured skin can enter.
                guard map.all[index] == 1 else { continue }

                let local = frame.toLocal(x: x, y: y)

                var best: SkinRegion?
                var bestRadius = Double.infinity
                var claims = 0

                for entry in shapes {
                    let du = (local.u - entry.shape.u) / max(0.01, entry.shape.ru)
                    let dv = (local.v - entry.shape.v) / max(0.01, entry.shape.rv)
                    let radius = du * du + dv * dv
                    guard radius <= 1 else { continue }
                    claims += 1
                    if radius < bestRadius {
                        bestRadius = radius
                        best = entry.region
                    }
                }

                if claims > 1 { contested += 1 }
                guard let best, paired.contains(best) else { continue }
                masks[best]?[index] = 1
                areas[best, default: 0] += 1
            }
        }

        return BilateralRegions(
            masks: masks,
            areas: areas,
            width: map.width,
            height: map.height,
            contestedPixels: contested)
    }
}
