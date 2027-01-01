import Foundation

/// Hardware sensing tier determining direct capture vs. 3rd-party import & IFC authoring role.
public enum DeviceCaptureCapability: String, Sendable {
    case lidarDualSensor = "LiDAR + 12MP RGB"
    case cameraPhotogrammetryOnly = "Camera + BIM Authoring (No LiDAR)"
    case simulatorDemo = "Simulator QA/QC Mode"

    public var supportsDirectLiDAR: Bool {
        self == .lidarDualSensor
    }

    public var subtitleSummary: String {
        switch self {
        case .lidarDualSensor:
            "Direct LiDAR depth + RGB capture, IFC data authoring & export"
        case .cameraPhotogrammetryOnly:
            "Ideal for 3rd-party LAS/E57/PTS/RCP review, IFC schema templates & bulk data authoring"
        case .simulatorDemo:
            "Synthetic QA/QC scans, IFC authoring, bulk editing & export validation"
        }
    }
}

/// One-tap AEC field capture profiles balancing voxel detail, range, and handset thermal/memory headroom.
public enum CaptureProfile: String, CaseIterable, Identifiable, Codable, Sendable {
    case detailMEP = "Detail / MEP (1 cm)"
    case standardRoom = "Standard Room (2 cm)"
    case largeSpace = "Large Space (4 cm)"
    case custom = "Custom"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .detailMEP: "MEP 1cm"
        case .standardRoom: "Room 2cm"
        case .largeSpace: "Large 4cm"
        case .custom: "Custom"
        }
    }

    public var subtitle: String {
        switch self {
        case .detailMEP: "Pipes, conduits, manifolds & tight close-ups (3.0 m max)"
        case .standardRoom: "Architectural rooms, walls, doors & punch lists (4.5 m max)"
        case .largeSpace: "Corridors, warehouses & floorplate walks (5.0 m max)"
        case .custom: "Manual voxel, depth, and filter settings"
        }
    }

    public func makeConfiguration(pointBudgetLimit: Int = 600_000) -> CaptureConfiguration {
        switch self {
        case .detailMEP:
            CaptureConfiguration(
                profile: .detailMEP,
                voxelSizeMeters: 0.01,
                minimumConfidence: .medium,
                minDepthMeters: 0.22,
                maxDepthMeters: 3.0,
                useSmoothedDepth: true,
                pixelStride: 1,
                autoShutterDistanceMeters: 1.2,
                pointBudgetLimit: pointBudgetLimit,
                maxGrazingAngleDegrees: 72.0,
                rawSmoothMaxDeltaMeters: 0.03,
                rawSmoothRelativeRatio: 0.02,
                sensorRimBorderFraction: 0.06
            )
        case .standardRoom:
            CaptureConfiguration(
                profile: .standardRoom,
                voxelSizeMeters: 0.02,
                minimumConfidence: .medium,
                minDepthMeters: 0.25,
                maxDepthMeters: 4.5,
                useSmoothedDepth: true,
                pixelStride: 2,
                autoShutterDistanceMeters: 1.5,
                pointBudgetLimit: pointBudgetLimit,
                maxGrazingAngleDegrees: 75.0,
                rawSmoothMaxDeltaMeters: 0.04,
                rawSmoothRelativeRatio: 0.025,
                sensorRimBorderFraction: 0.06
            )
        case .largeSpace:
            CaptureConfiguration(
                profile: .largeSpace,
                voxelSizeMeters: 0.04,
                minimumConfidence: .medium,
                minDepthMeters: 0.30,
                maxDepthMeters: 5.0,
                useSmoothedDepth: true,
                pixelStride: 2,
                autoShutterDistanceMeters: 2.2,
                pointBudgetLimit: pointBudgetLimit,
                maxGrazingAngleDegrees: 77.0,
                rawSmoothMaxDeltaMeters: 0.06,
                rawSmoothRelativeRatio: 0.03,
                sensorRimBorderFraction: 0.04
            )
        case .custom:
            CaptureConfiguration(profile: .custom, pointBudgetLimit: pointBudgetLimit)
        }
    }
}

public struct CaptureConfiguration: Equatable, Codable, Sendable {
    public var profile: CaptureProfile
    public var voxelSizeMeters: Float
    public var minimumConfidence: ConfidenceLevel
    public var minDepthMeters: Float
    public var maxDepthMeters: Float
    public var useSmoothedDepth: Bool
    public var pixelStride: Int

    // #1 Sharpness gates
    public var enableVelocityGate: Bool
    public var maxLinearSpeedMetersPerSec: Float
    public var maxAngularSpeedDegPerSec: Float
    public var enablePoseDeltaGate: Bool
    public var minPoseTranslationMeters: Float
    public var minPoseRotationDegrees: Float
    public var steadyHeartbeatSeconds: Double
    public var enableFlyingPixelFilter: Bool
    public var flyingPixelMaxGradientMeters: Float
    public var flyingPixelRelativeRatio: Float

    // #2 & #3 Field intelligence
    public var useGravityAndHeading: Bool
    public var enableSceneMeshOverlay: Bool
    public var autoShutterEnabled: Bool
    public var autoShutterDistanceMeters: Float
    public var lowLightThresholdLumens: Double
    public var pointBudgetLimit: Int

    // Dynamic Hygiene, Mesh & Multi-Modal Priors
    public var enableDynamicHygiene: Bool
    public var enableAdaptiveWallCoarsening: Bool
    public var enableRoomPlanHybrid: Bool
    public var lockWhiteBalanceDuringScan: Bool
    public var enableVisionVisualPriors: Bool

    // Phase B Physics-Grade Capture Hygiene Gates
    public var enableGrazingAngleGate: Bool
    public var maxGrazingAngleDegrees: Float
    public var enableRawSmoothDisagreementGate: Bool
    public var rawSmoothMaxDeltaMeters: Float
    public var rawSmoothRelativeRatio: Float
    public var enableSensorRimMask: Bool
    public var sensorRimBorderFraction: Float
    public var enableHuberSurfelFusion: Bool
    public var autoStitchSubmapsOnFinish: Bool

    public var minCosIncidence: Float {
        cos(max(30.0, min(88.0, maxGrazingAngleDegrees)) * .pi / 180.0)
    }

    public init(
        profile: CaptureProfile = .standardRoom,
        voxelSizeMeters: Float = 0.02,
        minimumConfidence: ConfidenceLevel = .medium,
        minDepthMeters: Float = 0.25,
        maxDepthMeters: Float = 4.5,
        useSmoothedDepth: Bool = true,
        pixelStride: Int = 2,
        enableVelocityGate: Bool = true,
        maxLinearSpeedMetersPerSec: Float = 1.0,
        maxAngularSpeedDegPerSec: Float = 75.0,
        enablePoseDeltaGate: Bool = true,
        minPoseTranslationMeters: Float = 0.06,
        minPoseRotationDegrees: Float = 3.5,
        steadyHeartbeatSeconds: Double = 0.75,
        enableFlyingPixelFilter: Bool = true,
        flyingPixelMaxGradientMeters: Float = 0.08,
        flyingPixelRelativeRatio: Float = 0.06,
        useGravityAndHeading: Bool = true,
        enableSceneMeshOverlay: Bool = false,
        autoShutterEnabled: Bool = true,
        autoShutterDistanceMeters: Float = 1.5,
        lowLightThresholdLumens: Double = 300.0,
        pointBudgetLimit: Int = 600_000,
        enableDynamicHygiene: Bool = true,
        enableAdaptiveWallCoarsening: Bool = false,
        enableRoomPlanHybrid: Bool = false,
        lockWhiteBalanceDuringScan: Bool = true,
        enableVisionVisualPriors: Bool = true,
        enableGrazingAngleGate: Bool = true,
        maxGrazingAngleDegrees: Float = 75.0,
        enableRawSmoothDisagreementGate: Bool = true,
        rawSmoothMaxDeltaMeters: Float = 0.04,
        rawSmoothRelativeRatio: Float = 0.025,
        enableSensorRimMask: Bool = true,
        sensorRimBorderFraction: Float = 0.06,
        enableHuberSurfelFusion: Bool = true,
        autoStitchSubmapsOnFinish: Bool = false
    ) {
        self.profile = profile
        self.voxelSizeMeters = voxelSizeMeters
        self.minimumConfidence = minimumConfidence
        self.minDepthMeters = minDepthMeters
        self.maxDepthMeters = maxDepthMeters
        self.useSmoothedDepth = useSmoothedDepth
        self.pixelStride = max(1, pixelStride)
        self.enableVelocityGate = enableVelocityGate
        self.maxLinearSpeedMetersPerSec = maxLinearSpeedMetersPerSec
        self.maxAngularSpeedDegPerSec = maxAngularSpeedDegPerSec
        self.enablePoseDeltaGate = enablePoseDeltaGate
        self.minPoseTranslationMeters = minPoseTranslationMeters
        self.minPoseRotationDegrees = minPoseRotationDegrees
        self.steadyHeartbeatSeconds = steadyHeartbeatSeconds
        self.enableFlyingPixelFilter = enableFlyingPixelFilter
        self.flyingPixelMaxGradientMeters = flyingPixelMaxGradientMeters
        self.flyingPixelRelativeRatio = flyingPixelRelativeRatio
        self.useGravityAndHeading = useGravityAndHeading
        self.enableSceneMeshOverlay = enableSceneMeshOverlay
        self.autoShutterEnabled = autoShutterEnabled
        self.autoShutterDistanceMeters = autoShutterDistanceMeters
        self.lowLightThresholdLumens = lowLightThresholdLumens
        self.pointBudgetLimit = max(10000, pointBudgetLimit)
        self.enableDynamicHygiene = enableDynamicHygiene
        self.enableAdaptiveWallCoarsening = enableAdaptiveWallCoarsening
        self.enableRoomPlanHybrid = enableRoomPlanHybrid
        self.lockWhiteBalanceDuringScan = lockWhiteBalanceDuringScan
        self.enableVisionVisualPriors = enableVisionVisualPriors
        self.enableGrazingAngleGate = enableGrazingAngleGate
        self.maxGrazingAngleDegrees = maxGrazingAngleDegrees
        self.enableRawSmoothDisagreementGate = enableRawSmoothDisagreementGate
        self.rawSmoothMaxDeltaMeters = rawSmoothMaxDeltaMeters
        self.rawSmoothRelativeRatio = rawSmoothRelativeRatio
        self.enableSensorRimMask = enableSensorRimMask
        self.sensorRimBorderFraction = sensorRimBorderFraction
        self.enableHuberSurfelFusion = enableHuberSurfelFusion
        self.autoStitchSubmapsOnFinish = autoStitchSubmapsOnFinish
    }

    public static let availableVoxelSizes: [Float] = [0.01, 0.02, 0.03, 0.04, 0.05]

    public static func recommendedPointBudget(isPad: Bool) -> Int {
        isPad ? 1_200_000 : 600_000
    }
}
