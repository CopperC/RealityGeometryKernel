import Foundation
import simd

public struct PickHit: Equatable, Sendable {
    public let index: Int
    public let position: SIMD3<Float>

    public init(index: Int, position: SIMD3<Float>) {
        self.index = index
        self.position = position
    }
}

public enum SelectableBIMTarget: Equatable, Hashable, Sendable {
    case group(UUID)
    case opening(UUID)
    case mepRun(UUID)
    case penetration(UUID)
}

public struct BIMHitTestScene: Sendable {
    public let groups: [PointGroup]
    public let groupIndices: [UInt16]
    public let openings: [WallOpening3D]
    public let mepRuns: [MEPRunPrimitive3D]
    public let penetrations: [Penetration3D]

    public init(
        groups: [PointGroup] = [],
        groupIndices: [UInt16] = [],
        openings: [WallOpening3D] = [],
        mepRuns: [MEPRunPrimitive3D] = [],
        penetrations: [Penetration3D] = []
    ) {
        self.groups = groups
        self.groupIndices = groupIndices
        self.openings = openings
        self.mepRuns = mepRuns
        self.penetrations = penetrations
    }

    public var isEmpty: Bool {
        groups.isEmpty && openings.isEmpty && mepRuns.isEmpty && penetrations.isEmpty
    }
}

/// Picks the closest visible 3D point or classified BIM group to a screen tap ray.
public enum RaycastPicker {
    /// Finds the nearest surface point within a tight angular cone around the ray.
    /// Prefers medium/high-confidence surface points over stray low-confidence noise dots.
    public static func pickNearestPoint(
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        in points: [PointVertex],
        maxTanAngle: Float = 0.032,
        minimumConfidence: UInt8 = 0
    ) -> SIMD3<Float>? {
        pickNearestHit(
            rayOrigin: rayOrigin,
            rayDirection: rayDirection,
            in: points,
            maxTanAngle: maxTanAngle,
            minimumConfidence: minimumConfidence
        )?.position
    }

    /// Finds the nearest surface point and its array index within a tight angular cone around the ray.
    public static func pickNearestHit(
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        in points: [PointVertex],
        maxTanAngle: Float = 0.032,
        minimumConfidence: UInt8 = 0
    ) -> PickHit? {
        if minimumConfidence == 0,
           let surfaceHit = searchCone(
               rayOrigin: rayOrigin,
               rayDirection: rayDirection,
               in: points,
               maxTanAngle: maxTanAngle,
               minimumConfidence: 1
           ) {
            return surfaceHit
        }
        return searchCone(
            rayOrigin: rayOrigin,
            rayDirection: rayDirection,
            in: points,
            maxTanAngle: maxTanAngle,
            minimumConfidence: minimumConfidence
        )
    }

    /// Resolves which classified group (preferring direct `group_ids.bin` ownership, falling back to plane geometry)
    /// was tapped by the user's ray.
    public static func hitTestGroup(
        hit: PickHit?,
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        groups: [PointGroup],
        groupIndices: [UInt16]
    ) -> PointGroup? {
        guard !groups.isEmpty else { return nil }

        // 1. Exact per-point ownership lookup via `group_ids.bin` (1-based index into `groups`)
        if let hit, hit.index < groupIndices.count {
            let encoded = Int(groupIndices[hit.index])
            if encoded > 0, encoded <= groups.count {
                return groups[encoded - 1]
            }
        }

        // 2. Geometric fallback for legacy bundles without `group_ids.bin` or slightly off-point taps
        let dir = simd_normalize(rayDirection)
        var bestGroup: PointGroup?
        var bestScore = Float.greatestFiniteMagnitude
        let pad: Float = 0.08

        for group in groups {
            guard let summary = group.planeSummary else {
                if let obb = group.orientedBox {
                    if let t = obb.rayIntersectionDistance(rayOrigin: rayOrigin, rayDirection: dir, padding: 0.05) {
                        let score = t + 0.30
                        if score < bestScore {
                            bestScore = score
                            bestGroup = group
                        }
                    }
                } else if let b = group.bounds,
                          rayIntersectsAABB(rayOrigin: rayOrigin, rayDir: dir, box: b, padding: 0.04) {
                    let center = b.center
                    let t = simd_dot(center - rayOrigin, dir)
                    if t > 0.05 {
                        let score = t + 0.35
                        if score < bestScore {
                            bestScore = score
                            bestGroup = group
                        }
                    }
                }
                continue
            }
            let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
            let frame = summary.resolvedLocalFrame(fallbackBounds: group.bounds)
            let slabTol = max(0.14, summary.depthThicknessMeters + 0.06)
            // Slightly prioritize walls when overlapping edges compete
            let classBias: Float = group.semanticClass == .wall ? -0.15 : 0

            if let hit {
                let rel = hit.position - summary.origin
                let perp = abs(simd_dot(rel, n))
                let u = simd_dot(rel, frame.axisU)
                let v = simd_dot(rel, frame.axisV)
                if perp <= slabTol,
                   u >= frame.minU - pad, u <= frame.maxU + pad,
                   v >= frame.minV - pad, v <= frame.maxV + pad {
                    let score = perp * 2.0 + simd_distance(hit.position, rayOrigin) * 0.05 + classBias
                    if score < bestScore {
                        bestScore = score
                        bestGroup = group
                    }
                    continue
                }
            }

            let denom = simd_dot(dir, n)
            guard abs(denom) > 1e-4 else { continue }
            let t = simd_dot(summary.origin - rayOrigin, n) / denom
            guard t > 0.05 else { continue }
            let hitPt = rayOrigin + dir * t
            let rel = hitPt - summary.origin
            let u = simd_dot(rel, frame.axisU)
            let v = simd_dot(rel, frame.axisV)
            if u >= frame.minU - pad, u <= frame.maxU + pad,
               v >= frame.minV - pad, v <= frame.maxV + pad {
                let score = t + 0.5 + classBias
                if score < bestScore {
                    bestScore = score
                    bestGroup = group
                }
            }
        }

        return bestGroup
    }

    /// Unified 3D raycast selection across Penetrations, MEP Runs, Wall Openings, and Classified Groups.
    public static func hitTestBIMTarget(
        hit: PickHit?,
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        scene: BIMHitTestScene
    ) -> SelectableBIMTarget? {
        guard !scene.isEmpty else { return nil }
        let dir = simd_normalize(rayDirection)
        var bestTarget: SelectableBIMTarget?
        var bestScore = Float.greatestFiniteMagnitude

        // 1. Penetrations (compact foreground targets prioritized over host wall)
        for pen in scene.penetrations {
            let toPen = pen.position - rayOrigin
            let t = simd_dot(toPen, dir)
            guard t > 0.05 else { continue }
            let perpDist = simd_length(pen.position - (rayOrigin + dir * t))
            let tol = max(0.14, pen.openingDiameterOrWidthMeters * 0.85)
            if perpDist <= tol {
                let score = t + perpDist * 3.0 - 0.65
                if score < bestScore {
                    bestScore = score
                    bestTarget = .penetration(pen.id)
                }
            }
        }

        // 2. MEP Runs (Pipes, Conduits, Rectangular Ducts)
        for run in scene.mepRuns {
            if let (rayT, dist) = rayToSegmentDistance(rayOrigin: rayOrigin, rayDir: dir, segStart: run.start, segEnd: run.end) {
                let tol = max(0.10, run.radiusMeters + 0.06)
                if dist <= tol {
                    let score = rayT + dist * 2.5 - 0.45
                    if score < bestScore {
                        bestScore = score
                        bestTarget = .mepRun(run.id)
                    }
                }
            }
        }

        // 3. Hosted Wall Openings (Doors / Windows)
        for opening in scene.openings where opening.corners.count == 4 {
            let bl = opening.corners[0]
            let br = opening.corners[1]
            let tl = opening.corners[3]
            let uVec = br - bl
            let vVec = tl - bl
            let uLen = simd_length(uVec)
            let vLen = simd_length(vVec)
            guard uLen > 0.05, vLen > 0.05 else { continue }
            let uDir = uVec / uLen
            let vDir = vVec / vLen
            let nRaw = simd_cross(uDir, vDir)
            guard simd_length(nRaw) > 1e-4 else { continue }
            let n = simd_normalize(nRaw)
            let denom = simd_dot(dir, n)
            guard abs(denom) > 1e-4 else { continue }
            let t = simd_dot(bl - rayOrigin, n) / denom
            guard t > 0.05 else { continue }
            let pt = rayOrigin + dir * t
            let rel = pt - bl
            let u = simd_dot(rel, uDir)
            let v = simd_dot(rel, vDir)
            let pad: Float = 0.06
            if u >= -pad, u <= uLen + pad, v >= -pad, v <= vLen + pad {
                let score = t - 0.30
                if score < bestScore {
                    bestScore = score
                    bestTarget = .opening(opening.id)
                }
            }
        }

        if let bestTarget {
            return bestTarget
        }

        // 4. Classified Plane Groups (Walls, Floors, Ceilings, Surfaces)
        if let group = hitTestGroup(
            hit: hit,
            rayOrigin: rayOrigin,
            rayDirection: dir,
            groups: scene.groups,
            groupIndices: scene.groupIndices
        ) {
            return .group(group.id)
        }
        return nil
    }

    private static func rayToSegmentDistance(
        rayOrigin: SIMD3<Float>,
        rayDir: SIMD3<Float>,
        segStart: SIMD3<Float>,
        segEnd: SIMD3<Float>
    ) -> (rayT: Float, distance: Float)? {
        let segVec = segEnd - segStart
        let segLenSq = simd_length_squared(segVec)
        guard segLenSq > 1e-6 else {
            let t = simd_dot(segStart - rayOrigin, rayDir)
            guard t > 0.05 else { return nil }
            return (t, simd_length(segStart - (rayOrigin + rayDir * t)))
        }
        let w0 = rayOrigin - segStart
        let b = simd_dot(rayDir, segVec)
        let d = simd_dot(rayDir, w0)
        let e = simd_dot(segVec, w0)
        let denom = segLenSq - b * b
        let s: Float
        let t: Float
        if abs(denom) < 1e-5 {
            s = 0.0
            t = max(0, -d)
        } else {
            s = max(0, min(1, (e - b * d) / denom))
            t = max(0, b * s - d)
        }
        guard t > 0.05 else { return nil }
        let pRay = rayOrigin + rayDir * t
        let pSeg = segStart + segVec * s
        return (t, simd_length(pRay - pSeg))
    }

    private static func searchCone(
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        in points: [PointVertex],
        maxTanAngle: Float,
        minimumConfidence: UInt8
    ) -> PickHit? {
        let dir = simd_normalize(rayDirection)
        let maxTanSq = maxTanAngle * maxTanAngle

        var bestHit: PickHit?
        var bestScore = Float.greatestFiniteMagnitude

        for (idx, point) in points.enumerated() {
            if point.confidence < minimumConfidence { continue }
            let p = point.position
            let toPoint = p - rayOrigin
            let depth = simd_dot(toPoint, dir)
            guard depth > 0.05 else { continue }

            let closestOnRay = rayOrigin + dir * depth
            let perp = p - closestOnRay
            let perpDistSq = simd_length_squared(perp)
            let tanSq = perpDistSq / (depth * depth)
            guard tanSq <= maxTanSq else { continue }

            // Favor frontmost surface points with tight ray alignment
            let score = sqrt(tanSq) * 8.0 + depth * 0.14
            if score < bestScore {
                bestScore = score
                bestHit = PickHit(index: idx, position: p)
            }
        }
        return bestHit
    }

    private static func rayIntersectsAABB(
        rayOrigin: SIMD3<Float>,
        rayDir: SIMD3<Float>,
        box: BoundingBox3D,
        padding: Float
    ) -> Bool {
        let bMin = SIMD3<Float>(box.minX - padding, box.minY - padding, box.minZ - padding)
        let bMax = SIMD3<Float>(box.maxX + padding, box.maxY + padding, box.maxZ + padding)
        var tMin: Float = 0.05
        var tMax = Float.greatestFiniteMagnitude
        for axis in 0 ..< 3 {
            let d = rayDir[axis]
            if abs(d) < 1e-6 {
                if rayOrigin[axis] < bMin[axis] || rayOrigin[axis] > bMax[axis] { return false }
            } else {
                let invD = 1.0 / d
                var t0 = (bMin[axis] - rayOrigin[axis]) * invD
                var t1 = (bMax[axis] - rayOrigin[axis]) * invD
                if t0 > t1 { swap(&t0, &t1) }
                tMin = max(tMin, t0)
                tMax = min(tMax, t1)
                if tMax < tMin { return false }
            }
        }
        return tMax >= tMin
    }
}
