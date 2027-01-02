import Foundation
import simd

/// 3D architectural/interior object prior extracted from Apple `RoomPlan` (`CapturedRoom`)
/// or synthetic QA/QC suites (e.g., cabinetry `storage`, sinks, appliances, tables, stairs).
public struct RoomPlanPriorObject: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var category: String
    public var isOpen: Bool?
    public var centerX: Float
    public var centerY: Float
    public var centerZ: Float
    public var dimX: Float
    public var dimY: Float
    public var dimZ: Float
    /// Column-major 4x4 ARKit world transform (16 floats).
    public var transformColumns: [Float]
    /// Optional local-space polygon outline (`[x0, y0, z0, x1, y1, z1, ...]`) from iOS 17+ `CapturedRoom.Surface.polygonCorners`.
    public var polygonCornerCoords: [Float]?
    public var confidence: Float

    public init(
        id: UUID = UUID(),
        category: String,
        isOpen: Bool? = nil,
        center: SIMD3<Float>,
        dimensions: SIMD3<Float>,
        transformColumns: [Float] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1],
        polygonCorners: [SIMD3<Float>] = [],
        confidence: Float = 0.85
    ) {
        self.id = id
        self.category = category
        self.isOpen = isOpen
        centerX = center.x
        centerY = center.y
        centerZ = center.z
        dimX = max(0.05, dimensions.x)
        dimY = max(0.05, dimensions.y)
        dimZ = max(0.05, dimensions.z)
        self.transformColumns = transformColumns
        if !polygonCorners.isEmpty {
            var flat: [Float] = []
            flat.reserveCapacity(polygonCorners.count * 3)
            for c in polygonCorners {
                flat.append(c.x)
                flat.append(c.y)
                flat.append(c.z)
            }
            polygonCornerCoords = flat
        } else {
            polygonCornerCoords = nil
        }
        self.confidence = confidence
    }

    public var polygonCorners: [SIMD3<Float>] {
        guard let coords = polygonCornerCoords, coords.count >= 9 else { return [] }
        let count = coords.count / 3
        var out: [SIMD3<Float>] = []
        out.reserveCapacity(count)
        for i in 0 ..< count {
            let base = i * 3
            out.append(SIMD3<Float>(coords[base], coords[base + 1], coords[base + 2]))
        }
        return out
    }

    public var center: SIMD3<Float> { SIMD3<Float>(centerX, centerY, centerZ) }
    public var dimensions: SIMD3<Float> { SIMD3<Float>(dimX, dimY, dimZ) }

    public var bounds: BoundingBox3D {
        let half = dimensions * 0.5
        return BoundingBox3D(min: center - half, max: center + half)
    }

    public var displayTitle: String {
        switch category.lowercased() {
        case "storage": "Casework"
        case "table": "Casework / Work Surface"
        case "washerdryer": "Laundry Appliance"
        case "door": isOpen == true ? "Door (Open)" : "Door"
        case "opening": "Wall Opening"
        default: category.capitalized
        }
    }

    public var suggestedSemanticClass: SemanticClass {
        switch category.lowercased() {
        case "wall": .wall
        case "floor": .floor
        case "door": .door
        case "window": .window
        case "table": .surface
        default: .object
        }
    }

    public var ifcEntityHint: String {
        switch category.lowercased() {
        case "storage", "chair", "sofa", "bed", "table":
            "IfcFurniture"
        case "sink", "toilet", "bathtub":
            "IfcSanitaryTerminal"
        case "refrigerator", "oven", "stove", "dishwasher", "washerdryer", "television":
            "IfcElectricAppliance"
        case "stairs":
            "IfcStairFlight"
        case "door":
            "IfcDoor"
        case "window":
            "IfcWindow"
        case "opening":
            "IfcOpeningElement"
        case "wall":
            "IfcWall"
        case "floor":
            "IfcSlab"
        default:
            "IfcBuildingElementProxy"
        }
    }

    public var ifcPredefinedType: String {
        switch category.lowercased() {
        case "storage": "USERDEFINED"
        case "table": "TABLE"
        case "chair": "CHAIR"
        case "sofa": "SOFA"
        case "bed": "BED"
        case "sink": "SINK"
        case "toilet": "TOILETPAN"
        case "bathtub": "BATH"
        case "refrigerator": "REFRIGERATOR"
        case "oven", "stove": "ELECTRICCOOKER"
        case "dishwasher": "DISHWASHER"
        case "washerdryer": "WASHINGMACHINE"
        case "television": "TV"
        case "stairs": "STRAIGHT"
        case "door": "DOOR"
        case "window": "WINDOW"
        case "opening": "OPENING"
        case "wall": "STANDARD"
        case "floor": "FLOOR"
        default: "NOTDEFINED"
        }
    }

    public var ifcMarkPrefix: String {
        switch category.lowercased() {
        case "storage": "CW"
        case "table", "chair", "sofa", "bed": "FURN"
        case "sink", "toilet", "bathtub": "PLM"
        case "refrigerator", "oven", "stove", "dishwasher", "washerdryer", "television": "EQP"
        case "stairs": "STR"
        case "door": "DR"
        case "window": "WIN"
        case "opening": "OP"
        case "wall": "W"
        case "floor": "FL"
        default: "OBJ"
        }
    }

    public func ifcStandardDisplayName(sequenceIndex: Int) -> String {
        let mark = String(format: "%@-%02d", ifcMarkPrefix, sequenceIndex)
        if category.lowercased() == "storage" {
            return "\(ifcEntityHint) [USERDEFINED] - Casework \(mark)"
        }
        return "\(ifcEntityHint) [\(ifcPredefinedType)] - \(mark)"
    }
}

/// Compact per-patch visual embedding cluster, classification tags, and OCR nameplate tokens
/// produced on-device by Apple `Vision` (`VNGenerateImageFeaturePrintRequest`, `VNClassifyImageRequest`, `VNRecognizeTextRequest`).
public struct PatchVisualSignature: Codable, Equatable, Hashable, Sendable {
    public var visualClusterID: Int?
    public var visualLabels: [String]
    public var ocrTextTags: [String]
    public var sourceKeyframeFilename: String?

    public init(
        visualClusterID: Int? = nil,
        visualLabels: [String] = [],
        ocrTextTags: [String] = [],
        sourceKeyframeFilename: String? = nil
    ) {
        self.visualClusterID = visualClusterID
        self.visualLabels = visualLabels
        self.ocrTextTags = ocrTextTags
        self.sourceKeyframeFilename = sourceKeyframeFilename
    }
}
