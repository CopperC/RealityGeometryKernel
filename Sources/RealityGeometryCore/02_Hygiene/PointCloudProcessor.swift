import Foundation
import simd

public struct ProcessingOptions: Equatable, Sendable {
    public var minimumConfidence: ConfidenceLevel
    public var cropBox: BoundingBox3D?
    public var enableOutlierRemoval: Bool
    public var outlierVoxelSize: Float
    public var outlierMinNeighbors: Int
    public var downsampleVoxelSize: Float?

    public init(
        minimumConfidence: ConfidenceLevel = .low,
        cropBox: BoundingBox3D? = nil,
        enableOutlierRemoval: Bool = false,
        outlierVoxelSize: Float = 0.08,
        outlierMinNeighbors: Int = 4,
        downsampleVoxelSize: Float? = nil
    ) {
        self.minimumConfidence = minimumConfidence
        self.cropBox = cropBox
        self.enableOutlierRemoval = enableOutlierRemoval
        self.outlierVoxelSize = outlierVoxelSize
        self.outlierMinNeighbors = outlierMinNeighbors
        self.downsampleVoxelSize = downsampleVoxelSize
    }
}

public enum PointCloudProcessor {
    public static func filterByConfidence(_ points: [PointVertex], minimum: ConfidenceLevel) -> [PointVertex] {
        guard minimum.rawValue > 0 else { return points }
        return points.filter { $0.confidence >= minimum.rawValue }
    }

    public static func crop(_ points: [PointVertex], to box: BoundingBox3D) -> [PointVertex] {
        points.filter { box.contains($0.position) }
    }

    /// Voxel-accelerated O(N) statistical/radius outlier removal.
    /// Keeps points whose 3x3x3 voxel neighborhood contains at least `minNeighbors` points.
    public static func removeOutliers(
        _ points: [PointVertex],
        voxelSize: Float = 0.08,
        minNeighbors: Int = 4
    ) -> [PointVertex] {
        guard !points.isEmpty, minNeighbors > 1 else { return points }
        let clampedVoxel = max(0.01, voxelSize)
        let invVoxel = 1.0 / clampedVoxel

        var counts: [VoxelKey: Int] = Dictionary(minimumCapacity: points.count / 2)
        for point in points {
            let key = VoxelKey(
                ix: Int32(floor(point.x * invVoxel)),
                iy: Int32(floor(point.y * invVoxel)),
                iz: Int32(floor(point.z * invVoxel))
            )
            counts[key, default: 0] += 1
        }

        var result: [PointVertex] = []
        result.reserveCapacity(points.count)

        for point in points {
            let baseX = Int32(floor(point.x * invVoxel))
            let baseY = Int32(floor(point.y * invVoxel))
            let baseZ = Int32(floor(point.z * invVoxel))

            var neighborSum = 0
            outer: for dx in Int32(-1) ... Int32(1) {
                for dy in Int32(-1) ... Int32(1) {
                    for dz in Int32(-1) ... Int32(1) {
                        if let c = counts[VoxelKey(ix: baseX + dx, iy: baseY + dy, iz: baseZ + dz)] {
                            neighborSum += c
                            if neighborSum >= minNeighbors {
                                break outer
                            }
                        }
                    }
                }
            }

            if neighborSum >= minNeighbors {
                result.append(point)
            }
        }
        return result
    }

    public static func process(_ points: [PointVertex], options: ProcessingOptions) -> [PointVertex] {
        var current = filterByConfidence(points, minimum: options.minimumConfidence)
        if let cropBox = options.cropBox {
            current = crop(current, to: cropBox)
        }
        if options.enableOutlierRemoval {
            current = removeOutliers(
                current,
                voxelSize: options.outlierVoxelSize,
                minNeighbors: options.outlierMinNeighbors
            )
        }
        if let downsampleVoxel = options.downsampleVoxelSize {
            current = SpatialVoxelGrid.downsample(current, voxelSize: downsampleVoxel)
        }
        return current
    }
}
