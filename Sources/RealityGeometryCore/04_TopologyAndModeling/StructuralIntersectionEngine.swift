import Foundation
import simd

public enum StructuralEdgeKind: String, Codable, Equatable, Hashable, Sendable {
    case verticalWallCorner = "Wall Corner Edge"
    case floorWallBase = "Floor-Wall Base"
    case ceilingWallCrown = "Ceiling-Wall Line"
    case generalIntersection = "Plane Edge"
}

public struct StructuralEdge3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let kind: StructuralEdgeKind
    public let groupAID: UUID
    public let groupBID: UUID
    public let groupAName: String
    public let groupBName: String
    public let startX: Float
    public let startY: Float
    public let startZ: Float
    public let endX: Float
    public let endY: Float
    public let endZ: Float
    public let dihedralAngleDegrees: Float

    public init(
        id: UUID = UUID(),
        kind: StructuralEdgeKind,
        groupAID: UUID,
        groupBID: UUID,
        groupAName: String,
        groupBName: String,
        start: SIMD3<Float>,
        end: SIMD3<Float>,
        dihedralAngleDegrees: Float
    ) {
        self.id = id
        self.kind = kind
        self.groupAID = groupAID
        self.groupBID = groupBID
        self.groupAName = groupAName
        self.groupBName = groupBName
        startX = start.x
        startY = start.y
        startZ = start.z
        endX = end.x
        endY = end.y
        endZ = end.z
        self.dihedralAngleDegrees = dihedralAngleDegrees
    }

    public var start: SIMD3<Float> { SIMD3<Float>(startX, startY, startZ) }
    public var end: SIMD3<Float> { SIMD3<Float>(endX, endY, endZ) }
    public var lengthMeters: Float { simd_distance(start, end) }
}

public struct StructuralCorner3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let positionX: Float
    public let positionY: Float
    public let positionZ: Float
    public let parentGroupNames: [String]
    public let elevationAFFMeters: Float?

    public init(
        id: UUID = UUID(),
        position: SIMD3<Float>,
        parentGroupNames: [String],
        elevationAFFMeters: Float?
    ) {
        self.id = id
        positionX = position.x
        positionY = position.y
        positionZ = position.z
        self.parentGroupNames = parentGroupNames
        self.elevationAFFMeters = elevationAFFMeters
    }

    public var position: SIMD3<Float> { SIMD3<Float>(positionX, positionY, positionZ) }
}

/// Solves exact 2-plane intersection edges (1D) and 3-plane intersection corners (0D)
/// clipped to the real physical proximity of classified structural groups.
public enum StructuralIntersectionEngine {
    /// Resolves Finished Floor elevation (`Y` in ARKit gravity-aligned meters) from classified Floor groups, if any.
    public static func finishedFloorElevation(from groups: [PointGroup], fallbackMinY: Float? = nil) -> Float? {
        let floorPlanes = groups.filter { $0.semanticClass == .floor }.compactMap(\.planeSummary)
        if let lowestFloor = floorPlanes.map(\.origin.y).min() {
            return lowestFloor
        }
        return fallbackMinY
    }

    /// Computes verified 1D intersection edges between pairs of non-parallel planar groups.
    public static func computeEdges(
        from groups: [PointGroup],
        proximityTolerance: Float = 0.40
    ) -> [StructuralEdge3D] {
        let planar = groups.compactMap { group -> (PointGroup, PlanarObjectSummary, BoundingBox3D)? in
            guard let plane = group.planeSummary else { return nil }
            let box = group.bounds ?? fallbackBox(for: plane)
            return (group, plane, box)
        }

        var edges: [StructuralEdge3D] = []
        for i in 0 ..< planar.count {
            for j in (i + 1) ..< planar.count {
                let (gA, pA, bA) = planar[i]
                let (gB, pB, bB) = planar[j]
                let nA = simd_normalize(pA.normal)
                let nB = simd_normalize(pB.normal)
                let lineDirRaw = simd_cross(nA, nB)
                let sinAngle = simd_length(lineDirRaw)
                guard sinAngle > 0.2 else { continue } // Skip nearly parallel planes

                let lineDir = lineDirRaw / sinAngle
                let dotAB = simd_dot(nA, nB)
                let denom = 1.0 - dotAB * dotAB
                guard abs(denom) > 1e-5 else { continue }

                let dA = simd_dot(nA, pA.origin)
                let dB = simd_dot(nB, pB.origin)
                let cA = (dA - dB * dotAB) / denom
                let cB = (dB - dA * dotAB) / denom
                let lineOrigin = nA * cA + nB * cB

                // Clip line to overlapping 1D projection interval of both group bounding boxes
                let rangeA = projectBox(bA, ontoLineOrigin: lineOrigin, direction: lineDir)
                let rangeB = projectBox(bB, ontoLineOrigin: lineOrigin, direction: lineDir)
                let tMin = max(rangeA.minT, rangeB.minT)
                let tMax = min(rangeA.maxT, rangeB.maxT)
                guard tMax - tMin >= 0.25 else { continue }

                let start = lineOrigin + lineDir * tMin
                let end = lineOrigin + lineDir * tMax
                let mid = (start + end) * 0.5

                // Verify the intersection segment lies close to both physical surfaces
                guard distance(from: mid, to: bA) <= proximityTolerance,
                      distance(from: mid, to: bB) <= proximityTolerance else {
                    continue
                }

                let angleDeg = acos(min(1.0, abs(dotAB))) * 180.0 / .pi
                let kind: StructuralEdgeKind = if abs(lineDir.y) > 0.8 {
                    .verticalWallCorner
                } else if gA.semanticClass == .floor || gB.semanticClass == .floor {
                    .floorWallBase
                } else if gA.semanticClass == .ceiling || gB.semanticClass == .ceiling {
                    .ceilingWallCrown
                } else {
                    .generalIntersection
                }

                edges.append(
                    StructuralEdge3D(
                        kind: kind,
                        groupAID: gA.id,
                        groupBID: gB.id,
                        groupAName: gA.name,
                        groupBName: gB.name,
                        start: start,
                        end: end,
                        dihedralAngleDegrees: angleDeg
                    )
                )
            }
        }
        return edges
    }

    /// Computes verified 0D structural corner vertices where 3 mutually non-parallel planes intersect.
    public static func computeCorners(
        from groups: [PointGroup],
        floorElevationY: Float? = nil,
        proximityTolerance: Float = 0.45
    ) -> [StructuralCorner3D] {
        let planar = groups.compactMap { group -> (PointGroup, PlanarObjectSummary, BoundingBox3D)? in
            guard let plane = group.planeSummary else { return nil }
            let box = group.bounds ?? fallbackBox(for: plane)
            return (group, plane, box)
        }

        let resolvedFloor = floorElevationY ?? finishedFloorElevation(from: groups)
        var corners: [StructuralCorner3D] = []

        for i in 0 ..< planar.count {
            for j in (i + 1) ..< planar.count {
                for k in (j + 1) ..< planar.count {
                    let (gA, pA, bA) = planar[i]
                    let (gB, pB, bB) = planar[j]
                    let (gC, pC, bC) = planar[k]

                    let nA = simd_normalize(pA.normal)
                    let nB = simd_normalize(pB.normal)
                    let nC = simd_normalize(pC.normal)

                    // Row matrix M where M * X = [dA, dB, dC]
                    let det = simd_dot(nA, simd_cross(nB, nC))
                    guard abs(det) > 0.15 else { continue }

                    let dA = simd_dot(nA, pA.origin)
                    let dB = simd_dot(nB, pB.origin)
                    let dC = simd_dot(nC, pC.origin)

                    let pos = (
                        simd_cross(nB, nC) * dA +
                            simd_cross(nC, nA) * dB +
                            simd_cross(nA, nB) * dC
                    ) / det

                    guard distance(from: pos, to: bA) <= proximityTolerance,
                          distance(from: pos, to: bB) <= proximityTolerance,
                          distance(from: pos, to: bC) <= proximityTolerance else {
                        continue
                    }

                    let aff = resolvedFloor.map { pos.y - $0 }
                    corners.append(
                        StructuralCorner3D(
                            position: pos,
                            parentGroupNames: [gA.name, gB.name, gC.name],
                            elevationAFFMeters: aff
                        )
                    )
                }
            }
        }
        return corners
    }

    private static func fallbackBox(for plane: PlanarObjectSummary) -> BoundingBox3D {
        let half = max(plane.widthMeters, plane.heightMeters) * 0.5 + 0.25
        let o = plane.origin
        return BoundingBox3D(
            min: o - SIMD3<Float>(repeating: half),
            max: o + SIMD3<Float>(repeating: half)
        )
    }

    private static func projectBox(
        _ box: BoundingBox3D,
        ontoLineOrigin origin: SIMD3<Float>,
        direction: SIMD3<Float>
    ) -> (minT: Float, maxT: Float) {
        let xs = [box.minX, box.maxX]
        let ys = [box.minY, box.maxY]
        let zs = [box.minZ, box.maxZ]
        var minT = Float.greatestFiniteMagnitude
        var maxT = -Float.greatestFiniteMagnitude
        for x in xs {
            for y in ys {
                for z in zs {
                    let t = simd_dot(SIMD3<Float>(x, y, z) - origin, direction)
                    minT = min(minT, t)
                    maxT = max(maxT, t)
                }
            }
        }
        return (minT, maxT)
    }

    private static func distance(from point: SIMD3<Float>, to box: BoundingBox3D) -> Float {
        let clamped = SIMD3<Float>(
            max(box.minX, min(point.x, box.maxX)),
            max(box.minY, min(point.y, box.maxY)),
            max(box.minZ, min(point.z, box.maxZ))
        )
        return simd_distance(point, clamped)
    }
}
