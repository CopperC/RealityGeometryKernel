import Foundation
import simd

/// ISO 16739-1 buildingSMART 22-character base64 `IfcGloballyUniqueId` encoder.
public enum IFCGlobalID {
    private static let alphabet: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_$")

    /// Encodes a 128-bit `UUID` deterministically into a valid 22-character IFC `GlobalId`.
    public static func encode(uuid: UUID) -> String {
        let tuple = uuid.uuid
        let bytes: [UInt8] = [
            tuple.0, tuple.1, tuple.2, tuple.3,
            tuple.4, tuple.5, tuple.6, tuple.7,
            tuple.8, tuple.9, tuple.10, tuple.11,
            tuple.12, tuple.13, tuple.14, tuple.15,
        ]
        var chars: [Character] = []
        chars.reserveCapacity(22)

        // First byte contributes top 2 bits + remaining 6 bits = 2 chars.
        chars.append(alphabet[Int((bytes[0] >> 6) & 0x03)])
        chars.append(alphabet[Int(bytes[0] & 0x3F)])

        // Remaining 15 bytes = five 24-bit groups -> 20 chars.
        for i in stride(from: 1, to: 16, by: 3) {
            let val = (UInt32(bytes[i]) << 16) | (UInt32(bytes[i + 1]) << 8) | UInt32(bytes[i + 2])
            chars.append(alphabet[Int((val >> 18) & 0x3F)])
            chars.append(alphabet[Int((val >> 12) & 0x3F)])
            chars.append(alphabet[Int((val >> 6) & 0x3F)])
            chars.append(alphabet[Int(val & 0x3F)])
        }

        return String(chars)
    }

    public static func isValid(_ globalId: String) -> Bool {
        guard globalId.count == 22, let first = globalId.first, "0123".contains(first) else { return false }
        let validSet = Set(alphabet)
        return globalId.allSatisfy { validSet.contains($0) }
    }
}

/// Target IFC schema aligned with Autodesk authoring tools (Revit, AutoCAD, Civil 3D, Fusion, Inventor, Plant 3D).
public enum IFCSchemaTarget: String, Codable, CaseIterable, Identifiable, Sendable {
    case ifc4 = "IFC4"
    case ifc4x3 = "IFC4X3_ADD2"
    case ifc2x3 = "IFC2X3"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .ifc4: "IFC4 (DTV / RV)"
        case .ifc4x3: "IFC4.3 ADD2"
        case .ifc2x3: "IFC2x3 CV2.0"
        }
    }
}

/// Standard buildingSMART `IfcWallTypeEnum` predefined types consumed by Autodesk `revit-ifc`.
public enum IFCWallPredefinedType: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard = "STANDARD"
    case partitioning = "PARTITIONING"
    case solidWall = "SOLIDWALL"
    case shear = "SHEAR"
    case retainingWall = "RETAININGWALL"
    case parapet = "PARAPET"
    case elementedWall = "ELEMENTEDWALL"
    case movable = "MOVABLE"
    case polygonal = "POLYGONAL"
    case userDefined = "USERDEFINED"
    case notDefined = "NOTDEFINED"

    public var id: String { rawValue }
}

/// Standard `Pset_WallCommon.Status` lifecycle enum mapping directly to Revit Phases.
public enum IFCElementStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case existing = "EXISTING"
    case new = "NEW"
    case demolish = "DEMOLISH"
    case temporary = "TEMPORARY"
    case other = "OTHER"

    public var id: String { rawValue }

    public var revitPhaseDefault: String {
        switch self {
        case .existing: "Existing"
        case .new: "New Construction"
        case .demolish: "Existing"
        case .temporary: "Temporary"
        case .other: "Existing"
        }
    }
}

/// Autodesk Revit Wall `Location Line` determining extrusion offset direction from the scanned face.
public enum RevitWallLocationLine: String, Codable, CaseIterable, Identifiable, Sendable {
    case finishFaceInterior = "Finish Face: Interior"
    case finishFaceExterior = "Finish Face: Exterior"
    case wallCenterline = "Wall Centerline"
    case coreCenterline = "Core Centerline"
    case coreFaceInterior = "Core Face: Interior"
    case coreFaceExterior = "Core Face: Exterior"

    public var id: String { rawValue }

    /// Normal offset range `(startOffset, endOffset)` in meters relative to the scanned plane (`0.0`).
    /// Positive normal points away from the scanner / room interior into the solid (matching the green viewport arrow).
    public func extrusionOffsets(thicknessMeters: Float) -> (minOffset: Float, maxOffset: Float) {
        let t = max(0.01, thicknessMeters)
        switch self {
        case .finishFaceInterior, .coreFaceInterior:
            return (0, t)
        case .finishFaceExterior, .coreFaceExterior:
            return (-t, 0)
        case .wallCenterline, .coreCenterline:
            return (-t * 0.5, t * 0.5)
        }
    }
}

public enum BIMParameterDataType: String, Codable, CaseIterable, Identifiable, Sendable {
    case text = "Text"
    case length = "Length"
    case number = "Number"
    case boolean = "Yes/No"
    case integer = "Integer"

    public var id: String { rawValue }
}

/// Common US/AEC Revit Basic Wall assembly presets for rapid field attribution (20 archetypes).
public enum RevitWallAssemblyPreset: String, CaseIterable, Identifiable, Sendable {
    case generic6 = "Generic - 6\""
    case interiorPartition4875 = "Interior - 4 7/8\" Partition (1-hr)"
    case interiorStud3625 = "Interior - 3 5/8\" Metal Stud Partition"
    case interiorStud6 = "Interior - 6\" Metal Stud Partition"
    case interiorWood2x4 = "Interior - 2×4 Wood Stud Partition (4 1/2\")"
    case interiorWood2x6 = "Interior - 2×6 Wood Stud Partition (6 1/2\")"
    case shaftWall2Hr = "Shaft Wall - 2-Hr Rated (4 1/2\")"
    case chaseWallDouble12 = "Chase Wall - Double Stud (12\")"
    case acousticDemisingSTC55 = "Demising - Acoustic STC 55 (6 1/8\")"
    case furringMetal225 = "Furring - 1 5/8\" Metal Channel (2 1/4\")"
    case cmu4 = "Generic - 4\" CMU"
    case cmu6 = "Generic - 6\" CMU"
    case cmu8 = "Generic - 8\" CMU"
    case cmu12 = "Generic - 12\" CMU"
    case cipConcrete8 = "Exterior - 8\" CIP Concrete"
    case cipConcrete12 = "Exterior - 12\" CIP Concrete"
    case exteriorInsulated10 = "Exterior - 10\" Insulated"
    case exteriorBrickVeneer = "Exterior - Brick Veneer on Metal Stud (10 1/2\")"
    case exteriorEIFS = "Exterior - EIFS on Metal Stud (8 1/2\")"
    case precastTiltUp8 = "Exterior - Tilt-Up / Precast Concrete (8\")"

    public var id: String { rawValue }

    public var familyName: String { "Basic Wall" }
    public var typeName: String { rawValue }

    public var nominalThicknessMeters: Float {
        switch self {
        case .generic6, .interiorStud6, .cmu6: 0.1524
        case .interiorPartition4875: 0.1238
        case .interiorStud3625: 0.0921
        case .interiorWood2x4, .shaftWall2Hr: 0.1143
        case .interiorWood2x6: 0.1651
        case .chaseWallDouble12, .cmu12, .cipConcrete12: 0.3048
        case .acousticDemisingSTC55: 0.1556
        case .furringMetal225: 0.0572
        case .cmu4: 0.1016
        case .cmu8, .cipConcrete8, .precastTiltUp8: 0.2032
        case .exteriorInsulated10: 0.2540
        case .exteriorBrickVeneer: 0.2667
        case .exteriorEIFS: 0.2159
        }
    }

    public var predefinedType: IFCWallPredefinedType {
        switch self {
        case .generic6, .exteriorInsulated10, .exteriorBrickVeneer, .exteriorEIFS:
            .standard
        case .interiorPartition4875, .interiorStud3625, .interiorStud6,
             .interiorWood2x4, .interiorWood2x6, .shaftWall2Hr,
             .chaseWallDouble12, .acousticDemisingSTC55, .furringMetal225:
            .partitioning
        case .cmu4, .cmu6, .cmu8, .cmu12, .cipConcrete8, .cipConcrete12, .precastTiltUp8:
            .solidWall
        }
    }

    public var isExternal: Bool {
        switch self {
        case .cipConcrete8, .cipConcrete12, .exteriorInsulated10,
             .exteriorBrickVeneer, .exteriorEIFS, .precastTiltUp8:
            true
        default:
            false
        }
    }

    public var loadBearing: Bool {
        switch self {
        case .cmu6, .cmu8, .cmu12, .cipConcrete8, .cipConcrete12, .precastTiltUp8:
            true
        default:
            false
        }
    }

    public var fireRating: String {
        switch self {
        case .interiorPartition4875, .acousticDemisingSTC55, .cmu4, .exteriorBrickVeneer:
            "1 HR"
        case .shaftWall2Hr, .cmu6, .cmu8, .cipConcrete8, .precastTiltUp8:
            "2 HR"
        case .cmu12, .cipConcrete12:
            "4 HR"
        default:
            ""
        }
    }

    public var structuralMaterial: String {
        switch self {
        case .generic6: "Default Wall"
        case .interiorPartition4875, .interiorStud3625, .interiorStud6,
             .chaseWallDouble12, .acousticDemisingSTC55, .furringMetal225:
            "Gypsum Wall Board / Metal Stud"
        case .interiorWood2x4, .interiorWood2x6:
            "Gypsum Wall Board / Wood Stud"
        case .shaftWall2Hr:
            "Shaftliner Gypsum / C-H Stud"
        case .cmu4, .cmu6, .cmu8, .cmu12:
            "Concrete Masonry Units"
        case .cipConcrete8, .cipConcrete12:
            "Concrete, Cast-in-Place"
        case .precastTiltUp8:
            "Precast Concrete"
        case .exteriorInsulated10:
            "Insulated Metal / Stud Wall"
        case .exteriorBrickVeneer:
            "Brick Veneer / Metal Stud"
        case .exteriorEIFS:
            "EIFS / Metal Stud"
        }
    }
}

/// Standard IFC4 `Pset_WallCommon` properties consumed by Autodesk Revit.
public struct PsetWallCommon: Codable, Equatable, Hashable, Sendable {
    public var reference: String
    public var isExternal: Bool
    public var loadBearing: Bool
    public var fireRating: String
    public var acousticRating: String
    public var status: IFCElementStatus
    public var thermalTransmittance: Double?
    public var compartmentation: Bool
    public var extendToStructure: Bool

    public init(
        reference: String = "Basic Wall:Generic - 6\"",
        isExternal: Bool = false,
        loadBearing: Bool = false,
        fireRating: String = "",
        acousticRating: String = "",
        status: IFCElementStatus = .existing,
        thermalTransmittance: Double? = nil,
        compartmentation: Bool = false,
        extendToStructure: Bool = false
    ) {
        self.reference = reference
        self.isExternal = isExternal
        self.loadBearing = loadBearing
        self.fireRating = fireRating
        self.acousticRating = acousticRating
        self.status = status
        self.thermalTransmittance = thermalTransmittance
        self.compartmentation = compartmentation
        self.extendToStructure = extendToStructure
    }
}

/// Standard IFC4 `Qto_WallBaseQuantities` derived from scanned plane geometry, nominal thickness, and hosted voids.
public struct QtoWallBaseQuantities: Codable, Equatable, Hashable, Sendable {
    public var lengthMeters: Float
    public var heightMeters: Float
    public var widthMeters: Float
    public var scannedSlabDepthMeters: Float
    public var grossFootprintAreaSqM: Float
    public var grossSideAreaSqM: Float
    public var netSideAreaSqM: Float
    public var grossVolumeCubicM: Float
    public var netVolumeCubicM: Float

    public static func compute(
        lengthMeters: Float,
        heightMeters: Float,
        widthMeters: Float,
        scannedSlabDepthMeters: Float,
        deductedOpeningAreaSqM: Float
    ) -> QtoWallBaseQuantities {
        let safeL = max(0, lengthMeters)
        let safeH = max(0, heightMeters)
        let safeW = max(0, widthMeters)
        let grossSide = safeL * safeH
        let netSide = max(0, grossSide - max(0, deductedOpeningAreaSqM))
        return QtoWallBaseQuantities(
            lengthMeters: safeL,
            heightMeters: safeH,
            widthMeters: safeW,
            scannedSlabDepthMeters: max(0, scannedSlabDepthMeters),
            grossFootprintAreaSqM: safeL * safeW,
            grossSideAreaSqM: grossSide,
            netSideAreaSqM: netSide,
            grossVolumeCubicM: grossSide * safeW,
            netVolumeCubicM: netSide * safeW
        )
    }
}

/// Autodesk Revit Wall instance & type parameters mapped alongside IFC4 attributes.
public struct RevitWallParameters: Codable, Equatable, Hashable, Sendable {
    public var familyName: String
    public var typeName: String
    public var mark: String
    public var locationLine: RevitWallLocationLine
    public var nominalThicknessMeters: Float
    public var baseConstraintLevel: String
    public var baseOffsetMeters: Float
    public var topConstraint: String
    public var unconnectedHeightMeters: Float
    public var phaseCreated: String
    public var roomBounding: Bool
    public var structuralMaterial: String
    public var comments: String

    public init(
        familyName: String = "Basic Wall",
        typeName: String = "Generic - 6\"",
        mark: String = "W-01",
        locationLine: RevitWallLocationLine = .finishFaceInterior,
        nominalThicknessMeters: Float = 0.1524,
        baseConstraintLevel: String = "Level 1",
        baseOffsetMeters: Float = 0.0,
        topConstraint: String = "Unconnected",
        unconnectedHeightMeters: Float = 2.74,
        phaseCreated: String = "Existing",
        roomBounding: Bool = true,
        structuralMaterial: String = "Default Wall",
        comments: String = ""
    ) {
        self.familyName = familyName
        self.typeName = typeName
        self.mark = mark
        self.locationLine = locationLine
        self.nominalThicknessMeters = nominalThicknessMeters
        self.baseConstraintLevel = baseConstraintLevel
        self.baseOffsetMeters = baseOffsetMeters
        self.topConstraint = topConstraint
        self.unconnectedHeightMeters = unconnectedHeightMeters
        self.phaseCreated = phaseCreated
        self.roomBounding = roomBounding
        self.structuralMaterial = structuralMaterial
        self.comments = comments
    }

    public var revitObjectType: String {
        "\(familyName):\(typeName)"
    }
}

/// User-defined Revit Shared Parameter / custom IFC property entry.
public struct CustomBIMParameter: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var propertySetName: String
    public var name: String
    public var value: String
    public var dataType: BIMParameterDataType

    public init(
        id: UUID = UUID(),
        propertySetName: String = "Revit_Shared_Params",
        name: String,
        value: String,
        dataType: BIMParameterDataType = .text
    ) {
        self.id = id
        self.propertySetName = propertySetName
        self.name = name
        self.value = value
        self.dataType = dataType
    }
}

/// Downstream Autodesk Platform Services (APS) automation intent for a scanned IFC object.
public enum APSAuthoringIntent: String, Codable, CaseIterable, Identifiable, Sendable {
    case matchExisting = "Match Existing"
    case createNew = "Create Revit Element"
    case referenceOnly = "As-Built Reference"
    case flagDemolition = "Flag Demolition"
    case flagClash = "Flag Field Clash / RFI"

    public var id: String { rawValue }
}

/// Field verification & BIM data readiness status for Forma Data Management / APS Revit automation.
public enum APSInfillStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case needsOfficeInfill = "Needs Office Infill"
    case fieldVerifiedReady = "Field Verified — APS Ready"
    case draft = "Field Draft"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .draft: "Field Draft"
        case .needsOfficeInfill: "Missing BIM Data"
        case .fieldVerifiedReady: "BIM Data Ready"
        }
    }

    public var shortBadge: String {
        switch self {
        case .draft: "Draft"
        case .needsOfficeInfill: "Missing Data"
        case .fieldVerifiedReady: "BIM Ready"
        }
    }
}

/// Live hint highlighting a missing or custom-flagged BIM attribute needed before APS Revit authoring.
public struct BIMMissingDataHint: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let fieldName: String
    public let category: String
    public let isCustomNote: Bool

    public init(fieldName: String, category: String, isCustomNote: Bool = false) {
        id = "\(isCustomNote ? "custom" : "dyn")-\(category)-\(fieldName)"
        self.fieldName = fieldName
        self.category = category
        self.isCustomNote = isCustomNote
    }
}

/// Tracks what data must be infilled before automated Revit authoring inside APS / AEC Data Model.
public struct APSAutomationReadiness: Codable, Equatable, Hashable, Sendable {
    public var authoringIntent: APSAuthoringIntent
    public var infillStatus: APSInfillStatus
    public var fieldsNeedingInfill: [String]
    public var automationNotes: String

    public init(
        authoringIntent: APSAuthoringIntent = .matchExisting,
        infillStatus: APSInfillStatus = .needsOfficeInfill,
        fieldsNeedingInfill: [String] = [],
        automationNotes: String = ""
    ) {
        self.authoringIntent = authoringIntent
        self.infillStatus = infillStatus
        self.fieldsNeedingInfill = fieldsNeedingInfill
        self.automationNotes = automationNotes
    }

    public static func suggestedInfillFields(for semanticClass: SemanticClass) -> [String] {
        IFC4EntityCatalog.container(for: semanticClass).requiredInfillFields
    }

    public static func makeDefault(for semanticClass: SemanticClass) -> APSAutomationReadiness {
        APSAutomationReadiness(
            authoringIntent: .matchExisting,
            infillStatus: .needsOfficeInfill,
            fieldsNeedingInfill: [],
            automationNotes: ""
        )
    }
}

/// IFC4 parameters for Floors (`IfcSlab`) and Ceilings (`IfcCovering`).
public struct IFCSlabCoveringParameters: Codable, Equatable, Hashable, Sendable {
    public var familyName: String
    public var typeName: String
    public var nominalThicknessMeters: Float
    public var isExternal: Bool
    public var loadBearing: Bool
    public var finishMaterial: String
    public var elevationAFFMeters: Float?
    public var areaSquareMeters: Float
    public var status: IFCElementStatus

    public init(
        familyName: String,
        typeName: String,
        nominalThicknessMeters: Float,
        isExternal: Bool = false,
        loadBearing: Bool = false,
        finishMaterial: String = "",
        elevationAFFMeters: Float? = nil,
        areaSquareMeters: Float = 0,
        status: IFCElementStatus = .existing
    ) {
        self.familyName = familyName
        self.typeName = typeName
        self.nominalThicknessMeters = nominalThicknessMeters
        self.isExternal = isExternal
        self.loadBearing = loadBearing
        self.finishMaterial = finishMaterial
        self.elevationAFFMeters = elevationAFFMeters
        self.areaSquareMeters = areaSquareMeters
        self.status = status
    }

    public var revitObjectType: String { "\(familyName):\(typeName)" }
}

/// IFC4 parameters for Doors (`IfcDoor`), Windows (`IfcWindow`), and Wall/Slab Penetrations (`IfcOpeningElement`).
public struct IFCOpeningParameters: Codable, Equatable, Hashable, Sendable {
    public var familyName: String
    public var typeName: String
    public var hostWallName: String
    public var widthMeters: Float
    public var heightMeters: Float
    public var sillHeightAFFMeters: Float?
    public var headerHeightAFFMeters: Float?
    public var nearestCornerOffsetMeters: Float?
    public var fireRating: String
    public var specNotes: String
    public var sleeveSpec: String
    public var isPenetration: Bool
    public var status: IFCElementStatus

    public init(
        familyName: String,
        typeName: String,
        hostWallName: String,
        widthMeters: Float,
        heightMeters: Float,
        sillHeightAFFMeters: Float? = nil,
        headerHeightAFFMeters: Float? = nil,
        nearestCornerOffsetMeters: Float? = nil,
        fireRating: String = "",
        specNotes: String = "",
        sleeveSpec: String = "",
        isPenetration: Bool = false,
        status: IFCElementStatus = .existing
    ) {
        self.familyName = familyName
        self.typeName = typeName
        self.hostWallName = hostWallName
        self.widthMeters = widthMeters
        self.heightMeters = heightMeters
        self.sillHeightAFFMeters = sillHeightAFFMeters
        self.headerHeightAFFMeters = headerHeightAFFMeters
        self.nearestCornerOffsetMeters = nearestCornerOffsetMeters
        self.fireRating = fireRating
        self.specNotes = specNotes
        self.sleeveSpec = sleeveSpec
        self.isPenetration = isPenetration
        self.status = status
    }

    public var revitObjectType: String { "\(familyName):\(typeName)" }
}

/// IFC4 parameters for Pipes (`IfcPipeSegment`), Conduits (`IfcCableCarrierSegment`), and Ducts (`IfcDuctSegment`).
public struct IFCMEPParameters: Codable, Equatable, Hashable, Sendable {
    public var systemClassification: String
    public var familyName: String
    public var typeName: String
    public var nominalSizeLabel: String
    public var outerDiameterOrWidthMeters: Float
    public var heightMeters: Float
    public var lengthMeters: Float
    public var centerlineAFFMeters: Float?
    public var bottomElevationAFFMeters: Float?
    public var insulationThicknessMeters: Float
    public var material: String
    public var status: IFCElementStatus

    public init(
        systemClassification: String,
        familyName: String,
        typeName: String,
        nominalSizeLabel: String,
        outerDiameterOrWidthMeters: Float,
        heightMeters: Float,
        lengthMeters: Float,
        centerlineAFFMeters: Float? = nil,
        bottomElevationAFFMeters: Float? = nil,
        insulationThicknessMeters: Float = 0,
        material: String = "",
        status: IFCElementStatus = .existing
    ) {
        self.systemClassification = systemClassification
        self.familyName = familyName
        self.typeName = typeName
        self.nominalSizeLabel = nominalSizeLabel
        self.outerDiameterOrWidthMeters = outerDiameterOrWidthMeters
        self.heightMeters = heightMeters
        self.lengthMeters = lengthMeters
        self.centerlineAFFMeters = centerlineAFFMeters
        self.bottomElevationAFFMeters = bottomElevationAFFMeters
        self.insulationThicknessMeters = insulationThicknessMeters
        self.material = material
        self.status = status
    }

    public var revitObjectType: String { "\(familyName):\(typeName)" }
}

/// Unified Autodesk-aligned IFC4 / IFC2x3-fallback BIM metadata attached to any classified scan object.
public struct IFCBIMProfile: Codable, Equatable, Hashable, Sendable {
    public var schemaTarget: IFCSchemaTarget
    public var globalId: String
    public var ifcEntity: String
    public var ifc2x3FallbackEntity: String?
    public var predefinedType: String
    public var tag: String
    public var objectType: String
    public var spatialContainerBuilding: String
    public var spatialContainerStorey: String
    public var spatialContainerZone: String
    public var wallCommon: PsetWallCommon?
    public var wallQuantities: QtoWallBaseQuantities?
    public var revitWall: RevitWallParameters?
    public var slabCovering: IFCSlabCoveringParameters?
    public var opening: IFCOpeningParameters?
    public var mep: IFCMEPParameters?
    public var apsReadiness: APSAutomationReadiness
    public var customParameters: [CustomBIMParameter]
    public var childComponents: [ChildAssemblyComponent]
    public var scanFlatnessRMSMeters: Float?
    public var scanPlumbDeviationDegrees: Float?

    public init(
        schemaTarget: IFCSchemaTarget,
        globalId: String,
        ifcEntity: String,
        ifc2x3FallbackEntity: String?,
        predefinedType: String,
        tag: String,
        objectType: String,
        spatialContainerBuilding: String,
        spatialContainerStorey: String,
        spatialContainerZone: String,
        wallCommon: PsetWallCommon? = nil,
        wallQuantities: QtoWallBaseQuantities? = nil,
        revitWall: RevitWallParameters? = nil,
        slabCovering: IFCSlabCoveringParameters? = nil,
        opening: IFCOpeningParameters? = nil,
        mep: IFCMEPParameters? = nil,
        apsReadiness: APSAutomationReadiness = APSAutomationReadiness(),
        customParameters: [CustomBIMParameter] = [],
        childComponents: [ChildAssemblyComponent] = [],
        scanFlatnessRMSMeters: Float? = nil,
        scanPlumbDeviationDegrees: Float? = nil
    ) {
        self.schemaTarget = schemaTarget
        self.globalId = globalId
        self.ifcEntity = ifcEntity
        self.ifc2x3FallbackEntity = ifc2x3FallbackEntity
        self.predefinedType = predefinedType
        self.tag = tag
        self.objectType = objectType
        self.spatialContainerBuilding = spatialContainerBuilding
        self.spatialContainerStorey = spatialContainerStorey
        self.spatialContainerZone = spatialContainerZone
        self.wallCommon = wallCommon
        self.wallQuantities = wallQuantities
        self.revitWall = revitWall
        self.slabCovering = slabCovering
        self.opening = opening
        self.mep = mep
        self.apsReadiness = apsReadiness
        self.customParameters = customParameters
        self.childComponents = childComponents
        self.scanFlatnessRMSMeters = scanFlatnessRMSMeters
        self.scanPlumbDeviationDegrees = scanPlumbDeviationDegrees
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaTarget = try c.decodeIfPresent(IFCSchemaTarget.self, forKey: .schemaTarget) ?? .ifc4
        globalId = try c.decode(String.self, forKey: .globalId)
        ifcEntity = try c.decode(String.self, forKey: .ifcEntity)
        ifc2x3FallbackEntity = try c.decodeIfPresent(String.self, forKey: .ifc2x3FallbackEntity)
        predefinedType = try c.decodeIfPresent(String.self, forKey: .predefinedType) ?? "NOTDEFINED"
        tag = try c.decodeIfPresent(String.self, forKey: .tag) ?? ""
        objectType = try c.decodeIfPresent(String.self, forKey: .objectType) ?? ""
        spatialContainerBuilding = try c.decodeIfPresent(String.self, forKey: .spatialContainerBuilding) ?? "Building 1"
        spatialContainerStorey = try c.decodeIfPresent(String.self, forKey: .spatialContainerStorey) ?? "Level 1"
        spatialContainerZone = try c.decodeIfPresent(String.self, forKey: .spatialContainerZone) ?? ""
        wallCommon = try c.decodeIfPresent(PsetWallCommon.self, forKey: .wallCommon)
        wallQuantities = try c.decodeIfPresent(QtoWallBaseQuantities.self, forKey: .wallQuantities)
        revitWall = try c.decodeIfPresent(RevitWallParameters.self, forKey: .revitWall)
        slabCovering = try c.decodeIfPresent(IFCSlabCoveringParameters.self, forKey: .slabCovering)
        opening = try c.decodeIfPresent(IFCOpeningParameters.self, forKey: .opening)
        mep = try c.decodeIfPresent(IFCMEPParameters.self, forKey: .mep)
        apsReadiness = try c.decodeIfPresent(APSAutomationReadiness.self, forKey: .apsReadiness)
            ?? APSAutomationReadiness(
                authoringIntent: .matchExisting,
                infillStatus: .needsOfficeInfill,
                fieldsNeedingInfill: wallCommon != nil ? APSAutomationReadiness.suggestedInfillFields(for: .wall) : []
            )
        customParameters = try c.decodeIfPresent([CustomBIMParameter].self, forKey: .customParameters) ?? []
        childComponents = try c.decodeIfPresent([ChildAssemblyComponent].self, forKey: .childComponents) ?? []
        scanFlatnessRMSMeters = try c.decodeIfPresent(Float.self, forKey: .scanFlatnessRMSMeters)
        scanPlumbDeviationDegrees = try c.decodeIfPresent(Float.self, forKey: .scanPlumbDeviationDegrees)
    }

    public struct EntityMapping: Equatable, Sendable {
        public let entity: String
        public let fallback2x3: String?
        public let defaultPredefined: String
        public let markPrefix: String
    }

    public struct BuildContext: Sendable {
        public let groupID: UUID
        public let semanticClass: SemanticClass
        public let sequenceIndex: Int
        public let planeSummary: PlanarObjectSummary?
        public let jobsite: JobsiteMetadata
        public let floorElevationY: Float?
        public let flatnessRMSMeters: Float?
        public let deductedOpeningAreaSqM: Float

        public init(
            groupID: UUID,
            semanticClass: SemanticClass,
            sequenceIndex: Int,
            planeSummary: PlanarObjectSummary? = nil,
            jobsite: JobsiteMetadata = JobsiteMetadata(),
            floorElevationY: Float? = nil,
            flatnessRMSMeters: Float? = nil,
            deductedOpeningAreaSqM: Float = 0
        ) {
            self.groupID = groupID
            self.semanticClass = semanticClass
            self.sequenceIndex = sequenceIndex
            self.planeSummary = planeSummary
            self.jobsite = jobsite
            self.floorElevationY = floorElevationY
            self.flatnessRMSMeters = flatnessRMSMeters
            self.deductedOpeningAreaSqM = deductedOpeningAreaSqM
        }
    }

    public static func ifcEntityMapping(for semanticClass: SemanticClass) -> EntityMapping {
        let c = IFC4EntityCatalog.container(for: semanticClass)
        return EntityMapping(
            entity: c.ifc4Entity,
            fallback2x3: c.ifc2x3Fallback,
            defaultPredefined: c.defaultPredefinedType,
            markPrefix: c.markPrefix
        )
    }

    public static func defaultGroupName(
        semanticClass: SemanticClass,
        predefinedType: String? = nil,
        mark: String
    ) -> String {
        let mapping = ifcEntityMapping(for: semanticClass)
        let resolvedType = (predefinedType?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? mapping.defaultPredefined
        if resolvedType == "NOTDEFINED" {
            return "\(mapping.entity) - \(mark)"
        }
        return "\(mapping.entity) [\(resolvedType)] - \(mark)"
    }

    public static func makeDefault(context: BuildContext) -> IFCBIMProfile {
        let mapping = ifcEntityMapping(for: context.semanticClass)
        let mark = String(format: "%@-%02d", mapping.markPrefix, max(1, context.sequenceIndex))
        let building = context.jobsite.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Building 1"
            : context.jobsite.projectName
        let storey = context.jobsite.buildingLevel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Level 1"
            : context.jobsite.buildingLevel
        let zone = context.jobsite.roomZone

        var plumbDeg: Float?
        if context.semanticClass == .wall, let summary = context.planeSummary {
            let norm = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
            plumbDeg = asin(min(1.0, abs(norm.y))) * 180.0 / .pi
        }

        var wallCommon: PsetWallCommon?
        var wallQuantities: QtoWallBaseQuantities?
        var revitWall: RevitWallParameters?
        var slabCovering: IFCSlabCoveringParameters?
        var objectType = "\(mapping.entity):Generic"

        if context.semanticClass == .wall {
            let preset = RevitWallAssemblyPreset.generic6
            objectType = "\(preset.familyName):\(preset.typeName)"
            let height = context.planeSummary?.heightMeters ?? 2.74
            let length = context.planeSummary?.widthMeters ?? 0
            let slabDepth = context.planeSummary?.depthThicknessMeters ?? 0
            let baseOffset: Float = if let floorY = context.floorElevationY, let summary = context.planeSummary {
                max(-1.0, (summary.originY - height * 0.5) - floorY)
            } else {
                0
            }

            wallCommon = PsetWallCommon(
                reference: objectType,
                isExternal: preset.isExternal,
                loadBearing: preset.loadBearing,
                fireRating: preset.fireRating,
                status: .existing
            )
            revitWall = RevitWallParameters(
                familyName: preset.familyName,
                typeName: preset.typeName,
                mark: mark,
                locationLine: .finishFaceInterior,
                nominalThicknessMeters: preset.nominalThicknessMeters,
                baseConstraintLevel: storey,
                baseOffsetMeters: abs(baseOffset) < 0.03 ? 0 : baseOffset,
                topConstraint: "Unconnected",
                unconnectedHeightMeters: height,
                phaseCreated: IFCElementStatus.existing.revitPhaseDefault,
                roomBounding: true,
                structuralMaterial: preset.structuralMaterial
            )
            wallQuantities = QtoWallBaseQuantities.compute(
                lengthMeters: length,
                heightMeters: height,
                widthMeters: preset.nominalThicknessMeters,
                scannedSlabDepthMeters: slabDepth,
                deductedOpeningAreaSqM: context.deductedOpeningAreaSqM
            )
        } else if context.semanticClass == .floor || context.semanticClass == .ceiling {
            let isFloor = context.semanticClass == .floor
            let family = isFloor ? "Floor" : "Compound Ceiling"
            let typeName = isFloor ? "Generic 6\" Concrete" : "2'×4' ACT System"
            objectType = "\(family):\(typeName)"
            let aff: Float? = if let floorY = context.floorElevationY, let summary = context.planeSummary {
                summary.originY - floorY
            } else {
                nil
            }
            slabCovering = IFCSlabCoveringParameters(
                familyName: family,
                typeName: typeName,
                nominalThicknessMeters: isFloor ? 0.1524 : 0.038,
                isExternal: false,
                loadBearing: isFloor,
                finishMaterial: isFloor ? "Concrete" : "Acoustic Tile",
                elevationAFFMeters: aff,
                areaSquareMeters: context.planeSummary?.areaSquareMeters ?? 0,
                status: .existing
            )
        }

        return IFCBIMProfile(
            schemaTarget: .ifc4,
            globalId: IFCGlobalID.encode(uuid: context.groupID),
            ifcEntity: mapping.entity,
            ifc2x3FallbackEntity: mapping.fallback2x3,
            predefinedType: mapping.defaultPredefined,
            tag: mark,
            objectType: objectType,
            spatialContainerBuilding: building,
            spatialContainerStorey: storey,
            spatialContainerZone: zone,
            wallCommon: wallCommon,
            wallQuantities: wallQuantities,
            revitWall: revitWall,
            slabCovering: slabCovering,
            apsReadiness: APSAutomationReadiness.makeDefault(for: context.semanticClass),
            customParameters: [],
            scanFlatnessRMSMeters: context.flatnessRMSMeters,
            scanPlumbDeviationDegrees: plumbDeg
        )
    }

    public static func makeForOpening(
        _ opening: WallOpening3D,
        sequenceIndex: Int,
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) -> IFCBIMProfile {
        let cls = opening.openingClass
        let mapping = ifcEntityMapping(for: cls)
        let mark = String(format: "%@-%02d", mapping.markPrefix, max(1, sequenceIndex))
        let family = cls == .door ? "Single-Flush" : (cls == .window ? "Fixed" : "Generic Opening")
        let typeName = String(format: "%d×%d cm", Int((opening.widthMeters * 100).rounded()), Int((opening.heightMeters * 100).rounded()))
        let params = IFCOpeningParameters(
            familyName: family,
            typeName: typeName,
            hostWallName: opening.parentWallName,
            widthMeters: opening.widthMeters,
            heightMeters: opening.heightMeters,
            sillHeightAFFMeters: opening.sillHeightAFFMeters,
            headerHeightAFFMeters: opening.headerHeightAFFMeters,
            nearestCornerOffsetMeters: opening.nearestCornerOffsetMeters,
            isPenetration: cls == .penetration,
            status: .existing
        )
        return IFCBIMProfile(
            schemaTarget: .ifc4,
            globalId: IFCGlobalID.encode(uuid: opening.id),
            ifcEntity: mapping.entity,
            ifc2x3FallbackEntity: mapping.fallback2x3,
            predefinedType: mapping.defaultPredefined,
            tag: mark,
            objectType: params.revitObjectType,
            spatialContainerBuilding: jobsite.projectName.isEmpty ? "Building 1" : jobsite.projectName,
            spatialContainerStorey: jobsite.buildingLevel.isEmpty ? "Level 1" : jobsite.buildingLevel,
            spatialContainerZone: jobsite.roomZone,
            opening: params,
            apsReadiness: APSAutomationReadiness.makeDefault(for: cls)
        )
    }

    public static func makeForMEPRun(
        _ run: MEPRunPrimitive3D,
        sequenceIndex: Int,
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) -> IFCBIMProfile {
        let mapping = ifcEntityMapping(for: run.semanticClass)
        let mark = String(format: "%@-%02d", mapping.markPrefix, max(1, sequenceIndex))
        let (systemClass, family, material) = switch run.semanticClass {
        case .pipe: ("Domestic / Hydronic", "Pipe Types", "Copper / Carbon Steel")
        case .conduit: ("Power / Comms", "Conduit with Fittings", "EMT")
        case .duct: ("Supply Air", "Rectangular Duct", "Galvanized Sheet Metal")
        default: ("MEP Generic", "MEP Segment", "")
        }
        let params = IFCMEPParameters(
            systemClassification: systemClass,
            familyName: family,
            typeName: run.tradeSizeLabel,
            nominalSizeLabel: run.tradeSizeLabel,
            outerDiameterOrWidthMeters: run.kind == .cylinder ? run.diameterMeters : run.widthMeters,
            heightMeters: run.heightMeters,
            lengthMeters: run.lengthMeters,
            centerlineAFFMeters: run.centerlineElevationAFFMeters,
            bottomElevationAFFMeters: run.bottomElevationAFFMeters,
            material: material,
            status: .existing
        )
        return IFCBIMProfile(
            schemaTarget: .ifc4,
            globalId: IFCGlobalID.encode(uuid: run.id),
            ifcEntity: mapping.entity,
            ifc2x3FallbackEntity: mapping.fallback2x3,
            predefinedType: mapping.defaultPredefined,
            tag: mark,
            objectType: params.revitObjectType,
            spatialContainerBuilding: jobsite.projectName.isEmpty ? "Building 1" : jobsite.projectName,
            spatialContainerStorey: jobsite.buildingLevel.isEmpty ? "Level 1" : jobsite.buildingLevel,
            spatialContainerZone: jobsite.roomZone,
            mep: params,
            apsReadiness: APSAutomationReadiness.makeDefault(for: run.semanticClass)
        )
    }

    public static func makeForPenetration(
        _ pen: Penetration3D,
        sequenceIndex: Int,
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) -> IFCBIMProfile {
        let mapping = ifcEntityMapping(for: .penetration)
        let mark = String(format: "%@-%02d", mapping.markPrefix, max(1, sequenceIndex))
        let h = pen.openingHeightMeters ?? pen.openingDiameterOrWidthMeters
        let params = IFCOpeningParameters(
            familyName: "Wall Penetration",
            typeName: pen.openingHeightMeters == nil ? "Round Sleeve" : "Rectangular Opening",
            hostWallName: pen.hostPlaneName,
            widthMeters: pen.openingDiameterOrWidthMeters,
            heightMeters: h,
            sillHeightAFFMeters: pen.elevationAFFMeters.map { $0 - h * 0.5 },
            headerHeightAFFMeters: pen.elevationAFFMeters.map { $0 + h * 0.5 },
            nearestCornerOffsetMeters: pen.nearestCornerOffsetMeters,
            isPenetration: true,
            status: .existing
        )
        return IFCBIMProfile(
            schemaTarget: .ifc4,
            globalId: IFCGlobalID.encode(uuid: pen.id),
            ifcEntity: mapping.entity,
            ifc2x3FallbackEntity: mapping.fallback2x3,
            predefinedType: mapping.defaultPredefined,
            tag: mark,
            objectType: params.revitObjectType,
            spatialContainerBuilding: jobsite.projectName.isEmpty ? "Building 1" : jobsite.projectName,
            spatialContainerStorey: jobsite.buildingLevel.isEmpty ? "Level 1" : jobsite.buildingLevel,
            spatialContainerZone: jobsite.roomZone,
            opening: params,
            apsReadiness: APSAutomationReadiness.makeDefault(for: .penetration)
        )
    }

    public mutating func reclassify(
        to newClass: SemanticClass,
        planeSummary: PlanarObjectSummary?,
        jobsite: JobsiteMetadata,
        floorElevationY: Float?
    ) {
        let fresh = IFCBIMProfile.makeDefault(
            context: BuildContext(
                groupID: UUID(),
                semanticClass: newClass,
                sequenceIndex: 1,
                planeSummary: planeSummary,
                jobsite: jobsite,
                floorElevationY: floorElevationY,
                flatnessRMSMeters: scanFlatnessRMSMeters
            )
        )
        ifcEntity = fresh.ifcEntity
        ifc2x3FallbackEntity = fresh.ifc2x3FallbackEntity
        predefinedType = fresh.predefinedType
        objectType = fresh.objectType
        wallCommon = fresh.wallCommon
        wallQuantities = fresh.wallQuantities
        revitWall = fresh.revitWall
        slabCovering = fresh.slabCovering
        scanPlumbDeviationDegrees = fresh.scanPlumbDeviationDegrees
        apsReadiness = APSAutomationReadiness(
            authoringIntent: apsReadiness.authoringIntent,
            infillStatus: apsReadiness.infillStatus,
            fieldsNeedingInfill: APSAutomationReadiness.suggestedInfillFields(for: newClass),
            automationNotes: apsReadiness.automationNotes
        )
    }

    public mutating func applyAssemblyPreset(_ preset: RevitWallAssemblyPreset) {
        predefinedType = preset.predefinedType.rawValue
        objectType = "\(preset.familyName):\(preset.typeName)"
        if var revit = revitWall {
            revit.familyName = preset.familyName
            revit.typeName = preset.typeName
            revit.nominalThicknessMeters = preset.nominalThicknessMeters
            revit.structuralMaterial = preset.structuralMaterial
            revitWall = revit
        }
        if var common = wallCommon {
            common.reference = objectType
            common.isExternal = preset.isExternal
            common.loadBearing = preset.loadBearing
            if !preset.fireRating.isEmpty {
                common.fireRating = preset.fireRating
            }
            wallCommon = common
        }
    }

    /// Applies a user-authored reusable `CustomAssemblyArchetype` across any BIM discipline.
    public mutating func applyCustomArchetype(_ archetype: CustomAssemblyArchetype) {
        if !archetype.ifcEntity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ifcEntity = archetype.ifcEntity
        }
        if !archetype.predefinedType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            predefinedType = archetype.predefinedType
        }
        objectType = archetype.objectTypeLabel
        let fam = archetype.familyName.isEmpty ? archetype.semanticClass.title : archetype.familyName
        let typ = archetype.typeName.isEmpty ? archetype.name : archetype.typeName

        switch archetype.semanticClass {
        case .wall:
            var revit = revitWall ?? RevitWallParameters(mark: tag)
            revit.familyName = fam
            revit.typeName = typ
            revit.nominalThicknessMeters = archetype.nominalThicknessMeters
            if !archetype.material.isEmpty { revit.structuralMaterial = archetype.material }
            revitWall = revit

            var common = wallCommon ?? PsetWallCommon(reference: objectType)
            common.reference = objectType
            common.isExternal = archetype.isExternal
            common.loadBearing = archetype.loadBearing
            if !archetype.fireRating.isEmpty { common.fireRating = archetype.fireRating }
            wallCommon = common

        case .floor, .ceiling, .roof:
            var slab = slabCovering ?? IFCSlabCoveringParameters(
                familyName: fam,
                typeName: typ,
                nominalThicknessMeters: archetype.nominalThicknessMeters,
                areaSquareMeters: 0
            )
            slab.familyName = fam
            slab.typeName = typ
            slab.nominalThicknessMeters = archetype.nominalThicknessMeters
            slab.isExternal = archetype.isExternal
            slab.loadBearing = archetype.loadBearing
            if !archetype.material.isEmpty { slab.finishMaterial = archetype.material }
            slabCovering = slab

        case .door, .window, .penetration:
            var op = opening ?? IFCOpeningParameters(
                familyName: fam,
                typeName: typ,
                hostWallName: "",
                widthMeters: 0,
                heightMeters: 0
            )
            op.familyName = fam
            op.typeName = typ
            if !archetype.fireRating.isEmpty { op.fireRating = archetype.fireRating }
            opening = op

        case .pipe, .duct, .conduit, .pipeFitting, .ductFitting:
            var m = mep ?? IFCMEPParameters(
                systemClassification: archetype.semanticClass.title,
                familyName: fam,
                typeName: typ,
                nominalSizeLabel: "",
                outerDiameterOrWidthMeters: 0,
                heightMeters: 0,
                lengthMeters: 0
            )
            m.familyName = fam
            m.typeName = typ
            if !archetype.material.isEmpty { m.material = archetype.material }
            mep = m

        default:
            break
        }
    }

    public mutating func refreshWallQuantities(
        from summary: PlanarObjectSummary?,
        deductedOpeningAreaSqM: Float
    ) {
        guard let summary, let revit = revitWall else { return }
        objectType = revit.revitObjectType
        if var common = wallCommon {
            common.reference = objectType
            wallCommon = common
        }
        wallQuantities = QtoWallBaseQuantities.compute(
            lengthMeters: summary.widthMeters,
            heightMeters: summary.heightMeters,
            widthMeters: revit.nominalThicknessMeters,
            scannedSlabDepthMeters: summary.depthThicknessMeters,
            deductedOpeningAreaSqM: deductedOpeningAreaSqM
        )
    }

    /// Dynamically evaluates which required IFC / Revit attributes are still blank or flagged for completion.
    public func missingDataHints(for semanticClass: SemanticClass) -> [BIMMissingDataHint] {
        var hints: [BIMMissingDataHint] = []

        func check(_ value: String?, fieldName: String, category: String, rejecting rejected: Set<String> = []) {
            let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || rejected.contains(trimmed) {
                hints.append(BIMMissingDataHint(fieldName: fieldName, category: category))
            }
        }

        // Common IFC hierarchy & type
        check(objectType, fieldName: "ObjectType (Family:Type)", category: "Common")
        check(spatialContainerStorey, fieldName: "Level (IfcBuildingStorey)", category: "Common")
        check(spatialContainerZone, fieldName: "Zone / Room", category: "Common")

        // Discipline-specific rules
        switch semanticClass {
        case .wall:
            check(revitWall?.typeName, fieldName: "Revit Wall Type", category: "Wall")
            check(wallCommon?.fireRating, fieldName: "Fire Rating", category: "Wall")
            check(revitWall?.structuralMaterial, fieldName: "Structural Material", category: "Wall", rejecting: ["Default Wall"])
        case .floor, .ceiling:
            check(slabCovering?.typeName, fieldName: "Slab / Ceiling Type", category: semanticClass.title)
            check(slabCovering?.finishMaterial, fieldName: "Finish Material", category: semanticClass.title)
        case .door, .window:
            check(opening?.typeName, fieldName: "Door / Window Type", category: semanticClass.title)
            check(opening?.specNotes, fieldName: "Hardware / Glazing Spec", category: semanticClass.title)
            check(opening?.fireRating, fieldName: "Fire Rating", category: semanticClass.title)
        case .penetration:
            check(opening?.fireRating, fieldName: "Fire Rating / UL Assembly", category: "Penetration")
            check(opening?.sleeveSpec, fieldName: "Sleeve / Firestop Spec", category: "Penetration")
        case .pipe, .duct, .conduit:
            check(mep?.systemClassification, fieldName: "System Classification", category: "MEP", rejecting: ["MEP"])
            check(mep?.material, fieldName: "MEP Material", category: "MEP")
            check(mep?.typeName, fieldName: "MEP Type / Schedule", category: "MEP")
        default:
            break
        }

        // Append custom user-flagged missing reminders
        let existingNames = Set(hints.map { $0.fieldName.lowercased() })
        for custom in apsReadiness.fieldsNeedingInfill {
            let trimmed = custom.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !existingNames.contains(trimmed.lowercased()) {
                hints.append(BIMMissingDataHint(fieldName: trimmed, category: "Custom", isCustomNote: true))
            }
        }
        return hints
    }

    public func hasAllRequiredFieldsFilled(for semanticClass: SemanticClass) -> Bool {
        missingDataHints(for: semanticClass).filter { !$0.isCustomNote }.isEmpty
    }
}
