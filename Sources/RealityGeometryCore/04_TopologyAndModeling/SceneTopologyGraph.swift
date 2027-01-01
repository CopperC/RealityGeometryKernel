import Foundation
import simd

public enum TopologicalSurfaceRole: String, Codable, Equatable, Hashable, CaseIterable, Sendable {
    case floor
    case ceiling
    case elevatedHorizontalSurface
    case perimeterWall
    case interiorPartition
    case freestandingFace
    case slopedOrOther

    public var displayTitle: String {
        switch self {
        case .floor: "Floor Datum"
        case .ceiling: "Ceiling Datum"
        case .elevatedHorizontalSurface: "Casework / Work Surface"
        case .perimeterWall: "Perimeter Wall"
        case .interiorPartition: "Interior Partition"
        case .freestandingFace: "Freestanding Face"
        case .slopedOrOther: "Sloped Surface"
        }
    }

    public var suggestedSemanticClass: SemanticClass {
        switch self {
        case .floor: .floor
        case .ceiling: .ceiling
        case .elevatedHorizontalSurface: .surface
        case .perimeterWall, .interiorPartition: .wall
        case .freestandingFace: .object
        case .slopedOrOther: .unclassified
        }
    }
}

public enum TopologicalEdgeKind: String, Codable, Equatable, Hashable, CaseIterable, Sendable {
    case concaveInterior = "Interior Corner"
    case convexExterior = "Exterior Corner"
    case freeSilhouette = "Free Silhouette"

    public var shortLabel: String {
        switch self {
        case .concaveInterior: "Interior"
        case .convexExterior: "Exterior"
        case .freeSilhouette: "Free"
        }
    }
}

public struct TopologicalPatch: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let patchIndex: Int
    public let originX: Float
    public let originY: Float
    public let originZ: Float
    public let normalX: Float
    public let normalY: Float
    public let normalZ: Float
    public let axisUX: Float
    public let axisUY: Float
    public let axisUZ: Float
    public let axisVX: Float
    public let axisVY: Float
    public let axisVZ: Float
    public let minU: Float
    public let maxU: Float
    public let minV: Float
    public let maxV: Float
    public let widthMeters: Float
    public let heightMeters: Float
    public let areaSqMeters: Float
    public let flatnessRMSMeters: Float
    public let pointCount: Int
    public let voxelCount: Int
    public let bounds: BoundingBox3D
    public var role: TopologicalSurfaceRole
    public var concaveEdgeCount: Int
    public var convexEdgeCount: Int
    public var freeEdgeCount: Int
    public var appleMeshClass: AppleMeshClass?
    public var roomPlanCategory: String?
    public var visualSignature: PatchVisualSignature?

    public init(
        id: UUID = UUID(),
        patchIndex: Int,
        origin: SIMD3<Float>,
        normal: SIMD3<Float>,
        axisU: SIMD3<Float>,
        axisV: SIMD3<Float>,
        uvLimits: (minU: Float, maxU: Float, minV: Float, maxV: Float),
        metrics: (flatnessRMS: Float, pointCount: Int, voxelCount: Int),
        bounds: BoundingBox3D,
        role: TopologicalSurfaceRole = .slopedOrOther,
        edgeCounts: (concave: Int, convex: Int, free: Int) = (0, 0, 0),
        appleMeshClass: AppleMeshClass? = nil,
        roomPlanCategory: String? = nil,
        visualSignature: PatchVisualSignature? = nil
    ) {
        self.id = id
        self.patchIndex = patchIndex
        originX = origin.x
        originY = origin.y
        originZ = origin.z
        normalX = normal.x
        normalY = normal.y
        normalZ = normal.z
        axisUX = axisU.x
        axisUY = axisU.y
        axisUZ = axisU.z
        axisVX = axisV.x
        axisVY = axisV.y
        axisVZ = axisV.z
        minU = uvLimits.minU
        maxU = uvLimits.maxU
        minV = uvLimits.minV
        maxV = uvLimits.maxV
        widthMeters = max(0, uvLimits.maxU - uvLimits.minU)
        heightMeters = max(0, uvLimits.maxV - uvLimits.minV)
        areaSqMeters = widthMeters * heightMeters
        flatnessRMSMeters = metrics.flatnessRMS
        pointCount = metrics.pointCount
        voxelCount = metrics.voxelCount
        self.bounds = bounds
        self.role = role
        concaveEdgeCount = edgeCounts.concave
        convexEdgeCount = edgeCounts.convex
        freeEdgeCount = edgeCounts.free
        self.appleMeshClass = appleMeshClass
        self.roomPlanCategory = roomPlanCategory
        self.visualSignature = visualSignature
    }

    public var origin: SIMD3<Float> { SIMD3<Float>(originX, originY, originZ) }
    public var normal: SIMD3<Float> { SIMD3<Float>(normalX, normalY, normalZ) }
    public var axisU: SIMD3<Float> { SIMD3<Float>(axisUX, axisUY, axisUZ) }
    public var axisV: SIMD3<Float> { SIMD3<Float>(axisVX, axisVY, axisVZ) }

    /// Returns BL, BR, TR, TL world corners of the patch rectangle.
    public func worldQuadCorners() -> [SIMD3<Float>] {
        [
            origin + axisU * minU + axisV * minV,
            origin + axisU * maxU + axisV * minV,
            origin + axisU * maxU + axisV * maxV,
            origin + axisU * minU + axisV * maxV,
        ]
    }

    public var edgeBadgeSummary: String {
        var parts: [String] = []
        if convexEdgeCount > 0 { parts.append("\(convexEdgeCount) Exterior") }
        if concaveEdgeCount > 0 { parts.append("\(concaveEdgeCount) Interior") }
        if freeEdgeCount > 0 { parts.append("\(freeEdgeCount) Free") }
        return parts.isEmpty ? "Unbounded" : parts.joined(separator: " • ")
    }
}

public struct TopologicalEdge: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let kind: TopologicalEdgeKind
    public let patchAID: UUID
    public let patchBID: UUID?
    public let startX: Float
    public let startY: Float
    public let startZ: Float
    public let endX: Float
    public let endY: Float
    public let endZ: Float
    public let dihedralAngleDegrees: Float

    public init(
        id: UUID = UUID(),
        kind: TopologicalEdgeKind,
        patchAID: UUID,
        patchBID: UUID?,
        start: SIMD3<Float>,
        end: SIMD3<Float>,
        dihedralAngleDegrees: Float
    ) {
        self.id = id
        self.kind = kind
        self.patchAID = patchAID
        self.patchBID = patchBID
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
    public var midpoint: SIMD3<Float> { (start + end) * 0.5 }
    public var lengthMeters: Float { simd_distance(start, end) }
}

public struct SceneTopologySummary: Codable, Equatable, Hashable, Sendable {
    public let patchCount: Int
    public let concaveEdgeCount: Int
    public let convexEdgeCount: Int
    public let freeEdgeCount: Int
    public let dominantAzimuthDegrees: Double
    public let finishedFloorY: Float?
    public let primaryCeilingY: Float?
    public let elapsedSeconds: Double
    public let voxelSizeMeters: Float
    public let analyzedPointCount: Int
}

public struct SceneTopologyGraph: Codable, Equatable, Sendable {
    public let schemaVersion: String
    public let createdAt: Date
    public let voxelSizeMeters: Float
    public let dominantAzimuthDegrees: Double
    public let finishedFloorY: Float?
    public let primaryCeilingY: Float?
    public let elapsedSeconds: Double
    public let analyzedPointCount: Int
    public let patches: [TopologicalPatch]
    public let edges: [TopologicalEdge]

    public var summary: SceneTopologySummary {
        SceneTopologySummary(
            patchCount: patches.count,
            concaveEdgeCount: edges.count { $0.kind == .concaveInterior },
            convexEdgeCount: edges.count { $0.kind == .convexExterior },
            freeEdgeCount: edges.count { $0.kind == .freeSilhouette },
            dominantAzimuthDegrees: dominantAzimuthDegrees,
            finishedFloorY: finishedFloorY,
            primaryCeilingY: primaryCeilingY,
            elapsedSeconds: elapsedSeconds,
            voxelSizeMeters: voxelSizeMeters,
            analyzedPointCount: analyzedPointCount
        )
    }

    public func edges(for patchID: UUID) -> [TopologicalEdge] {
        edges.filter { $0.patchAID == patchID || $0.patchBID == patchID }
    }

    public func matchingPatch(
        for plane: PlanarSelectionModel,
        maxAngleDegrees: Float = 22,
        maxPlaneDistanceMeters: Float = 0.09
    ) -> TopologicalPatch? {
        let minCos = cos(maxAngleDegrees * .pi / 180)
        var bestPatch: TopologicalPatch?
        var bestScore: (contained: Int, negDist: Float, area: Float) = (-1, -.greatestFiniteMagnitude, -1)

        for patch in patches {
            guard abs(simd_dot(patch.normal, plane.normal)) >= minCos else { continue }
            let originDist = abs(simd_dot(plane.origin - patch.origin, patch.normal))
            guard originDist <= maxPlaneDistanceMeters else { continue }

            let originRel = plane.origin - patch.origin
            let ou = simd_dot(originRel, patch.axisU)
            let ov = simd_dot(originRel, patch.axisV)
            guard ou >= patch.minU - 0.15, ou <= patch.maxU + 0.15,
                  ov >= patch.minV - 0.15, ov <= patch.maxV + 0.15 else {
                continue
            }

            let contained = plane.pickedPoints.count { pt in
                let rel = pt - patch.origin
                let u = simd_dot(rel, patch.axisU)
                let v = simd_dot(rel, patch.axisV)
                let d = abs(simd_dot(rel, patch.normal))
                return d <= maxPlaneDistanceMeters
                    && u >= patch.minU - 0.15 && u <= patch.maxU + 0.15
                    && v >= patch.minV - 0.15 && v <= patch.maxV + 0.15
            }

            let score = (contained: contained, negDist: -originDist, area: patch.areaSqMeters)
            if score.contained > bestScore.contained
                || (score.contained == bestScore.contained && score.negDist > bestScore.negDist + 0.005)
                || (score.contained == bestScore.contained && abs(score.negDist - bestScore.negDist) <= 0.005 && score.area > bestScore.area) {
                bestScore = score
                bestPatch = patch
            }
        }
        return bestPatch
    }

    public func matchingPatch(near point: SIMD3<Float>, maxDistanceMeters: Float = 0.14) -> TopologicalPatch? {
        var bestPatch: TopologicalPatch?
        var bestDist = maxDistanceMeters
        for patch in patches {
            let rel = point - patch.origin
            let d = abs(simd_dot(rel, patch.normal))
            guard d <= bestDist else { continue }
            let u = simd_dot(rel, patch.axisU)
            let v = simd_dot(rel, patch.axisV)
            guard u >= patch.minU - 0.10, u <= patch.maxU + 0.10,
                  v >= patch.minV - 0.10, v <= patch.maxV + 0.10 else {
                continue
            }
            bestDist = d
            bestPatch = patch
        }
        return bestPatch
    }

    /// Enriches a topology graph with Apple `.meshWithClassification` triangle votes,
    /// `RoomPlan` object priors, and on-device `Vision` visual signatures.
    public static func attachNeuralPriors(
        to graph: SceneTopologyGraph,
        mesh: ReconstructedMesh?,
        roomPlanPriors: [RoomPlanPriorObject],
        visualSignatures: [UUID: PatchVisualSignature] = [:]
    ) -> SceneTopologyGraph {
        var updatedPatches = graph.patches
        guard !updatedPatches.isEmpty else { return graph }

        if let mesh, !mesh.isEmpty, !mesh.faceClassifications.isEmpty {
            let triCount = min(mesh.triangleCount, mesh.faceClassifications.count)
            let stride = max(1, triCount / 6000)
            var votes: [[UInt8: Int]] = Array(repeating: [:], count: updatedPatches.count)

            for t in Swift.stride(from: 0, to: triCount, by: stride) {
                let raw = mesh.faceClassifications[t]
                guard raw != AppleMeshClass.none.rawValue,
                      let center = mesh.triangleCenter(at: t),
                      let triN = mesh.triangleNormal(at: t) else {
                    continue
                }
                var bestIdx: Int?
                var bestDist: Float = 0.16
                for pIdx in updatedPatches.indices {
                    let p = updatedPatches[pIdx]
                    guard abs(simd_dot(p.normal, triN)) >= 0.78 else { continue }
                    let rel = center - p.origin
                    let d = abs(simd_dot(rel, p.normal))
                    guard d <= bestDist else { continue }
                    let u = simd_dot(rel, p.axisU)
                    let v = simd_dot(rel, p.axisV)
                    guard u >= p.minU - 0.12, u <= p.maxU + 0.12,
                          v >= p.minV - 0.12, v <= p.maxV + 0.12 else {
                        continue
                    }
                    bestDist = d
                    bestIdx = pIdx
                }
                if let bestIdx {
                    votes[bestIdx][raw, default: 0] += 1
                }
            }

            for pIdx in updatedPatches.indices {
                if let top = votes[pIdx].max(by: { $0.value < $1.value }), top.value >= 2,
                   let cls = AppleMeshClass(rawValue: top.key) {
                    updatedPatches[pIdx].appleMeshClass = cls
                    if cls == .table, updatedPatches[pIdx].role != .floor, updatedPatches[pIdx].role != .ceiling {
                        updatedPatches[pIdx].role = .elevatedHorizontalSurface
                    } else if cls == .seat, abs(updatedPatches[pIdx].normal.y) <= 0.45 {
                        updatedPatches[pIdx].role = .freestandingFace
                    }
                }
            }
        }

        if !roomPlanPriors.isEmpty {
            for pIdx in updatedPatches.indices {
                let p = updatedPatches[pIdx]
                for obj in roomPlanPriors {
                    let expanded = BoundingBox3D(
                        min: obj.bounds.minPoint - SIMD3<Float>(repeating: 0.14),
                        max: obj.bounds.maxPoint + SIMD3<Float>(repeating: 0.14)
                    )
                    if expanded.contains(p.origin) {
                        updatedPatches[pIdx].roomPlanCategory = obj.category
                        let cat = obj.category.lowercased()
                        if cat == "storage" || cat == "table" || cat == "refrigerator" || cat == "dishwasher" || cat == "oven" || cat == "stove",
                           p.role != .floor, p.role != .ceiling {
                            updatedPatches[pIdx].role = abs(p.normal.y) > 0.7 ? .elevatedHorizontalSurface : .freestandingFace
                        }
                        break
                    }
                }
            }
        }

        for pIdx in updatedPatches.indices {
            if let sig = visualSignatures[updatedPatches[pIdx].id] {
                updatedPatches[pIdx].visualSignature = sig
            }
        }

        return SceneTopologyGraph(
            schemaVersion: graph.schemaVersion,
            createdAt: graph.createdAt,
            voxelSizeMeters: graph.voxelSizeMeters,
            dominantAzimuthDegrees: graph.dominantAzimuthDegrees,
            finishedFloorY: graph.finishedFloorY,
            primaryCeilingY: graph.primaryCeilingY,
            elapsedSeconds: graph.elapsedSeconds,
            analyzedPointCount: graph.analyzedPointCount,
            patches: updatedPatches,
            edges: graph.edges
        )
    }

    /// Computes a compact holistic scene topology graph from the full point cloud.
    public static func build(
        points: [PointVertex],
        voxelSize: Float = 0.06,
        minPatchVoxels: Int = 6
    ) -> SceneTopologyGraph {
        let startTime = CFAbsoluteTimeGetCurrent()
        let safeVoxelSize = max(0.03, voxelSize)
        guard points.count >= 40 else {
            return SceneTopologyGraph(
                schemaVersion: "1.0",
                createdAt: Date(),
                voxelSizeMeters: safeVoxelSize,
                dominantAzimuthDegrees: 0,
                finishedFloorY: nil,
                primaryCeilingY: nil,
                elapsedSeconds: CFAbsoluteTimeGetCurrent() - startTime,
                analyzedPointCount: points.count,
                patches: [],
                edges: []
            )
        }

        let effectiveVoxelSize = points.count > 80000 ? max(safeVoxelSize, 0.10) : safeVoxelSize
        var voxels = buildVoxelField(points: points, voxelSize: effectiveVoxelSize)
        var keyToIndex: [Int64: Int] = Dictionary(minimumCapacity: voxels.count)
        for idx in voxels.indices {
            keyToIndex[voxels[idx].key] = idx
        }

        estimateVoxelPCA(voxels: &voxels, keyToIndex: keyToIndex, skipSinglePointVoxels: points.count > 50000)
        let scanBounds = BoundingBox3D.compute(from: points)
        let datums = estimateGlobalDatums(voxels: voxels, scanBounds: scanBounds)
        let interiorCentroid = computeVoxelCentroid(voxels: voxels)
        let resolvedMinVoxels = points.count < 5000 ? min(4, minPatchVoxels) : minPatchVoxels

        let segResult = segmentPatches(
            voxels: voxels,
            keyToIndex: keyToIndex,
            voxelSize: effectiveVoxelSize,
            minPatchVoxels: resolvedMinVoxels,
            interiorCentroid: interiorCentroid
        )
        var patches = segResult.patches

        let edgeResult = buildDihedralAndFreeEdges(
            patches: &patches,
            voxels: voxels,
            keyToIndex: keyToIndex,
            voxelPatchID: segResult.voxelPatchID,
            datums: datums
        )

        classifySurfaceRoles(
            patches: &patches,
            voxels: voxels,
            datums: datums,
            scanBounds: scanBounds
        )

        return SceneTopologyGraph(
            schemaVersion: "1.0",
            createdAt: Date(),
            voxelSizeMeters: effectiveVoxelSize,
            dominantAzimuthDegrees: datums.dominantAzimuthDegrees,
            finishedFloorY: datums.finishedFloorY,
            primaryCeilingY: datums.primaryCeilingY,
            elapsedSeconds: CFAbsoluteTimeGetCurrent() - startTime,
            analyzedPointCount: points.count,
            patches: patches,
            edges: edgeResult
        )
    }

    // MARK: - Internal Structures

    private static let keyBias: Int64 = 1 << 20
    private static let keyStrideX: Int64 = 1 << 42
    private static let keyStrideY: Int64 = 1 << 21

    private static func packKey(x: Int32, y: Int32, z: Int32) -> Int64 {
        ((Int64(x) + keyBias) << 42) | ((Int64(y) + keyBias) << 21) | (Int64(z) + keyBias)
    }

    private static let neighborDeltas26: [Int64] = {
        var out: [Int64] = []
        out.reserveCapacity(26)
        for dx in Int64(-1) ... Int64(1) {
            for dy in Int64(-1) ... Int64(1) {
                for dz in Int64(-1) ... Int64(1) where dx != 0 || dy != 0 || dz != 0 {
                    out.append(dx * keyStrideX + dy * keyStrideY + dz)
                }
            }
        }
        return out
    }()

    private static let neighborDeltas27: [Int64] = {
        var out: [Int64] = []
        out.reserveCapacity(27)
        for dx in Int64(-1) ... Int64(1) {
            for dy in Int64(-1) ... Int64(1) {
                for dz in Int64(-1) ... Int64(1) {
                    out.append(dx * keyStrideX + dy * keyStrideY + dz)
                }
            }
        }
        return out
    }()

    private struct Moments3D {
        var count = 0
        var sum = SIMD3<Double>.zero
        var xx = 0.0
        var xy = 0.0
        var xz = 0.0
        var yy = 0.0
        var yz = 0.0
        var zz = 0.0

        mutating func add(_ p: SIMD3<Float>) {
            let x = Double(p.x)
            let y = Double(p.y)
            let z = Double(p.z)
            count += 1
            sum += SIMD3<Double>(x, y, z)
            xx += x * x
            xy += x * y
            xz += x * z
            yy += y * y
            yz += y * z
            zz += z * z
        }

        mutating func addMoments(_ rhs: Moments3D) {
            count += rhs.count
            sum += rhs.sum
            xx += rhs.xx
            xy += rhs.xy
            xz += rhs.xz
            yy += rhs.yy
            yz += rhs.yz
            zz += rhs.zz
        }

        var centroid: SIMD3<Float> {
            guard count > 0 else { return .zero }
            let inv = 1.0 / Double(count)
            return SIMD3<Float>(Float(sum.x * inv), Float(sum.y * inv), Float(sum.z * inv))
        }

        func eigenDecomposition() -> (l0: Double, l1: Double, l2: Double, smallestVec: SIMD3<Float>) {
            guard count > 0 else {
                return (0, 0, 0, SIMD3<Float>(0, 1, 0))
            }
            let invN = 1.0 / Double(count)
            let mx = sum.x * invN
            let my = sum.y * invN
            let mz = sum.z * invN

            var a00 = xx - sum.x * mx
            var a01 = xy - sum.x * my
            var a02 = xz - sum.x * mz
            var a11 = yy - sum.y * my
            var a12 = yz - sum.y * mz
            var a22 = zz - sum.z * mz

            var v00 = 1.0, v01 = 0.0, v02 = 0.0
            var v10 = 0.0, v11 = 1.0, v12 = 0.0
            var v20 = 0.0, v21 = 0.0, v22 = 1.0

            for _ in 0 ..< 6 {
                // (p, q) = (0, 1), r = 2
                if abs(a01) >= 1e-12 {
                    let tau = (a11 - a00) / (2.0 * a01)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    let tA = t * a01
                    a00 -= tA
                    a11 += tA
                    a01 = 0.0
                    let r0 = a02, r1 = a12
                    a02 = c * r0 - s * r1
                    a12 = s * r0 + c * r1
                    let u00 = v00, u01 = v01
                    v00 = c * u00 - s * u01; v01 = s * u00 + c * u01
                    let u10 = v10, u11 = v11
                    v10 = c * u10 - s * u11; v11 = s * u10 + c * u11
                    let u20 = v20, u21 = v21
                    v20 = c * u20 - s * u21; v21 = s * u20 + c * u21
                }
                // (p, q) = (0, 2), r = 1
                if abs(a02) >= 1e-12 {
                    let tau = (a22 - a00) / (2.0 * a02)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    let tA = t * a02
                    a00 -= tA
                    a22 += tA
                    a02 = 0.0
                    let r0 = a01, r2 = a12
                    a01 = c * r0 - s * r2
                    a12 = s * r0 + c * r2
                    let u00 = v00, u02 = v02
                    v00 = c * u00 - s * u02; v02 = s * u00 + c * u02
                    let u10 = v10, u12 = v12
                    v10 = c * u10 - s * u12; v12 = s * u10 + c * u12
                    let u20 = v20, u22 = v22
                    v20 = c * u20 - s * u22; v22 = s * u20 + c * u22
                }
                // (p, q) = (1, 2), r = 0
                if abs(a12) >= 1e-12 {
                    let tau = (a22 - a11) / (2.0 * a12)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c
                    let tA = t * a12
                    a11 -= tA
                    a22 += tA
                    a12 = 0.0
                    let r1 = a01, r2 = a02
                    a01 = c * r1 - s * r2
                    a02 = s * r1 + c * r2
                    let u01 = v01, u02 = v02
                    v01 = c * u01 - s * u02; v02 = s * u01 + c * u02
                    let u11 = v11, u12 = v12
                    v11 = c * u11 - s * u12; v12 = s * u11 + c * u12
                    let u21 = v21, u22 = v22
                    v21 = c * u21 - s * u22; v22 = s * u21 + c * u22
                }
            }

            let d0 = max(0.0, a00)
            let d1 = max(0.0, a11)
            let d2 = max(0.0, a22)

            let l0: Double
            let l1: Double
            let l2: Double
            let rawVec: SIMD3<Float>
            if d0 <= d1, d0 <= d2 {
                l0 = d0
                rawVec = SIMD3<Float>(Float(v00), Float(v10), Float(v20))
                if d1 <= d2 { l1 = d1; l2 = d2 } else { l1 = d2; l2 = d1 }
            } else if d1 <= d0, d1 <= d2 {
                l0 = d1
                rawVec = SIMD3<Float>(Float(v01), Float(v11), Float(v21))
                if d0 <= d2 { l1 = d0; l2 = d2 } else { l1 = d2; l2 = d0 }
            } else {
                l0 = d2
                rawVec = SIMD3<Float>(Float(v02), Float(v12), Float(v22))
                if d0 <= d1 { l1 = d0; l2 = d1 } else { l1 = d1; l2 = d0 }
            }

            let len = simd_length(rawVec)
            let smallest = len > 1e-6 ? rawVec / len : SIMD3<Float>(0, 1, 0)
            return (l0, l1, l2, smallest)
        }
    }

    private struct VoxelCell {
        let key: Int64
        var moments: Moments3D
        var centroid: SIMD3<Float> = .zero
        var normal: SIMD3<Float> = .init(0, 1, 0)
        var planarity: Float = 0
        var linearity: Float = 0
        var curvature: Float = 1
    }

    private struct GlobalDatums {
        let dominantAzimuthDegrees: Double
        let finishedFloorY: Float?
        let primaryCeilingY: Float?
    }

    private struct PatchPair: Hashable {
        let a: Int
        let b: Int
    }

    private struct SegmentationResult {
        let patches: [TopologicalPatch]
        let voxelPatchID: [Int]
    }

    // MARK: - Layer 1: Bulk Voxel-PCA Surface Field

    private static func buildVoxelField(points: [PointVertex], voxelSize: Float) -> [VoxelCell] {
        let filterLowConf = points.contains { $0.confidence >= 1 }
        let inv = 1.0 / voxelSize
        var map: [Int64: Moments3D] = Dictionary(minimumCapacity: min(points.count / 3, 60000))

        for pt in points {
            if filterLowConf, pt.confidence == 0 { continue }
            let key = packKey(
                x: Int32(floor(pt.x * inv)),
                y: Int32(floor(pt.y * inv)),
                z: Int32(floor(pt.z * inv))
            )
            var m = map[key] ?? Moments3D()
            m.add(pt.position)
            map[key] = m
        }

        var voxels: [VoxelCell] = []
        voxels.reserveCapacity(map.count)
        for (key, moments) in map {
            var cell = VoxelCell(key: key, moments: moments)
            cell.centroid = moments.centroid
            voxels.append(cell)
        }
        return voxels
    }

    private static func estimateVoxelPCA(
        voxels: inout [VoxelCell],
        keyToIndex: [Int64: Int],
        skipSinglePointVoxels: Bool
    ) {
        let deltas = neighborDeltas27
        for idx in voxels.indices {
            if skipSinglePointVoxels, voxels[idx].moments.count < 2 { continue }
            let baseKey = voxels[idx].key
            var pooled = Moments3D()
            for delta in deltas {
                if let nbIdx = keyToIndex[baseKey &+ delta] {
                    pooled.addMoments(voxels[nbIdx].moments)
                }
            }
            guard pooled.count >= 4 else { continue }
            let eigen = pooled.eigenDecomposition()
            let l0 = eigen.l0
            let l1 = eigen.l1
            let l2 = eigen.l2
            let trace = l0 + l1 + l2
            voxels[idx].normal = eigen.smallestVec
            voxels[idx].planarity = l2 > 1e-7 ? Float(max(0, (l1 - l0) / l2)) : 0
            voxels[idx].linearity = l2 > 1e-7 ? Float(max(0, (l2 - l1) / l2)) : 0
            voxels[idx].curvature = trace > 1e-7 ? Float(max(0, l0 / trace)) : 1
        }
    }

    private static func estimateGlobalDatums(voxels: [VoxelCell], scanBounds: BoundingBox3D) -> GlobalDatums {
        var azHist = Array(repeating: 0, count: 90)
        var yHist: [Int: Int] = [:]
        let yBinSize: Float = 0.06
        let invYBin = 1.0 / yBinSize

        for v in voxels where v.planarity >= 0.25 {
            if abs(v.normal.y) <= 0.30 {
                var deg = atan2(Double(v.normal.z), Double(v.normal.x)) * 180.0 / .pi
                while deg < 0 {
                    deg += 90.0
                }
                while deg >= 90.0 {
                    deg -= 90.0
                }
                let bin = min(89, max(0, Int(deg.rounded()) % 90))
                azHist[bin] += 1
            } else if abs(v.normal.y) >= 0.80 {
                let yBin = Int(floor(v.centroid.y * invYBin))
                yHist[yBin, default: 0] += 1
            }
        }

        let dominantAz = Double(azHist.enumerated().max { $0.element < $1.element }?.offset ?? 0)
        let scanH = max(0.5, scanBounds.size.y)
        let floorCutoffY = scanBounds.minY + scanH * 0.25

        var floorBin: Int?
        var floorCount = 0
        for (bin, count) in yHist {
            let y = (Float(bin) + 0.5) * yBinSize
            if y <= floorCutoffY, count >= 12, count > floorCount {
                floorCount = count
                floorBin = bin
            }
        }
        let floorY = floorBin.map { (Float($0) + 0.5) * yBinSize }

        let refFloor = floorY ?? scanBounds.minY
        var ceilBin: Int?
        var ceilYMax: Float = -.greatestFiniteMagnitude
        var ceilCandidates = yHist.compactMap { bin, count -> (bin: Int, y: Float, count: Int)? in
            let y = (Float(bin) + 0.5) * yBinSize
            guard y >= refFloor + 2.0, count >= 12 else { return nil }
            return (bin, y, count)
        }
        ceilCandidates.sort { $0.count > $1.count }
        for cand in ceilCandidates.prefix(3) where cand.y > ceilYMax {
            ceilYMax = cand.y
            ceilBin = cand.bin
        }
        let ceilingY = ceilBin.map { (Float($0) + 0.5) * yBinSize }

        return GlobalDatums(dominantAzimuthDegrees: dominantAz, finishedFloorY: floorY, primaryCeilingY: ceilingY)
    }

    private static func computeVoxelCentroid(voxels: [VoxelCell]) -> SIMD3<Float> {
        guard !voxels.isEmpty else { return .zero }
        let step = max(1, voxels.count / 1024)
        var sum = SIMD3<Double>.zero
        var count = 0.0
        for i in Swift.stride(from: 0, to: voxels.count, by: step) {
            let c = voxels[i].centroid
            sum += SIMD3<Double>(Double(c.x), Double(c.y), Double(c.z))
            count += 1.0
        }
        guard count > 0 else { return .zero }
        return SIMD3<Float>(Float(sum.x / count), Float(sum.y / count), Float(sum.z / count))
    }

    // MARK: - Layer 2: Global Normal-Consistent Coplanar Patch Segmentation

    private static func segmentPatches(
        voxels: [VoxelCell],
        keyToIndex: [Int64: Int],
        voxelSize: Float,
        minPatchVoxels: Int,
        interiorCentroid: SIMD3<Float>
    ) -> SegmentationResult {
        var voxelPatchID = Array(repeating: -1, count: voxels.count)
        let candidateSeeds = voxels.indices
            .filter { voxels[$0].planarity >= 0.30 && voxels[$0].curvature <= 0.16 }
            .sorted { lhs, rhs in
                if abs(voxels[lhs].curvature - voxels[rhs].curvature) > 0.015 {
                    return voxels[lhs].curvature < voxels[rhs].curvature
                }
                return voxels[lhs].planarity > voxels[rhs].planarity
            }

        let maxPlaneDist = max(0.06, voxelSize * 1.15)
        let minNormalDot: Float = 0.90
        let deltas = neighborDeltas26

        var patches: [TopologicalPatch] = []
        var visited = Array(repeating: false, count: voxels.count)

        for seed in candidateSeeds {
            guard !visited[seed], voxels[seed].curvature <= 0.10 else { continue }
            var planeOrigin = voxels[seed].centroid
            var planeNormal = voxels[seed].normal
            var memberVoxels: [Int] = [seed]
            var queue: [Int] = [seed]
            visited[seed] = true
            var recentered = false
            var head = 0

            while head < queue.count {
                let curr = queue[head]
                head += 1
                let currKey = voxels[curr].key
                for delta in deltas {
                    guard let nb = keyToIndex[currKey &+ delta], !visited[nb] else { continue }
                    let nbCell = voxels[nb]
                    guard nbCell.planarity >= 0.22, abs(simd_dot(nbCell.normal, planeNormal)) >= minNormalDot else { continue }
                    let dist = abs(simd_dot(nbCell.centroid - planeOrigin, planeNormal))
                    guard dist <= maxPlaneDist else { continue }

                    visited[nb] = true
                    memberVoxels.append(nb)
                    if nbCell.curvature <= 0.11 {
                        queue.append(nb)
                    }

                    if !recentered, memberVoxels.count == 12 {
                        recentered = true
                        var refit = Moments3D()
                        for mIdx in memberVoxels {
                            refit.addMoments(voxels[mIdx].moments)
                        }
                        if refit.count >= 6 {
                            planeOrigin = refit.centroid
                            planeNormal = refit.eigenDecomposition().smallestVec
                        }
                    }
                }
            }

            guard memberVoxels.count >= minPatchVoxels else {
                for mIdx in memberVoxels {
                    visited[mIdx] = false
                }
                continue
            }

            let patchIndex = patches.count
            guard let patch = makeTopologicalPatch(
                patchIndex: patchIndex,
                memberVoxels: memberVoxels,
                voxels: voxels,
                interiorCentroid: interiorCentroid
            ) else {
                continue
            }
            for mIdx in memberVoxels {
                voxelPatchID[mIdx] = patchIndex
            }
            patches.append(patch)
        }

        return SegmentationResult(patches: patches, voxelPatchID: voxelPatchID)
    }

    private static func makeTopologicalPatch(
        patchIndex: Int,
        memberVoxels: [Int],
        voxels: [VoxelCell],
        interiorCentroid: SIMD3<Float>
    ) -> TopologicalPatch? {
        var moments = Moments3D()
        var minPt = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maxPt = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        var totalPoints = 0

        for idx in memberVoxels {
            let cell = voxels[idx]
            moments.addMoments(cell.moments)
            totalPoints += cell.moments.count
            minPt = simd_min(minPt, cell.centroid)
            maxPt = simd_max(maxPt, cell.centroid)
        }
        guard moments.count >= 4 else { return nil }

        let eigen = moments.eigenDecomposition()
        let origin = moments.centroid
        var normal = eigen.smallestVec
        normal = orientPatchNormal(normal: normal, origin: origin, voxels: voxels, interiorCentroid: interiorCentroid)

        let (axisU, axisV) = buildOrthonormalAxes(normal: normal)
        var minU = Float.greatestFiniteMagnitude
        var maxU = -Float.greatestFiniteMagnitude
        var minV = Float.greatestFiniteMagnitude
        var maxV = -Float.greatestFiniteMagnitude
        var sumSq = 0.0

        for idx in memberVoxels {
            let rel = voxels[idx].centroid - origin
            let u = simd_dot(rel, axisU)
            let v = simd_dot(rel, axisV)
            let d = Double(simd_dot(rel, normal))
            minU = min(minU, u)
            maxU = max(maxU, u)
            minV = min(minV, v)
            maxV = max(maxV, v)
            sumSq += d * d
        }
        let rms = Float(sqrt(sumSq / Double(max(1, memberVoxels.count))))
        let bounds = BoundingBox3D(min: minPt, max: maxPt)

        return TopologicalPatch(
            patchIndex: patchIndex,
            origin: origin,
            normal: normal,
            axisU: axisU,
            axisV: axisV,
            uvLimits: (minU, maxU, minV, maxV),
            metrics: (rms, totalPoints, memberVoxels.count),
            bounds: bounds
        )
    }

    private static func orientPatchNormal(
        normal: SIMD3<Float>,
        origin: SIMD3<Float>,
        voxels: [VoxelCell],
        interiorCentroid: SIMD3<Float>
    ) -> SIMD3<Float> {
        let len = simd_length(normal)
        guard len > 1e-6 else { return SIMD3<Float>(0, 0, -1) }
        let n = normal / len

        if abs(n.y) > 0.78 {
            if origin.y < interiorCentroid.y {
                return n.y > 0 ? -n : n
            }
            return n.y < 0 ? -n : n
        }

        let balance = voxelSideBalance(origin: origin, normal: n, voxels: voxels)
        let total = balance.pos + balance.neg
        if total >= 16 {
            let minorFrac = Double(min(balance.pos, balance.neg)) / Double(total)
            if minorFrac < 0.12 {
                return balance.pos > balance.neg ? -n : n
            }
        }

        let dInterior = simd_dot(origin - interiorCentroid, n)
        if abs(dInterior) >= 0.35 {
            return dInterior < 0 ? -n : n
        }
        return n
    }

    private static func voxelSideBalance(origin: SIMD3<Float>, normal: SIMD3<Float>, voxels: [VoxelCell]) -> (pos: Int, neg: Int) {
        let step = max(1, voxels.count / 600)
        var pos = 0
        var neg = 0
        for i in Swift.stride(from: 0, to: voxels.count, by: step) {
            let d = simd_dot(voxels[i].centroid - origin, normal)
            if d > 0.25 {
                pos += 1
            } else if d < -0.25 {
                neg += 1
            }
        }
        return (pos, neg)
    }

    private static func buildOrthonormalAxes(normal: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>) {
        let n = simd_normalize(normal)
        let worldUp = SIMD3<Float>(0, 1, 0)
        if abs(n.y) < 0.78 {
            let rawU = simd_cross(worldUp, n)
            let axisU = simd_length(rawU) > 1e-5 ? simd_normalize(rawU) : SIMD3<Float>(1, 0, 0)
            let axisV = simd_normalize(simd_cross(n, axisU))
            return (axisU, axisV.y < 0 ? -axisV : axisV)
        }
        let worldX = SIMD3<Float>(1, 0, 0)
        let rawV = simd_cross(n, worldX)
        let axisV = simd_length(rawV) > 1e-5 ? simd_normalize(rawV) : SIMD3<Float>(0, 0, 1)
        let axisU = simd_normalize(simd_cross(axisV, n))
        return (axisU, axisV)
    }

    // MARK: - Layer 3: Dihedral & Free Silhouette Edge Graph

    private static func buildDihedralAndFreeEdges(
        patches: inout [TopologicalPatch],
        voxels: [VoxelCell],
        keyToIndex: [Int64: Int],
        voxelPatchID: [Int],
        datums: GlobalDatums
    ) -> [TopologicalEdge] {
        var contactPoints: [PatchPair: [SIMD3<Float>]] = [:]
        let deltas = neighborDeltas26

        for idx in voxels.indices where voxelPatchID[idx] >= 0 {
            let idA = voxelPatchID[idx]
            let baseKey = voxels[idx].key
            for delta in deltas {
                guard let nbIdx = keyToIndex[baseKey &+ delta] else { continue }
                let idB = voxelPatchID[nbIdx]
                guard idB > idA else { continue }
                let dotN = abs(simd_dot(patches[idA].normal, patches[idB].normal))
                guard dotN < 0.78 else { continue }
                let pair = PatchPair(a: idA, b: idB)
                contactPoints[pair, default: []].append(0.5 * (voxels[idx].centroid + voxels[nbIdx].centroid))
            }
        }

        var edges: [TopologicalEdge] = []
        var sampleCentroids: [SIMD3<Float>] = []
        let sampleStep = max(1, voxels.count / 600)
        for i in Swift.stride(from: 0, to: voxels.count, by: sampleStep) where voxelPatchID[i] >= 0 {
            sampleCentroids.append(voxels[i].centroid)
        }
        var samplePatchIDs: [Int] = []
        for i in Swift.stride(from: 0, to: voxels.count, by: sampleStep) where voxelPatchID[i] >= 0 {
            samplePatchIDs.append(voxelPatchID[i])
        }

        for (pair, contacts) in contactPoints where contacts.count >= 2 {
            let pA = patches[pair.a]
            let pB = patches[pair.b]
            guard let segment = solveIntersectionSegment(patchA: pA, patchB: pB, contacts: contacts) else { continue }
            let kind = classifyDihedralKind(
                patchA: pA,
                patchB: pB,
                segment: segment,
                samples: (sampleCentroids, samplePatchIDs),
                datums: datums
            )
            let dotClamped = min(1.0, abs(simd_dot(pA.normal, pB.normal)))
            let dihedralDeg = Float(acos(Double(dotClamped)) * 180.0 / .pi)
            edges.append(
                TopologicalEdge(
                    kind: kind,
                    patchAID: pA.id,
                    patchBID: pB.id,
                    start: segment.start,
                    end: segment.end,
                    dihedralAngleDegrees: dihedralDeg
                )
            )
        }

        // Emit Free Silhouette edges for patch rectangle sides lacking a shared dihedral edge
        var patchEdgesMap: [UUID: [TopologicalEdge]] = [:]
        for edge in edges {
            patchEdgesMap[edge.patchAID, default: []].append(edge)
            if let bid = edge.patchBID {
                patchEdgesMap[bid, default: []].append(edge)
            }
        }

        // Build per-patch voxel centroid lists so Free Silhouette edges trace actual occupied
        // concave contours (prevents huge empty rectangles over L-shaped floors/ceilings!)
        var patchVoxelIndices: [[Int]] = Array(repeating: [], count: patches.count)
        for vIdx in voxels.indices {
            let pid = voxelPatchID[vIdx]
            if pid >= 0, pid < patches.count {
                patchVoxelIndices[pid].append(vIdx)
            }
        }

        let contourCellSize: Float = 0.16

        for patch in patches {
            let existing = patchEdgesMap[patch.id] ?? []
            let memberIds = patch.patchIndex < patchVoxelIndices.count ? patchVoxelIndices[patch.patchIndex] : []
            let contourSegments = buildOccupiedContourEdges(
                for: patch,
                memberVoxels: memberIds,
                voxels: voxels,
                cellSize: contourCellSize
            )
            let candidateSides: [(SIMD3<Float>, SIMD3<Float>)]
            if !contourSegments.isEmpty {
                candidateSides = contourSegments
            } else {
                let q = patch.worldQuadCorners()
                candidateSides = [(q[0], q[1]), (q[1], q[2]), (q[2], q[3]), (q[3], q[0])]
            }

            for (s0, s1) in candidateSides {
                let sideVec = s1 - s0
                let sideLen = simd_length(sideVec)
                guard sideLen >= 0.22 else { continue }
                let sideDir = sideVec / sideLen
                let covered = existing.contains { edge in
                    let eLen = edge.lengthMeters
                    guard eLen > 1e-4 else { return false }
                    let eDir = (edge.end - edge.start) / eLen
                    guard abs(simd_dot(eDir, sideDir)) >= 0.78 else { return false }
                    return distancePointToSegment(edge.midpoint, segA: s0, segB: s1) <= 0.26
                        || distancePointToSegment((s0 + s1) * 0.5, segA: edge.start, segB: edge.end) <= 0.26
                }
                if !covered {
                    edges.append(
                        TopologicalEdge(
                            kind: .freeSilhouette,
                            patchAID: patch.id,
                            patchBID: nil,
                            start: s0,
                            end: s1,
                            dihedralAngleDegrees: 0
                        )
                    )
                }
            }
        }

        // Tally per-patch edge counts
        var patchIndexByID: [UUID: Int] = Dictionary(minimumCapacity: patches.count)
        for idx in patches.indices {
            patchIndexByID[patches[idx].id] = idx
            patches[idx].concaveEdgeCount = 0
            patches[idx].convexEdgeCount = 0
            patches[idx].freeEdgeCount = 0
        }
        for edge in edges {
            let targetIDs: [UUID] = edge.patchBID.map { [edge.patchAID, $0] } ?? [edge.patchAID]
            for tid in targetIDs {
                guard let pIdx = patchIndexByID[tid] else { continue }
                switch edge.kind {
                case .concaveInterior: patches[pIdx].concaveEdgeCount += 1
                case .convexExterior: patches[pIdx].convexEdgeCount += 1
                case .freeSilhouette: patches[pIdx].freeEdgeCount += 1
                }
            }
        }

        return edges
    }

    private static func solveIntersectionSegment(
        patchA: TopologicalPatch,
        patchB: TopologicalPatch,
        contacts: [SIMD3<Float>]
    ) -> (start: SIMD3<Float>, end: SIMD3<Float>)? {
        let nA = patchA.normal
        let nB = patchB.normal
        let dirRaw = simd_cross(nA, nB)
        let dirLen = simd_length(dirRaw)
        guard dirLen > 1e-4 else { return nil }
        let dir = dirRaw / dirLen

        let dA = simd_dot(nA, patchA.origin)
        let dB = simd_dot(nB, patchB.origin)
        let nAnB = simd_dot(nA, nB)
        let denom = 1.0 - nAnB * nAnB
        guard abs(denom) > 1e-5 else { return nil }
        let c1 = (dA - dB * nAnB) / denom
        let c2 = (dB - dA * nAnB) / denom
        let anchor = nA * c1 + nB * c2

        var tMin = Float.greatestFiniteMagnitude
        var tMax = -Float.greatestFiniteMagnitude
        for pt in contacts {
            let t = simd_dot(pt - anchor, dir)
            tMin = min(tMin, t)
            tMax = max(tMax, t)
        }
        let start = anchor + dir * tMin
        let end = anchor + dir * tMax
        guard simd_distance(start, end) >= 0.16 else { return nil }
        return (start, end)
    }

    private static func classifyDihedralKind(
        patchA: TopologicalPatch,
        patchB: TopologicalPatch,
        segment: (start: SIMD3<Float>, end: SIMD3<Float>),
        samples: (points: [SIMD3<Float>], patchIDs: [Int]),
        datums: GlobalDatums
    ) -> TopologicalEdgeKind {
        let mid = (segment.start + segment.end) * 0.5
        let edgeDir = simd_normalize(segment.end - segment.start)

        // Floor / ceiling datum corners are reliably concave interior room seams
        if let floorY = datums.finishedFloorY {
            let aIsFloor = abs(patchA.normal.y) >= 0.80 && abs(patchA.origin.y - floorY) <= 0.18
            let bIsFloor = abs(patchB.normal.y) >= 0.80 && abs(patchB.origin.y - floorY) <= 0.18
            if aIsFloor, patchB.bounds.center.y > mid.y + 0.08 { return .concaveInterior }
            if bIsFloor, patchA.bounds.center.y > mid.y + 0.08 { return .concaveInterior }
        }
        if let ceilY = datums.primaryCeilingY {
            let aIsCeil = abs(patchA.normal.y) >= 0.80 && abs(patchA.origin.y - ceilY) <= 0.22
            let bIsCeil = abs(patchB.normal.y) >= 0.80 && abs(patchB.origin.y - ceilY) <= 0.22
            if aIsCeil, patchB.bounds.center.y < mid.y - 0.08 { return .concaveInterior }
            if bIsCeil, patchA.bounds.center.y < mid.y - 0.08 { return .concaveInterior }
        }

        let rawVA = patchA.bounds.center - mid
        let perpVA = rawVA - edgeDir * simd_dot(rawVA, edgeDir)
        let rawVB = patchB.bounds.center - mid
        let perpVB = rawVB - edgeDir * simd_dot(rawVB, edgeDir)
        let lenVA = simd_length(perpVA)
        let lenVB = simd_length(perpVB)
        guard lenVA > 1e-4, lenVB > 1e-4 else { return .concaveInterior }

        let vA = perpVA / lenVA
        let vB = perpVB / lenVB
        let negSum = -(vA + vB)
        let wOut = simd_length(negSum) > 1e-4 ? simd_normalize(negSum) : -patchA.normal

        var sampleCount = 0
        var inWedgeCount = 0
        var reflexOutCount = 0
        for i in samples.points.indices {
            let pID = samples.patchIDs[i]
            if pID == patchA.patchIndex || pID == patchB.patchIndex { continue }
            sampleCount += 1
            let rel = samples.points[i] - mid
            if simd_dot(rel, vA) > 0.05, simd_dot(rel, vB) > 0.05 {
                inWedgeCount += 1
            }
            if simd_dot(rel, wOut) > 0.12 {
                reflexOutCount += 1
            }
        }
        guard sampleCount > 0 else { return .concaveInterior }
        let inWedgeFrac = Double(inWedgeCount) / Double(sampleCount)
        let reflexOutFrac = Double(reflexOutCount) / Double(sampleCount)
        if inWedgeFrac >= 0.42 {
            return .concaveInterior
        }
        if reflexOutFrac >= 0.35 {
            return .convexExterior
        }
        return inWedgeFrac >= reflexOutFrac ? .concaveInterior : .convexExterior
    }

    private static func distancePointToSegment(_ p: SIMD3<Float>, segA: SIMD3<Float>, segB: SIMD3<Float>) -> Float {
        let ab = segB - segA
        let lenSq = simd_length_squared(ab)
        guard lenSq > 1e-6 else { return simd_distance(p, segA) }
        let t = max(0, min(1, simd_dot(p - segA, ab) / lenSq))
        return simd_distance(p, segA + ab * t)
    }

    /// Traces merged collinear boundary runs of occupied 2D `(u, v)` cells so L-shaped floors/ceilings
    /// and stepped walls hug their true scanned perimeter instead of stretching empty AABB rectangles.
    private static func buildOccupiedContourEdges(
        for patch: TopologicalPatch,
        memberVoxels: [Int],
        voxels: [VoxelCell],
        cellSize: Float
    ) -> [(SIMD3<Float>, SIMD3<Float>)] {
        guard memberVoxels.count >= 6 else { return [] }
        let inv = 1.0 / cellSize
        struct Cell2: Hashable { let u: Int32; let v: Int32 }
        var occupied = Set<Cell2>()
        var minCU = Int32.max, maxCU = Int32.min
        var minCV = Int32.max, maxCV = Int32.min

        for idx in memberVoxels {
            let rel = voxels[idx].centroid - patch.origin
            let cu = Int32(floor(simd_dot(rel, patch.axisU) * inv))
            let cv = Int32(floor(simd_dot(rel, patch.axisV) * inv))
            occupied.insert(Cell2(u: cu, v: cv))
            minCU = min(minCU, cu); maxCU = max(maxCU, cu)
            minCV = min(minCV, cv); maxCV = max(maxCV, cv)
        }

        // Fill 1-cell interior pinholes so solid rooms don't sprout internal silhouette noise
        var filled = occupied
        for cu in minCU ... maxCU {
            for cv in minCV ... maxCV {
                let c = Cell2(u: cu, v: cv)
                guard !occupied.contains(c) else { continue }
                var adj = 0
                if occupied.contains(Cell2(u: cu - 1, v: cv)) { adj += 1 }
                if occupied.contains(Cell2(u: cu + 1, v: cv)) { adj += 1 }
                if occupied.contains(Cell2(u: cu, v: cv - 1)) { adj += 1 }
                if occupied.contains(Cell2(u: cu, v: cv + 1)) { adj += 1 }
                if adj >= 3 { filled.insert(c) }
            }
        }

        func worldPt(_ u: Float, _ v: Float) -> SIMD3<Float> {
            patch.origin + patch.axisU * (u * cellSize) + patch.axisV * (v * cellSize)
        }

        var segments: [(SIMD3<Float>, SIMD3<Float>)] = []

        // Horizontal boundary runs (bottom & top edges of each occupied row)
        for cv in minCV ... maxCV {
            var botStart: Int32?
            var topStart: Int32?
            for cu in minCU ... (maxCU + 1) {
                let inside = cu <= maxCU && filled.contains(Cell2(u: cu, v: cv))
                let botEdge = inside && !filled.contains(Cell2(u: cu, v: cv - 1))
                let topEdge = inside && !filled.contains(Cell2(u: cu, v: cv + 1))

                if botEdge, botStart == nil { botStart = cu }
                if !botEdge, let s = botStart {
                    if Float(cu - s) * cellSize >= 0.28 {
                        segments.append((worldPt(Float(s), Float(cv)), worldPt(Float(cu), Float(cv))))
                    }
                    botStart = nil
                }
                if topEdge, topStart == nil { topStart = cu }
                if !topEdge, let s = topStart {
                    if Float(cu - s) * cellSize >= 0.28 {
                        segments.append((worldPt(Float(s), Float(cv + 1)), worldPt(Float(cu), Float(cv + 1))))
                    }
                    topStart = nil
                }
            }
        }

        // Vertical boundary runs (left & right edges of each occupied column)
        for cu in minCU ... maxCU {
            var leftStart: Int32?
            var rightStart: Int32?
            for cv in minCV ... (maxCV + 1) {
                let inside = cv <= maxCV && filled.contains(Cell2(u: cu, v: cv))
                let leftEdge = inside && !filled.contains(Cell2(u: cu - 1, v: cv))
                let rightEdge = inside && !filled.contains(Cell2(u: cu + 1, v: cv))

                if leftEdge, leftStart == nil { leftStart = cv }
                if !leftEdge, let s = leftStart {
                    if Float(cv - s) * cellSize >= 0.28 {
                        segments.append((worldPt(Float(cu), Float(s)), worldPt(Float(cu), Float(cv))))
                    }
                    leftStart = nil
                }
                if rightEdge, rightStart == nil { rightStart = cv }
                if !rightEdge, let s = rightStart {
                    if Float(cv - s) * cellSize >= 0.28 {
                        segments.append((worldPt(Float(cu + 1), Float(s)), worldPt(Float(cu + 1), Float(cv))))
                    }
                    rightStart = nil
                }
            }
        }

        return segments
    }

    // MARK: - Layer 4: Holistic Role Classification

    private static func classifySurfaceRoles(
        patches: inout [TopologicalPatch],
        voxels: [VoxelCell],
        datums: GlobalDatums,
        scanBounds: BoundingBox3D
    ) {
        let floorRef = datums.finishedFloorY ?? scanBounds.minY
        let ceilRef = datums.primaryCeilingY ?? scanBounds.maxY
        let roomHeight = max(1.0, ceilRef - floorRef)

        for idx in patches.indices {
            let p = patches[idx]
            let ny = abs(p.normal.y)

            if ny >= 0.78 {
                if let f = datums.finishedFloorY, abs(p.origin.y - f) <= 0.20, p.areaSqMeters >= 1.5 {
                    patches[idx].role = .floor
                } else if let c = datums.primaryCeilingY, abs(p.origin.y - c) <= 0.24, p.areaSqMeters >= 1.5 {
                    patches[idx].role = .ceiling
                } else if let f = datums.finishedFloorY,
                          p.origin.y >= f + 0.30,
                          p.origin.y <= ceilRef - 0.25 {
                    patches[idx].role = .elevatedHorizontalSurface
                } else {
                    patches[idx].role = .slopedOrOther
                }
            } else if ny <= 0.30 {
                let balance = voxelSideBalance(origin: p.origin, normal: p.normal, voxels: voxels)
                let total = balance.pos + balance.neg
                let minorFrac = total > 0 ? Double(min(balance.pos, balance.neg)) / Double(total) : 0.0

                let isCompactConvex = p.convexEdgeCount >= 2 && p.heightMeters < roomHeight * 0.85
                let isShortConvexFree = p.convexEdgeCount >= 1 && p.freeEdgeCount >= 1 && p.heightMeters < roomHeight * 0.75
                let isLowFreestanding = p.heightMeters < min(2.0, roomHeight * 0.72)
                    && p.concaveEdgeCount <= 1
                    && p.bounds.maxY < ceilRef - 0.35

                if isCompactConvex || isShortConvexFree || isLowFreestanding {
                    patches[idx].role = .freestandingFace
                } else if minorFrac < 0.12 {
                    patches[idx].role = .perimeterWall
                } else {
                    patches[idx].role = .interiorPartition
                }
            } else {
                patches[idx].role = .slopedOrOther
            }
        }
    }
}
