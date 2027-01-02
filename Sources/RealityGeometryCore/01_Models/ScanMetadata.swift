import Foundation

public enum AECTrade: String, CaseIterable, Identifiable, Codable, Sendable {
    case general = "General / Existing Conditions"
    case architectural = "Architectural"
    case mechanical = "Mechanical (HVAC)"
    case electrical = "Electrical"
    case plumbing = "Plumbing / Fire"
    case structural = "Structural"
    case punchList = "Punch List / QA"

    public var id: String { rawValue }

    public var shortBadge: String {
        switch self {
        case .general: "AEC"
        case .architectural: "ARCH"
        case .mechanical: "MECH"
        case .electrical: "ELEC"
        case .plumbing: "PLMB"
        case .structural: "STRUC"
        case .punchList: "PUNCH"
        }
    }
}

/// Aligns the field capture directly with an Autodesk Forma Data Management project,
/// Revit Cloud Worksharing model, and AEC Data Model sync pipeline.
public struct FormaProjectContext: Codable, Equatable, Hashable, Sendable {
    public var formaProjectName: String
    public var formaHubOrAccount: String
    public var revitCloudModelName: String
    public var revitWorksetName: String
    public var aecDataModelSyncEnabled: Bool

    public init(
        formaProjectName: String = "",
        formaHubOrAccount: String = "",
        revitCloudModelName: String = "",
        revitWorksetName: String = "Existing Conditions - Field Capture",
        aecDataModelSyncEnabled: Bool = true
    ) {
        self.formaProjectName = formaProjectName
        self.formaHubOrAccount = formaHubOrAccount
        self.revitCloudModelName = revitCloudModelName
        self.revitWorksetName = revitWorksetName
        self.aecDataModelSyncEnabled = aecDataModelSyncEnabled
    }
}

public struct JobsiteMetadata: Codable, Equatable, Hashable, Sendable {
    public var projectName: String
    public var buildingLevel: String
    public var roomZone: String
    public var trade: AECTrade
    public var fieldNotes: String
    public var formaContext: FormaProjectContext?

    public init(
        projectName: String = "",
        buildingLevel: String = "",
        roomZone: String = "",
        trade: AECTrade = .general,
        fieldNotes: String = "",
        formaContext: FormaProjectContext? = nil
    ) {
        self.projectName = projectName
        self.buildingLevel = buildingLevel
        self.roomZone = roomZone
        self.trade = trade
        self.fieldNotes = fieldNotes
        self.formaContext = formaContext
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        projectName = try c.decodeIfPresent(String.self, forKey: .projectName) ?? ""
        buildingLevel = try c.decodeIfPresent(String.self, forKey: .buildingLevel) ?? ""
        roomZone = try c.decodeIfPresent(String.self, forKey: .roomZone) ?? ""
        trade = try c.decodeIfPresent(AECTrade.self, forKey: .trade) ?? .general
        fieldNotes = try c.decodeIfPresent(String.self, forKey: .fieldNotes) ?? ""
        formaContext = try c.decodeIfPresent(FormaProjectContext.self, forKey: .formaContext)
    }

    public var locationSummary: String {
        [projectName, buildingLevel, roomZone]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " • ")
    }
}

public enum CaptureLightingQuality: String, Codable, CaseIterable, Sendable {
    case optimal = "Optimal RGB + LiDAR"
    case mixedLowLight = "Mixed Low-Light (Partial Untextured)"
    case lowLightUntextured = "Low-Light — Unstructured RGB (No Textured Mesh)"
}

/// Persisted QA summary describing capture conditions, filtering stats, and textured-mesh eligibility.
public struct CaptureQualitySummary: Codable, Equatable, Hashable, Sendable {
    public var lightingQuality: CaptureLightingQuality
    public var isTexturedMeshEligible: Bool
    public var minAmbientIntensityLumens: Double?
    public var averageAmbientIntensityLumens: Double?
    public var lowLightFrameRatio: Double
    public var captureProfileName: String
    public var usedGravityAndHeading: Bool
    public var flyingPixelsRejectedCount: Int
    public var velocityFramesSkippedCount: Int
    public var poseDeltaFramesSkippedCount: Int
    public var reachedPointBudgetLimit: Bool
    public var peakThermalState: String
    public var rayCarvedVoxelCount: Int?
    public var loopClosureUpdatesCount: Int?
    public var usedAdaptiveWallCoarsening: Bool?
    public var capturedMeshTriangleCount: Int?
    public var capturedRoomPlanObjectCount: Int?
    public var grazingPixelsRejectedCount: Int?
    public var temporalLagRejectedCount: Int?
    public var rimMaskedPixelsCount: Int?
    public var huberBackfaceRejectedCount: Int?
    public var submapStitchBeforeRMSmm: Float?
    public var submapStitchAfterRMSmm: Float?
    public var hasLiDARDetailPass: Bool?

    public var isEnvelopePlusMEP: Bool {
        (capturedRoomPlanObjectCount ?? 0) > 0 && hasLiDARDetailPass == true
    }

    public var isRoomPlanEnvelopeOnly: Bool {
        (capturedRoomPlanObjectCount ?? 0) > 0 &&
            hasLiDARDetailPass != true &&
            captureProfileName == "RoomPlan Pass"
    }

    public init(
        lightingQuality: CaptureLightingQuality = .optimal,
        isTexturedMeshEligible: Bool? = nil,
        minAmbientIntensityLumens: Double? = nil,
        averageAmbientIntensityLumens: Double? = nil,
        lowLightFrameRatio: Double = 0,
        captureProfileName: String = CaptureProfile.standardRoom.rawValue,
        usedGravityAndHeading: Bool = false,
        flyingPixelsRejectedCount: Int = 0,
        velocityFramesSkippedCount: Int = 0,
        poseDeltaFramesSkippedCount: Int = 0,
        reachedPointBudgetLimit: Bool = false,
        peakThermalState: String = "Nominal",
        rayCarvedVoxelCount: Int? = nil,
        loopClosureUpdatesCount: Int? = nil,
        usedAdaptiveWallCoarsening: Bool? = nil,
        capturedMeshTriangleCount: Int? = nil,
        capturedRoomPlanObjectCount: Int? = nil,
        grazingPixelsRejectedCount: Int? = nil,
        temporalLagRejectedCount: Int? = nil,
        rimMaskedPixelsCount: Int? = nil,
        huberBackfaceRejectedCount: Int? = nil,
        submapStitchBeforeRMSmm: Float? = nil,
        submapStitchAfterRMSmm: Float? = nil,
        hasLiDARDetailPass: Bool? = nil
    ) {
        self.lightingQuality = lightingQuality
        self.isTexturedMeshEligible = isTexturedMeshEligible ?? (lightingQuality == .optimal)
        self.minAmbientIntensityLumens = minAmbientIntensityLumens
        self.averageAmbientIntensityLumens = averageAmbientIntensityLumens
        self.lowLightFrameRatio = lowLightFrameRatio
        self.captureProfileName = captureProfileName
        self.usedGravityAndHeading = usedGravityAndHeading
        self.flyingPixelsRejectedCount = flyingPixelsRejectedCount
        self.velocityFramesSkippedCount = velocityFramesSkippedCount
        self.poseDeltaFramesSkippedCount = poseDeltaFramesSkippedCount
        self.reachedPointBudgetLimit = reachedPointBudgetLimit
        self.peakThermalState = peakThermalState
        self.rayCarvedVoxelCount = rayCarvedVoxelCount
        self.loopClosureUpdatesCount = loopClosureUpdatesCount
        self.usedAdaptiveWallCoarsening = usedAdaptiveWallCoarsening
        self.capturedMeshTriangleCount = capturedMeshTriangleCount
        self.capturedRoomPlanObjectCount = capturedRoomPlanObjectCount
        self.grazingPixelsRejectedCount = grazingPixelsRejectedCount
        self.temporalLagRejectedCount = temporalLagRejectedCount
        self.rimMaskedPixelsCount = rimMaskedPixelsCount
        self.huberBackfaceRejectedCount = huberBackfaceRejectedCount
        self.submapStitchBeforeRMSmm = submapStitchBeforeRMSmm
        self.submapStitchAfterRMSmm = submapStitchAfterRMSmm
        self.hasLiDARDetailPass = hasLiDARDetailPass
    }
}

public enum AECUnitFormatter {
    public static func length(_ meters: Float, system: MeasurementUnitSystem) -> String {
        Measurement3D.formatDistance(meters: meters, unitSystem: system)
    }

    public static func area(_ squareMeters: Float, system: MeasurementUnitSystem) -> String {
        switch system {
        case .metric:
            String(format: "%.2f m²", squareMeters)
        case .imperial:
            String(format: "%.1f ft²", squareMeters * 10.7639104)
        }
    }

    public static func smallDimension(_ meters: Float, system: MeasurementUnitSystem) -> String {
        switch system {
        case .metric:
            String(format: "%.1f cm", meters * 100.0)
        case .imperial:
            String(format: "%.2f\"", meters * 39.3700787)
        }
    }

    public static func dimensions3D(_ size: SIMD3<Float>, system: MeasurementUnitSystem) -> String {
        switch system {
        case .metric:
            String(format: "%.1f × %.1f × %.1f m", size.x, size.z, size.y)
        case .imperial:
            String(
                format: "%.1f × %.1f × %.1f ft",
                size.x * 3.2808399,
                size.z * 3.2808399,
                size.y * 3.2808399
            )
        }
    }

    /// Maps an outer diameter in meters to the closest standard US AEC pipe/conduit trade size.
    public static func standardTradeDiameter(meters: Float) -> String {
        let inches = meters * 39.3700787
        let sizes: [(odInches: Float, label: String)] = [
            (0.706, "1/2\""),
            (0.922, "3/4\""),
            (1.163, "1\""),
            (1.510, "1-1/4\""),
            (1.740, "1-1/2\""),
            (2.197, "2\""),
            (2.875, "2-1/2\""),
            (3.500, "3\""),
            (4.500, "4\""),
            (6.625, "6\""),
            (8.625, "8\""),
        ]
        guard let closest = sizes.min(by: { abs($0.odInches - inches) < abs($1.odInches - inches) }) else {
            return String(format: "%.1f\" OD", inches)
        }
        return closest.label
    }
}

public struct ScanMetadata: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var createdAt: Date
    public var updatedAt: Date
    public var deviceModel: String
    public var isSimulated: Bool
    public var voxelSizeMeters: Float
    public var rawPointCount: Int
    public var editedPointCount: Int
    public var bounds: BoundingBox3D
    public var coordinateSystem: String
    public var spatialReference: SpatialReferenceSystem
    public var jobsite: JobsiteMetadata
    public var captureQuality: CaptureQualitySummary?

    public init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deviceModel: String = "iOS Device",
        isSimulated: Bool = false,
        voxelSizeMeters: Float = 0.02,
        rawPointCount: Int,
        editedPointCount: Int? = nil,
        bounds: BoundingBox3D,
        coordinateSystem: String = "ARKit-Y-Up-RightHanded-Meters",
        spatialReference: SpatialReferenceSystem? = nil,
        jobsite: JobsiteMetadata = JobsiteMetadata(),
        captureQuality: CaptureQualitySummary? = nil
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deviceModel = deviceModel
        self.isSimulated = isSimulated
        self.voxelSizeMeters = voxelSizeMeters
        self.rawPointCount = rawPointCount
        self.editedPointCount = editedPointCount ?? rawPointCount
        self.bounds = bounds
        self.coordinateSystem = coordinateSystem
        self.spatialReference = spatialReference ?? .localEngineeringDefault(scanName: "\(name) Local Grid")
        self.jobsite = jobsite
        self.captureQuality = captureQuality
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, createdAt, updatedAt, deviceModel, isSimulated
        case voxelSizeMeters, rawPointCount, editedPointCount, bounds, coordinateSystem, spatialReference, jobsite, captureQuality
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        deviceModel = try c.decode(String.self, forKey: .deviceModel)
        isSimulated = try c.decode(Bool.self, forKey: .isSimulated)
        voxelSizeMeters = try c.decode(Float.self, forKey: .voxelSizeMeters)
        rawPointCount = try c.decode(Int.self, forKey: .rawPointCount)
        editedPointCount = try c.decode(Int.self, forKey: .editedPointCount)
        bounds = try c.decode(BoundingBox3D.self, forKey: .bounds)
        coordinateSystem = try c.decode(String.self, forKey: .coordinateSystem)
        spatialReference = try c.decodeIfPresent(SpatialReferenceSystem.self, forKey: .spatialReference)
            ?? .localEngineeringDefault(scanName: "\(name) Local Grid")
        jobsite = (try? c.decode(JobsiteMetadata.self, forKey: .jobsite)) ?? JobsiteMetadata()
        captureQuality = try c.decodeIfPresent(CaptureQualitySummary.self, forKey: .captureQuality)
    }

    public var dimensionsSummary: String {
        AECUnitFormatter.dimensions3D(bounds.size, system: .metric)
    }

    public func dimensionsSummary(unitSystem: MeasurementUnitSystem) -> String {
        AECUnitFormatter.dimensions3D(bounds.size, system: unitSystem)
    }
}
