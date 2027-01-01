import Foundation
import simd

public struct SubmapStitchConfig: Equatable, Sendable {
    public var chunkPointCount: Int
    public var voxelSizeMeters: Float
    public var maxCorrespondenceMeters: Float
    public var icpIterations: Int
    public var maxTranslationCorrectionMeters: Float
    public var maxRotationCorrectionDegrees: Float
    public var minNormalDotAlignment: Float

    public init(
        chunkPointCount: Int = 45000,
        voxelSizeMeters: Float = 0.05,
        maxCorrespondenceMeters: Float = 0.16,
        icpIterations: Int = 8,
        maxTranslationCorrectionMeters: Float = 0.18,
        maxRotationCorrectionDegrees: Float = 6.0,
        minNormalDotAlignment: Float = 0.80
    ) {
        self.chunkPointCount = max(1000, chunkPointCount)
        self.voxelSizeMeters = max(0.02, voxelSizeMeters)
        self.maxCorrespondenceMeters = max(0.05, maxCorrespondenceMeters)
        self.icpIterations = max(1, icpIterations)
        self.maxTranslationCorrectionMeters = max(0.02, maxTranslationCorrectionMeters)
        self.maxRotationCorrectionDegrees = max(0.5, maxRotationCorrectionDegrees)
        self.minNormalDotAlignment = max(0.3, min(0.99, minNormalDotAlignment))
    }
}

public struct SubmapStitchReport: Codable, Equatable, Sendable {
    public let submapCount: Int
    public let alignedPairCount: Int
    public let beforeWallRMSMeters: Float
    public let afterWallRMSMeters: Float
    public let maxTranslationCorrectionMeters: Float
    public let maxRotationCorrectionDegrees: Float
    public let elapsedSeconds: Double
    public let didImprove: Bool

    public var beforeWallRMSmm: Float { beforeWallRMSMeters * 1000.0 }
    public var afterWallRMSmm: Float { afterWallRMSMeters * 1000.0 }
}

/// Clean-room native Swift Point-to-Plane ICP Submap Loop-Closure Stitcher &
/// `geomapi`-style weighted quaternion pose averager (`Σ w_i q_i q_iᵀ` dominant eigenvector).
public enum SubmapLoopClosureStitcher {
    private struct Surfel {
        var position: SIMD3<Float>
        var normal: SIMD3<Float>
        var planarity: Float
    }

    private struct Cov3 {
        var count = 0
        var sum = SIMD3<Double>.zero
        var xx = 0.0, xy = 0.0, xz = 0.0, yy = 0.0, yz = 0.0, zz = 0.0

        mutating func add(_ p: SIMD3<Float>) {
            let x = Double(p.x), y = Double(p.y), z = Double(p.z)
            sum.x += x; sum.y += y; sum.z += z
            xx += x * x; xy += x * y; xz += x * z
            yy += y * y; yz += y * z; zz += z * z
            count += 1
        }
    }

    @inline(__always)
    private static func packKey(ix: Int32, iy: Int32, iz: Int32) -> Int64 {
        let bx = Int64(ix) &+ 1_048_576
        let by = Int64(iy) &+ 1_048_576
        let bz = Int64(iz) &+ 1_048_576
        return (bx << 42) | (by << 21) | bz
    }

    private static let deltas27: [Int64] = {
        let sx = Int64(1) << 42
        let sy = Int64(1) << 21
        var out: [Int64] = []
        out.reserveCapacity(27)
        for dx in Int64(-1) ... Int64(1) {
            for dy in Int64(-1) ... Int64(1) {
                for dz in Int64(-1) ... Int64(1) {
                    out.append(dx * sx + dy * sy + dz)
                }
            }
        }
        return out
    }()

    /// Stitches sequential walkthrough chunks using linearized Point-to-Plane ICP to collapse
    /// multi-pass ARKit double-wall drift without modifying raw input arrays.
    public static func stitch(
        points: [PointVertex],
        config: SubmapStitchConfig = SubmapStitchConfig()
    ) -> (points: [PointVertex], report: SubmapStitchReport) {
        let start = CFAbsoluteTimeGetCurrent()
        let beforeRMS = estimateWallRMS(points: points, voxelSize: config.voxelSizeMeters)
        let minPointsForMulti = Int(Float(config.chunkPointCount) * 1.4)
        guard points.count >= minPointsForMulti else {
            return (
                points,
                SubmapStitchReport(
                    submapCount: 1,
                    alignedPairCount: 0,
                    beforeWallRMSMeters: beforeRMS,
                    afterWallRMSMeters: beforeRMS,
                    maxTranslationCorrectionMeters: 0,
                    maxRotationCorrectionDegrees: 0,
                    elapsedSeconds: CFAbsoluteTimeGetCurrent() - start,
                    didImprove: false
                )
            )
        }

        // Partition into sequential walkthrough chunks
        var ranges: [Range<Int>] = []
        var cursor = 0
        while cursor < points.count {
            let end = min(points.count, cursor + config.chunkPointCount)
            if !ranges.isEmpty, end - cursor < config.chunkPointCount / 3 {
                let last = ranges.removeLast()
                ranges.append(last.lowerBound ..< end)
            } else {
                ranges.append(cursor ..< end)
            }
            cursor = end
        }
        guard ranges.count >= 2 else {
            return (
                points,
                SubmapStitchReport(
                    submapCount: 1,
                    alignedPairCount: 0,
                    beforeWallRMSMeters: beforeRMS,
                    afterWallRMSMeters: beforeRMS,
                    maxTranslationCorrectionMeters: 0,
                    maxRotationCorrectionDegrees: 0,
                    elapsedSeconds: CFAbsoluteTimeGetCurrent() - start,
                    didImprove: false
                )
            )
        }

        // Build planar surfels for submap 0 (anchor) and align each subsequent submap onto accumulated model
        var refSurfels = extractSurfels(points: points[ranges[0]], voxelSize: config.voxelSizeMeters)
        var transforms: [simd_float4x4] = [matrix_identity_float4x4]
        var alignedPairs = 0
        var maxTrans: Float = 0
        var maxRotDeg: Float = 0

        for idx in 1 ..< ranges.count {
            let srcSurfels = extractSurfels(points: points[ranges[idx]], voxelSize: config.voxelSizeMeters)
            guard srcSurfels.count >= 30, refSurfels.count >= 30 else {
                transforms.append(matrix_identity_float4x4)
                continue
            }
            let result = alignPointToPlaneICP(source: srcSurfels, target: refSurfels, config: config)
            if result.didConverge {
                transforms.append(result.transform)
                alignedPairs += 1
                let tLen = simd_length(SIMD3<Float>(
                    result.transform.columns.3.x,
                    result.transform.columns.3.y,
                    result.transform.columns.3.z
                ))
                let angleDeg = rotationAngleDegrees(result.transform)
                maxTrans = max(maxTrans, tLen)
                maxRotDeg = max(maxRotDeg, angleDeg)
                // Append transformed surfels so future chunks align against the stitched envelope
                let rot = upperLeft3x3(result.transform)
                let trans = SIMD3<Float>(result.transform.columns.3.x, result.transform.columns.3.y, result.transform.columns.3.z)
                for s in srcSurfels {
                    refSurfels.append(Surfel(position: rot * s.position + trans, normal: simd_normalize(rot * s.normal), planarity: s.planarity))
                }
            } else {
                transforms.append(matrix_identity_float4x4)
                refSurfels.append(contentsOf: srcSurfels)
            }
        }

        guard alignedPairs > 0 else {
            return (
                points,
                SubmapStitchReport(
                    submapCount: ranges.count,
                    alignedPairCount: 0,
                    beforeWallRMSMeters: beforeRMS,
                    afterWallRMSMeters: beforeRMS,
                    maxTranslationCorrectionMeters: 0,
                    maxRotationCorrectionDegrees: 0,
                    elapsedSeconds: CFAbsoluteTimeGetCurrent() - start,
                    didImprove: false
                )
            )
        }

        var stitched: [PointVertex] = []
        stitched.reserveCapacity(points.count)
        for (i, range) in ranges.enumerated() {
            let t = transforms[i]
            let isIdentity = simd_length(SIMD3<Float>(t.columns.3.x, t.columns.3.y, t.columns.3.z)) < 1e-5 && rotationAngleDegrees(t) < 1e-3
            if isIdentity {
                stitched.append(contentsOf: points[range])
            } else {
                let rot = upperLeft3x3(t)
                let trans = SIMD3<Float>(t.columns.3.x, t.columns.3.y, t.columns.3.z)
                for pt in points[range] {
                    let wp = rot * pt.position + trans
                    stitched.append(PointVertex(x: wp.x, y: wp.y, z: wp.z, r: pt.r, g: pt.g, b: pt.b, confidence: pt.confidence))
                }
            }
        }

        let afterRMS = estimateWallRMS(points: stitched, voxelSize: config.voxelSizeMeters)
        let improved = afterRMS < beforeRMS * 0.995
        let report = SubmapStitchReport(
            submapCount: ranges.count,
            alignedPairCount: alignedPairs,
            beforeWallRMSMeters: beforeRMS,
            afterWallRMSMeters: improved ? afterRMS : beforeRMS,
            maxTranslationCorrectionMeters: improved ? maxTrans : 0,
            maxRotationCorrectionDegrees: improved ? maxRotDeg : 0,
            elapsedSeconds: CFAbsoluteTimeGetCurrent() - start,
            didImprove: improved
        )
        return (improved ? stitched : points, report)
    }

    /// Port of `geomapi`'s `weighted_average_quaternions`: dominant eigenvector of `Σ w_i q_i q_iᵀ`.
    public static func weightedAverageQuaternion(
        quaternions: [simd_quatf],
        weights: [Float]
    ) -> simd_quatf {
        guard !quaternions.isEmpty, quaternions.count == weights.count else {
            return simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        }
        var a = [[Double]](repeating: [Double](repeating: 0.0, count: 4), count: 4)
        var wSum = 0.0
        for i in quaternions.indices {
            let w = max(0.0, Double(weights[i]))
            guard w > 0 else { continue }
            let q = quaternions[i].normalized
            let v = [Double(q.vector.x), Double(q.vector.y), Double(q.vector.z), Double(q.vector.w)]
            for r in 0 ..< 4 {
                for c in 0 ..< 4 {
                    a[r][c] += w * v[r] * v[c]
                }
            }
            wSum += w
        }
        guard wSum > 1e-9 else { return quaternions[0].normalized }
        for r in 0 ..< 4 {
            for c in 0 ..< 4 {
                a[r][c] /= wSum
            }
        }

        // Cyclic Jacobi eigensolver on 4x4 real symmetric matrix
        var v = [[Double]](repeating: [Double](repeating: 0.0, count: 4), count: 4)
        for i in 0 ..< 4 {
            v[i][i] = 1.0
        }
        for _ in 0 ..< 16 {
            for p in 0 ..< 3 {
                for q in (p + 1) ..< 4 {
                    let apq = a[p][q]
                    guard abs(apq) > 1e-12 else { continue }
                    let tau = (a[q][q] - a[p][p]) / (2.0 * apq)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    a[p][p] -= t * apq
                    a[q][q] += t * apq
                    a[p][q] = 0.0
                    a[q][p] = 0.0
                    for k in 0 ..< 4 where k != p && k != q {
                        let akp = a[k][p], akq = a[k][q]
                        a[k][p] = c * akp - s * akq; a[p][k] = a[k][p]
                        a[k][q] = s * akp + c * akq; a[q][k] = a[k][q]
                    }
                    for k in 0 ..< 4 {
                        let vkp = v[k][p], vkq = v[k][q]
                        v[k][p] = c * vkp - s * vkq
                        v[k][q] = s * vkp + c * vkq
                    }
                }
            }
        }

        var bestIdx = 0
        for i in 1 ..< 4 where a[i][i] > a[bestIdx][bestIdx] {
            bestIdx = i
        }
        let result = simd_quatf(
            ix: Float(v[0][bestIdx]),
            iy: Float(v[1][bestIdx]),
            iz: Float(v[2][bestIdx]),
            r: Float(v[3][bestIdx])
        ).normalized
        return result.real < 0 ? simd_quatf(vector: -result.vector) : result
    }

    // MARK: - Internal Helpers

    private static func extractSurfels(points: ArraySlice<PointVertex>, voxelSize: Float) -> [Surfel] {
        let inv = 1.0 / max(0.02, voxelSize)
        var map: [Int64: (ix: Int32, iy: Int32, iz: Int32, sum: SIMD3<Double>, count: Int)] = Dictionary(minimumCapacity: points.count / 12)
        for p in points {
            let ix = Int32(floor(p.x * inv))
            let iy = Int32(floor(p.y * inv))
            let iz = Int32(floor(p.z * inv))
            let key = packKey(ix: ix, iy: iy, iz: iz)
            if var e = map[key] {
                e.sum += SIMD3<Double>(Double(p.x), Double(p.y), Double(p.z))
                e.count += 1
                map[key] = e
            } else {
                map[key] = (ix, iy, iz, SIMD3<Double>(Double(p.x), Double(p.y), Double(p.z)), 1)
            }
        }
        var centroids: [SIMD3<Float>] = []
        var keys: [Int64] = []
        var keyToIdx: [Int64: Int] = Dictionary(minimumCapacity: map.count)
        centroids.reserveCapacity(map.count)
        keys.reserveCapacity(map.count)
        for (k, v) in map {
            keyToIdx[k] = centroids.count
            keys.append(k)
            let invC = 1.0 / Double(v.count)
            centroids.append(SIMD3<Float>(Float(v.sum.x * invC), Float(v.sum.y * invC), Float(v.sum.z * invC)))
        }

        var surfels: [Surfel] = []
        surfels.reserveCapacity(centroids.count / 2)
        for i in centroids.indices {
            var cov = Cov3()
            let base = keys[i]
            for d in deltas27 {
                if let ni = keyToIdx[base &+ d] {
                    cov.add(centroids[ni])
                }
            }
            guard cov.count >= 5 else { continue }
            let eig = eigen3x3Smallest(cov)
            let l2 = max(1e-7, eig.l2)
            let planarity = Float((max(0.0, eig.l1) - max(0.0, eig.l0)) / l2)
            guard planarity >= 0.25 else { continue }
            surfels.append(Surfel(position: centroids[i], normal: eig.normal, planarity: planarity))
        }
        return surfels
    }

    private static func alignPointToPlaneICP(
        source: [Surfel],
        target: [Surfel],
        config: SubmapStitchConfig
    ) -> (transform: simd_float4x4, didConverge: Bool) {
        let cell = max(0.08, config.maxCorrespondenceMeters)
        let invCell = 1.0 / cell
        var hash: [Int64: [Int]] = Dictionary(minimumCapacity: target.count)
        for (i, s) in target.enumerated() {
            let k = packKey(ix: Int32(floor(s.position.x * invCell)), iy: Int32(floor(s.position.y * invCell)), iz: Int32(floor(s.position.z * invCell)))
            hash[k, default: []].append(i)
        }

        var current = matrix_identity_float4x4
        let maxDistSq = config.maxCorrespondenceMeters * config.maxCorrespondenceMeters
        var initialRMS: Float = .greatestFiniteMagnitude
        var latestRMS: Float = .greatestFiniteMagnitude
        var acceptedAny = false

        for iter in 0 ..< config.icpIterations {
            let rot = upperLeft3x3(current)
            let trans = SIMD3<Float>(current.columns.3.x, current.columns.3.y, current.columns.3.z)

            var h = [[Double]](repeating: [Double](repeating: 0.0, count: 6), count: 6)
            var b = [Double](repeating: 0.0, count: 6)
            var sqErrSum = 0.0
            var corrCount = 0

            let step = max(1, source.count / 3500)
            for si in Swift.stride(from: 0, to: source.count, by: step) {
                let sp = rot * source[si].position + trans
                let sn = simd_normalize(rot * source[si].normal)
                let baseK = packKey(ix: Int32(floor(sp.x * invCell)), iy: Int32(floor(sp.y * invCell)), iz: Int32(floor(sp.z * invCell)))

                var bestDistSq = maxDistSq
                var bestTarget: Surfel?
                for d in deltas27 {
                    guard let bucket = hash[baseK &+ d] else { continue }
                    for ti in bucket {
                        let tp = target[ti]
                        let ds = simd_length_squared(sp - tp.position)
                        if ds < bestDistSq {
                            let nd = abs(simd_dot(sn, tp.normal))
                            if nd >= config.minNormalDotAlignment {
                                bestDistSq = ds
                                bestTarget = tp
                            }
                        }
                    }
                }
                guard let match = bestTarget else { continue }
                let diff = sp - match.position
                var n = match.normal
                if simd_dot(sn, n) < 0 { n = -n }
                let r = Double(simd_dot(diff, n))
                let huberDelta = 0.04
                let w = abs(r) > huberDelta ? (huberDelta / abs(r)) : 1.0
                let c = simd_cross(sp, n)
                let j = [Double(c.x), Double(c.y), Double(c.z), Double(n.x), Double(n.y), Double(n.z)]
                for row in 0 ..< 6 {
                    b[row] -= w * j[row] * r
                    for col in row ..< 6 {
                        h[row][col] += w * j[row] * j[col]
                    }
                }
                sqErrSum += r * r
                corrCount += 1
            }

            guard corrCount >= 40 else { break }
            let iterRMS = Float(sqrt(sqErrSum / Double(corrCount)))
            if iter == 0 {
                initialRMS = iterRMS
            }
            latestRMS = iterRMS

            for row in 0 ..< 6 {
                h[row][row] += 1e-3 // Tikhonov damping
                for col in 0 ..< row {
                    h[row][col] = h[col][row]
                }
            }
            guard let delta = solveLinear6x6(h, b) else { break }
            let omega = SIMD3<Float>(Float(delta[0]), Float(delta[1]), Float(delta[2]))
            let dTrans = SIMD3<Float>(Float(delta[3]), Float(delta[4]), Float(delta[5]))
            let omegaMag = simd_length(omega)
            let dRot = omegaMag > 1e-6 ? simd_float3x3(simd_quatf(angle: omegaMag, axis: omega / omegaMag)) : matrix_identity_float3x3
            var stepMat = matrix_identity_float4x4
            stepMat.columns.0 = SIMD4(dRot.columns.0, 0)
            stepMat.columns.1 = SIMD4(dRot.columns.1, 0)
            stepMat.columns.2 = SIMD4(dRot.columns.2, 0)
            stepMat.columns.3 = SIMD4(dTrans, 1)

            let candidate = stepMat * current
            let totalTrans = simd_length(SIMD3<Float>(candidate.columns.3.x, candidate.columns.3.y, candidate.columns.3.z))
            let totalRotDeg = rotationAngleDegrees(candidate)
            if totalTrans > config.maxTranslationCorrectionMeters || totalRotDeg > config.maxRotationCorrectionDegrees {
                break
            }
            current = candidate
            acceptedAny = true
            if omegaMag < 1e-4, simd_length(dTrans) < 5e-4 {
                break
            }
        }

        let improved = acceptedAny && latestRMS <= initialRMS * 0.96
        return (current, improved)
    }

    private static func estimateWallRMS(points: [PointVertex], voxelSize: Float) -> Float {
        guard points.count >= 50 else { return 0 }
        let stride = max(1, points.count / 30000)
        var sampled: [PointVertex] = []
        sampled.reserveCapacity(points.count / stride + 1)
        for i in Swift.stride(from: 0, to: points.count, by: stride) {
            sampled.append(points[i])
        }
        let inv = 1.0 / max(0.05, voxelSize * 2.0)
        var buckets: [Int64: Cov3] = Dictionary(minimumCapacity: sampled.count / 6)
        for p in sampled {
            let k = packKey(ix: Int32(floor(p.x * inv)), iy: Int32(floor(p.y * inv)), iz: Int32(floor(p.z * inv)))
            var c = buckets[k] ?? Cov3()
            c.add(p.position)
            buckets[k] = c
        }
        var rmsList: [Float] = []
        rmsList.reserveCapacity(buckets.count)
        for c in buckets.values where c.count >= 6 {
            let eig = eigen3x3Smallest(c)
            let l2 = max(1e-7, eig.l2)
            let planarity = Float((max(0.0, eig.l1) - max(0.0, eig.l0)) / l2)
            if abs(eig.normal.y) < 0.35, planarity > 0.2 {
                rmsList.append(Float(sqrt(max(0.0, eig.l0))))
            }
        }
        guard !rmsList.isEmpty else { return 0 }
        rmsList.sort()
        return rmsList[rmsList.count / 2]
    }

    private static func solveLinear6x6(_ aIn: [[Double]], _ bIn: [Double]) -> [Double]? {
        var aug = [[Double]]()
        aug.reserveCapacity(6)
        for r in 0 ..< 6 {
            var row = aIn[r]
            row.append(bIn[r])
            aug.append(row)
        }
        for col in 0 ..< 6 {
            var pivot = col
            for r in (col + 1) ..< 6 where abs(aug[r][col]) > abs(aug[pivot][col]) {
                pivot = r
            }
            guard abs(aug[pivot][col]) > 1e-12 else { return nil }
            if pivot != col { aug.swapAt(col, pivot) }
            let div = aug[col][col]
            for j in col ... 6 {
                aug[col][j] /= div
            }
            for r in 0 ..< 6 where r != col {
                let factor = aug[r][col]
                for j in col ... 6 {
                    aug[r][j] -= factor * aug[col][j]
                }
            }
        }
        return (0 ..< 6).map { aug[$0][6] }
    }

    private static func eigen3x3Smallest(_ m: Cov3) -> (l0: Double, l1: Double, l2: Double, normal: SIMD3<Float>) {
        let invN = 1.0 / Double(max(1, m.count))
        let mx = m.sum.x * invN, my = m.sum.y * invN, mz = m.sum.z * invN
        var a00 = m.xx - m.sum.x * mx, a01 = m.xy - m.sum.x * my, a02 = m.xz - m.sum.x * mz
        var a11 = m.yy - m.sum.y * my, a12 = m.yz - m.sum.y * mz, a22 = m.zz - m.sum.z * mz
        var v00 = 1.0, v01 = 0.0, v02 = 0.0
        var v10 = 0.0, v11 = 1.0, v12 = 0.0
        var v20 = 0.0, v21 = 0.0, v22 = 1.0
        for _ in 0 ..< 6 {
            if abs(a01) >= 1e-12 {
                let tau = (a11 - a00) / (2.0 * a01)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t), s = t * c
                a00 -= t * a01; a11 += t * a01; a01 = 0
                let r0 = a02, r1 = a12; a02 = c * r0 - s * r1; a12 = s * r0 + c * r1
                let u00 = v00, u01 = v01; v00 = c * u00 - s * u01; v01 = s * u00 + c * u01
                let u10 = v10, u11 = v11; v10 = c * u10 - s * u11; v11 = s * u10 + c * u11
                let u20 = v20, u21 = v21; v20 = c * u20 - s * u21; v21 = s * u20 + c * u21
            }
            if abs(a02) >= 1e-12 {
                let tau = (a22 - a00) / (2.0 * a02)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t), s = t * c
                a00 -= t * a02; a22 += t * a02; a02 = 0
                let r0 = a01, r2 = a12; a01 = c * r0 - s * r2; a12 = s * r0 + c * r2
                let u00 = v00, u02 = v02; v00 = c * u00 - s * u02; v02 = s * u00 + c * u02
                let u10 = v10, u12 = v12; v10 = c * u10 - s * u12; v12 = s * u10 + c * u12
                let u20 = v20, u22 = v22; v20 = c * u20 - s * u22; v22 = s * u20 + c * u22
            }
            if abs(a12) >= 1e-12 {
                let tau = (a22 - a11) / (2.0 * a12)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t), s = t * c
                a11 -= t * a12; a22 += t * a12; a12 = 0
                let r1 = a01, r2 = a02; a01 = c * r1 - s * r2; a02 = s * r1 + c * r2
                let u01 = v01, u02 = v02; v01 = c * u01 - s * u02; v02 = s * u01 + c * u02
                let u11 = v11, u12 = v12; v11 = c * u11 - s * u12; v12 = s * u11 + c * u12
                let u21 = v21, u22 = v22; v21 = c * u21 - s * u22; v22 = s * u21 + c * u22
            }
        }
        var e0 = a00, c0 = SIMD3<Double>(v00, v10, v20)
        var e1 = a11, c1 = SIMD3<Double>(v01, v11, v21)
        var e2 = a22, c2 = SIMD3<Double>(v02, v12, v22)
        if e0 > e1 { swap(&e0, &e1); swap(&c0, &c1) }
        if e1 > e2 { swap(&e1, &e2); swap(&c1, &c2) }
        if e0 > e1 { swap(&e0, &e1); swap(&c0, &c1) }
        let len = simd_length(c0)
        let n = len > 1e-9 ? SIMD3<Float>(Float(c0.x / len), Float(c0.y / len), Float(c0.z / len)) : SIMD3<Float>(0, 1, 0)
        return (e0 * invN, e1 * invN, e2 * invN, n)
    }

    private static func upperLeft3x3(_ m: simd_float4x4) -> simd_float3x3 {
        simd_float3x3(
            SIMD3<Float>(m.columns.0.x, m.columns.0.y, m.columns.0.z),
            SIMD3<Float>(m.columns.1.x, m.columns.1.y, m.columns.1.z),
            SIMD3<Float>(m.columns.2.x, m.columns.2.y, m.columns.2.z)
        )
    }

    private static func rotationAngleDegrees(_ m: simd_float4x4) -> Float {
        let r = upperLeft3x3(m)
        let trace = r[0][0] + r[1][1] + r[2][2]
        let cosA = max(-1.0, min(1.0, (trace - 1.0) * 0.5))
        return acos(cosA) * 180.0 / .pi
    }
}
