import Foundation
import simd

/// A posed RGB keyframe photo captured alongside LiDAR scanning for AEC punch lists,
/// existing-condition documentation, and downstream hybrid LiDAR + photogrammetry pipelines.
public struct PosedKeyframe: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var filename: String
    public var capturedAt: Date
    public var caption: String
    public var imageWidth: Int
    public var imageHeight: Int
    public var cameraPositionX: Float
    public var cameraPositionY: Float
    public var cameraPositionZ: Float
    public var cameraForwardX: Float
    public var cameraForwardY: Float
    public var cameraForwardZ: Float
    public var cameraUpX: Float
    public var cameraUpY: Float
    public var cameraUpZ: Float
    /// Column-major 4x4 ARKit world transform (16 floats).
    public var transformColumns: [Float]
    /// Column-major 3x3 camera intrinsics matrix (9 floats).
    public var intrinsicsColumns: [Float]
    public var isHighResHardwarePhoto: Bool
    /// Optional EXIF orientation (`6` = portrait CW 90° for raw landscape-right ARFrame camera buffer).
    public var exifOrientation: Int?

    public init(
        id: UUID = UUID(),
        filename: String,
        capturedAt: Date = Date(),
        caption: String = "",
        imageWidth: Int,
        imageHeight: Int,
        cameraPosition: SIMD3<Float>,
        cameraForward: SIMD3<Float>,
        cameraUp: SIMD3<Float>,
        transformColumns: [Float],
        intrinsicsColumns: [Float],
        isHighResHardwarePhoto: Bool,
        exifOrientation: Int? = nil
    ) {
        self.id = id
        self.filename = filename
        self.capturedAt = capturedAt
        self.caption = caption
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        cameraPositionX = cameraPosition.x
        cameraPositionY = cameraPosition.y
        cameraPositionZ = cameraPosition.z
        cameraForwardX = cameraForward.x
        cameraForwardY = cameraForward.y
        cameraForwardZ = cameraForward.z
        cameraUpX = cameraUp.x
        cameraUpY = cameraUp.y
        cameraUpZ = cameraUp.z
        self.transformColumns = transformColumns
        self.intrinsicsColumns = intrinsicsColumns
        self.isHighResHardwarePhoto = isHighResHardwarePhoto
        self.exifOrientation = exifOrientation
    }

    public var cameraPosition: SIMD3<Float> { SIMD3<Float>(cameraPositionX, cameraPositionY, cameraPositionZ) }
    public var cameraForward: SIMD3<Float> { simd_normalize(SIMD3<Float>(cameraForwardX, cameraForwardY, cameraForwardZ)) }
    public var cameraUp: SIMD3<Float> { simd_normalize(SIMD3<Float>(cameraUpX, cameraUpY, cameraUpZ)) }
}
