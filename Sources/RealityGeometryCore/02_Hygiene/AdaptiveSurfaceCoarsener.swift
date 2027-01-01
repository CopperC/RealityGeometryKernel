import Foundation
import simd

public struct AdaptiveCoarseningConfig: Codable, Equatable, Sendable {
    public var coarseVoxelMeters: Float
    public var maxFlatCurvature: Float
    public var minPlanarity: Float
    public var minPointsPerCell: Int

    public init(
        coarseVoxelMeters: Float = 0.055,
        maxFlatCurvature: Float = 0.015,
        minPlanarity: Float = 0.25,
        minPointsPerCell: Int = 4
    ) {
        self.coarseVoxelMeters = max(0.03, coarseVoxelMeters)
        self.maxFlatCurvature = max(0.001, maxFlatCurvature)
        self.minPlanarity = max(0.1, min(0.95, minPlanarity))
        self.minPointsPerCell = max(3, minPointsPerCell)
    }
}

public struct AdaptiveCoarseningReport: Equatable, Sendable {
    public let inputCount: Int
    public let outputCount: Int
    public let coarsenedFlatPointsCount: Int
    public let preservedDetailPointsCount: Int

    public var reductionRatio: Double {
        guard inputCount > 0 else { return 0 }
        return Double(inputCount - outputCount) / Double(inputCount)
    }
}

/// Curvature-aware adaptive coarsener: merges dead-flat, well-supported wall/floor/ceiling
/// interiors into lower-density, lower-RMS surfels while preserving 100% of raw points on
/// corners, edges, trim, cabinets, openings, and MEP runs.
public enum AdaptiveSurfaceCoarsener {
    private static let keyBias: Int64 = 1 << 20
    private static let keyStrideX: Int64 = 1 << 42
    private static let keyStrideY: Int64 = 1 << 21

    private static func packKey(x: Int32, y: Int32, z: Int32) -> Int64 {
        ((Int64(x) + keyBias) << 42) | ((Int64(y) + keyBias) << 21) | (Int64(z) + keyBias)
    }

    private struct CellBucket {
        var indices: [Int] = []
        var sumX = 0.0
        var sumY = 0.0
        var sumZ = 0.0
        var xx = 0.0
        var xy = 0.0
        var xz = 0.0
        var yy = 0.0
        var yz = 0.0
        var zz = 0.0
        var sumR = 0
        var sumG = 0
        var sumB = 0
        var maxConf: UInt8 = 0

        mutating func add(_ p: PointVertex, index: Int) {
            indices.append(index)
            let x = Double(p.x)
            let y = Double(p.y)
            let z = Double(p.z)
            sumX += x; sumY += y; sumZ += z
            xx += x * x; xy += x * y; xz += x * z
            yy += y * y; yz += y * z; zz += z * z
            sumR += Int(p.r); sumG += Int(p.g); sumB += Int(p.b)
            if p.confidence > maxConf { maxConf = p.confidence }
        }

        func isFlat(maxCurvature: Float, minPlanarity: Float) -> Bool {
            let n = Double(indices.count)
            guard n >= 3 else { return false }
            let inv = 1.0 / n
            let mx = sumX * inv
            let my = sumY * inv
            let mz = sumZ * inv

            var a00 = xx - sumX * mx
            var a01 = xy - sumX * my
            var a02 = xz - sumX * mz
            var a11 = yy - sumY * my
            var a12 = yz - sumY * mz
            var a22 = zz - sumZ * mz

            for _ in 0 ..< 6 {
                if abs(a01) >= 1e-12 {
                    let tau = (a11 - a00) / (2.0 * a01)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    let tA = t * a01
                    a00 -= tA; a11 += tA; a01 = 0.0
                    let r0 = a02, r1 = a12
                    a02 = c * r0 - s * r1; a12 = s * r0 + c * r1
                }
                if abs(a02) >= 1e-12 {
                    let tau = (a22 - a00) / (2.0 * a02)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    let tA = t * a02
                    a00 -= tA; a22 += tA; a02 = 0.0
                    let r0 = a01, r2 = a12
                    a01 = c * r0 - s * r2; a12 = s * r0 + c * r2
                }
                if abs(a12) >= 1e-12 {
                    let tau = (a22 - a11) / (2.0 * a12)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    let tA = t * a12
                    a11 -= tA; a22 += tA; a12 = 0.0
                    let r1 = a01, r2 = a02
                    a01 = c * r1 - s * r2; a02 = s * r1 + c * r2
                }
            }

            let d0 = max(0.0, a00)
            let d1 = max(0.0, a11)
            let d2 = max(0.0, a22)
            let l0: Double, l1: Double, l2: Double
            if d0 <= d1 && d0 <= d2 {
                l0 = d0
                if d1 <= d2 { l1 = d1; l2 = d2 } else { l1 = d2; l2 = d1 }
            } else if d1 <= d0 && d1 <= d2 {
                l0 = d1
                if d0 <= d2 { l1 = d0; l2 = d2 } else { l1 = d2; l2 = d0 }
            } else {
                l0 = d2
                if d0 <= d1 { l1 = d0; l2 = d1 } else { l1 = d1; l2 = d0 }
            }

            let trace = l0 + l1 + l2
            guard trace > 1e-9, l2 > 1e-9 else { return false }
            let curvature = Float(l0 / trace)
            let planarity = Float((l1 - l0) / l2)
            return curvature <= maxCurvature && planarity >= minPlanarity
        }

        func centroidVertex() -> PointVertex {
            let n = Double(max(1, indices.count))
            let inv = 1.0 / n
            return PointVertex(
                x: Float(sumX * inv),
                y: Float(sumY * inv),
                z: Float(sumZ * inv),
                r: UInt8(clamping: Int((Double(sumR) * inv).rounded())),
                g: UInt8(clamping: Int((Double(sumG) * inv).rounded())),
                b: UInt8(clamping: Int((Double(sumB) * inv).rounded())),
                confidence: maxConf
            )
        }
    }

    public static func coarsen(
        points: [PointVertex],
        config: AdaptiveCoarseningConfig = AdaptiveCoarseningConfig()
    ) -> (points: [PointVertex], report: AdaptiveCoarseningReport) {
        guard points.count >= config.minPointsPerCell else {
            return (
                points,
                AdaptiveCoarseningReport(
                    inputCount: points.count,
                    outputCount: points.count,
                    coarsenedFlatPointsCount: 0,
                    preservedDetailPointsCount: points.count
                )
            )
        }

        let inv = 1.0 / config.coarseVoxelMeters
        var buckets: [Int64: CellBucket] = Dictionary(minimumCapacity: max(16, points.count / 6))
        for idx in points.indices {
            let p = points[idx]
            let key = packKey(
                x: Int32(floor(p.x * inv)),
                y: Int32(floor(p.y * inv)),
                z: Int32(floor(p.z * inv))
            )
            var bucket = buckets[key] ?? CellBucket()
            bucket.add(p, index: idx)
            buckets[key] = bucket
        }

        var output: [PointVertex] = []
        output.reserveCapacity(points.count / 2)
        var coarsenedFlatCount = 0
        var preservedDetailCount = 0

        for bucket in buckets.values {
            if bucket.indices.count >= config.minPointsPerCell,
               bucket.isFlat(maxCurvature: config.maxFlatCurvature, minPlanarity: config.minPlanarity) {
                output.append(bucket.centroidVertex())
                coarsenedFlatCount += bucket.indices.count
            } else {
                for idx in bucket.indices {
                    output.append(points[idx])
                }
                preservedDetailCount += bucket.indices.count
            }
        }

        return (
            output,
            AdaptiveCoarseningReport(
                inputCount: points.count,
                outputCount: output.count,
                coarsenedFlatPointsCount: coarsenedFlatCount,
                preservedDetailPointsCount: preservedDetailCount
            )
        )
    }
}
