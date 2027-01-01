import Foundation
import simd

public enum MeasurementUnitSystem: String, CaseIterable, Identifiable, Codable, Sendable {
    case metric
    case imperial

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .metric: "Meters"
        case .imperial: "Feet"
        }
    }
}

public struct Measurement3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var startX: Float
    public var startY: Float
    public var startZ: Float
    public var endX: Float
    public var endY: Float
    public var endZ: Float
    public var label: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        start: SIMD3<Float>,
        end: SIMD3<Float>,
        label: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        startX = start.x
        startY = start.y
        startZ = start.z
        endX = end.x
        endY = end.y
        endZ = end.z
        self.label = label
        self.createdAt = createdAt
    }

    public var start: SIMD3<Float> {
        SIMD3<Float>(startX, startY, startZ)
    }

    public var end: SIMD3<Float> {
        SIMD3<Float>(endX, endY, endZ)
    }

    public var midpoint: SIMD3<Float> {
        (start + end) * 0.5
    }

    public var distanceMeters: Float {
        simd_distance(start, end)
    }

    public func formattedDistance(unitSystem: MeasurementUnitSystem) -> String {
        Self.formatDistance(meters: distanceMeters, unitSystem: unitSystem)
    }

    public static func formatDistance(meters: Float, unitSystem: MeasurementUnitSystem) -> String {
        switch unitSystem {
        case .metric:
            if meters < 1.0 {
                return String(format: "%.1f cm", meters * 100.0)
            }
            return String(format: "%.2f m", meters)
        case .imperial:
            let totalInches = meters * 39.3700787
            if totalInches < 12.0 {
                return String(format: "%.1f in", totalInches)
            }
            let feet = Int(totalInches / 12.0)
            let inches = totalInches.truncatingRemainder(dividingBy: 12.0)
            return String(format: "%d' %.1f\"", feet, inches)
        }
    }
}
