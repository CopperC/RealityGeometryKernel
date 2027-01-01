import Foundation
import simd

public struct ScanToBIMAlignmentConfig: Equatable, Sendable {
    public var sampleResolutionMeters: Float
    public var maxCorrespondenceMeters: Float
    public var icpIterations: Int
    public var minNormalDotAlignment: Float

    public init(
        sampleResolutionMeters: Float = 0.08,
        maxCorrespondenceMeters: Float = 0.25,
        icpIterations: Int = 12,
        minNormalDotAlignment: Float = 0.72
    ) {
        self.sampleResolutionMeters = max(0.03, sampleResolutionMeters)
        self.maxCorrespondenceMeters = max(0.08, maxCorrespondenceMeters)
        self.icpIterations = max(1, icpIterations)
        self.minNormalDotAlignment = max(0.3, min(0.99, minNormalDotAlignment))
    }
}

public struct ScanToBIMAlignmentResult: Sendable {
    public let transform: simd_float4x4
    public let beforeRMSMeters: Float
    public let afterRMSMeters: Float
    public let inlierRatio: Float
    public let yawDeltaDegrees: Float
    public let translationDeltaMeters: Float
    public let didImprove: Bool
    public let elapsedSeconds: Double

    public var beforeRMSmm: Float { beforeRMSMeters * 1000.0 }
    public var afterRMSmm: Float { afterRMSMeters * 1000.0 }
}

/// Clean-room native Swift port of `geomapi`'s Scan-to-BIM registration pipeline:
/// coarse centroid + orthogonal yaw hypothesis search (`0° / 90° / 180° / 270°`) followed by
/// Huber-weighted linearized Point-to-Plane ICP against a 3D `ReferenceBIMModel`.
public enum ScanToBIMAlignmentEngine {
    private struct RefSample {
        let position: SIMD3<Float>
        let normal: SIMD3<Float>
    }

    private struct EvalContext {
        let scanPositions: [SIMD3<Float>]
        let refSamples: [RefSample]
        let refHash: [Int64: [Int]]
        let invCell: Float
        let maxDistSq: Float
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

    public static func align(
        scanPoints: [PointVertex],
        to reference: ReferenceBIMModel,
        config: ScanToBIMAlignmentConfig = ScanToBIMAlignmentConfig()
    ) -> ScanToBIMAlignmentResult {
        let start = CFAbsoluteTimeGetCurrent()
        guard !scanPoints.isEmpty, !reference.isEmpty else {
            return ScanToBIMAlignmentResult(
                transform: matrix_identity_float4x4,
                beforeRMSMeters: 0,
                afterRMSMeters: 0,
                inlierRatio: 0,
                yawDeltaDegrees: 0,
                translationDeltaMeters: 0,
                didImprove: false,
                elapsedSeconds: CFAbsoluteTimeGetCurrent() - start
            )
        }

        let refSamples = sampleReferenceModel(reference, spacing: config.sampleResolutionMeters)
        guard refSamples.count >= 20 else {
            return ScanToBIMAlignmentResult(
                transform: matrix_identity_float4x4,
                beforeRMSMeters: 0,
                afterRMSMeters: 0,
                inlierRatio: 0,
                yawDeltaDegrees: 0,
                translationDeltaMeters: 0,
                didImprove: false,
                elapsedSeconds: CFAbsoluteTimeGetCurrent() - start
            )
        }

        // Downsample scan points evenly for fast alignment
        let scanStep = max(1, scanPoints.count / 4500)
        var scanPositions: [SIMD3<Float>] = []
        scanPositions.reserveCapacity(scanPoints.count / scanStep + 1)
        for i in Swift.stride(from: 0, to: scanPoints.count, by: scanStep) {
            scanPositions.append(scanPoints[i].position)
        }

        let invCell = 1.0 / max(0.10, config.maxCorrespondenceMeters)
        var refHash: [Int64: [Int]] = Dictionary(minimumCapacity: refSamples.count)
        for (i, s) in refSamples.enumerated() {
            let k = packKey(ix: Int32(floor(s.position.x * invCell)), iy: Int32(floor(s.position.y * invCell)), iz: Int32(floor(s.position.z * invCell)))
            refHash[k, default: []].append(i)
        }

        let evalCtx = EvalContext(
            scanPositions: scanPositions,
            refSamples: refSamples,
            refHash: refHash,
            invCell: invCell,
            maxDistSq: config.maxCorrespondenceMeters * config.maxCorrespondenceMeters
        )
        let identityEval = evaluateAlignment(context: evalCtx, transform: matrix_identity_float4x4)
        let beforeRMS = identityEval.rms

        // Coarse centroid alignment across 4 cardinal yaw hypotheses (plus identity)
        let scanCenter = scanPositions.reduce(.zero, +) / Float(scanPositions.count)
        let refCenter = reference.overallBounds.center

        var bestInit = matrix_identity_float4x4
        var bestInitScore = identityEval.inlierRatio - identityEval.rms * 0.5
        for yawDeg in [Float(0), 90, 180, 270] {
            let cand = makeRigidTransform(yawRadians: yawDeg * .pi / 180.0, from: scanCenter, to: refCenter)
            let ev = evaluateAlignment(context: evalCtx, transform: cand)
            let score = ev.inlierRatio - ev.rms * 0.5
            if score > bestInitScore {
                bestInitScore = score
                bestInit = cand
            }
        }

        // Fine Huber-weighted Point-to-Plane ICP
        var current = bestInit
        let maxDistSq = config.maxCorrespondenceMeters * config.maxCorrespondenceMeters
        for _ in 0 ..< config.icpIterations {
            let rot = upperLeft3x3(current)
            let trans = SIMD3<Float>(current.columns.3.x, current.columns.3.y, current.columns.3.z)
            var h = [[Double]](repeating: [Double](repeating: 0, count: 6), count: 6)
            var b = [Double](repeating: 0, count: 6)
            var corr = 0

            for spRaw in scanPositions {
                let sp = rot * spRaw + trans
                let baseK = packKey(ix: Int32(floor(sp.x * invCell)), iy: Int32(floor(sp.y * invCell)), iz: Int32(floor(sp.z * invCell)))
                var bestD = maxDistSq
                var bestMatch: RefSample?
                for d in deltas27 {
                    guard let bucket = refHash[baseK &+ d] else { continue }
                    for ri in bucket {
                        let rs = refSamples[ri]
                        let ds = simd_length_squared(sp - rs.position)
                        if ds < bestD {
                            bestD = ds
                            bestMatch = rs
                        }
                    }
                }
                guard let m = bestMatch else { continue }
                let r = Double(simd_dot(sp - m.position, m.normal))
                let huber = 0.05
                let w = abs(r) > huber ? (huber / abs(r)) : 1.0
                let c = simd_cross(sp, m.normal)
                let j = [Double(c.x), Double(c.y), Double(c.z), Double(m.normal.x), Double(m.normal.y), Double(m.normal.z)]
                for row in 0 ..< 6 {
                    b[row] -= w * j[row] * r
                    for col in row ..< 6 {
                        h[row][col] += w * j[row] * j[col]
                    }
                }
                corr += 1
            }

            guard corr >= 25 else { break }
            for row in 0 ..< 6 {
                h[row][row] += 1e-3
                for col in 0 ..< row {
                    h[row][col] = h[col][row]
                }
            }
            guard let delta = solveLinear6x6(h, b) else { break }
            let omega = SIMD3<Float>(Float(delta[0]), Float(delta[1]), Float(delta[2]))
            let dTrans = SIMD3<Float>(Float(delta[3]), Float(delta[4]), Float(delta[5]))
            let omegaMag = simd_length(omega)
            let dRot = omegaMag > 1e-6 ? simd_float3x3(simd_quatf(angle: omegaMag, axis: omega / omegaMag)) : matrix_identity_float3x3
            var step = matrix_identity_float4x4
            step.columns.0 = SIMD4(dRot.columns.0, 0)
            step.columns.1 = SIMD4(dRot.columns.1, 0)
            step.columns.2 = SIMD4(dRot.columns.2, 0)
            step.columns.3 = SIMD4(dTrans, 1)
            current = step * current
            if omegaMag < 1e-4, simd_length(dTrans) < 5e-4 {
                break
            }
        }

        let afterEval = evaluateAlignment(context: evalCtx, transform: current)
        let improved = afterEval.inlierRatio > identityEval.inlierRatio + 0.05 ||
            (afterEval.inlierRatio >= identityEval.inlierRatio && afterEval.rms < beforeRMS * 0.95)
        let finalMat = improved ? current : matrix_identity_float4x4
        let tDelta = simd_length(SIMD3<Float>(finalMat.columns.3.x, finalMat.columns.3.y, finalMat.columns.3.z))
        let yawDelta = abs(atan2(finalMat.columns.0.z, finalMat.columns.0.x) * 180.0 / .pi)

        return ScanToBIMAlignmentResult(
            transform: finalMat,
            beforeRMSMeters: beforeRMS,
            afterRMSMeters: improved ? afterEval.rms : beforeRMS,
            inlierRatio: improved ? afterEval.inlierRatio : identityEval.inlierRatio,
            yawDeltaDegrees: improved ? yawDelta : 0,
            translationDeltaMeters: improved ? tDelta : 0,
            didImprove: improved,
            elapsedSeconds: CFAbsoluteTimeGetCurrent() - start
        )
    }

    public static func apply(transform: simd_float4x4, to points: [PointVertex]) -> [PointVertex] {
        let rot = upperLeft3x3(transform)
        let trans = SIMD3<Float>(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        return points.map { p in
            let wp = rot * p.position + trans
            return PointVertex(x: wp.x, y: wp.y, z: wp.z, r: p.r, g: p.g, b: p.b, confidence: p.confidence)
        }
    }

    // MARK: - Helpers

    private static func sampleReferenceModel(_ model: ReferenceBIMModel, spacing: Float) -> [RefSample] {
        let step = max(0.05, spacing)
        var samples: [RefSample] = []
        for el in model.elements {
            for tri in el.worldTriangles() {
                let area = simd_length(simd_cross(tri.b - tri.a, tri.c - tri.a)) * 0.5
                let n = max(1, min(80, Int(ceil(area / (step * step)))))
                let side = max(1, Int(ceil(sqrt(Float(n)))))
                for i in 0 ..< side {
                    for j in 0 ..< (side - i) {
                        let u = (Float(i) + 0.33) / Float(side)
                        let v = (Float(j) + 0.33) / Float(side)
                        if u + v <= 1.0 {
                            let p = tri.a * (1 - u - v) + tri.b * u + tri.c * v
                            samples.append(RefSample(position: p, normal: tri.normal))
                        }
                    }
                }
            }
        }
        return samples
    }

    private static func evaluateAlignment(
        context: EvalContext,
        transform: simd_float4x4
    ) -> (rms: Float, inlierRatio: Float) {
        let rot = upperLeft3x3(transform)
        let trans = SIMD3<Float>(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        var sumSq = 0.0
        var hits = 0
        for pRaw in context.scanPositions {
            let sp = rot * pRaw + trans
            let baseK = packKey(ix: Int32(floor(sp.x * context.invCell)), iy: Int32(floor(sp.y * context.invCell)), iz: Int32(floor(sp.z * context.invCell)))
            var bestD = context.maxDistSq
            var bestN: SIMD3<Float>?
            for d in deltas27 {
                guard let bucket = context.refHash[baseK &+ d] else { continue }
                for ri in bucket {
                    let rs = context.refSamples[ri]
                    let ds = simd_length_squared(sp - rs.position)
                    if ds < bestD {
                        bestD = ds
                        bestN = rs.normal
                    }
                }
            }
            if let n = bestN {
                // Evaluate point-to-plane error so sparse sample spacing doesn't inflate RMS on flush walls
                var planeErr: Float = sqrt(bestD)
                for d in deltas27 {
                    guard let bucket = context.refHash[baseK &+ d] else { continue }
                    for ri in bucket {
                        let rs = context.refSamples[ri]
                        if simd_length_squared(sp - rs.position) <= bestD + 1e-5 {
                            planeErr = abs(simd_dot(sp - rs.position, rs.normal))
                            break
                        }
                    }
                }
                _ = n
                sumSq += Double(planeErr * planeErr)
                hits += 1
            }
        }
        let ratio = Float(hits) / Float(max(1, context.scanPositions.count))
        let rms = hits > 0 ? Float(sqrt(sumSq / Double(hits))) : 1.0
        return (rms, ratio)
    }

    private static func makeRigidTransform(yawRadians: Float, from src: SIMD3<Float>, to dst: SIMD3<Float>) -> simd_float4x4 {
        let c = cos(yawRadians)
        let s = sin(yawRadians)
        let rot = simd_float3x3(
            SIMD3(c, 0, -s),
            SIMD3(0, 1, 0),
            SIMD3(s, 0, c)
        )
        let t = dst - rot * src
        return simd_float4x4(
            SIMD4(rot.columns.0, 0),
            SIMD4(rot.columns.1, 0),
            SIMD4(rot.columns.2, 0),
            SIMD4(t.x, t.y, t.z, 1)
        )
    }

    private static func solveLinear6x6(_ aIn: [[Double]], _ bIn: [Double]) -> [Double]? {
        var aug = (0 ..< 6).map { aIn[$0] + [bIn[$0]] }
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
                let f = aug[r][col]
                for j in col ... 6 {
                    aug[r][j] -= f * aug[col][j]
                }
            }
        }
        return (0 ..< 6).map { aug[$0][6] }
    }

    private static func upperLeft3x3(_ m: simd_float4x4) -> simd_float3x3 {
        simd_float3x3(
            SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z),
            SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
            SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z)
        )
    }
}
