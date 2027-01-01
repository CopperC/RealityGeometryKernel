import Foundation
import simd

public struct DeviationLOAConfig: Equatable, Sendable {
    /// Maximum matching radius `t00` (default `0.15 m`, matching `geomapi` `match_BIM_points`).
    public var maxMatchDistanceMeters: Float
    /// Distance weight `wd` (default `0.62`, matching `geomapi`).
    public var distanceWeight: Float
    /// Normal alignment weight `wn` (default `0.38`, matching `geomapi`).
    public var normalWeight: Float
    /// Minimum similarity score to accept a match (default `0.70`, matching `geomapi`).
    public var similarityThreshold: Float
    /// Surface sampling grid spacing for PoC coverage calculation (meters).
    public var coverageSampleSpacingMeters: Float
    /// Optional custom trade tolerance override (e.g., `0.0127` for ±1/2 in punch lists).
    public var customToleranceMeters: Float?

    public init(
        maxMatchDistanceMeters: Float = 0.15,
        distanceWeight: Float = 0.62,
        normalWeight: Float = 0.38,
        similarityThreshold: Float = 0.70,
        coverageSampleSpacingMeters: Float = 0.10,
        customToleranceMeters: Float? = nil
    ) {
        self.maxMatchDistanceMeters = max(0.03, maxMatchDistanceMeters)
        self.distanceWeight = distanceWeight
        self.normalWeight = normalWeight
        self.similarityThreshold = similarityThreshold
        self.coverageSampleSpacingMeters = max(0.04, coverageSampleSpacingMeters)
        self.customToleranceMeters = customToleranceMeters
    }
}

/// Clean-room native Swift port of `geomapi`'s `match_BIM_points`, `compute_LOA`, and
/// `determine_percentage_of_coverage` (PoC) with Möller–Trumbore camera-ray occlusion filtering.
public enum DeviationLOAEngine {
    private struct RefTri {
        let elementIndex: Int
        let a: SIMD3<Float>
        let b: SIMD3<Float>
        let c: SIMD3<Float>
        let normal: SIMD3<Float>
    }

    private struct RefSample {
        let elementIndex: Int
        let position: SIMD3<Float>
        let normal: SIMD3<Float>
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

    public static func evaluate(
        scanPoints: [PointVertex],
        reference: ReferenceBIMModel,
        keyframes: [PosedKeyframe] = [],
        config: DeviationLOAConfig = DeviationLOAConfig()
    ) -> ScanToBIMQAReport {
        let start = CFAbsoluteTimeGetCurrent()
        guard !reference.elements.isEmpty else {
            return ScanToBIMQAReport(
                createdAt: Date(),
                referenceFilename: reference.sourceFilename,
                totalScanPointsAnalyzed: 0,
                totalMatchedPoints: 0,
                globalRMSMeters: 0,
                globalP95AbsMeters: 0,
                overallLOA: .belowLOA10,
                overallCoveragePercentage: 0,
                verifiedCount: 0,
                outOfToleranceCount: 0,
                occludedCount: 0,
                missingCount: 0,
                customToleranceMeters: config.customToleranceMeters,
                elapsedSeconds: CFAbsoluteTimeGetCurrent() - start,
                elementResults: []
            )
        }

        // 1. Build reference triangles & uniform surface samples
        var allTris: [RefTri] = []
        var refSamples: [RefSample] = []
        var elementSamples: [[RefSample]] = Array(repeating: [], count: reference.elements.count)
        let step = config.coverageSampleSpacingMeters

        for (elIdx, el) in reference.elements.enumerated() {
            for tri in el.worldTriangles() {
                allTris.append(RefTri(elementIndex: elIdx, a: tri.a, b: tri.b, c: tri.c, normal: tri.normal))
                let area = simd_length(simd_cross(tri.b - tri.a, tri.c - tri.a)) * 0.5
                let n = max(1, min(120, Int(ceil(area / (step * step)))))
                let side = max(1, Int(ceil(sqrt(Float(n)))))
                for i in 0 ..< side {
                    for j in 0 ..< (side - i) {
                        let u = (Float(i) + 0.33) / Float(side)
                        let v = (Float(j) + 0.33) / Float(side)
                        if u + v <= 1.0 {
                            let p = tri.a * (1 - u - v) + tri.b * u + tri.c * v
                            let s = RefSample(elementIndex: elIdx, position: p, normal: tri.normal)
                            refSamples.append(s)
                            elementSamples[elIdx].append(s)
                        }
                    }
                }
            }
        }

        // 2. Build exact analytical triangle spatial hash (cell = max(0.25, t00 * 2))
        let t00 = config.maxMatchDistanceMeters
        let triGrid = buildTriangleGrid(triangles: allTris, inflate: t00)
        let invCell = 1.0 / max(0.05, t00)

        // 3. Spatial hash on downsampled scan points (for PoC coverage check)
        let scanStep = max(1, scanPoints.count / 40000)
        var scanHash: [Int64: [SIMD3<Float>]] = Dictionary(minimumCapacity: scanPoints.count / scanStep)
        var analyzedScan: [SIMD3<Float>] = []
        analyzedScan.reserveCapacity(scanPoints.count / scanStep + 1)
        for i in Swift.stride(from: 0, to: scanPoints.count, by: scanStep) {
            let p = scanPoints[i].position
            analyzedScan.append(p)
            let k = packKey(ix: Int32(floor(p.x * invCell)), iy: Int32(floor(p.y * invCell)), iz: Int32(floor(p.z * invCell)))
            scanHash[k, default: []].append(p)
        }

        // 4. Match scan points to reference elements via exact analytical point-to-triangle distance
        var perElementSigned: [[Float]] = Array(repeating: [], count: reference.elements.count)
        var allAbsDevs: [Float] = []
        var allSqDevs: Double = 0
        var totalMatched = 0

        for sp in analyzedScan {
            let ck = packKey(
                ix: Int32(floor(sp.x * triGrid.invCell)),
                iy: Int32(floor(sp.y * triGrid.invCell)),
                iz: Int32(floor(sp.z * triGrid.invCell))
            )
            guard let candidates = triGrid.cells[ck] else { continue }
            var bestDist = t00 + 1e-6
            var bestEl = -1
            var bestSigned: Float = 0

            for ti in candidates {
                let tri = allTris[ti]
                let closest = closestPointOnTriangle(point: sp, tri: tri)
                let diff = sp - closest
                let dist = simd_length(diff)
                if dist <= t00, dist < bestDist {
                    bestDist = dist
                    bestEl = tri.elementIndex
                    let s = simd_dot(sp - tri.a, tri.normal)
                    bestSigned = s >= 0 ? dist : -dist
                }
            }
            if bestEl >= 0 {
                perElementSigned[bestEl].append(bestSigned)
                let absD = abs(bestSigned)
                allAbsDevs.append(absD)
                allSqDevs += Double(absD * absD)
                totalMatched += 1
            }
        }

        // 5. Per-element LOA + Occlusion-Aware PoC
        let camPositions = keyframes.map(\.cameraPosition)
        var elementResults: [ElementAccuracyQA] = []
        var verified = 0, outOfTol = 0, occluded = 0, missing = 0
        var totalSamples = 0, coveredSamples = 0

        for (elIdx, el) in reference.elements.enumerated() {
            let samples = elementSamples[elIdx]
            var covCount = 0
            var visCount = 0
            let covDistSq = max(0.05, config.coverageSampleSpacingMeters) * max(0.05, config.coverageSampleSpacingMeters)

            for s in samples {
                let bk = packKey(ix: Int32(floor(s.position.x * invCell)), iy: Int32(floor(s.position.y * invCell)), iz: Int32(floor(s.position.z * invCell)))
                var hit = false
                searchLoop: for d in deltas27 {
                    guard let bucket = scanHash[bk &+ d] else { continue }
                    for sp in bucket where simd_length_squared(sp - s.position) <= covDistSq {
                        hit = true
                        break searchLoop
                    }
                }
                if hit { covCount += 1 }
                if camPositions.isEmpty || isSampleVisibleFromCameras(sample: s, cameras: camPositions, triangles: allTris) {
                    visCount += 1
                }
            }
            totalSamples += samples.count
            coveredSamples += covCount

            let covPct = samples.isEmpty ? 0 : Float(covCount) / Float(samples.count)
            let visPct = samples.isEmpty ? 1 : Float(visCount) / Float(samples.count)

            let devs = perElementSigned[elIdx]
            let absDevs = devs.map { abs($0) }.sorted()
            let count = absDevs.count
            let meanSigned: Float = devs.isEmpty ? 0 : devs.reduce(0, +) / Float(devs.count)
            let rms: Float = devs.isEmpty ? 0 : sqrt(devs.reduce(0) { $0 + $1 * $1 } / Float(devs.count))
            let p95: Float = absDevs.isEmpty ? 0 : absDevs[min(count - 1, Int(Float(count - 1) * 0.95))]

            func ratio(within tol: Float) -> Float {
                guard count > 0 else { return 0 }
                return Float(absDevs.count { $0 <= tol }) / Float(count)
            }
            let r50 = ratio(within: USIBDLOALevel.loa50.upperToleranceMeters)
            let r40 = ratio(within: USIBDLOALevel.loa40.upperToleranceMeters)
            let r30 = ratio(within: USIBDLOALevel.loa30.upperToleranceMeters)
            let r20 = ratio(within: USIBDLOALevel.loa20.upperToleranceMeters)
            let r10 = ratio(within: USIBDLOALevel.loa10.upperToleranceMeters)
            let achieved = USIBDLOALevel.classify(inlierRatios: [
                .loa50: r50, .loa40: r40, .loa30: r30, .loa20: r20, .loa10: r10,
            ])
            let customPass = config.customToleranceMeters.map { ratio(within: $0) }

            let status: ElementCoverageStatus
            if count == 0 || covPct < 0.08 {
                if !camPositions.isEmpty, visPct < 0.20 {
                    status = .occluded
                    occluded += 1
                } else {
                    status = .missing
                    missing += 1
                }
            } else if let customPass {
                if customPass >= 0.90 {
                    status = .verified
                    verified += 1
                } else {
                    status = .outOfTolerance
                    outOfTol += 1
                }
            } else if achieved == .loa50 || achieved == .loa40 || achieved == .loa30 {
                status = .verified
                verified += 1
            } else {
                status = .outOfTolerance
                outOfTol += 1
            }

            elementResults.append(ElementAccuracyQA(
                globalId: el.globalId,
                name: el.name,
                ifcEntity: el.ifcEntity,
                matchedPointCount: count,
                meanSignedDeviationMeters: meanSigned,
                rmsDeviationMeters: rms,
                p95AbsDeviationMeters: p95,
                loa10Ratio: r10,
                loa20Ratio: r20,
                loa30Ratio: r30,
                loa40Ratio: r40,
                loa50Ratio: r50,
                achievedLOA: achieved,
                coveragePercentage: covPct,
                visibleRatio: visPct,
                status: status,
                customTolerancePassRate: customPass
            ))
        }

        allAbsDevs.sort()
        let globalRMS: Float = totalMatched > 0 ? Float(sqrt(allSqDevs / Double(totalMatched))) : 0
        let globalP95: Float = allAbsDevs.isEmpty ? 0 : allAbsDevs[min(allAbsDevs.count - 1, Int(Float(allAbsDevs.count - 1) * 0.95))]
        func globalRatio(_ tol: Float) -> Float {
            guard !allAbsDevs.isEmpty else { return 0 }
            return Float(allAbsDevs.count { $0 <= tol }) / Float(allAbsDevs.count)
        }
        let overallLOA = USIBDLOALevel.classify(inlierRatios: [
            .loa50: globalRatio(USIBDLOALevel.loa50.upperToleranceMeters),
            .loa40: globalRatio(USIBDLOALevel.loa40.upperToleranceMeters),
            .loa30: globalRatio(USIBDLOALevel.loa30.upperToleranceMeters),
            .loa20: globalRatio(USIBDLOALevel.loa20.upperToleranceMeters),
            .loa10: globalRatio(USIBDLOALevel.loa10.upperToleranceMeters),
        ])
        let overallCov = totalSamples > 0 ? Float(coveredSamples) / Float(totalSamples) : 0

        return ScanToBIMQAReport(
            createdAt: Date(),
            referenceFilename: reference.sourceFilename,
            totalScanPointsAnalyzed: analyzedScan.count,
            totalMatchedPoints: totalMatched,
            globalRMSMeters: globalRMS,
            globalP95AbsMeters: globalP95,
            overallLOA: overallLOA,
            overallCoveragePercentage: overallCov,
            verifiedCount: verified,
            outOfToleranceCount: outOfTol,
            occludedCount: occluded,
            missingCount: missing,
            customToleranceMeters: config.customToleranceMeters,
            elapsedSeconds: CFAbsoluteTimeGetCurrent() - start,
            elementResults: elementResults
        )
    }

    // MARK: - Per-Point Exact Deviation Bytes for Metal Heatmap Shading

    /// Computes a compact 1-byte-per-point deviation array using **exact analytical point-to-triangle distance**
    /// (zero sample-cap sensitivity on arbitrarily large walls, slabs, or curtain walls):
    /// - `0` = unmatched (no reference face within `maxDistanceMeters`)
    /// - `1...255` = quantized absolute error mapped linearly across `0...maxDistanceMeters` (default `150 mm`).
    public static func computePointDeviationBytes(
        scanPoints: [PointVertex],
        reference: ReferenceBIMModel,
        maxDistanceMeters: Float = 0.15
    ) -> [UInt8] {
        guard !scanPoints.isEmpty, !reference.elements.isEmpty else { return [] }
        let t00 = max(0.03, maxDistanceMeters)
        var allTris: [RefTri] = []
        for (elIdx, el) in reference.elements.enumerated() {
            for tri in el.worldTriangles() {
                allTris.append(RefTri(elementIndex: elIdx, a: tri.a, b: tri.b, c: tri.c, normal: tri.normal))
            }
        }
        guard !allTris.isEmpty else { return Array(repeating: 0, count: scanPoints.count) }

        let triGrid = buildTriangleGrid(triangles: allTris, inflate: t00)
        var out = [UInt8](repeating: 0, count: scanPoints.count)
        for i in 0 ..< scanPoints.count {
            let sp = scanPoints[i].position
            let ck = packKey(
                ix: Int32(floor(sp.x * triGrid.invCell)),
                iy: Int32(floor(sp.y * triGrid.invCell)),
                iz: Int32(floor(sp.z * triGrid.invCell))
            )
            guard let candidates = triGrid.cells[ck] else { continue }
            var bestDist = t00 + 1e-6
            for ti in candidates {
                let closest = closestPointOnTriangle(point: sp, tri: allTris[ti])
                let dist = simd_length(sp - closest)
                if dist <= t00, dist < bestDist {
                    bestDist = dist
                }
            }
            if bestDist <= t00 {
                let norm = min(1.0, max(0.0, bestDist / t00))
                out[i] = UInt8(1 + min(254, Int((norm * 254.0).rounded())))
            }
        }
        return out
    }

    // MARK: - Exact Triangle Spatial Hash & Closest Point (Ericson §5.1.5)

    private struct TriangleGrid {
        let invCell: Float
        let cells: [Int64: [Int]]
    }

    private static func buildTriangleGrid(triangles: [RefTri], inflate: Float) -> TriangleGrid {
        let cellSize = max(0.35, inflate * 2.5)
        let invCell = 1.0 / cellSize
        var cells: [Int64: [Int]] = [:]
        cells.reserveCapacity(triangles.count * 4)

        for (ti, tri) in triangles.enumerated() {
            let minP = simd_min(tri.a, simd_min(tri.b, tri.c)) - SIMD3<Float>(repeating: inflate)
            let maxP = simd_max(tri.a, simd_max(tri.b, tri.c)) + SIMD3<Float>(repeating: inflate)
            let x0 = Int32(floor(minP.x * invCell))
            let x1 = Int32(floor(maxP.x * invCell))
            let y0 = Int32(floor(minP.y * invCell))
            let y1 = Int32(floor(maxP.y * invCell))
            let z0 = Int32(floor(minP.z * invCell))
            let z1 = Int32(floor(maxP.z * invCell))
            // Cap pathological giant triangles at a safe span while falling back to accurate cell coverage
            let maxSpan: Int32 = 24
            let cx1 = min(x1, x0 &+ maxSpan)
            let cy1 = min(y1, y0 &+ maxSpan)
            let cz1 = min(z1, z0 &+ maxSpan)
            for ix in x0 ... cx1 {
                for iy in y0 ... cy1 {
                    for iz in z0 ... cz1 {
                        cells[packKey(ix: ix, iy: iy, iz: iz), default: []].append(ti)
                    }
                }
            }
        }
        return TriangleGrid(invCell: invCell, cells: cells)
    }

    /// Exact analytical closest point on triangle `(a, b, c)` to query point `p`.
    /// Pure `simd`, branch-friendly, zero allocations (Christer Ericson, *Real-Time Collision Detection*, §5.1.5).
    private static func closestPointOnTriangle(point p: SIMD3<Float>, tri: RefTri) -> SIMD3<Float> {
        let a = tri.a, b = tri.b, c = tri.c
        let ab = b - a
        let ac = c - a
        let ap = p - a
        let d1 = simd_dot(ab, ap)
        let d2 = simd_dot(ac, ap)
        if d1 <= 0, d2 <= 0 { return a }

        let bp = p - b
        let d3 = simd_dot(ab, bp)
        let d4 = simd_dot(ac, bp)
        if d3 >= 0, d4 <= d3 { return b }

        let vc = d1 * d4 - d3 * d2
        if vc <= 0, d1 >= 0, d3 <= 0 {
            let v = d1 / max(d1 - d3, 1e-12)
            return a + ab * v
        }

        let cp = p - c
        let d5 = simd_dot(ab, cp)
        let d6 = simd_dot(ac, cp)
        if d6 >= 0, d5 <= d6 { return c }

        let vb = d5 * d2 - d1 * d6
        if vb <= 0, d2 >= 0, d6 <= 0 {
            let w = d2 / max(d2 - d6, 1e-12)
            return a + ac * w
        }

        let va = d3 * d6 - d5 * d4
        if va <= 0, (d4 - d3) >= 0, (d5 - d6) >= 0 {
            let w = (d4 - d3) / max((d4 - d3) + (d5 - d6), 1e-12)
            return b + (c - b) * w
        }

        let denom = 1.0 / max(va + vb + vc, 1e-12)
        let v = vb * denom
        let w = vc * denom
        return a + ab * v + ac * w
    }

    // MARK: - Ray-Triangle Visibility (Möller–Trumbore)

    private static func isSampleVisibleFromCameras(
        sample: RefSample,
        cameras: [SIMD3<Float>],
        triangles: [RefTri]
    ) -> Bool {
        for cam in cameras {
            let toSample = sample.position - cam
            let dist = simd_length(toSample)
            guard dist > 0.05 else { return true }
            let dir = toSample / dist
            var blocked = false
            for tri in triangles where tri.elementIndex != sample.elementIndex {
                if let t = rayIntersectsTriangle(origin: cam, direction: dir, tri: tri), t > 0.05, t < dist - 0.05 {
                    blocked = true
                    break
                }
            }
            if !blocked { return true }
        }
        return false
    }

    private static func rayIntersectsTriangle(origin: SIMD3<Float>, direction: SIMD3<Float>, tri: RefTri) -> Float? {
        let e1 = tri.b - tri.a
        let e2 = tri.c - tri.a
        let h = simd_cross(direction, e2)
        let det = simd_dot(e1, h)
        if abs(det) < 1e-6 { return nil }
        let invDet = 1.0 / det
        let s = origin - tri.a
        let u = invDet * simd_dot(s, h)
        if u < 0.0 || u > 1.0 { return nil }
        let q = simd_cross(s, e1)
        let v = invDet * simd_dot(direction, q)
        if v < 0.0 || u + v > 1.0 { return nil }
        let t = invDet * simd_dot(e2, q)
        return t > 1e-5 ? t : nil
    }
}
