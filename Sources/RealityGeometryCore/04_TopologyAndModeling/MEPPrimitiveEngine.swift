import Foundation
import simd

public enum MEPRunKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case cylinder
    case rectangularDuct

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cylinder: "Pipe / Conduit"
        case .rectangularDuct: "Rectangular Duct"
        }
    }
}

public struct MEPRunPrimitive3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var semanticClass: SemanticClass
    public var kind: MEPRunKind
    public var startX: Float
    public var startY: Float
    public var startZ: Float
    public var endX: Float
    public var endY: Float
    public var endZ: Float
    public var axisX: Float
    public var axisY: Float
    public var axisZ: Float
    public var radiusMeters: Float
    public var widthMeters: Float
    public var heightMeters: Float
    public var centerlineElevationAFFMeters: Float?
    public var bottomElevationAFFMeters: Float?
    public var pointCount: Int
    public var tradeSizeLabel: String
    public var bimProfile: IFCBIMProfile?

    public init(
        id: UUID = UUID(),
        name: String,
        semanticClass: SemanticClass,
        kind: MEPRunKind,
        start: SIMD3<Float>,
        end: SIMD3<Float>,
        axis: SIMD3<Float>,
        radiusMeters: Float,
        widthMeters: Float,
        heightMeters: Float,
        centerlineElevationAFFMeters: Float?,
        bottomElevationAFFMeters: Float?,
        pointCount: Int,
        tradeSizeLabel: String,
        bimProfile: IFCBIMProfile? = nil
    ) {
        self.id = id
        self.name = name
        self.semanticClass = semanticClass
        self.kind = kind
        startX = start.x
        startY = start.y
        startZ = start.z
        endX = end.x
        endY = end.y
        endZ = end.z
        axisX = axis.x
        axisY = axis.y
        axisZ = axis.z
        self.radiusMeters = radiusMeters
        self.widthMeters = widthMeters
        self.heightMeters = heightMeters
        self.centerlineElevationAFFMeters = centerlineElevationAFFMeters
        self.bottomElevationAFFMeters = bottomElevationAFFMeters
        self.pointCount = pointCount
        self.tradeSizeLabel = tradeSizeLabel
        self.bimProfile = bimProfile
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        semanticClass = try c.decode(SemanticClass.self, forKey: .semanticClass)
        kind = try c.decode(MEPRunKind.self, forKey: .kind)
        startX = try c.decode(Float.self, forKey: .startX)
        startY = try c.decode(Float.self, forKey: .startY)
        startZ = try c.decode(Float.self, forKey: .startZ)
        endX = try c.decode(Float.self, forKey: .endX)
        endY = try c.decode(Float.self, forKey: .endY)
        endZ = try c.decode(Float.self, forKey: .endZ)
        axisX = try c.decode(Float.self, forKey: .axisX)
        axisY = try c.decode(Float.self, forKey: .axisY)
        axisZ = try c.decode(Float.self, forKey: .axisZ)
        radiusMeters = try c.decode(Float.self, forKey: .radiusMeters)
        widthMeters = try c.decode(Float.self, forKey: .widthMeters)
        heightMeters = try c.decode(Float.self, forKey: .heightMeters)
        centerlineElevationAFFMeters = try c.decodeIfPresent(Float.self, forKey: .centerlineElevationAFFMeters)
        bottomElevationAFFMeters = try c.decodeIfPresent(Float.self, forKey: .bottomElevationAFFMeters)
        pointCount = try c.decode(Int.self, forKey: .pointCount)
        tradeSizeLabel = try c.decode(String.self, forKey: .tradeSizeLabel)
        bimProfile = try c.decodeIfPresent(IFCBIMProfile.self, forKey: .bimProfile)
    }

    public var start: SIMD3<Float> { SIMD3<Float>(startX, startY, startZ) }
    public var end: SIMD3<Float> { SIMD3<Float>(endX, endY, endZ) }
    public var axis: SIMD3<Float> { simd_normalize(SIMD3<Float>(axisX, axisY, axisZ)) }
    public var midpoint: SIMD3<Float> { (start + end) * 0.5 }
    public var lengthMeters: Float { simd_distance(start, end) }
    public var diameterMeters: Float { radiusMeters * 2.0 }

    public func fieldCallout(unitSystem: MeasurementUnitSystem) -> String {
        let len = AECUnitFormatter.length(lengthMeters, system: unitSystem)
        let sizeText = if kind == .cylinder {
            "\(tradeSizeLabel) (\(AECUnitFormatter.smallDimension(diameterMeters, system: unitSystem)) OD)"
        } else {
            "\(AECUnitFormatter.smallDimension(widthMeters, system: unitSystem)) × \(AECUnitFormatter.smallDimension(heightMeters, system: unitSystem))"
        }
        var parts = [sizeText, "L \(len)"]
        if let bod = bottomElevationAFFMeters {
            parts.append("\(kind == .cylinder ? "BOP" : "BOD") \(AECUnitFormatter.length(bod, system: unitSystem)) AFF")
        }
        if let cl = centerlineElevationAFFMeters, kind == .cylinder {
            parts.append("CL \(AECUnitFormatter.length(cl, system: unitSystem)) AFF")
        }
        return parts.joined(separator: " • ")
    }
}

public struct MEPBank3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var semanticClass: SemanticClass
    public var memberIDs: [UUID]
    public var memberNames: [String]
    public var averageOCSpacingMeters: Float
    public var minOCSpacingMeters: Float
    public var totalRackWidthMeters: Float
    public var averageElevationAFFMeters: Float?

    public init(
        id: UUID = UUID(),
        name: String,
        semanticClass: SemanticClass,
        memberIDs: [UUID],
        memberNames: [String],
        averageOCSpacingMeters: Float,
        minOCSpacingMeters: Float,
        totalRackWidthMeters: Float,
        averageElevationAFFMeters: Float?
    ) {
        self.id = id
        self.name = name
        self.semanticClass = semanticClass
        self.memberIDs = memberIDs
        self.memberNames = memberNames
        self.averageOCSpacingMeters = averageOCSpacingMeters
        self.minOCSpacingMeters = minOCSpacingMeters
        self.totalRackWidthMeters = totalRackWidthMeters
        self.averageElevationAFFMeters = averageElevationAFFMeters
    }

    public func fieldCallout(unitSystem: MeasurementUnitSystem) -> String {
        let oc = AECUnitFormatter.smallDimension(averageOCSpacingMeters, system: unitSystem)
        let rack = AECUnitFormatter.length(totalRackWidthMeters, system: unitSystem)
        var text = "\(memberIDs.count) parallel runs • \(oc) OC • Rack \(rack)"
        if let aff = averageElevationAFFMeters {
            text += " • CL \(AECUnitFormatter.length(aff, system: unitSystem)) AFF"
        }
        return text
    }
}

public struct Penetration3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var mepRunID: UUID
    public var mepRunName: String
    public var mepClass: SemanticClass
    public var hostPlaneName: String
    public var hostPlaneGroupID: UUID
    public var positionX: Float
    public var positionY: Float
    public var positionZ: Float
    public var hostNormalX: Float
    public var hostNormalY: Float
    public var hostNormalZ: Float
    public var openingDiameterOrWidthMeters: Float
    public var openingHeightMeters: Float?
    public var elevationAFFMeters: Float?
    public var nearestCornerOffsetMeters: Float?
    public var bimProfile: IFCBIMProfile?

    public var persistenceKey: String {
        "\(mepRunID.uuidString)::\(hostPlaneGroupID.uuidString)"
    }

    public init(
        id: UUID = UUID(),
        mepRunID: UUID,
        mepRunName: String,
        mepClass: SemanticClass,
        hostPlaneName: String,
        hostPlaneGroupID: UUID,
        position: SIMD3<Float>,
        hostNormal: SIMD3<Float>,
        openingDiameterOrWidthMeters: Float,
        openingHeightMeters: Float?,
        elevationAFFMeters: Float?,
        nearestCornerOffsetMeters: Float?,
        bimProfile: IFCBIMProfile? = nil
    ) {
        self.id = id
        self.mepRunID = mepRunID
        self.mepRunName = mepRunName
        self.mepClass = mepClass
        self.hostPlaneName = hostPlaneName
        self.hostPlaneGroupID = hostPlaneGroupID
        positionX = position.x
        positionY = position.y
        positionZ = position.z
        hostNormalX = hostNormal.x
        hostNormalY = hostNormal.y
        hostNormalZ = hostNormal.z
        self.openingDiameterOrWidthMeters = openingDiameterOrWidthMeters
        self.openingHeightMeters = openingHeightMeters
        self.elevationAFFMeters = elevationAFFMeters
        self.nearestCornerOffsetMeters = nearestCornerOffsetMeters
        self.bimProfile = bimProfile
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        mepRunID = try c.decode(UUID.self, forKey: .mepRunID)
        mepRunName = try c.decode(String.self, forKey: .mepRunName)
        mepClass = try c.decode(SemanticClass.self, forKey: .mepClass)
        hostPlaneName = try c.decode(String.self, forKey: .hostPlaneName)
        hostPlaneGroupID = try c.decode(UUID.self, forKey: .hostPlaneGroupID)
        positionX = try c.decode(Float.self, forKey: .positionX)
        positionY = try c.decode(Float.self, forKey: .positionY)
        positionZ = try c.decode(Float.self, forKey: .positionZ)
        hostNormalX = try c.decode(Float.self, forKey: .hostNormalX)
        hostNormalY = try c.decode(Float.self, forKey: .hostNormalY)
        hostNormalZ = try c.decode(Float.self, forKey: .hostNormalZ)
        openingDiameterOrWidthMeters = try c.decode(Float.self, forKey: .openingDiameterOrWidthMeters)
        openingHeightMeters = try c.decodeIfPresent(Float.self, forKey: .openingHeightMeters)
        elevationAFFMeters = try c.decodeIfPresent(Float.self, forKey: .elevationAFFMeters)
        nearestCornerOffsetMeters = try c.decodeIfPresent(Float.self, forKey: .nearestCornerOffsetMeters)
        bimProfile = try c.decodeIfPresent(IFCBIMProfile.self, forKey: .bimProfile)
    }

    public var position: SIMD3<Float> { SIMD3<Float>(positionX, positionY, positionZ) }
    public var hostNormal: SIMD3<Float> { SIMD3<Float>(hostNormalX, hostNormalY, hostNormalZ) }

    public func fieldCallout(unitSystem: MeasurementUnitSystem) -> String {
        let sizeStr = if let h = openingHeightMeters {
            "\(AECUnitFormatter.smallDimension(openingDiameterOrWidthMeters, system: unitSystem)) × \(AECUnitFormatter.smallDimension(h, system: unitSystem))"
        } else {
            "\(AECUnitFormatter.smallDimension(openingDiameterOrWidthMeters, system: unitSystem)) Ø"
        }
        var parts = ["\(hostPlaneName)", sizeStr]
        if let aff = elevationAFFMeters {
            parts.append("CL \(AECUnitFormatter.length(aff, system: unitSystem)) AFF")
        }
        if let corner = nearestCornerOffsetMeters {
            parts.append("\(AECUnitFormatter.length(corner, system: unitSystem)) from corner")
        }
        return parts.joined(separator: " • ")
    }
}

public enum MEPFitError: Error, LocalizedError, Sendable {
    case insufficientPoints(minimum: Int, actual: Int)
    case degenerateGeometry

    public var errorDescription: String? {
        switch self {
        case let .insufficientPoints(min, actual):
            "Need at least \(min) picked points along the MEP run (currently \(actual))."
        case .degenerateGeometry:
            "Picked points do not span a clear linear run. Spread picks along the length of the pipe, conduit, or duct."
        }
    }
}

/// Fits MEP cylinders (pipes, conduits) and rectangular ducts from sparse field picks,
/// clusters parallel banks with center-to-center spacing, and solves exact wall/slab penetrations.
public enum MEPPrimitiveEngine {
    /// Fits a cylindrical MEP run (Pipe or Conduit) using PCA run-axis extraction and Kåsa 2D circle fitting.
    public static func fitCylinder(
        pickedPoints: [SIMD3<Float>],
        in cloud: [PointVertex],
        semanticClass: SemanticClass = .pipe,
        name: String? = nil,
        floorElevationY: Float? = nil
    ) throws -> MEPRunPrimitive3D {
        guard pickedPoints.count >= 3 else {
            throw MEPFitError.insufficientPoints(minimum: 3, actual: pickedPoints.count)
        }

        let seedEigen = SpatialRelationshipEngine.computeEigenDecomposition(of: pickedPoints)
        let seedAxis = seedEigen.eigenvectors[2]
        let seedCenter = seedEigen.centroid

        // Verify linear spread
        let seedTs = pickedPoints.map { simd_dot($0 - seedCenter, seedAxis) }
        guard ((seedTs.max() ?? 0) - (seedTs.min() ?? 0)) >= 0.08 else {
            throw MEPFitError.degenerateGeometry
        }

        // Gather tight local surface points near the picked cylinder (prevents pulling in adjacent bank conduits!)
        let (seedU, seedV) = buildPerpendicularFrame(for: seedAxis)
        let initialSeedUV = pickedPoints.map { SIMD2<Float>(simd_dot($0 - seedCenter, seedU), simd_dot($0 - seedCenter, seedV)) }
        let initialSpreadR = initialSeedUV.map { simd_length($0) }.max() ?? 0.04
        let tightCorridorR = max(0.06, min(0.18, initialSpreadR + 0.045))

        let localPts = gatherCorridorPoints(
            cloud: cloud,
            origin: seedCenter,
            axis: seedAxis,
            tRange: ((seedTs.min() ?? 0) - 0.15) ... ((seedTs.max() ?? 0) + 0.15),
            maxRadius: tightCorridorR
        )
        let fitPool = localPts.count >= 12 ? localPts : pickedPoints

        // Refine run axis using tight single-run points
        let refinedEigen = SpatialRelationshipEngine.computeEigenDecomposition(of: fitPool)
        var axis = refinedEigen.eigenvectors[2]
        if simd_dot(axis, seedAxis) < 0 { axis = -axis }
        let origin = refinedEigen.centroid

        let (uAxis, vAxis) = buildPerpendicularFrame(for: axis)

        // Filter tighter radial cluster around the picked points' mean perpendicular position
        let seedUV = pickedPoints.map { p in
            SIMD2<Float>(simd_dot(p - origin, uAxis), simd_dot(p - origin, vAxis))
        }
        let approxCenterUV = seedUV.reduce(SIMD2<Float>.zero, +) / Float(seedUV.count)
        let seedSpreadR = seedUV.map { simd_distance($0, approxCenterUV) }.max() ?? 0.05
        let tubeSearchR = max(0.055, min(0.22, seedSpreadR + 0.045))

        // Collect all 1D-connected tube points along the full run length (including ends hitting walls!)
        var slicePoints: [SIMD3<Float>] = []
        var tValues: [Float] = []
        let pickMinT = pickedPoints.map { simd_dot($0 - origin, axis) }.min() ?? -0.5
        let pickMaxT = pickedPoints.map { simd_dot($0 - origin, axis) }.max() ?? 0.5

        for pt in cloud where pt.confidence >= 1 {
            let rel = pt.position - origin
            let t = simd_dot(rel, axis)
            guard t >= pickMinT - 3.0, t <= pickMaxT + 3.0 else { continue }
            let uv = SIMD2<Float>(simd_dot(rel, uAxis), simd_dot(rel, vAxis))
            if simd_distance(uv, approxCenterUV) <= tubeSearchR {
                slicePoints.append(pt.position)
                tValues.append(t)
            }
        }

        // Tighten cylinder cluster to exclude neighboring parallel conduits in a tight bank!
        let workingPts: [SIMD3<Float>]
        let workingTs: [Float]
        if slicePoints.count >= 12 {
            workingPts = slicePoints
            workingTs = tValues
        } else {
            workingPts = fitPool
            workingTs = fitPool.map { simd_dot($0 - origin, axis) }
        }

        // Fit 2D circle (center u,v + radius) on points inside the seed span using Kåsa least squares
        let coreUV = workingPts.compactMap { p -> SIMD2<Float>? in
            let rel = p - origin
            let t = simd_dot(rel, axis)
            guard t >= pickMinT - 0.15, t <= pickMaxT + 0.15 else { return nil }
            let uv = SIMD2<Float>(simd_dot(rel, uAxis), simd_dot(rel, vAxis))
            // Keep tightly clustered around the picked pipe/conduit (prevents jumping to adjacent bank member)
            guard simd_distance(uv, approxCenterUV) <= max(0.045, min(0.11, seedSpreadR + 0.045)) else { return nil }
            return uv
        }

        let circle = fitCircle2D(points: coreUV.count >= 8 ? coreUV : seedUV, fallbackCenter: approxCenterUV)
        let radius = max(0.01, min(0.45, circle.radius))
        let refinedCenterWorld = origin + uAxis * circle.center.x + vAxis * circle.center.y

        // Re-collect connected run extent strictly around refined cylinder shell (avoids parallel conduits!)
        let shellTol = max(0.025, radius * 0.45)
        var runTs: [Float] = []
        var runCount = 0
        for (idx, pt) in workingPts.enumerated() {
            let rel = pt - refinedCenterWorld
            let u = simd_dot(rel, uAxis)
            let v = simd_dot(rel, vAxis)
            let rDist = hypot(u, v)
            if abs(rDist - radius) <= shellTol {
                runTs.append(workingTs[idx])
                runCount += 1
            }
        }

        let sortedTs = runTs.sorted()
        let finalMinT: Float
        let finalMaxT: Float
        if sortedTs.count >= 6 {
            // Walk outward from picked segment center bridging small <= 0.18m gaps
            let midT = (pickMinT + pickMaxT) * 0.5
            let splitIdx = sortedTs.firstIndex(where: { $0 >= midT }) ?? (sortedTs.count / 2)
            var loIdx = splitIdx
            while loIdx > 0, sortedTs[loIdx] - sortedTs[loIdx - 1] <= 0.18 {
                loIdx -= 1
            }
            var hiIdx = splitIdx
            while hiIdx + 1 < sortedTs.count, sortedTs[hiIdx + 1] - sortedTs[hiIdx] <= 0.18 {
                hiIdx += 1
            }
            finalMinT = sortedTs[loIdx]
            finalMaxT = sortedTs[hiIdx]
        } else {
            finalMinT = pickMinT
            finalMaxT = pickMaxT
        }

        let startPt = refinedCenterWorld + axis * finalMinT
        let endPt = refinedCenterWorld + axis * finalMaxT
        let midY = (startPt.y + endPt.y) * 0.5
        let clAFF = floorElevationY.map { midY - $0 }
        let bopAFF = clAFF.map { $0 - radius }
        let tradeLabel = AECUnitFormatter.standardTradeDiameter(meters: radius * 2.0)
        let defaultName = "\(tradeLabel) \(semanticClass.title)"

        return MEPRunPrimitive3D(
            name: name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? name! : defaultName,
            semanticClass: semanticClass,
            kind: .cylinder,
            start: startPt,
            end: endPt,
            axis: axis,
            radiusMeters: radius,
            widthMeters: radius * 2.0,
            heightMeters: radius * 2.0,
            centerlineElevationAFFMeters: clAFF,
            bottomElevationAFFMeters: bopAFF,
            pointCount: max(runCount, pickedPoints.count),
            tradeSizeLabel: tradeLabel
        )
    }

    /// Fits a rectangular HVAC duct from sparse picked points along the duct faces.
    public static func fitRectangularDuct(
        pickedPoints: [SIMD3<Float>],
        in cloud: [PointVertex],
        name: String? = nil,
        floorElevationY: Float? = nil
    ) throws -> MEPRunPrimitive3D {
        guard pickedPoints.count >= 3 else {
            throw MEPFitError.insufficientPoints(minimum: 3, actual: pickedPoints.count)
        }

        let seedEigen = SpatialRelationshipEngine.computeEigenDecomposition(of: pickedPoints)
        let axis = seedEigen.eigenvectors[2]
        let seedCenter = seedEigen.centroid

        let seedTs = pickedPoints.map { simd_dot($0 - seedCenter, axis) }
        guard ((seedTs.max() ?? 0) - (seedTs.min() ?? 0)) >= 0.1 else {
            throw MEPFitError.degenerateGeometry
        }

        // Gravity-aligned cross-section frame (axisV = up-ish, axisU = horizontal width)
        let (uAxis, vAxis) = buildGravityCrossSectionFrame(for: axis)
        let seedUs = pickedPoints.map { simd_dot($0 - seedCenter, uAxis) }
        let seedVs = pickedPoints.map { simd_dot($0 - seedCenter, vAxis) }
        let centerUSeed = ((seedUs.min() ?? 0) + (seedUs.max() ?? 0)) * 0.5
        let centerVSeed = ((seedVs.min() ?? 0) + (seedVs.max() ?? 0)) * 0.5
        let seedOrigin = seedCenter + uAxis * centerUSeed + vAxis * centerVSeed

        // Gather local cross-section cluster tightly around the picked duct faces (avoids grabbing adjacent walls/ceilings)
        let seedHalfW = max(0.05, ((seedUs.max() ?? 0) - (seedUs.min() ?? 0)) * 0.5)
        let seedHalfH = max(0.05, ((seedVs.max() ?? 0) - (seedVs.min() ?? 0)) * 0.5)
        let crossPad: Float = 0.08
        let seedMinT = seedTs.min() ?? -0.5
        let seedMaxT = seedTs.max() ?? 0.5

        var crossPts: [SIMD3<Float>] = []
        var fullRunPts: [SIMD3<Float>] = []
        for pt in cloud where pt.confidence >= 1 {
            let rel = pt.position - seedOrigin
            let t = simd_dot(rel, axis)
            guard t >= seedMinT - 3.0, t <= seedMaxT + 3.0 else { continue }
            let u = abs(simd_dot(rel, uAxis))
            let v = abs(simd_dot(rel, vAxis))
            guard u <= seedHalfW + crossPad, v <= seedHalfH + crossPad else { continue }
            fullRunPts.append(pt.position)
            if t >= seedMinT - 0.1, t <= seedMaxT + 0.1 {
                crossPts.append(pt.position)
            }
        }

        let crossPool = crossPts.count >= 16 ? crossPts : pickedPoints
        let us = crossPool.map { simd_dot($0 - seedOrigin, uAxis) }.sorted()
        let vs = crossPool.map { simd_dot($0 - seedOrigin, vAxis) }.sorted()
        let minU = percentile(us, p: 0.02)
        let maxU = percentile(us, p: 0.98)
        let minV = percentile(vs, p: 0.02)
        let maxV = percentile(vs, p: 0.98)

        let width = max(0.10, maxU - minU)
        let height = max(0.10, maxV - minV)
        let crossCenter = seedOrigin + uAxis * ((minU + maxU) * 0.5) + vAxis * ((minV + maxV) * 0.5)

        // Filter points strictly belonging to the duct box cross-section to find true run length
        var runTs: [Float] = []
        let halfW = width * 0.5 + 0.04
        let halfH = height * 0.5 + 0.04
        for pt in fullRunPts {
            let rel = pt - crossCenter
            let u = abs(simd_dot(rel, uAxis))
            let v = abs(simd_dot(rel, vAxis))
            if u <= halfW, v <= halfH {
                runTs.append(simd_dot(rel, axis))
            }
        }
        runTs.sort()
        let minT: Float
        let maxT: Float
        if runTs.count >= 6 {
            // Walk outward from picked segment center bridging small <= 0.18m gaps
            let midT = (seedMinT + seedMaxT) * 0.5
            let splitIdx = runTs.firstIndex(where: { $0 >= midT }) ?? (runTs.count / 2)
            var loIdx = splitIdx
            while loIdx > 0, runTs[loIdx] - runTs[loIdx - 1] <= 0.18 {
                loIdx -= 1
            }
            var hiIdx = splitIdx
            while hiIdx + 1 < runTs.count, runTs[hiIdx + 1] - runTs[hiIdx] <= 0.18 {
                hiIdx += 1
            }
            minT = runTs[loIdx]
            maxT = runTs[hiIdx]
        } else {
            minT = seedMinT
            maxT = seedMaxT
        }

        let startPt = crossCenter + axis * minT
        let endPt = crossCenter + axis * maxT
        let midY = (startPt.y + endPt.y) * 0.5
        let clAFF = floorElevationY.map { midY - $0 }
        let bodAFF = clAFF.map { $0 - height * 0.5 }
        let sizeLabel = String(format: "%d×%d cm", Int((width * 100).rounded()), Int((height * 100).rounded()))
        let defaultName = "Duct \(sizeLabel)"

        return MEPRunPrimitive3D(
            name: name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? name! : defaultName,
            semanticClass: .duct,
            kind: .rectangularDuct,
            start: startPt,
            end: endPt,
            axis: axis,
            radiusMeters: max(width, height) * 0.5,
            widthMeters: width,
            heightMeters: height,
            centerlineElevationAFFMeters: clAFF,
            bottomElevationAFFMeters: bodAFF,
            pointCount: max(runTs.count, pickedPoints.count),
            tradeSizeLabel: sizeLabel
        )
    }

    /// Clusters parallel MEP runs of the same class into Conduit/Pipe/Duct Banks with OC spacing.
    public static func detectParallelBanks(from runs: [MEPRunPrimitive3D]) -> [MEPBank3D] {
        guard runs.count >= 2 else { return [] }
        var visited = Set<UUID>()
        var banks: [MEPBank3D] = []

        for i in 0 ..< runs.count {
            let anchor = runs[i]
            guard !visited.contains(anchor.id) else { continue }

            var cluster: [MEPRunPrimitive3D] = [anchor]
            visited.insert(anchor.id)

            for j in (i + 1) ..< runs.count {
                let candidate = runs[j]
                guard !visited.contains(candidate.id),
                      candidate.semanticClass == anchor.semanticClass,
                      candidate.kind == anchor.kind else {
                    continue
                }
                let dotAbs = min(1.0, abs(simd_dot(anchor.axis, candidate.axis)))
                let angleDeg = acos(dotAbs) * 180.0 / .pi
                guard angleDeg <= 6.0 else { continue }

                // Check longitudinal overlap and lateral distance <= 1.2 m
                let lateralDist = pointToLineDistance(point: candidate.midpoint, lineOrigin: anchor.start, lineDir: anchor.axis)
                guard lateralDist <= 1.2 else { continue }

                let anchorA = simd_dot(anchor.start - anchor.midpoint, anchor.axis)
                let anchorB = simd_dot(anchor.end - anchor.midpoint, anchor.axis)
                let candA = simd_dot(candidate.start - anchor.midpoint, anchor.axis)
                let candB = simd_dot(candidate.end - anchor.midpoint, anchor.axis)
                let overlap = min(max(anchorA, anchorB), max(candA, candB)) - max(min(anchorA, anchorB), min(candA, candB))
                guard overlap >= 0.2 else { continue }

                cluster.append(candidate)
                visited.insert(candidate.id)
            }

            guard cluster.count >= 2 else { continue }

            let (uAxis, _) = buildGravityCrossSectionFrame(for: anchor.axis)
            let ordered = cluster.sorted {
                simd_dot($0.midpoint - anchor.midpoint, uAxis) < simd_dot($1.midpoint - anchor.midpoint, uAxis)
            }

            var spacings: [Float] = []
            for k in 0 ..< (ordered.count - 1) {
                let dist = pointToLineDistance(
                    point: ordered[k + 1].midpoint,
                    lineOrigin: ordered[k].start,
                    lineDir: ordered[k].axis
                )
                spacings.append(dist)
            }

            let avgOC = spacings.reduce(0, +) / Float(max(spacings.count, 1))
            let minOC = spacings.min() ?? avgOC
            let firstLat = simd_dot(ordered.first!.midpoint - anchor.midpoint, uAxis)
            let lastLat = simd_dot(ordered.last!.midpoint - anchor.midpoint, uAxis)
            let rackWidth = abs(lastLat - firstLat) + ordered.first!.widthMeters * 0.5 + ordered.last!.widthMeters * 0.5
            let elevs = ordered.compactMap(\.centerlineElevationAFFMeters)
            let avgElev = elevs.isEmpty ? nil : (elevs.reduce(0, +) / Float(elevs.count))

            banks.append(
                MEPBank3D(
                    name: "\(anchor.semanticClass.title) Bank \(banks.count + 1)",
                    semanticClass: anchor.semanticClass,
                    memberIDs: ordered.map(\.id),
                    memberNames: ordered.map(\.name),
                    averageOCSpacingMeters: avgOC,
                    minOCSpacingMeters: minOC,
                    totalRackWidthMeters: rackWidth,
                    averageElevationAFFMeters: avgElev
                )
            )
        }
        return banks
    }

    /// Computes exact line-plane intersections between MEP runs and structural host planes (Walls/Floors/Ceilings).
    public static func detectPenetrations(
        runs: [MEPRunPrimitive3D],
        hostGroups: [PointGroup],
        floorElevationY: Float? = nil
    ) -> [Penetration3D] {
        let hosts = hostGroups.filter {
            ($0.semanticClass == .wall || $0.semanticClass == .floor || $0.semanticClass == .ceiling) && $0.planeSummary != nil
        }
        guard !runs.isEmpty, !hosts.isEmpty else { return [] }

        let resolvedFloor = floorElevationY ?? StructuralIntersectionEngine.finishedFloorElevation(from: hostGroups)
        var penetrations: [Penetration3D] = []

        for run in runs {
            let runDir = run.axis
            let runLen = run.lengthMeters
            for host in hosts {
                guard let plane = host.planeSummary else { continue }
                let n = simd_normalize(plane.normal)
                let denom = simd_dot(runDir, n)
                guard abs(denom) > 0.25 else { continue } // Run must cross plane, not graze parallel

                let t = simd_dot(plane.origin - run.start, n) / denom
                // Allow 0.25m extension at run endpoints to catch flush wall/slab sleeves
                guard t >= -0.25, t <= runLen + 0.25 else { continue }

                let hit = run.start + runDir * t
                if let bounds = host.bounds {
                    let padded = BoundingBox3D(
                        min: bounds.minPoint - SIMD3<Float>(repeating: 0.15),
                        max: bounds.maxPoint + SIMD3<Float>(repeating: 0.15)
                    )
                    guard padded.contains(hit) else { continue }
                }

                let aff = resolvedFloor.map { hit.y - $0 }
                var cornerOffset: Float?
                if host.semanticClass == .wall, let bounds = host.bounds {
                    // Horizontal wall axis U
                    let worldUp = SIMD3<Float>(0, 1, 0)
                    let wallU = simd_normalize(simd_cross(worldUp, n))
                    let xs = [bounds.minX, bounds.maxX]
                    let zs = [bounds.minZ, bounds.maxZ]
                    var minU = Float.greatestFiniteMagnitude
                    var maxU = -Float.greatestFiniteMagnitude
                    for x in xs {
                        for z in zs {
                            let proj = simd_dot(SIMD3<Float>(x, hit.y, z) - plane.origin, wallU)
                            minU = min(minU, proj)
                            maxU = max(maxU, proj)
                        }
                    }
                    let hitU = simd_dot(hit - plane.origin, wallU)
                    cornerOffset = max(0, min(abs(hitU - minU), abs(maxU - hitU)))
                }

                penetrations.append(
                    Penetration3D(
                        mepRunID: run.id,
                        mepRunName: run.name,
                        mepClass: run.semanticClass,
                        hostPlaneName: host.name,
                        hostPlaneGroupID: host.id,
                        position: hit,
                        hostNormal: n,
                        openingDiameterOrWidthMeters: run.kind == .cylinder ? run.diameterMeters : run.widthMeters,
                        openingHeightMeters: run.kind == .rectangularDuct ? run.heightMeters : nil,
                        elevationAFFMeters: aff,
                        nearestCornerOffsetMeters: cornerOffset
                    )
                )
            }
        }
        return penetrations
    }

    // MARK: - Geometry Helpers

    private static func gatherCorridorPoints(
        cloud: [PointVertex],
        origin: SIMD3<Float>,
        axis: SIMD3<Float>,
        tRange: ClosedRange<Float>,
        maxRadius: Float
    ) -> [SIMD3<Float>] {
        let maxRSq = maxRadius * maxRadius
        var result: [SIMD3<Float>] = []
        for pt in cloud where pt.confidence >= 1 {
            let rel = pt.position - origin
            let t = simd_dot(rel, axis)
            guard tRange.contains(t) else { continue }
            let perp = rel - axis * t
            if simd_length_squared(perp) <= maxRSq {
                result.append(pt.position)
            }
        }
        return result
    }

    private static func buildPerpendicularFrame(for axis: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>) {
        let ref = abs(axis.y) < 0.85 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
        let u = simd_normalize(simd_cross(axis, ref))
        let v = simd_normalize(simd_cross(axis, u))
        return (u, v)
    }

    private static func buildGravityCrossSectionFrame(for axis: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>) {
        let worldUp = SIMD3<Float>(0, 1, 0)
        if abs(simd_dot(axis, worldUp)) < 0.85 {
            let u = simd_normalize(simd_cross(axis, worldUp))
            let v = simd_normalize(simd_cross(u, axis))
            return (u, v)
        }
        return (SIMD3<Float>(1, 0, 0), SIMD3<Float>(0, 0, 1))
    }

    private static func pointToLineDistance(point: SIMD3<Float>, lineOrigin: SIMD3<Float>, lineDir: SIMD3<Float>) -> Float {
        let rel = point - lineOrigin
        let proj = lineDir * simd_dot(rel, lineDir)
        return simd_length(rel - proj)
    }

    private static func percentile(_ sorted: [Float], p: Float) -> Float {
        guard !sorted.isEmpty else { return 0 }
        let idx = min(sorted.count - 1, max(0, Int((Float(sorted.count - 1) * p).rounded())))
        return sorted[idx]
    }

    /// Kåsa algebraic least-squares 2D circle fit with safe fallback to bounding-box half-span.
    private static func fitCircle2D(
        points: [SIMD2<Float>],
        fallbackCenter: SIMD2<Float>
    ) -> (center: SIMD2<Float>, radius: Float) {
        guard points.count >= 4 else {
            let r = points.map { simd_distance($0, fallbackCenter) }.max() ?? 0.03
            return (fallbackCenter, r)
        }

        // Solve: 2*cx*x + 2*cy*y + c = x^2 + y^2
        var m = matrix_float3x3(0)
        var rhs = SIMD3<Float>(0, 0, 0)
        for p in points {
            let x = p.x, y = p.y
            let b = x * x + y * y
            let row = SIMD3<Float>(2 * x, 2 * y, 1)
            m.columns.0 += row * row.x
            m.columns.1 += row * row.y
            m.columns.2 += row * row.z
            rhs += row * b
        }

        let det = simd_determinant(m)
        if abs(det) > 1e-6 {
            let sol = simd_inverse(m) * rhs
            let cx = sol.x
            let cy = sol.y
            let rSq = sol.z + cx * cx + cy * cy
            if rSq.isFinite, rSq > 0.00008, rSq < 0.25 {
                let c = SIMD2<Float>(cx, cy)
                let r = sqrt(rSq)
                if simd_distance(c, fallbackCenter) < 0.35 {
                    return (c, r)
                }
            }
        }

        // Fallback: average distance to bounding-box center
        let xs = points.map(\.x), ys = points.map(\.y)
        let boxCenter = SIMD2<Float>(((xs.min() ?? 0) + (xs.max() ?? 0)) * 0.5, ((ys.min() ?? 0) + (ys.max() ?? 0)) * 0.5)
        let span = max((xs.max() ?? 0) - (xs.min() ?? 0), (ys.max() ?? 0) - (ys.min() ?? 0))
        return (boxCenter, max(0.015, span * 0.5))
    }
}
