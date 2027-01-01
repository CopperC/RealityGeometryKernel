import simd

/// Compact 16-byte GPU- and binary-aligned point cloud vertex.
/// Matches Metal `struct PointVertex { packed_float3 position; uchar4 colorAndConfidence; };`.
public struct PointVertex: Equatable, Hashable, Sendable {
    public var x: Float
    public var y: Float
    public var z: Float
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    /// LiDAR confidence level: 0 = low, 1 = medium, 2 = high.
    public var confidence: UInt8

    public init(
        x: Float,
        y: Float,
        z: Float,
        r: UInt8,
        g: UInt8,
        b: UInt8,
        confidence: UInt8 = 2
    ) {
        self.x = x
        self.y = y
        self.z = z
        self.r = r
        self.g = g
        self.b = b
        self.confidence = confidence
    }

    public init(
        position: SIMD3<Float>,
        color: SIMD3<UInt8>,
        confidence: UInt8 = 2
    ) {
        x = position.x
        y = position.y
        z = position.z
        r = color.x
        g = color.y
        b = color.z
        self.confidence = confidence
    }

    public var position: SIMD3<Float> {
        get { SIMD3<Float>(x, y, z) }
        set {
            x = newValue.x
            y = newValue.y
            z = newValue.z
        }
    }

    public var rgb: SIMD3<UInt8> {
        SIMD3<UInt8>(r, g, b)
    }
}

public enum ConfidenceLevel: UInt8, CaseIterable, Identifiable, Codable, Sendable {
    case low = 0
    case medium = 1
    case high = 2

    public var id: UInt8 { rawValue }

    public var title: String {
        switch self {
        case .low: "Low+"
        case .medium: "Medium+"
        case .high: "High Only"
        }
    }
}
