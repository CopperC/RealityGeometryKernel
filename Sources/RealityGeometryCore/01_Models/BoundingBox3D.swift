import Foundation
import simd

public struct BoundingBox3D: Codable, Equatable, Hashable, Sendable {
    public var minX: Float
    public var minY: Float
    public var minZ: Float
    public var maxX: Float
    public var maxY: Float
    public var maxZ: Float

    public init(min: SIMD3<Float>, max: SIMD3<Float>) {
        minX = min.x
        minY = min.y
        minZ = min.z
        maxX = max.x
        maxY = max.y
        maxZ = max.z
    }

    public static let empty = BoundingBox3D(min: .zero, max: .zero)

    public var minPoint: SIMD3<Float> {
        SIMD3<Float>(minX, minY, minZ)
    }

    public var maxPoint: SIMD3<Float> {
        SIMD3<Float>(maxX, maxY, maxZ)
    }

    public var center: SIMD3<Float> {
        (minPoint + maxPoint) * 0.5
    }

    public var size: SIMD3<Float> {
        maxPoint - minPoint
    }

    public var diagonalLength: Float {
        simd_length(size)
    }

    public func contains(_ point: SIMD3<Float>) -> Bool {
        point.x >= minX && point.x <= maxX &&
            point.y >= minY && point.y <= maxY &&
            point.z >= minZ && point.z <= maxZ
    }

    public mutating func expand(toInclude point: SIMD3<Float>) {
        minX = min(minX, point.x)
        minY = min(minY, point.y)
        minZ = min(minZ, point.z)
        maxX = max(maxX, point.x)
        maxY = max(maxY, point.y)
        maxZ = max(maxZ, point.z)
    }

    public static func compute(from points: [PointVertex]) -> BoundingBox3D {
        guard let first = points.first else { return .empty }
        var minP = first.position
        var maxP = first.position
        for point in points {
            let p = point.position
            minP = simd_min(minP, p)
            maxP = simd_max(maxP, p)
        }
        return BoundingBox3D(min: minP, max: maxP)
    }
}
