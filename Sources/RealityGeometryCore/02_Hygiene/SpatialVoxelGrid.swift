import Foundation
import simd

public struct VoxelKey: Hashable, Sendable {
    public let ix: Int32
    public let iy: Int32
    public let iz: Int32

    public init(ix: Int32, iy: Int32, iz: Int32) {
        self.ix = ix
        self.iy = iy
        self.iz = iz
    }
}

public struct VoxelSlotPatch: Equatable, Sendable {
    public let slotIndex: Int
    public let vertex: PointVertex

    public init(slotIndex: Int, vertex: PointVertex) {
        self.slotIndex = slotIndex
        self.vertex = vertex
    }
}

public struct LivePointPatchBatch: Equatable, Sendable {
    public let revision: UUID
    public let totalCount: Int
    public let patches: [VoxelSlotPatch]

    public init(revision: UUID = UUID(), totalCount: Int, patches: [VoxelSlotPatch]) {
        self.revision = revision
        self.totalCount = totalCount
        self.patches = patches
    }
}

public enum VoxelHygieneState: UInt8, Codable, Sendable {
    case tentative = 0
    case confirmed = 1
    case converged = 2
}

public struct VoxelHygieneStats: Equatable, Sendable {
    public var tentativePrunedCount: Int
    public var rayCarvedCount: Int
    public var confirmedCount: Int
    public var convergedCount: Int
    public var anchorRealignedCount: Int

    public init(
        tentativePrunedCount: Int = 0,
        rayCarvedCount: Int = 0,
        confirmedCount: Int = 0,
        convergedCount: Int = 0,
        anchorRealignedCount: Int = 0
    ) {
        self.tentativePrunedCount = tentativePrunedCount
        self.rayCarvedCount = rayCarvedCount
        self.confirmedCount = confirmedCount
        self.convergedCount = convergedCount
        self.anchorRealignedCount = anchorRealignedCount
    }
}

public struct VoxelInsertContext: Sendable {
    public var sensorDepthMeters: Float?
    public var anchorID: UUID?
    public var anchorInverseTransform: simd_float4x4?
    public var maxSlots: Int?
    public var surfaceNormal: SIMD3<Float>?
    public var cosIncidence: Float?
    public var enableHuberSurfel: Bool

    public init(
        sensorDepthMeters: Float? = nil,
        anchorID: UUID? = nil,
        anchorInverseTransform: simd_float4x4? = nil,
        maxSlots: Int? = nil,
        surfaceNormal: SIMD3<Float>? = nil,
        cosIncidence: Float? = nil,
        enableHuberSurfel: Bool = true
    ) {
        self.sensorDepthMeters = sensorDepthMeters
        self.anchorID = anchorID
        self.anchorInverseTransform = anchorInverseTransform
        self.maxSlots = maxSlots
        self.surfaceNormal = surfaceNormal
        self.cosIncidence = cosIncidence
        self.enableHuberSurfel = enableHuberSurfel
    }
}

private struct VoxelAccumulator: Sendable {
    let slotIndex: Int
    var sumX: Double
    var sumY: Double
    var sumZ: Double
    var sumR: Double
    var sumG: Double
    var sumB: Double
    var sumWeight: Double
    var sumNX: Double = 0
    var sumNY: Double = 0
    var sumNZ: Double = 0
    var normalWeight: Double = 0
    var maxConfidence: UInt8
    var count: UInt32
    var carveScore: Int16 = 0
    var anchorID: UUID?
    var localPos: SIMD3<Float> = .zero
    var isDeleted = false

    var hygieneState: VoxelHygieneState {
        if count >= 6, maxConfidence >= 2 { return .converged }
        if count >= 2 || maxConfidence >= 2 { return .confirmed }
        return .tentative
    }

    var averageNormal: SIMD3<Float>? {
        guard normalWeight > 1e-6 else { return nil }
        let n = SIMD3<Float>(Float(sumNX), Float(sumNY), Float(sumNZ))
        let len = simd_length(n)
        return len > 1e-5 ? n / len : nil
    }

    mutating func add(_ point: PointVertex, weight: Double, normal: SIMD3<Float>? = nil) {
        let w = max(1e-4, weight)
        sumX += Double(point.x) * w
        sumY += Double(point.y) * w
        sumZ += Double(point.z) * w
        sumR += Double(point.r) * w
        sumG += Double(point.g) * w
        sumB += Double(point.b) * w
        sumWeight += w
        if let n = normal, simd_length_squared(n) > 1e-4 {
            let un = simd_normalize(n)
            sumNX += Double(un.x) * w
            sumNY += Double(un.y) * w
            sumNZ += Double(un.z) * w
            normalWeight += w
        }
        if point.confidence > maxConfidence {
            maxConfidence = point.confidence
        }
        let boost: Int16 = point.confidence >= 2 ? 2 : 1
        carveScore = min(12, carveScore + boost)
        if isDeleted, carveScore > 0 {
            isDeleted = false
        }
        count &+= 1
    }

    func resolvedPoint() -> PointVertex {
        if isDeleted {
            return PointVertex(x: 0, y: 0, z: 0, r: 0, g: 0, b: 0, confidence: 0)
        }
        let inv = 1.0 / max(1e-9, sumWeight)
        return PointVertex(
            x: Float(sumX * inv),
            y: Float(sumY * inv),
            z: Float(sumZ * inv),
            r: UInt8(clamping: Int((sumR * inv).rounded())),
            g: UInt8(clamping: Int((sumG * inv).rounded())),
            b: UInt8(clamping: Int((sumB * inv).rounded())),
            confidence: maxConfidence
        )
    }
}

/// Slot-indexed spatial hash voxel grid supporting incremental GPU buffer patching,
/// hard point-budget capping, inverse-distance confidence weighting (`confidence / depth²`),
/// free-space ray carving, and `ARAnchor` loop-closure submap realignment.
public struct SpatialVoxelGrid: Sendable {
    public let voxelSize: Float
    private let invVoxelSize: Float
    private var cells: [VoxelKey: VoxelAccumulator]
    private var denseSlots: [PointVertex] = []
    private var pendingDirtySlots: [Int: PointVertex] = [:]
    private var anchorSlotKeys: [UUID: [VoxelKey]] = [:]
    public private(set) var rayCarvedCount: Int = 0
    public private(set) var anchorRealignedCount: Int = 0
    public private(set) var backfaceRejectedCount: Int = 0

    public init(voxelSize: Float = 0.02, minimumCapacity: Int = 0) {
        let clamped = max(0.002, voxelSize)
        self.voxelSize = clamped
        invVoxelSize = 1.0 / clamped
        cells = Dictionary(minimumCapacity: minimumCapacity)
        if minimumCapacity > 0 {
            denseSlots.reserveCapacity(minimumCapacity)
        }
    }

    public var count: Int { denseSlots.count }

    public func key(for position: SIMD3<Float>) -> VoxelKey {
        VoxelKey(
            ix: Int32(floor(position.x * invVoxelSize)),
            iy: Int32(floor(position.y * invVoxelSize)),
            iz: Int32(floor(position.z * invVoxelSize))
        )
    }

    /// Standard unweighted insertion (preserves exact arithmetic mean for offline downsampling & tests).
    public mutating func insert(_ point: PointVertex) {
        _ = insert(point, sensorDepthMeters: nil, maxSlots: nil)
    }

    /// Inserts a point with optional inverse-distance confidence weighting and hard slot budget cap.
    /// Returns the updated slot patch for incremental Metal GPU streaming, or `nil` if capped.
    @discardableResult
    public mutating func insert(
        _ point: PointVertex,
        sensorDepthMeters: Float?,
        maxSlots: Int? = nil
    ) -> VoxelSlotPatch? {
        insert(point, context: VoxelInsertContext(sensorDepthMeters: sensorDepthMeters, maxSlots: maxSlots))
    }

    /// Inserts a point with full hygiene context (depth² × cos²θ weighting, Huber surfel + backface guard,
    /// optional `ARAnchor` submap ownership, budget cap).
    @discardableResult
    public mutating func insert(_ point: PointVertex, context: VoxelInsertContext) -> VoxelSlotPatch? {
        var weight = if let d = context.sensorDepthMeters {
            Double(max(1, Int(point.confidence) + 1)) / pow(max(0.25, Double(d)), 2.0)
        } else {
            1.0
        }
        if let cosInc = context.cosIncidence {
            let clampedCos = max(0.15, min(1.0, Double(cosInc)))
            weight *= clampedCos * clampedCos
        }

        let cellKey = key(for: point.position)
        if var existing = cells[cellKey] {
            if context.enableHuberSurfel, existing.count >= 2, !existing.isDeleted {
                // Backface / opposite-wall bleed rejection once voxel normal is established
                if let avgN = existing.averageNormal,
                   let newN = context.surfaceNormal,
                   simd_length_squared(newN) > 1e-4 {
                    let dot = simd_dot(simd_normalize(newN), avgN)
                    if dot < 0.35 {
                        backfaceRejectedCount += 1
                        return VoxelSlotPatch(slotIndex: existing.slotIndex, vertex: existing.resolvedPoint())
                    }
                }
                // Huber residual damping so late drift/outliers cannot yank a converged surface
                if context.sensorDepthMeters != nil || context.surfaceNormal != nil {
                    let current = existing.resolvedPoint()
                    let residual = Double(simd_distance(point.position, current.position))
                    let huberDelta = Double(voxelSize) * 1.5
                    if residual > huberDelta {
                        let scale = huberDelta / residual
                        weight *= (residual > huberDelta * 3.0 && existing.count >= 4) ? scale * 0.05 : scale
                    }
                }
            }
            existing.add(point, weight: weight, normal: context.surfaceNormal)
            let resolved = existing.resolvedPoint()
            if existing.anchorID != nil, let invTransform = context.anchorInverseTransform {
                let l4 = invTransform * SIMD4<Float>(resolved.x, resolved.y, resolved.z, 1.0)
                existing.localPos = SIMD3<Float>(l4.x, l4.y, l4.z)
            }
            cells[cellKey] = existing
            denseSlots[existing.slotIndex] = resolved
            pendingDirtySlots[existing.slotIndex] = resolved
            return VoxelSlotPatch(slotIndex: existing.slotIndex, vertex: resolved)
        } else {
            if let cap = context.maxSlots, denseSlots.count >= cap {
                return nil
            }
            let slot = denseSlots.count
            let localPos: SIMD3<Float> = if let invTransform = context.anchorInverseTransform {
                {
                    let l4 = invTransform * SIMD4<Float>(point.x, point.y, point.z, 1.0)
                    return SIMD3<Float>(l4.x, l4.y, l4.z)
                }()
            } else {
                .zero
            }
            let initialScore: Int16 = point.confidence >= 2 ? 2 : 1
            var sumNX = 0.0, sumNY = 0.0, sumNZ = 0.0, normalWeight = 0.0
            if let n = context.surfaceNormal, simd_length_squared(n) > 1e-4 {
                let un = simd_normalize(n)
                sumNX = Double(un.x) * weight
                sumNY = Double(un.y) * weight
                sumNZ = Double(un.z) * weight
                normalWeight = weight
            }
            let accumulator = VoxelAccumulator(
                slotIndex: slot,
                sumX: Double(point.x) * weight,
                sumY: Double(point.y) * weight,
                sumZ: Double(point.z) * weight,
                sumR: Double(point.r) * weight,
                sumG: Double(point.g) * weight,
                sumB: Double(point.b) * weight,
                sumWeight: weight,
                sumNX: sumNX,
                sumNY: sumNY,
                sumNZ: sumNZ,
                normalWeight: normalWeight,
                maxConfidence: point.confidence,
                count: 1,
                carveScore: initialScore,
                anchorID: context.anchorID,
                localPos: localPos
            )
            let resolved = accumulator.resolvedPoint()
            cells[cellKey] = accumulator
            if let anchorID = context.anchorID {
                anchorSlotKeys[anchorID, default: []].append(cellKey)
            }
            denseSlots.append(resolved)
            pendingDirtySlots[slot] = resolved
            return VoxelSlotPatch(slotIndex: slot, vertex: resolved)
        }
    }

    /// Marches a free-space ray from `origin` toward `hit`, eroding stale/tentative ghost voxels
    /// caught strictly in the empty air corridor before the measured surface.
    @discardableResult
    public mutating func carveFreeSpace(from origin: SIMD3<Float>, to hit: SIMD3<Float>) -> Int {
        let delta = hit - origin
        let dist = simd_length(delta)
        let clearance = max(0.06, voxelSize * 2.5)
        let startDist: Float = 0.25
        guard dist > startDist + clearance else { return 0 }

        let dir = delta / dist
        let endDist = dist - clearance
        let step = max(0.03, voxelSize * 1.5)
        var t = startDist
        var carvedNow = 0
        var lastKey: VoxelKey?

        while t < endDist {
            let p = origin + dir * t
            let ck = key(for: p)
            if ck != lastKey {
                lastKey = ck
                if var existing = cells[ck], !existing.isDeleted, existing.count < 5 {
                    existing.carveScore -= 1
                    if existing.carveScore <= -2 {
                        existing.isDeleted = true
                        let hidden = PointVertex(x: 0, y: 0, z: 0, r: 0, g: 0, b: 0, confidence: 0)
                        denseSlots[existing.slotIndex] = hidden
                        pendingDirtySlots[existing.slotIndex] = hidden
                        rayCarvedCount += 1
                        carvedNow += 1
                    }
                    cells[ck] = existing
                }
            }
            t += step
        }
        return carvedNow
    }

    /// Realigns all voxels belonging to an `ARAnchor` submap when ARKit updates the anchor on loop closure.
    @discardableResult
    public mutating func applyAnchorTransformUpdate(anchorID: UUID, newTransform: simd_float4x4) -> Int {
        guard let keys = anchorSlotKeys[anchorID], !keys.isEmpty else { return 0 }
        var updated = 0
        for ck in keys {
            guard var acc = cells[ck], !acc.isDeleted, acc.anchorID == anchorID else { continue }
            let w4 = newTransform * SIMD4<Float>(acc.localPos.x, acc.localPos.y, acc.localPos.z, 1.0)
            let invCount = max(1e-9, acc.sumWeight)
            let oldX = Float(acc.sumX / invCount)
            let oldY = Float(acc.sumY / invCount)
            let oldZ = Float(acc.sumZ / invCount)
            let shiftSq = simd_length_squared(SIMD3<Float>(w4.x - oldX, w4.y - oldY, w4.z - oldZ))
            guard shiftSq >= 0.0001 else { continue } // ignore sub-cm jitter (<1 cm)

            acc.sumX = Double(w4.x) * acc.sumWeight
            acc.sumY = Double(w4.y) * acc.sumWeight
            acc.sumZ = Double(w4.z) * acc.sumWeight
            let resolved = acc.resolvedPoint()
            cells[ck] = acc
            denseSlots[acc.slotIndex] = resolved
            pendingDirtySlots[acc.slotIndex] = resolved
            updated += 1
        }
        if updated > 0 {
            anchorRealignedCount += 1
        }
        return updated
    }

    /// Fast O(1) color lookup against this voxel grid (checks center + 6 cardinal neighbors).
    public func colorForNearestPoint(to position: SIMD3<Float>) -> (r: UInt8, g: UInt8, b: UInt8)? {
        let base = key(for: position)
        let offsets: [(Int32, Int32, Int32)] = [(0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
        for (dx, dy, dz) in offsets {
            let ck = VoxelKey(ix: base.ix + dx, iy: base.iy + dy, iz: base.iz + dz)
            if let acc = cells[ck], !acc.isDeleted {
                let pt = acc.resolvedPoint()
                return (pt.r, pt.g, pt.b)
            }
        }
        return nil
    }

    public mutating func insert(contentsOf points: [PointVertex]) {
        for point in points {
            insert(point)
        }
    }

    /// Drains all slots created or refined since the previous call into a compact GPU patch batch.
    public mutating func consumePendingPatchBatch() -> LivePointPatchBatch? {
        guard !pendingDirtySlots.isEmpty else { return nil }
        var patches: [VoxelSlotPatch] = []
        patches.reserveCapacity(pendingDirtySlots.count)
        for (slot, vertex) in pendingDirtySlots {
            patches.append(VoxelSlotPatch(slotIndex: slot, vertex: vertex))
        }
        pendingDirtySlots.removeAll(keepingCapacity: true)
        return LivePointPatchBatch(totalCount: denseSlots.count, patches: patches)
    }

    public func extractPoints() -> [PointVertex] {
        extractPoints(pruneTentative: false)
    }

    public func extractPoints(pruneTentative: Bool) -> [PointVertex] {
        if !pruneTentative, rayCarvedCount == 0 {
            return denseSlots
        }
        var out: [PointVertex] = []
        out.reserveCapacity(cells.count)
        for acc in cells.values where !acc.isDeleted {
            if pruneTentative, acc.count == 1, acc.maxConfidence < 2, acc.carveScore <= 0 {
                continue
            }
            out.append(acc.resolvedPoint())
        }
        return out
    }

    public func hygieneStats(pruneTentative: Bool = false) -> VoxelHygieneStats {
        var pruned = 0
        var confirmed = 0
        var converged = 0
        for acc in cells.values where !acc.isDeleted {
            if pruneTentative, acc.count == 1, acc.maxConfidence < 2, acc.carveScore <= 0 {
                pruned += 1
                continue
            }
            switch acc.hygieneState {
            case .converged: converged += 1
            case .confirmed: confirmed += 1
            case .tentative: break
            }
        }
        return VoxelHygieneStats(
            tentativePrunedCount: pruned,
            rayCarvedCount: rayCarvedCount,
            confirmedCount: confirmed,
            convergedCount: converged,
            anchorRealignedCount: anchorRealignedCount
        )
    }

    public mutating func clear() {
        cells.removeAll(keepingCapacity: true)
        denseSlots.removeAll(keepingCapacity: true)
        pendingDirtySlots.removeAll(keepingCapacity: true)
        anchorSlotKeys.removeAll(keepingCapacity: true)
        rayCarvedCount = 0
        anchorRealignedCount = 0
        backfaceRejectedCount = 0
    }

    public static func downsample(_ points: [PointVertex], voxelSize: Float) -> [PointVertex] {
        var grid = SpatialVoxelGrid(voxelSize: voxelSize, minimumCapacity: points.count / 2)
        grid.insert(contentsOf: points)
        return grid.extractPoints()
    }
}
