import Foundation
import simd

/// Standard AEC / MEP / LAS-aligned semantic classes for point cloud pre-labeling and export.
public enum SemanticClass: UInt8, CaseIterable, Identifiable, Codable, Sendable {
    case unclassified = 0
    case floor = 1
    case wall = 2
    case ceiling = 3
    case door = 4
    case window = 5
    case surface = 6
    case object = 7
    case trim = 8
    case pipe = 9
    case conduit = 10
    case duct = 11
    case penetration = 12
    case column = 13
    case beam = 14
    case footing = 15
    case stair = 16
    case ramp = 17
    case railing = 18
    case roof = 19
    case curtainWall = 20
    case flowTerminal = 21
    case distributionControl = 22
    case pipeFitting = 23
    case ductFitting = 24
    case space = 25

    public var id: UInt8 { rawValue }

    public var title: String {
        switch self {
        case .unclassified: "Unclassified"
        case .floor: "Floor"
        case .wall: "Wall"
        case .ceiling: "Ceiling"
        case .door: "Door"
        case .window: "Window"
        case .surface: "Table / Surface"
        case .object: "Furniture / Object"
        case .trim: "Trim / Attachment"
        case .pipe: "Pipe"
        case .conduit: "Conduit"
        case .duct: "Duct"
        case .penetration: "Penetration"
        case .column: "Column"
        case .beam: "Beam"
        case .footing: "Footing"
        case .stair: "Stair"
        case .ramp: "Ramp"
        case .railing: "Railing"
        case .roof: "Roof"
        case .curtainWall: "Curtain Wall"
        case .flowTerminal: "MEP Terminal"
        case .distributionControl: "Control / Panel"
        case .pipeFitting: "Pipe Fitting"
        case .ductFitting: "Duct Fitting"
        case .space: "Room / Space"
        }
    }

    public var ifcEntity: String {
        IFCBIMProfile.ifcEntityMapping(for: self).entity
    }

    /// Unified IFC4 classification label with friendly field prefix (LAS codes preserved underneath).
    public var ifcDisplayTitle: String {
        switch self {
        case .unclassified: "Unclassified"
        case .floor: "Floor • IfcSlab"
        case .wall: "Wall • IfcWall"
        case .ceiling: "Ceiling • IfcCovering"
        case .door: "Door • IfcDoor"
        case .window: "Window • IfcWindow"
        case .surface: "Surface • IfcFurnishingElement"
        case .object: "Object • IfcBuildingElementProxy"
        case .trim: "Trim • IfcMember"
        case .pipe: "Pipe • IfcPipeSegment"
        case .conduit: "Conduit • IfcCableCarrierSegment"
        case .duct: "Duct • IfcDuctSegment"
        case .penetration: "Penetration • IfcOpeningElement"
        case .column: "Column • IfcColumn"
        case .beam: "Beam • IfcBeam"
        case .footing: "Footing • IfcFooting"
        case .stair: "Stair • IfcStairFlight"
        case .ramp: "Ramp • IfcRamp"
        case .railing: "Railing • IfcRailing"
        case .roof: "Roof • IfcRoof"
        case .curtainWall: "Curtain Wall • IfcCurtainWall"
        case .flowTerminal: "Terminal • IfcFlowTerminal"
        case .distributionControl: "Control • IfcDistributionControlElement"
        case .pipeFitting: "Pipe Fitting • IfcPipeFitting"
        case .ductFitting: "Duct Fitting • IfcDuctFitting"
        case .space: "Space • IfcSpace"
        }
    }

    /// Standard ASPRS LAS 1.4 classification code (standard classes 1-6 + user-defined 64-73).
    public var lasCode: UInt8 {
        switch self {
        case .unclassified: 1
        case .floor: 2
        case .wall: 6
        case .ceiling: 64
        case .door: 65
        case .window: 66
        case .surface: 67
        case .object: 68
        case .trim: 69
        case .pipe: 70
        case .conduit: 71
        case .duct: 72
        case .penetration: 73
        case .column: 74
        case .beam: 75
        case .footing: 76
        case .stair: 77
        case .ramp: 78
        case .railing: 79
        case .roof: 80
        case .curtainWall: 81
        case .flowTerminal: 82
        case .distributionControl: 83
        case .pipeFitting: 84
        case .ductFitting: 85
        case .space: 86
        }
    }

    public var systemImage: String {
        switch self {
        case .unclassified: "questionmark.square.dashed"
        case .floor: "square.split.bottomrightquarter"
        case .wall: "rectangle.portrait.fill"
        case .ceiling: "rectangle.topthird.inset.filled"
        case .door: "door.left.hand.open"
        case .window: "window.vertical.open"
        case .surface: "table.furniture"
        case .object: "chair.lounge"
        case .trim: "sparkles.rectangle.stack"
        case .pipe: "pipe.and.drop"
        case .conduit: "bolt.horizontal.circle"
        case .duct: "wind"
        case .penetration: "circle.dashed.inset.filled"
        case .column: "building.columns.fill"
        case .beam: "rectangle.split.3x1.fill"
        case .footing: "square.bottomhalf.filled"
        case .stair: "stairs"
        case .ramp: "arrow.up.right.square"
        case .railing: "line.3.horizontal.decrease"
        case .roof: "house.fill"
        case .curtainWall: "square.grid.3x3"
        case .flowTerminal: "fanblades.fill"
        case .distributionControl: "dial.medium.fill"
        case .pipeFitting: "arrow.triangle.branch"
        case .ductFitting: "arrow.turn.up.right"
        case .space: "cube.transparent"
        }
    }

    public var rgbColor: SIMD3<UInt8> {
        switch self {
        case .unclassified: SIMD3<UInt8>(142, 148, 160)
        case .floor: SIMD3<UInt8>(176, 128, 86)
        case .wall: SIMD3<UInt8>(72, 164, 245)
        case .ceiling: SIMD3<UInt8>(168, 124, 246)
        case .door: SIMD3<UInt8>(246, 154, 62)
        case .window: SIMD3<UInt8>(64, 224, 232)
        case .surface: SIMD3<UInt8>(52, 206, 178)
        case .object: SIMD3<UInt8>(74, 214, 112)
        case .trim: SIMD3<UInt8>(244, 88, 178)
        case .pipe: SIMD3<UInt8>(238, 92, 92)
        case .conduit: SIMD3<UInt8>(250, 212, 52)
        case .duct: SIMD3<UInt8>(148, 216, 236)
        case .penetration: SIMD3<UInt8>(255, 68, 132)
        case .column: SIMD3<UInt8>(232, 118, 66)
        case .beam: SIMD3<UInt8>(218, 148, 58)
        case .footing: SIMD3<UInt8>(136, 116, 98)
        case .stair: SIMD3<UInt8>(192, 162, 112)
        case .ramp: SIMD3<UInt8>(182, 174, 122)
        case .railing: SIMD3<UInt8>(204, 210, 224)
        case .roof: SIMD3<UInt8>(176, 84, 72)
        case .curtainWall: SIMD3<UInt8>(94, 208, 248)
        case .flowTerminal: SIMD3<UInt8>(92, 232, 172)
        case .distributionControl: SIMD3<UInt8>(248, 182, 68)
        case .pipeFitting: SIMD3<UInt8>(228, 72, 72)
        case .ductFitting: SIMD3<UInt8>(118, 198, 228)
        case .space: SIMD3<UInt8>(138, 172, 255)
        }
    }

    /// Default nominal extrusion thickness (meters) for live previews and fallback solid modeling.
    public var defaultExtrusionThicknessMeters: Float {
        switch self {
        case .wall, .curtainWall: 0.2032 // 8" CMU / Curtain Wall mullion depth
        case .floor, .roof: 0.1524 // 6" concrete slab / roof deck
        case .column, .beam: 0.3048 // 12" nominal structural member
        case .footing: 0.4572 // 18" footing
        case .ceiling: 0.05 // ~2" ACT assembly
        case .surface, .stair, .ramp: 0.05
        case .trim, .railing: 0.04
        case .object, .flowTerminal, .distributionControl: 0.25
        default: 0.08
        }
    }
}

public enum SpatialPrimitiveKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case plane
    case edge
    case corner
    case opening
    case cylinder
    case rectangularDuct
    case bank
    case penetration

    public var id: String { rawValue }
}

/// Governs whether already-authored planar IFC element bounds remain locked to their
/// engineering/regularized extents or tighten around surviving inlier points after a point crop/filter.
public enum PostCropBIMBoundsPolicy: String, Codable, CaseIterable, Identifiable, Sendable {
    case lockAuthoredIntent = "Lock Authored IFC Bounds"
    case shrinkToSurvivingInliers = "Shrink to Surviving Points"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .lockAuthoredIntent: "Lock IFC Bounds"
        case .shrinkToSurvivingInliers: "Shrink to Points"
        }
    }
}

public struct PlanarObjectSummary: Codable, Equatable, Hashable, Sendable {
    public var originX: Float
    public var originY: Float
    public var originZ: Float
    public var normalX: Float
    public var normalY: Float
    public var normalZ: Float
    public var widthMeters: Float
    public var heightMeters: Float
    public var depthThicknessMeters: Float
    public var areaSquareMeters: Float
    public var axisUX: Float?
    public var axisUY: Float?
    public var axisUZ: Float?
    public var axisVX: Float?
    public var axisVY: Float?
    public var axisVZ: Float?
    public var minU: Float?
    public var maxU: Float?
    public var minV: Float?
    public var maxV: Float?

    public init(
        origin: SIMD3<Float>,
        normal: SIMD3<Float>,
        widthMeters: Float,
        heightMeters: Float,
        depthThicknessMeters: Float
    ) {
        originX = origin.x
        originY = origin.y
        originZ = origin.z
        normalX = normal.x
        normalY = normal.y
        normalZ = normal.z
        self.widthMeters = widthMeters
        self.heightMeters = heightMeters
        self.depthThicknessMeters = depthThicknessMeters
        areaSquareMeters = max(0, widthMeters * heightMeters)
    }

    public mutating func setLocalFrame(
        axisU: SIMD3<Float>,
        axisV: SIMD3<Float>,
        uRange: ClosedRange<Float>,
        vRange: ClosedRange<Float>
    ) {
        axisUX = axisU.x
        axisUY = axisU.y
        axisUZ = axisU.z
        axisVX = axisV.x
        axisVY = axisV.y
        axisVZ = axisV.z
        minU = uRange.lowerBound
        maxU = uRange.upperBound
        minV = vRange.lowerBound
        maxV = vRange.upperBound
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        originX = try container.decode(Float.self, forKey: .originX)
        originY = try container.decode(Float.self, forKey: .originY)
        originZ = try container.decode(Float.self, forKey: .originZ)
        normalX = try container.decode(Float.self, forKey: .normalX)
        normalY = try container.decode(Float.self, forKey: .normalY)
        normalZ = try container.decode(Float.self, forKey: .normalZ)
        widthMeters = try container.decode(Float.self, forKey: .widthMeters)
        heightMeters = try container.decode(Float.self, forKey: .heightMeters)
        depthThicknessMeters = try container.decode(Float.self, forKey: .depthThicknessMeters)
        areaSquareMeters = try container.decodeIfPresent(Float.self, forKey: .areaSquareMeters)
            ?? max(0, widthMeters * heightMeters)
        axisUX = try container.decodeIfPresent(Float.self, forKey: .axisUX)
        axisUY = try container.decodeIfPresent(Float.self, forKey: .axisUY)
        axisUZ = try container.decodeIfPresent(Float.self, forKey: .axisUZ)
        axisVX = try container.decodeIfPresent(Float.self, forKey: .axisVX)
        axisVY = try container.decodeIfPresent(Float.self, forKey: .axisVY)
        axisVZ = try container.decodeIfPresent(Float.self, forKey: .axisVZ)
        minU = try container.decodeIfPresent(Float.self, forKey: .minU)
        maxU = try container.decodeIfPresent(Float.self, forKey: .maxU)
        minV = try container.decodeIfPresent(Float.self, forKey: .minV)
        maxV = try container.decodeIfPresent(Float.self, forKey: .maxV)
    }

    public var origin: SIMD3<Float> { SIMD3<Float>(originX, originY, originZ) }
    public var normal: SIMD3<Float> { SIMD3<Float>(normalX, normalY, normalZ) }

    /// Reverses surface normal polarity and mirrors the local horizontal frame so the quad stays in place.
    public mutating func flipNormal() {
        normalX = -normalX
        normalY = -normalY
        normalZ = -normalZ
        if let ux = axisUX, let uy = axisUY, let uz = axisUZ {
            axisUX = -ux
            axisUY = -uy
            axisUZ = -uz
        }
        if let oldMinU = minU, let oldMaxU = maxU {
            minU = -oldMaxU
            maxU = -oldMinU
        }
    }

    /// Resolves local `(axisU, axisV, minU, maxU, minV, maxV)` using persisted values,
    /// or projects `fallbackBounds` onto the reconstructed plane basis so legacy walls snap 1:1 onto their points.
    public func resolvedLocalFrame(fallbackBounds: BoundingBox3D? = nil) -> (
        axisU: SIMD3<Float>,
        axisV: SIMD3<Float>,
        minU: Float,
        maxU: Float,
        minV: Float,
        maxV: Float
    ) {
        if let ux = axisUX, let uy = axisUY, let uz = axisUZ,
           let vx = axisVX, let vy = axisVY, let vz = axisVZ,
           let u0 = minU, let u1 = maxU, let v0 = minV, let v1 = maxV {
            let uVec = SIMD3<Float>(ux, uy, uz)
            let vVec = SIMD3<Float>(vx, vy, vz)
            if simd_length(uVec) > 1e-4, simd_length(vVec) > 1e-4 {
                return (simd_normalize(uVec), simd_normalize(vVec), u0, u1, v0, v1)
            }
        }
        let n = simd_length(normal) > 1e-5 ? simd_normalize(normal) : SIMD3<Float>(0, 0, 1)
        let refUp = abs(n.y) < 0.85 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(0, 0, -1)
        let u = simd_normalize(simd_cross(refUp, n))
        let v = simd_normalize(simd_cross(n, u))

        if let b = fallbackBounds, b.maxX >= b.minX, b.maxY >= b.minY, b.maxZ >= b.minZ {
            let corners: [SIMD3<Float>] = [
                SIMD3<Float>(b.minX, b.minY, b.minZ),
                SIMD3<Float>(b.maxX, b.minY, b.minZ),
                SIMD3<Float>(b.minX, b.maxY, b.minZ),
                SIMD3<Float>(b.maxX, b.maxY, b.minZ),
                SIMD3<Float>(b.minX, b.minY, b.maxZ),
                SIMD3<Float>(b.maxX, b.minY, b.maxZ),
                SIMD3<Float>(b.minX, b.maxY, b.maxZ),
                SIMD3<Float>(b.maxX, b.maxY, b.maxZ),
            ]
            var uMin = Float.greatestFiniteMagnitude
            var uMax = -Float.greatestFiniteMagnitude
            var vMin = Float.greatestFiniteMagnitude
            var vMax = -Float.greatestFiniteMagnitude
            for corner in corners {
                let rel = corner - origin
                let pu = simd_dot(rel, u)
                let pv = simd_dot(rel, v)
                uMin = min(uMin, pu)
                uMax = max(uMax, pu)
                vMin = min(vMin, pv)
                vMax = max(vMax, pv)
            }
            if uMax - uMin > 0.05, vMax - vMin > 0.05 {
                return (u, v, uMin, uMax, vMin, vMax)
            }
        }

        let hw = max(0.05, widthMeters * 0.5)
        let hh = max(0.05, heightMeters * 0.5)
        return (u, v, -hw, hw, -hh, hh)
    }

    /// Returns the 4 world-space corners (BL, BR, TR, TL) at the given signed offset along `normal`.
    public func worldQuadCorners(atNormalOffset offset: Float = 0, fallbackBounds: BoundingBox3D? = nil) -> [SIMD3<Float>] {
        let n = simd_length(normal) > 1e-5 ? simd_normalize(normal) : SIMD3<Float>(0, 0, 1)
        let frame = resolvedLocalFrame(fallbackBounds: fallbackBounds)
        let shift = origin + n * offset
        return [
            shift + frame.axisU * frame.minU + frame.axisV * frame.minV,
            shift + frame.axisU * frame.maxU + frame.axisV * frame.minV,
            shift + frame.axisU * frame.maxU + frame.axisV * frame.maxV,
            shift + frame.axisU * frame.minU + frame.axisV * frame.maxV,
        ]
    }

    /// Returns a copy whose in-plane `(minU, maxU, minV, maxV)` and `(widthMeters, heightMeters, areaSquareMeters)`
    /// are tightened around `survivingPoints`, keeping at least a `0.05 m` minimum span along each local axis.
    public func tightened(
        toSurvivingPoints survivingPoints: [PointVertex],
        fallbackBounds: BoundingBox3D? = nil
    ) -> PlanarObjectSummary {
        guard !survivingPoints.isEmpty else { return self }
        let frame = resolvedLocalFrame(fallbackBounds: fallbackBounds)
        var uMin = Float.greatestFiniteMagnitude
        var uMax = -Float.greatestFiniteMagnitude
        var vMin = Float.greatestFiniteMagnitude
        var vMax = -Float.greatestFiniteMagnitude
        for pt in survivingPoints {
            let rel = pt.position - origin
            let pu = simd_dot(rel, frame.axisU)
            let pv = simd_dot(rel, frame.axisV)
            uMin = min(uMin, pu)
            uMax = max(uMax, pu)
            vMin = min(vMin, pv)
            vMax = max(vMax, pv)
        }
        guard uMin.isFinite, uMax.isFinite, vMin.isFinite, vMax.isFinite else { return self }
        if uMax - uMin < 0.05 {
            let mid = (uMin + uMax) * 0.5
            uMin = mid - 0.025
            uMax = mid + 0.025
        }
        if vMax - vMin < 0.05 {
            let mid = (vMin + vMax) * 0.5
            vMin = mid - 0.025
            vMax = mid + 0.025
        }
        var copy = self
        copy.setLocalFrame(axisU: frame.axisU, axisV: frame.axisV, uRange: uMin ... uMax, vRange: vMin ... vMax)
        copy.widthMeters = max(0.05, uMax - uMin)
        copy.heightMeters = max(0.05, vMax - vMin)
        copy.areaSquareMeters = copy.widthMeters * copy.heightMeters
        return copy
    }
}

public enum SpatialRelationshipKind: Codable, Equatable, Hashable, Sendable {
    case coplanar
    case parallel(offsetMeters: Float)
    case orthogonal(angleDegrees: Float)
    case meetsAtEdge
    case meetsAtCorner
    case hostedIn
    case penetrates(elevationAFFMeters: Float?, cornerOffsetMeters: Float?)
    case memberOfBank(spacingMeters: Float)

    public var summaryLabel: String {
        switch self {
        case .coplanar:
            "Coplanar"
        case let .parallel(offset):
            String(format: "Parallel (%.2f m apart)", offset)
        case let .orthogonal(angle):
            String(format: "Orthogonal (%.1f°)", angle)
        case .meetsAtEdge:
            "Meets at Edge"
        case .meetsAtCorner:
            "Meets at Corner"
        case .hostedIn:
            "Hosted Opening"
        case let .penetrates(aff, corner):
            if let aff, let corner {
                String(format: "Penetrates (AFF %.2f m, Corner %.2f m)", aff, corner)
            } else if let aff {
                String(format: "Penetrates (AFF %.2f m)", aff)
            } else {
                "Penetrates"
            }
        case let .memberOfBank(spacing):
            String(format: "Bank Member (%.1f cm OC)", spacing * 100)
        }
    }
}

public struct SpatialRelationship: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let sourceGroupID: UUID
    public let targetGroupID: UUID
    public let sourceName: String
    public let targetName: String
    public let kind: SpatialRelationshipKind

    public init(
        id: UUID = UUID(),
        sourceGroupID: UUID,
        targetGroupID: UUID,
        sourceName: String,
        targetName: String,
        kind: SpatialRelationshipKind
    ) {
        self.id = id
        self.sourceGroupID = sourceGroupID
        self.targetGroupID = targetGroupID
        self.sourceName = sourceName
        self.targetName = targetName
        self.kind = kind
    }
}

/// Orthonormal 3D oriented bounding box for non-planar RoomPlan & Auto-Classify objects
/// (casework, appliances, TVs, furniture, stairs) so wireframes and hit-testing align to true room yaw.
public struct OrientedBoundingBox3D: Codable, Equatable, Hashable, Sendable {
    public var centerX: Float
    public var centerY: Float
    public var centerZ: Float
    public var axisUX: Float
    public var axisUY: Float
    public var axisUZ: Float
    public var axisVX: Float
    public var axisVY: Float
    public var axisVZ: Float
    public var axisWX: Float
    public var axisWY: Float
    public var axisWZ: Float
    public var halfExtentX: Float
    public var halfExtentY: Float
    public var halfExtentZ: Float

    public init(
        center: SIMD3<Float>,
        axisU: SIMD3<Float>,
        axisV: SIMD3<Float>,
        axisW: SIMD3<Float>,
        halfExtents: SIMD3<Float>
    ) {
        let u = simd_length(axisU) > 1e-5 ? simd_normalize(axisU) : SIMD3<Float>(1, 0, 0)
        var v = axisV - u * simd_dot(axisV, u)
        if simd_length(v) <= 1e-5 {
            let fallback = abs(u.y) < 0.9 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(0, 0, 1)
            v = fallback - u * simd_dot(fallback, u)
        }
        v = simd_normalize(v)
        var w = axisW - u * simd_dot(axisW, u) - v * simd_dot(axisW, v)
        if simd_length(w) <= 1e-5 {
            w = simd_cross(u, v)
        }
        w = simd_normalize(w)

        centerX = center.x
        centerY = center.y
        centerZ = center.z
        axisUX = u.x
        axisUY = u.y
        axisUZ = u.z
        axisVX = v.x
        axisVY = v.y
        axisVZ = v.z
        axisWX = w.x
        axisWY = w.y
        axisWZ = w.z
        halfExtentX = max(0.02, halfExtents.x)
        halfExtentY = max(0.02, halfExtents.y)
        halfExtentZ = max(0.02, halfExtents.z)
    }

    public var center: SIMD3<Float> { SIMD3<Float>(centerX, centerY, centerZ) }
    public var axisU: SIMD3<Float> { SIMD3<Float>(axisUX, axisUY, axisUZ) }
    public var axisV: SIMD3<Float> { SIMD3<Float>(axisVX, axisVY, axisVZ) }
    public var axisW: SIMD3<Float> { SIMD3<Float>(axisWX, axisWY, axisWZ) }
    public var halfExtents: SIMD3<Float> { SIMD3<Float>(halfExtentX, halfExtentY, halfExtentZ) }
    public var dimensions: SIMD3<Float> { halfExtents * 2.0 }

    /// Standard 8 corners: bottom (`-v`) indices `0...3`, top (`+v`) indices `4...7`.
    public func worldCorners() -> [SIMD3<Float>] {
        let u = axisU * halfExtentX
        let v = axisV * halfExtentY
        let w = axisW * halfExtentZ
        return [
            center - u - v - w,
            center + u - v - w,
            center + u - v + w,
            center - u - v + w,
            center - u + v - w,
            center + u + v - w,
            center + u + v + w,
            center - u + v + w,
        ]
    }

    public func topQuadCorners() -> [SIMD3<Float>] {
        let c = worldCorners()
        return [c[4], c[5], c[6], c[7]]
    }

    public func frontQuadCorners() -> [SIMD3<Float>] {
        let c = worldCorners()
        return [c[3], c[2], c[6], c[7]]
    }

    public func contains(_ point: SIMD3<Float>, padding: Float = 0) -> Bool {
        let rel = point - center
        return abs(simd_dot(rel, axisU)) <= halfExtentX + padding
            && abs(simd_dot(rel, axisV)) <= halfExtentY + padding
            && abs(simd_dot(rel, axisW)) <= halfExtentZ + padding
    }

    public func rotated(yawRad: Float, translation: SIMD3<Float>) -> OrientedBoundingBox3D {
        let c = cos(yawRad)
        let s = sin(yawRad)
        func rotY(_ v: SIMD3<Float>) -> SIMD3<Float> {
            SIMD3<Float>(c * v.x + s * v.z, v.y, -s * v.x + c * v.z)
        }
        return OrientedBoundingBox3D(
            center: rotY(center) + translation,
            axisU: rotY(axisU),
            axisV: rotY(axisV),
            axisW: rotY(axisW),
            halfExtents: halfExtents
        )
    }

    /// Exact ray–OBB slab intersection in local `(u, v, w)` coordinates.
    public func rayIntersectionDistance(
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        padding: Float = 0.08
    ) -> Float? {
        let dir = simd_normalize(rayDirection)
        let rel = center - rayOrigin
        var tMin: Float = 0.05
        var tMax: Float = .greatestFiniteMagnitude

        let axes: [(SIMD3<Float>, Float)] = [
            (axisU, halfExtentX + padding),
            (axisV, halfExtentY + padding),
            (axisW, halfExtentZ + padding),
        ]
        for (axis, half) in axes {
            let e = simd_dot(axis, rel)
            let f = simd_dot(axis, dir)
            if abs(f) > 1e-6 {
                var t1 = (e - half) / f
                var t2 = (e + half) / f
                if t1 > t2 { swap(&t1, &t2) }
                tMin = max(tMin, t1)
                tMax = min(tMax, t2)
                if tMin > tMax { return nil }
            } else if -e - half > 0 || -e + half < 0 {
                return nil
            }
        }
        return tMin <= tMax ? tMin : nil
    }
}

public struct PointGroup: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var semanticClass: SemanticClass
    public var primitiveKind: SpatialPrimitiveKind
    public var pointCount: Int
    public var bounds: BoundingBox3D?
    public var orientedBox: OrientedBoundingBox3D?
    public var planeSummary: PlanarObjectSummary?
    public var bimProfile: IFCBIMProfile?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        semanticClass: SemanticClass,
        primitiveKind: SpatialPrimitiveKind = .plane,
        pointCount: Int,
        bounds: BoundingBox3D? = nil,
        orientedBox: OrientedBoundingBox3D? = nil,
        planeSummary: PlanarObjectSummary? = nil,
        bimProfile: IFCBIMProfile? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.semanticClass = semanticClass
        self.primitiveKind = primitiveKind
        self.pointCount = pointCount
        self.bounds = bounds
        self.orientedBox = orientedBox
        self.planeSummary = planeSummary
        self.bimProfile = bimProfile
        self.createdAt = createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        semanticClass = try container.decode(SemanticClass.self, forKey: .semanticClass)
        primitiveKind = try container.decodeIfPresent(SpatialPrimitiveKind.self, forKey: .primitiveKind) ?? .plane
        pointCount = try container.decode(Int.self, forKey: .pointCount)
        bounds = try container.decodeIfPresent(BoundingBox3D.self, forKey: .bounds)
        orientedBox = try container.decodeIfPresent(OrientedBoundingBox3D.self, forKey: .orientedBox)
        planeSummary = try container.decodeIfPresent(PlanarObjectSummary.self, forKey: .planeSummary)
        bimProfile = try container.decodeIfPresent(IFCBIMProfile.self, forKey: .bimProfile)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
    }
}
