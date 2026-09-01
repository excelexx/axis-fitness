import Foundation

/// Eigen- and singular-value decomposition for 3x3 matrices.
///
/// ## Why this is hand-written
///
/// `FaceAlignment` needs exactly one thing from linear algebra: the SVD of a
/// 3x3 cross-covariance matrix. Accelerate can do it, but Accelerate is not
/// available to the no-Xcode gate that checks this module in under two seconds,
/// and a dependency that forces every check onto a device is a dependency that
/// stops the checks being run.
///
/// Three-by-three is also the size at which the classical algorithm is simply
/// better: Jacobi rotations on a symmetric matrix converge in a handful of
/// sweeps, are unconditionally stable, and are short enough to read. Nothing
/// here is novel and none of it should be clever.
///
/// ## The one numerical decision worth stating
///
/// Everything is `Double`. The inputs are sums of products of coordinates
/// around 0.1 metres, and the quantity eventually reported is a difference of
/// around 0.0001 metres. In `Float` that difference sits close enough to the
/// representable gap between the accumulated sums to be visibly quantised, and
/// a measurement that moves in visible steps invites a reader to interpret the
/// steps.
enum SymmetricEigen {

    /// Eigenvalues and eigenvectors of a symmetric 3x3, largest first.
    struct Eigen {
        /// Descending.
        let values: [Double]
        /// `vectors[i]` is the unit eigenvector for `values[i]`.
        let vectors: [[Double]]
    }

    /// Off-diagonal magnitude below which the matrix is called diagonal.
    ///
    /// Relative to the matrix's own scale, not absolute: a covariance built
    /// from metres and one built from millimetres differ by a factor of a
    /// million, and a fixed epsilon would over-rotate one and under-rotate the
    /// other.
    static let convergenceRatio = 1e-14

    /// Hard cap on sweeps. Jacobi on a 3x3 converges in well under ten; this
    /// exists so a pathological input cannot spin rather than return.
    static let maximumSweeps = 32

    /// Jacobi eigendecomposition of a symmetric 3x3.
    ///
    /// The caller is trusted to pass a symmetric matrix — every caller here
    /// builds one as AᵀA — and asymmetry is not checked because the check would
    /// cost more than the routine.
    static func eigen(symmetric matrix: [[Double]]) -> Eigen? {
        guard matrix.count == 3, matrix.allSatisfy({ $0.count == 3 }) else { return nil }
        guard matrix.allSatisfy({ $0.allSatisfy(\.isFinite) }) else { return nil }

        var a = matrix
        var v: [[Double]] = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

        let scale = (0..<3).reduce(0.0) { partial, row in
            max(partial, (0..<3).reduce(0.0) { max($1 == row ? $0 : $0, abs(a[row][$1])) })
        }
        // An all-zero matrix is already diagonal, and its eigenvectors are
        // arbitrary. Returning the identity basis is the honest answer; the
        // caller decides whether zero eigenvalues are usable.
        guard scale > 0 else { return Eigen(values: [0, 0, 0], vectors: v) }
        let threshold = scale * convergenceRatio

        for _ in 0..<maximumSweeps {
            // Largest off-diagonal element.
            var p = 0
            var q = 1
            var largest = abs(a[0][1])
            for (row, column) in [(0, 2), (1, 2)] where abs(a[row][column]) > largest {
                largest = abs(a[row][column])
                p = row
                q = column
            }
            if largest <= threshold { break }

            // The rotation annihilating a[p][q]. `t` is chosen as the smaller
            // root, which is what keeps Jacobi stable: the larger root is a
            // valid rotation too and accumulates error.
            let theta = (a[q][q] - a[p][p]) / (2 * a[p][q])
            let t = (theta >= 0 ? 1.0 : -1.0) / (abs(theta) + (theta * theta + 1).squareRoot())
            let c = 1 / (t * t + 1).squareRoot()
            let s = t * c

            var next = a
            next[p][p] = a[p][p] - t * a[p][q]
            next[q][q] = a[q][q] + t * a[p][q]
            next[p][q] = 0
            next[q][p] = 0
            for r in 0..<3 where r != p && r != q {
                next[r][p] = c * a[r][p] - s * a[r][q]
                next[p][r] = next[r][p]
                next[r][q] = s * a[r][p] + c * a[r][q]
                next[q][r] = next[r][q]
            }
            a = next

            for r in 0..<3 {
                let vp = v[r][p]
                let vq = v[r][q]
                v[r][p] = c * vp - s * vq
                v[r][q] = s * vp + c * vq
            }
        }

        let pairs = (0..<3)
            .map { (value: a[$0][$0], vector: [v[0][$0], v[1][$0], v[2][$0]]) }
            .sorted { $0.value > $1.value }
        return Eigen(values: pairs.map(\.value), vectors: pairs.map(\.vector))
    }

    /// U, singular values, and V for a general 3x3, singular values descending.
    struct SVD {
        /// Column-major: `u[row][column]`.
        let u: [[Double]]
        let singularValues: [Double]
        /// Column-major: `v[row][column]`.
        let v: [[Double]]
    }

    /// A singular value below this fraction of the largest is treated as zero.
    ///
    /// At that point the corresponding U column is not determined by the data
    /// and is completed by orthogonality instead — see below. Reading it out of
    /// `M v / σ` would be dividing by noise.
    static let rankTolerance = 1e-9

    /// SVD via the eigendecomposition of MᵀM.
    ///
    /// The textbook caution about this route is that squaring the matrix
    /// squares its condition number. It does, and it does not matter here: the
    /// only consumer is Kabsch, which uses U and V and discards the singular
    /// values entirely, and the rotation is insensitive to precision lost in
    /// the magnitudes.
    ///
    /// Returns nil only when the matrix has rank below two, where the rotation
    /// really is unconstrained about an axis and any answer would be invented.
    static func singularValueDecomposition3x3(_ m: [[Double]]) -> SVD? {
        guard m.count == 3, m.allSatisfy({ $0.count == 3 }) else { return nil }
        guard m.allSatisfy({ $0.allSatisfy(\.isFinite) }) else { return nil }

        // MᵀM, symmetric positive semi-definite.
        var mtm = [[Double]](repeating: [Double](repeating: 0, count: 3), count: 3)
        for row in 0..<3 {
            for column in 0..<3 {
                mtm[row][column] = (0..<3).reduce(0) { $0 + m[$1][row] * m[$1][column] }
            }
        }
        guard let eig = eigen(symmetric: mtm) else { return nil }

        // Clamped at zero: an eigenvalue of a PSD matrix cannot be negative,
        // but round-off produces small negatives and a square root of one is a
        // NaN that would travel all the way to a reported millimetre.
        let singularValues = eig.values.map { max($0, 0).squareRoot() }
        guard let largest = singularValues.first, largest > 0 else { return nil }

        let v = (0..<3).map { row in (0..<3).map { column in eig.vectors[column][row] } }

        var u = [[Double]](repeating: [Double](repeating: 0, count: 3), count: 3)
        var determined: [Int] = []
        for column in 0..<3 where singularValues[column] > largest * rankTolerance {
            let vc = (0..<3).map { v[$0][column] }
            let mv = (0..<3).map { row in (0..<3).reduce(0.0) { $0 + m[row][$1] * vc[$1] } }
            for row in 0..<3 { u[row][column] = mv[row] / singularValues[column] }
            determined.append(column)
        }

        switch determined.count {
        case 3:
            break
        case 2:
            // Rank two: the third U column is fixed by orthogonality, so
            // complete it with a cross product rather than dividing by a
            // singular value indistinguishable from zero. A planar point set
            // lands here and is perfectly alignable.
            let missing = (0..<3).first { !determined.contains($0) }!
            let a = (0..<3).map { u[$0][determined[0]] }
            let b = (0..<3).map { u[$0][determined[1]] }
            let cross = [
                a[1] * b[2] - a[2] * b[1],
                a[2] * b[0] - a[0] * b[2],
                a[0] * b[1] - a[1] * b[0],
            ]
            let length = (cross[0] * cross[0] + cross[1] * cross[1] + cross[2] * cross[2])
                .squareRoot()
            guard length > 0 else { return nil }
            for row in 0..<3 { u[row][missing] = cross[row] / length }
        default:
            // Rank one or zero: rotation about the remaining axis is
            // unconstrained. There is no answer, so there is no answer.
            return nil
        }

        return SVD(u: u, singularValues: singularValues, v: v)
    }
}
