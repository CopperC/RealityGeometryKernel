import Foundation
import simd

public struct AutoCleanupConfig: Equatable, Sendable {
    public var fineVoxelSize: Float
    public var coarseVoxelSize: Float
    public var minSurfaceNeighbors: Int
    public var minLowConfidenceNeighbors: Int
    public var stripLowConfidenceGhosts: Bool
    public var preserveThinLinearStructures: Bool
    public var protectClassifiedPoints: Bool

    public init(
        fineVoxelSize: Float = 0.06,
        coarseVoxelSize: Float = 0.14,
        minSurfaceNeighbors: Int = 5,
        minLowConfidenceNeighbors: Int = 9,
        stripLowConfidenceGhosts: Bool = true,
        preserveThinLinearStructures: Bool = true,
        protectClassifiedPoints: Bool = true
    ) {
        self.fineVoxelSize = fineVoxelSize
        self.coarseVoxelSize = coarseVoxelSize
        self.minSurfaceNeighbors = minSurfaceNeighbors
        self.minLowConfidenceNeighbors = minLowConfidenceNeighbors
        self.stripLowConfidenceGhosts = stripLowConfidenceGhosts
        self.preserveThinLinearStructures = preserveThinLinearStructures
        self.protectClassifiedPoints = protectClassifiedPoints
    }
}

public struct AutoCleanupReport: Equatable, Sendable {
    public let totalInputPoints: Int
    public let keptIndices: [Int]
    public let removedGhostCount: Int
    public let removedIsolatedCount: Int
    public let preservedLinearCount: Int
    public let preservedClassifiedCount: Int
    /// Survey-fidelity attestation: surviving raw XYZ coordinates are never altered.
    public let coordinatesModifiedCount: Int = 0

    public var totalRemovedCount: Int {
        removedGhostCount + removedIsolatedCount
    }

    public var keptPointCount: Int {
        keptIndices.count
    }
}

/// Survey-fidelity noise cleanup that strips floating LiDAR ghosts and isolated speckle
/// WITHOUT altering any surviving point's raw measured XYZ coordinates, while explicitly
/// protecting classified geometry, sharp corners, and thin linear structures (pipes/conduits).
public enum IntegrityAutoCleaner {
    public static func analyze(
        points: [PointVertex],
        labels: [UInt8] = [],
        config: AutoCleanupConfig = AutoCleanupConfig()
    ) -> AutoCleanupReport {
        guard !points.isEmpty else {
            return AutoCleanupReport(
                totalInputPoints: 0,
                keptIndices: [],
                removedGhostCount: 0,
                removedIsolatedCount: 0,
                preservedLinearCount: 0,
                preservedClassifiedCount: 0
            )
        }

        let invFine = 1.0 / max(0.015, config.fineVoxelSize)
        let invCoarse = 1.0 / max(0.04, config.coarseVoxelSize)

        var fineCounts: [VoxelKey: Int] = Dictionary(minimumCapacity: points.count / 2)
        var coarseCells: [VoxelKey: [Int]] = Dictionary(minimumCapacity: points.count / 3)

        for (idx, pt) in points.enumerated() {
            let fKey = VoxelKey(
                ix: Int32(floor(pt.x * invFine)),
                iy: Int32(floor(pt.y * invFine)),
                iz: Int32(floor(pt.z * invFine))
            )
            fineCounts[fKey, default: 0] += 1

            let cKey = VoxelKey(
                ix: Int32(floor(pt.x * invCoarse)),
                iy: Int32(floor(pt.y * invCoarse)),
                iz: Int32(floor(pt.z * invCoarse))
            )
            coarseCells[cKey, default: []].append(idx)
        }

        var kept: [Int] = []
        kept.reserveCapacity(points.count)
        var removedGhosts = 0
        var removedIsolated = 0
        var preservedLinear = 0
        var preservedClassified = 0

        for (idx, pt) in points.enumerated() {
            // 1. Always preserve already-classified structural / MEP points when enabled
            if config.protectClassifiedPoints, idx < labels.count, labels[idx] != SemanticClass.unclassified.rawValue {
                kept.append(idx)
                preservedClassified += 1
                continue
            }

            // 2. Count fine 3x3x3 neighborhood density
            let fx = Int32(floor(pt.x * invFine))
            let fy = Int32(floor(pt.y * invFine))
            let fz = Int32(floor(pt.z * invFine))
            var fineNeighbors = 0
            let fineStop = max(config.minSurfaceNeighbors, config.minLowConfidenceNeighbors)
            fineLoop: for dx in Int32(-1) ... Int32(1) {
                for dy in Int32(-1) ... Int32(1) {
                    for dz in Int32(-1) ... Int32(1) {
                        if let c = fineCounts[VoxelKey(ix: fx + dx, iy: fy + dy, iz: fz + dz)] {
                            fineNeighbors += c
                            if fineNeighbors >= fineStop {
                                break fineLoop
                            }
                        }
                    }
                }
            }

            // 3. Low-confidence LiDAR ghost / glass multipath check
            if pt.confidence == 0, config.stripLowConfidenceGhosts {
                if fineNeighbors >= config.minLowConfidenceNeighbors {
                    kept.append(idx)
                } else {
                    removedGhosts += 1
                }
                continue
            }

            // 4. Dense surface or corner point -> keep untouched
            if fineNeighbors >= config.minSurfaceNeighbors {
                kept.append(idx)
                continue
            }

            // 5. Linear-structure protection for thin pipes / conduits / edges (high 1D eigenvalue anisotropy)
            if config.preserveThinLinearStructures {
                let cx = Int32(floor(pt.x * invCoarse))
                let cy = Int32(floor(pt.y * invCoarse))
                let cz = Int32(floor(pt.z * invCoarse))
                var localPositions: [SIMD3<Float>] = []
                localPositions.reserveCapacity(16)
                coarseLoop: for dx in Int32(-1) ... Int32(1) {
                    for dy in Int32(-1) ... Int32(1) {
                        for dz in Int32(-1) ... Int32(1) {
                            if let bucket = coarseCells[VoxelKey(ix: cx + dx, iy: cy + dy, iz: cz + dz)] {
                                for memberIdx in bucket {
                                    localPositions.append(points[memberIdx].position)
                                    if localPositions.count >= 24 {
                                        break coarseLoop
                                    }
                                }
                            }
                        }
                    }
                }

                if localPositions.count >= 3 {
                    let eigen = SpatialRelationshipEngine.computeEigenDecomposition(of: localPositions)
                    let largest = eigen.eigenvalues[2]
                    let transverse = eigen.eigenvalues[1] + eigen.eigenvalues[0]
                    // Strong 1D axial structure (pipe, conduit, sharp frame bar)
                    if largest > 1e-4, largest / max(transverse, 1e-6) >= 4.0 {
                        kept.append(idx)
                        preservedLinear += 1
                        continue
                    }
                }
            }

            removedIsolated += 1
        }

        return AutoCleanupReport(
            totalInputPoints: points.count,
            keptIndices: kept,
            removedGhostCount: removedGhosts,
            removedIsolatedCount: removedIsolated,
            preservedLinearCount: preservedLinear,
            preservedClassifiedCount: preservedClassified
        )
    }

    public static func apply(
        points: [PointVertex],
        labels: [UInt8],
        report: AutoCleanupReport
    ) -> (points: [PointVertex], labels: [UInt8]) {
        var keptPoints: [PointVertex] = []
        var keptLabels: [UInt8] = []
        keptPoints.reserveCapacity(report.keptIndices.count)
        keptLabels.reserveCapacity(report.keptIndices.count)

        for idx in report.keptIndices where idx < points.count {
            keptPoints.append(points[idx])
            keptLabels.append(idx < labels.count ? labels[idx] : SemanticClass.unclassified.rawValue)
        }
        return (keptPoints, keptLabels)
    }
}
