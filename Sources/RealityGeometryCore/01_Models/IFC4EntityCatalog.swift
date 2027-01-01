import Foundation

public enum IFCDiscipline: String, Codable, CaseIterable, Identifiable, Sendable {
    case architectural = "Architectural"
    case structural = "Structural"
    case mep = "MEP"
    case spatial = "Spatial"

    public var id: String { rawValue }
}

/// Allowed geometric regularization physics for a buildingSMART IFC4 factory container.
public struct IFCGeometryExpectation: Codable, Equatable, Sendable {
    public let expectsPlumb: Bool
    public let expectsLevel: Bool
    public let participatesInManhattanFrame: Bool
    public let snapsToFloorAndCeiling: Bool

    public init(
        expectsPlumb: Bool = false,
        expectsLevel: Bool = false,
        participatesInManhattanFrame: Bool = false,
        snapsToFloorAndCeiling: Bool = false
    ) {
        self.expectsPlumb = expectsPlumb
        self.expectsLevel = expectsLevel
        self.participatesInManhattanFrame = participatesInManhattanFrame
        self.snapsToFloorAndCeiling = snapsToFloorAndCeiling
    }
}

/// Preconfigured buildingSMART IFC4 (`ADD2 TC1`) factory object container ready for Revit/Forma authoring.
public struct IFC4FactoryContainer: Codable, Equatable, Identifiable, Sendable {
    public var id: UInt8 { semanticClass.rawValue }
    public let semanticClass: SemanticClass
    public let ifc4Entity: String
    public let ifc2x3Fallback: String
    public let defaultPredefinedType: String
    public let markPrefix: String
    public let discipline: IFCDiscipline
    public let revitCategory: String
    public let commonPsetName: String
    public let baseQuantitiesName: String
    public let requiredInfillFields: [String]
    public let geometryExpectation: IFCGeometryExpectation

    public init(
        semanticClass: SemanticClass,
        ifc4Entity: String,
        ifc2x3Fallback: String,
        defaultPredefinedType: String,
        markPrefix: String,
        discipline: IFCDiscipline,
        revitCategory: String,
        commonPsetName: String,
        baseQuantitiesName: String,
        requiredInfillFields: [String],
        geometryExpectation: IFCGeometryExpectation
    ) {
        self.semanticClass = semanticClass
        self.ifc4Entity = ifc4Entity
        self.ifc2x3Fallback = ifc2x3Fallback
        self.defaultPredefinedType = defaultPredefinedType
        self.markPrefix = markPrefix
        self.discipline = discipline
        self.revitCategory = revitCategory
        self.commonPsetName = commonPsetName
        self.baseQuantitiesName = baseQuantitiesName
        self.requiredInfillFields = requiredInfillFields
        self.geometryExpectation = geometryExpectation
    }
}

/// Canonical buildingSMART IFC4 factory container catalog so every authored object lands
/// in a standardized Revit / Forma / AEC Data Model container from creation.
public enum IFC4EntityCatalog {
    public static let allContainers: [IFC4FactoryContainer] = [
        container(.wall, "IfcWall", "IfcWallStandardCase", "STANDARD", "W", .architectural, "Walls", "Pset_WallCommon", "Qto_WallBaseQuantities", ["Revit Wall Type", "Fire Rating", "Structural Material"], .init(expectsPlumb: true, participatesInManhattanFrame: true, snapsToFloorAndCeiling: true)),
        container(.curtainWall, "IfcCurtainWall", "IfcCurtainWall", "NOTDEFINED", "CW", .architectural, "Curtain Walls", "Pset_CurtainWallCommon", "Qto_WallBaseQuantities", ["Mullion System", "Glazing Spec", "Thermal U-Value"], .init(expectsPlumb: true, participatesInManhattanFrame: true, snapsToFloorAndCeiling: true)),
        container(.floor, "IfcSlab", "IfcSlab", "FLOOR", "FL", .structural, "Floors", "Pset_SlabCommon", "Qto_SlabBaseQuantities", ["Slab Thickness", "Structural Material", "Finish Material"], .init(expectsLevel: true)),
        container(.ceiling, "IfcCovering", "IfcCovering", "CEILING", "CLG", .architectural, "Ceilings", "Pset_CoveringCommon", "Qto_CoveringBaseQuantities", ["Ceiling Grid Type", "Finish Material", "Plenum Clearance"], .init(expectsLevel: true)),
        container(.roof, "IfcRoof", "IfcRoof", "FLAT_ROOF", "RF", .architectural, "Roofs", "Pset_RoofCommon", "Qto_RoofBaseQuantities", ["Roof Assembly", "Slope / Drainage", "R-Value"], .init(expectsLevel: false)),
        container(.column, "IfcColumn", "IfcColumn", "COLUMN", "COL", .structural, "Structural Columns", "Pset_ColumnCommon", "Qto_ColumnBaseQuantities", ["Structural Section / Size", "Structural Material", "Fire Rating"], .init(expectsPlumb: true, snapsToFloorAndCeiling: true)),
        container(.beam, "IfcBeam", "IfcBeam", "BEAM", "BM", .structural, "Structural Framing", "Pset_BeamCommon", "Qto_BeamBaseQuantities", ["Structural Section / Size", "Structural Material", "Fireproofing"], .init(expectsLevel: true, participatesInManhattanFrame: true)),
        container(.footing, "IfcFooting", "IfcFooting", "PAD_FOOTING", "FTG", .structural, "Structural Foundations", "Pset_FootingCommon", "Qto_FootingBaseQuantities", ["Concrete Strength", "Reinforcement", "Bearing Elevation"], .init(expectsLevel: true)),
        container(.door, "IfcDoor", "IfcDoor", "DOOR", "D", .architectural, "Doors", "Pset_DoorCommon", "Qto_DoorBaseQuantities", ["Door Family / Type", "Hardware Set", "Fire Rating"], .init(expectsPlumb: true)),
        container(.window, "IfcWindow", "IfcWindow", "WINDOW", "WIN", .architectural, "Windows", "Pset_WindowCommon", "Qto_WindowBaseQuantities", ["Window Family / Type", "Glazing Spec", "Sill Height"], .init(expectsPlumb: true)),
        container(.stair, "IfcStairFlight", "IfcStairFlight", "STRAIGHT", "ST", .architectural, "Stairs", "Pset_StairFlightCommon", "Qto_StairFlightBaseQuantities", ["Riser / Tread Spec", "Structural Material", "ADA Compliance"], .init()),
        container(.ramp, "IfcRamp", "IfcRamp", "STRAIGHT_RUN_RAMP", "RMP", .architectural, "Ramps", "Pset_RampCommon", "Qto_RampBaseQuantities", ["Max Slope Ratio", "Surface Finish", "ADA Compliance"], .init()),
        container(.railing, "IfcRailing", "IfcRailing", "GUARDRAIL", "RL", .architectural, "Railings", "Pset_RailingCommon", "Qto_RailingBaseQuantities", ["Guard Height", "Material", "Mounting Detail"], .init(expectsPlumb: true)),
        container(.pipe, "IfcPipeSegment", "IfcFlowSegment", "RIGIDSEGMENT", "P", .mep, "Pipes", "Pset_PipeSegmentTypeCommon", "Qto_PipeSegmentBaseQuantities", ["System Classification", "Pipe Schedule / Material", "Insulation"], .init(participatesInManhattanFrame: true)),
        container(.pipeFitting, "IfcPipeFitting", "IfcFlowFitting", "BEND", "PF", .mep, "Pipe Fittings", "Pset_PipeFittingTypeCommon", "Qto_PipeFittingBaseQuantities", ["System Classification", "Fitting Type", "Material"], .init()),
        container(.duct, "IfcDuctSegment", "IfcFlowSegment", "RIGIDSEGMENT", "DT", .mep, "Ducts", "Pset_DuctSegmentTypeCommon", "Qto_DuctSegmentBaseQuantities", ["System Classification", "Lining / Insulation", "Pressure Class"], .init(participatesInManhattanFrame: true)),
        container(.ductFitting, "IfcDuctFitting", "IfcFlowFitting", "BEND", "DF", .mep, "Duct Fittings", "Pset_DuctFittingTypeCommon", "Qto_DuctFittingBaseQuantities", ["System Classification", "Fitting Type", "Pressure Class"], .init()),
        container(.conduit, "IfcCableCarrierSegment", "IfcFlowSegment", "CONDUITSEGMENT", "C", .mep, "Conduits", "Pset_CableCarrierSegmentTypeCommon", "Qto_CableCarrierSegmentBaseQuantities", ["Electrical Panel / Circuit", "Conduit Material", "Wire Fill"], .init(participatesInManhattanFrame: true)),
        container(.flowTerminal, "IfcFlowTerminal", "IfcFlowTerminal", "NOTDEFINED", "FT", .mep, "Mechanical / Plumbing Equipment", "Pset_AirTerminalTypeCommon", "Qto_BaseQuantities", ["Equipment Tag", "System Classification", "Manufacturer / Model"], .init()),
        container(.distributionControl, "IfcDistributionControlElement", "IfcDistributionControlElement", "NOTDEFINED", "CTRL", .mep, "Electrical / Control Devices", "Pset_ControllerTypeCommon", "Qto_BaseQuantities", ["Panel / Device ID", "Voltage / Protocol", "Circuit"], .init()),
        container(.penetration, "IfcOpeningElement", "IfcOpeningElement", "OPENING", "PEN", .mep, "Generic Models / Openings", "Pset_OpeningElementCommon", "Qto_OpeningElementBaseQuantities", ["Firestop / UL Assembly", "Sleeve Size", "Structural Approval"], .init()),
        container(.surface, "IfcFurnishingElement", "IfcFurnishingElement", "NOTDEFINED", "OBJ", .architectural, "Casework / Furniture", "Pset_FurnitureTypeCommon", "Qto_BaseQuantities", ["Revit Category", "Finish Material"], .init(expectsLevel: true)),
        container(.object, "IfcFurnishingElement", "IfcFurnishingElement", "NOTDEFINED", "OBJ", .architectural, "Furniture", "Pset_FurnitureTypeCommon", "Qto_BaseQuantities", ["Revit Family", "Asset Tag"], .init()),
        container(.trim, "IfcMember", "IfcMember", "NOTDEFINED", "TRM", .architectural, "Generic Models", "Pset_MemberCommon", "Qto_MemberBaseQuantities", ["Profile / Material"], .init()),
        container(.space, "IfcSpace", "IfcSpace", "INTERNAL", "RM", .spatial, "Rooms", "Pset_SpaceCommon", "Qto_SpaceBaseQuantities", ["Room Number", "Room Name", "Department / Occupancy"], .init()),
        container(.unclassified, "IfcBuildingElementProxy", "IfcBuildingElementProxy", "NOTDEFINED", "EL", .architectural, "Generic Models", "Pset_BuildingElementProxyCommon", "Qto_BaseQuantities", ["Revit Category Mapping", "Assembly / Material"], .init()),
    ]

    private static let lookupByClass: [SemanticClass: IFC4FactoryContainer] = Dictionary(
        uniqueKeysWithValues: allContainers.map { ($0.semanticClass, $0) }
    )

    public static func container(for semanticClass: SemanticClass) -> IFC4FactoryContainer {
        lookupByClass[semanticClass] ?? allContainers[allContainers.count - 1]
    }

    // swiftlint:disable:next function_parameter_count
    private static func container(
        _ cls: SemanticClass,
        _ entity: String,
        _ fallback2x3: String,
        _ predefined: String,
        _ prefix: String,
        _ discipline: IFCDiscipline,
        _ revitCategory: String,
        _ pset: String,
        _ qto: String,
        _ infill: [String],
        _ geom: IFCGeometryExpectation
    ) -> IFC4FactoryContainer {
        IFC4FactoryContainer(
            semanticClass: cls,
            ifc4Entity: entity,
            ifc2x3Fallback: fallback2x3,
            defaultPredefinedType: predefined,
            markPrefix: prefix,
            discipline: discipline,
            revitCategory: revitCategory,
            commonPsetName: pset,
            baseQuantitiesName: qto,
            requiredInfillFields: infill,
            geometryExpectation: geom
        )
    }
}
