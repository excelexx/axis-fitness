import Foundation

/// Binary mask operations. Small, explicit, and written against a flat
/// `[UInt8]` rather than a bitmap type, so every caller can index a mask with
/// the same `y * width + x` it uses for the pixels.
enum SkinMorphology {

    /// Binary dilation with a plus-shaped kernel, applied `radius` times.
    static func dilate(_ mask: [UInt8], width: Int, height: Int, radius: Int) -> [UInt8] {
        var current = mask
        for _ in 0..<max(0, radius) {
            var next = [UInt8](repeating: 0, count: current.count)
            for y in 0..<height {
                for x in 0..<width {
                    let index = y * width + x
                    if current[index] == 1 {
                        next[index] = 1
                        continue
                    }
                    let up = y > 0 ? current[index - width] : 0
                    let down = y < height - 1 ? current[index + width] : 0
                    let left = x > 0 ? current[index - 1] : 0
                    let right = x < width - 1 ? current[index + 1] : 0
                    if up == 1 || down == 1 || left == 1 || right == 1 { next[index] = 1 }
                }
            }
            current = next
        }
        return current
    }

    static func erode(_ mask: [UInt8], width: Int, height: Int, radius: Int) -> [UInt8] {
        var current = mask
        for _ in 0..<max(0, radius) {
            var next = [UInt8](repeating: 0, count: current.count)
            for y in 0..<height {
                for x in 0..<width {
                    let index = y * width + x
                    guard current[index] == 1 else { continue }
                    // A pixel on the frame edge is treated as surrounded, so a
                    // face that runs off the top of the photograph is not
                    // eroded away from that edge inward.
                    let up = y > 0 ? current[index - width] : 1
                    let down = y < height - 1 ? current[index + width] : 1
                    let left = x > 0 ? current[index - 1] : 1
                    let right = x < width - 1 ? current[index + 1] : 1
                    if up == 1 && down == 1 && left == 1 && right == 1 { next[index] = 1 }
                }
            }
            current = next
        }
        return current
    }

    /// Dilate then erode. Fills the eye and mouth holes so a face arrives as
    /// one connected shape rather than as several pieces.
    static func close(_ mask: [UInt8], width: Int, height: Int, radius: Int) -> [UInt8] {
        erode(dilate(mask, width: width, height: height, radius: radius),
              width: width, height: height, radius: radius)
    }

    /// Largest 4-connected component, returned as a mask.
    ///
    /// A mask rather than a bounding box: a box would include the background
    /// either side of a tilted head, and every measurement downstream would
    /// then be taken partly on the wall.
    static func largestComponent(_ mask: [UInt8], width: Int, height: Int) -> [UInt8] {
        var labels = [Int32](repeating: -1, count: mask.count)
        var stack: [Int] = []
        stack.reserveCapacity(1024)
        var best: Int32 = -1
        var bestArea = 0
        var label: Int32 = 0

        for start in 0..<mask.count {
            guard mask[start] == 1, labels[start] == -1 else { continue }
            labels[start] = label
            stack.removeAll(keepingCapacity: true)
            stack.append(start)
            var area = 0

            while let index = stack.popLast() {
                area += 1
                let x = index % width
                let y = index / width
                if x > 0 { visit(index - 1) }
                if x < width - 1 { visit(index + 1) }
                if y > 0 { visit(index - width) }
                if y < height - 1 { visit(index + width) }
            }

            if area > bestArea {
                bestArea = area
                best = label
            }
            label += 1
        }

        var out = [UInt8](repeating: 0, count: mask.count)
        if best >= 0 {
            for index in 0..<labels.count where labels[index] == best { out[index] = 1 }
        }
        return out

        func visit(_ index: Int) {
            if mask[index] == 1, labels[index] == -1 {
                labels[index] = label
                stack.append(index)
            }
        }
    }

    /// How many pixels a mask covers.
    static func count(of mask: [UInt8]) -> Int {
        var total = 0
        for value in mask where value == 1 { total += 1 }
        return total
    }

    /// Bounding box of a mask, in pixels. Empty when the mask is empty.
    static func bounds(of mask: [UInt8], width: Int, height: Int) -> (x: Int, y: Int, width: Int, height: Int) {
        var minX = width
        var maxX = -1
        var minY = height
        var maxY = -1
        for index in 0..<mask.count where mask[index] == 1 {
            let x = index % width
            let y = index / width
            minX = min(minX, x)
            maxX = max(maxX, x)
            minY = min(minY, y)
            maxY = max(maxY, y)
        }
        guard maxX >= 0 else { return (0, 0, 0, 0) }
        return (minX, minY, maxX - minX + 1, maxY - minY + 1)
    }

    /// One blob found by `labelBlobs`.
    struct Blob {
        let area: Int
        let width: Int
        let height: Int
        /// Longer side over shorter. A spot is near 1; a crease is not.
        var elongation: Double {
            Double(max(width, height)) / Double(max(1, min(width, height)))
        }

        /// Share of the bounding box the blob actually fills.
        ///
        /// A filled disc is about 0.79. A band-pass run over the *edge* of
        /// something larger than the filter's scale produces curved ring
        /// fragments, and those have a squarish bounding box they barely
        /// occupy — so elongation alone lets them through, and a field of
        /// pigmented marks gets counted a second time as pores.
        var fill: Double {
            Double(area) / Double(max(1, width * height))
        }
    }

    /// 8-connected blobs inside an area gate, optionally rejecting elongated
    /// ones.
    ///
    /// The elongation gate is what makes this usable for counting spots:
    /// thresholding a band-pass over a lined face produces plenty of blobs
    /// inside any sensible area range, and they are all long and thin. Counting
    /// them as marks is how a wrinkle turns into a report of
    /// hyperpigmentation — and then into the wrong ingredient.
    static func labelBlobs(
        _ mask: [UInt8],
        width: Int,
        height: Int,
        minArea: Int,
        maxArea: Int,
        maxElongation: Double = .infinity,
        minFill: Double = 0
    ) -> [Blob] {
        var seen = [UInt8](repeating: 0, count: mask.count)
        var stack: [Int] = []
        var blobs: [Blob] = []

        for start in 0..<mask.count {
            guard mask[start] == 1, seen[start] == 0 else { continue }
            seen[start] = 1
            stack.removeAll(keepingCapacity: true)
            stack.append(start)

            var area = 0
            var minX = width
            var maxX = 0
            var minY = height
            var maxY = 0

            while let index = stack.popLast() {
                area += 1
                let x = index % width
                let y = index / width
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)

                for dy in -1...1 {
                    let ny = y + dy
                    guard ny >= 0, ny < height else { continue }
                    for dx in -1...1 {
                        let nx = x + dx
                        guard nx >= 0, nx < width else { continue }
                        let neighbour = ny * width + nx
                        if mask[neighbour] == 1, seen[neighbour] == 0 {
                            seen[neighbour] = 1
                            stack.append(neighbour)
                        }
                    }
                }
            }

            guard area >= minArea, area <= maxArea else { continue }
            let blob = Blob(area: area, width: maxX - minX + 1, height: maxY - minY + 1)
            guard blob.elongation <= maxElongation, blob.fill >= minFill else { continue }
            blobs.append(blob)
        }

        return blobs
    }
}
