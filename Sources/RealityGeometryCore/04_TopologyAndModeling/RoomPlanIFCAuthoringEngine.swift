import Foundation
import simd

/// Synchronized IFC4 architectural envelope + surface point shell materialized directly from
/// Apple RoomPlan (`RoomBuilder`) priors so Stage 2 LiDAR MEP scans land onto an existing BIM frame.
public struct RoomPlanIFCShellResult: Sendable {
    public let points: [PointVertex]
    public let labels: [UInt8]
    public let groupIndices: [UInt16]
    public let groups: [PointGroup]
    public let openings: [WallOpening3D]

    public init(
        points: [PointVertex],
        labels: [UInt8],
        groupIndices: [UInt16],
        groups: [PointGroup],
        openings: [WallOpening3D]
    ) {
        self.points = points
        self.labels = labels
        self.groupIndices = groupIndices
        self.groups = groups
        self.openings = openings
    }
}

/// Bundled inputs for aligning and re-binding a Stage 1 RoomPlan envelope onto a Stage 2 LiDAR cloud.
public struct RoomPlanLiDARRebindInput: Sendable {
    public let groups: [PointGroup]
    public let openings: [WallOpening3D]
    public let existingPoints: [PointVertex]
    public let existingLabels: [UInt8]
    public let existingGroupIndices: [UInt16]
    public let lidarPoints: [PointVertex]

    public init(
        groups: [PointGroup],
        openings: [WallOpening3D],
        existingPoints: [PointVertex],
        existingLabels: [UInt8],
        existingGroupIndices: [UInt16],
        lidarPoints: [PointVertex]
    ) {
        self.groups = groups
        self.openings = openings
        self.existingPoints = existingPoints
        self.existingLabels = existingLabels
        self.existingGroupIndices = existingGroupIndices
        self.lidarPoints = lidarPoints
    }
}

/// Result of aligning a RoomPlan envelope onto a Stage 2 LiDAR scan and re-binding real points to IFC groups.
public struct RoomPlanLiDARRebindResult: Sendable {
    public let points: [PointVertex]
    public let labels: [UInt8]
    public let groupIndices: [UInt16]
    public let groups: [PointGroup]
    public let openings: [WallOpening3D]
    public let appliedYawDegrees: Float
    public let appliedTranslationMeters: SIMD3<Float>
    public let boundLiDARPointCount: Int
    public let didRealign: Bool

    public init(
        points: [PointVertex],
        labels: [UInt8],
        groupIndices: [UInt16],
        groups: [PointGroup],
        openings: [WallOpening3D],
        appliedYawDegrees: Float,
        appliedTranslationMeters: SIMD3<Float>,
        boundLiDARPointCount: Int,
        didRealign: Bool
    ) {
        self.points = points
        self.labels = labels
        self.groupIndices = groupIndices
        self.groups = groups
        self.openings = openings
        self.appliedYawDegrees = appliedYawDegrees
        self.appliedTranslationMeters = appliedTranslationMeters
        self.boundLiDARPointCount = boundLiDARPointCount
        self.didRealign = didRealign
    }
}

/// Converts parametric `RoomPlanPriorObject`s (`wall`, `floor`, `door`, `window`, `stairs`, `storage`,
/// plumbing fixtures, appliances) directly into IFC4-ready `PointGroup`s, hosted `WallOpening3D`s,
/// and 1:1 synchronized `points` / `labels` / `groupIndices` buffers.
public enum RoomPlanIFCAuthoringEngine {
    public static func buildIFCShell(
        from priors: [RoomPlanPriorObject],
        jobsite: JobsiteMetadata = JobsiteMetadata(),
        template: IFCSchemaTemplate? = nil,
        spacingMeters: Float = 0.05
    ) -> RoomPlanIFCShellResult {
        guard !priors.isEmpty else {
            return RoomPlanIFCShellResult(points: [], labels: [], groupIndices: [], groups: [], openings: [])
        }
        let step = max(0.04, spacingMeters)
        let openingCats: Set = ["door", "window", "opening"]
        let openingPriors = priors.filter { openingCats.contains($0.category.lowercased()) }
        let bodyPriors = priors.filter { !openingCats.contains($0.category.lowercased()) }

        let surfaceCenters = bodyPriors
            .filter {
                let c = $0.category.lowercased()
                return c == "wall" || c == "floor"
            }
            .map(\.center)
        let roomCentroid = surfaceCenters.isEmpty
            ? bodyPriors.map(\.center).reduce(.zero, +) / Float(max(1, bodyPriors.count))
            : surfaceCenters.reduce(.zero, +) / Float(surfaceCenters.count)

        let floorY = computeFloorElevation(from: bodyPriors, allPriors: priors)

        var points: [PointVertex] = []
        var labels: [UInt8] = []
        var groupIndices: [UInt16] = []
        var groups: [PointGroup] = []
        var classSeq: [SemanticClass: Int] = [:]

        for prior in bodyPriors {
            let semClass = resolvedSemanticClass(for: prior)
            let seq = (classSeq[semClass] ?? 0) + 1
            classSeq[semClass] = seq
            let encodedID = UInt16(min(Int(UInt16.max), groups.count + 1))

            let baseFrame = orthonormalFrame(from: prior)
            let geometry = resolvedGeometry(for: prior, semClass: semClass, baseFrame: baseFrame, roomCentroid: roomCentroid)
            let shellRGB = neutralShellRGB(for: semClass)

            let shellPts = synthesizeShellPoints(
                for: geometry,
                isSurfacePrior: prior.category.lowercased() == "wall" || prior.category.lowercased() == "floor",
                color: shellRGB,
                step: step
            )
            let groupBounds = BoundingBox3D.compute(from: shellPts)
            let planeSummary = makePlanarSummaryIfApplicable(
                for: prior,
                semClass: semClass,
                geometry: geometry
            )
            let orientedBox: OrientedBoundingBox3D? = planeSummary == nil
                ? OrientedBoundingBox3D(
                    center: geometry.objectCenter,
                    axisU: baseFrame.axisU,
                    axisV: baseFrame.axisV,
                    axisW: baseFrame.normal,
                    halfExtents: geometry.objectDimensions * 0.5
                )
                : nil

            let gID = UUID()
            var profile = IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: gID,
                    semanticClass: semClass,
                    sequenceIndex: seq,
                    planeSummary: planeSummary,
                    jobsite: jobsite,
                    floorElevationY: floorY
                )
            )
            profile.ifcEntity = prior.ifcEntityHint
            profile.predefinedType = prior.ifcPredefinedType
            let mark = String(format: "%@-%02d", prior.ifcMarkPrefix, seq)
            profile.tag = mark
            if let template {
                profile = template.apply(to: profile, semanticClass: semClass, overwriteExisting: false)
            }

            let groupName = "\(prior.ifcEntityHint) [\(prior.ifcPredefinedType)] - \(mark)"
            groups.append(PointGroup(
                id: gID,
                name: groupName,
                semanticClass: semClass,
                primitiveKind: .plane,
                pointCount: shellPts.count,
                bounds: groupBounds,
                orientedBox: orientedBox,
                planeSummary: planeSummary,
                bimProfile: profile
            ))

            points.append(contentsOf: shellPts)
            labels.append(contentsOf: repeatElement(semClass.rawValue, count: shellPts.count))
            groupIndices.append(contentsOf: repeatElement(encodedID, count: shellPts.count))
        }

        let openingsResult = buildOpenings(
            from: openingPriors,
            walls: groups.filter { $0.semanticClass == .wall && $0.planeSummary != nil },
            floorY: floorY,
            jobsite: jobsite,
            template: template
        )

        for i in groups.indices where groups[i].semanticClass == .wall {
            let deducted = openingsResult.openingAreaByWall[groups[i].id] ?? 0
            if deducted > 0, var profile = groups[i].bimProfile {
                profile.refreshWallQuantities(from: groups[i].planeSummary, deductedOpeningAreaSqM: deducted)
                groups[i].bimProfile = profile
            }
        }

        return RoomPlanIFCShellResult(
            points: points,
            labels: labels,
            groupIndices: groupIndices,
            groups: groups,
            openings: openingsResult.openings
        )
    }

    /// Aligns an existing RoomPlan IFC envelope onto a Stage 2 LiDAR cloud using a gravity-leveled
    /// coarse-to-fine `(yaw, translation)` search, anchors wall/floor planes onto LiDAR medians,
    /// and re-binds every real LiDAR point to its owning IFC group (`labels` + `groupIndices`).
    public static func alignAndRebindToLiDAR(_ input: RoomPlanLiDARRebindInput) -> RoomPlanLiDARRebindResult {
        guard !input.groups.isEmpty, !input.lidarPoints.isEmpty else {
            return RoomPlanLiDARRebindResult(
                points: input.existingPoints + input.lidarPoints,
                labels: input.existingLabels + Array(repeating: SemanticClass.unclassified.rawValue, count: input.lidarPoints.count),
                groupIndices: input.existingGroupIndices + Array(repeating: UInt16(0), count: input.lidarPoints.count),
                groups: input.groups,
                openings: input.openings,
                appliedYawDegrees: 0,
                appliedTranslationMeters: .zero,
                boundLiDARPointCount: 0,
                didRealign: false
            )
        }

        let planarGroups = input.groups.filter {
            ($0.semanticClass == .wall || $0.semanticClass == .floor || $0.semanticClass == .ceiling) && $0.planeSummary != nil
        }
        let sampleLiDAR = subsample(input.lidarPoints, maxCount: 3000)
        let alignment = solveGravityRigidAlignment(
            planarGroups: planarGroups,
            lidarSample: sampleLiDAR
        )

        var updatedGroups = input.groups
        var updatedOpenings = input.openings
        if alignment.didRealign {
            for i in updatedGroups.indices {
                updatedGroups[i] = transformGroup(updatedGroups[i], yawRad: alignment.yawRad, translation: alignment.translation)
            }
            for i in updatedOpenings.indices {
                updatedOpenings[i] = transformOpening(
                    updatedOpenings[i],
                    yawRad: alignment.yawRad,
                    translation: alignment.translation,
                    groups: updatedGroups
                )
            }
        }

        // Bind every real LiDAR point to the best matching transformed IFC group
        var lidarLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: input.lidarPoints.count)
        var lidarGroupIDs = Array(repeating: UInt16(0), count: input.lidarPoints.count)
        var inlierCounts = Array(repeating: 0, count: updatedGroups.count)
        var planeOffsets: [[Float]] = Array(repeating: [], count: updatedGroups.count)
        var lidarBoundsByGroup: [BoundingBox3D?] = Array(repeating: nil, count: updatedGroups.count)
        var boundTotal = 0

        for i in input.lidarPoints.indices {
            let pt = input.lidarPoints[i].position
            if let match = matchGroupIndex(for: pt, groups: updatedGroups) {
                let encoded = UInt16(min(Int(UInt16.max), match.index + 1))
                lidarLabels[i] = updatedGroups[match.index].semanticClass.rawValue
                lidarGroupIDs[i] = encoded
                inlierCounts[match.index] += 1
                boundTotal += 1
                if let signedOffset = match.signedPlaneOffset {
                    planeOffsets[match.index].append(signedOffset)
                }
                if var box = lidarBoundsByGroup[match.index] {
                    box.expand(toInclude: pt)
                    lidarBoundsByGroup[match.index] = box
                } else {
                    lidarBoundsByGroup[match.index] = BoundingBox3D(min: pt, max: pt)
                }
            }
        }

        // Refine planar IFC wall/floor origins onto median LiDAR surfaces when supported by >= 25 real points
        for idx in updatedGroups.indices {
            if inlierCounts[idx] >= 25, var summary = updatedGroups[idx].planeSummary, !planeOffsets[idx].isEmpty {
                let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
                let sorted = planeOffsets[idx].sorted()
                let medianOff = sorted[sorted.count / 2]
                let newOrigin = summary.origin + n * medianOff
                summary.originX = newOrigin.x
                summary.originY = newOrigin.y
                summary.originZ = newOrigin.z
                updatedGroups[idx].planeSummary = summary
            }
            if inlierCounts[idx] >= 15 {
                updatedGroups[idx].pointCount = inlierCounts[idx]
                if let realBox = lidarBoundsByGroup[idx] {
                    updatedGroups[idx].bounds = realBox
                }
            }
        }

        // Keep all real LiDAR points + retain synthetic shell points ONLY for uncovered groups (< 15 real pts)
        var mergedPoints = input.lidarPoints
        var mergedLabels = lidarLabels
        var mergedGroupIDs = lidarGroupIDs

        if input.existingGroupIndices.count == input.existingPoints.count {
            let existingLabelCount = input.existingLabels.count
            for i in input.existingPoints.indices {
                let gid = input.existingGroupIndices[i]
                guard gid > 0, Int(gid - 1) < updatedGroups.count else { continue }
                let groupIdx = Int(gid - 1)
                guard inlierCounts[groupIdx] < 15 else { continue }
                let p = alignment.didRealign
                    ? transformPointVertex(input.existingPoints[i], yawRad: alignment.yawRad, translation: alignment.translation)
                    : input.existingPoints[i]
                mergedPoints.append(p)
                mergedLabels.append(i < existingLabelCount ? input.existingLabels[i] : updatedGroups[groupIdx].semanticClass.rawValue)
                mergedGroupIDs.append(gid)
            }
        }

        return RoomPlanLiDARRebindResult(
            points: mergedPoints,
            labels: mergedLabels,
            groupIndices: mergedGroupIDs,
            groups: updatedGroups,
            openings: updatedOpenings,
            appliedYawDegrees: alignment.yawRad * 180.0 / .pi,
            appliedTranslationMeters: alignment.translation,
            boundLiDARPointCount: boundTotal,
            didRealign: alignment.didRealign
        )
    }

    // MARK: - Internal Geometry Helpers

    private struct LocalFrame {
        let transform: simd_float4x4
        let axisU: SIMD3<Float>
        let axisV: SIMD3<Float>
        let normal: SIMD3<Float>
    }

    private struct ResolvedGeometry {
        let origin: SIMD3<Float>
        let axisU: SIMD3<Float>
        let axisV: SIMD3<Float>
        let normal: SIMD3<Float>
        let width: Float
        let height: Float
        let depth: Float
        let minU: Float
        let maxU: Float
        let minV: Float
        let maxV: Float
        let polygon2D: [SIMD2<Float>]
        let objectDimensions: SIMD3<Float>
        let objectCenter: SIMD3<Float>
        let objectTransform: simd_float4x4
    }

    private struct AlignmentSolution {
        let yawRad: Float
        let translation: SIMD3<Float>
        let didRealign: Bool
    }

    private struct GroupMatch {
        let index: Int
        let score: Float
        let signedPlaneOffset: Float?
    }

    private static func computeFloorElevation(from bodyPriors: [RoomPlanPriorObject], allPriors: [RoomPlanPriorObject]) -> Float {
        var candidates: [Float] = []
        for p in bodyPriors where p.category.lowercased() == "floor" {
            candidates.append(p.center.y)
        }
        if let minFloor = candidates.min() { return minFloor }
        return allPriors.map(\.bounds.minY).min() ?? 0.0
    }

    private static func resolvedSemanticClass(for prior: RoomPlanPriorObject) -> SemanticClass {
        switch prior.category.lowercased() {
        case "wall": .wall
        case "floor": .floor
        case "stairs": .stair
        case "table": .surface
        case "sink", "toilet", "bathtub": .flowTerminal
        default: .object
        }
    }

    /// Clean neutral architectural RGB tones so cyan selection highlights pop cleanly in `RGB` mode
    /// while `Class` color mode displays full semantic class colors via `labels`.
    private static func neutralShellRGB(for semClass: SemanticClass) -> SIMD3<UInt8> {
        switch semClass {
        case .wall: SIMD3<UInt8>(206, 208, 212)
        case .floor: SIMD3<UInt8>(158, 162, 168)
        default: SIMD3<UInt8>(178, 182, 188)
        }
    }

    private static func orthonormalFrame(from prior: RoomPlanPriorObject) -> LocalFrame {
        let c = prior.transformColumns
        let t = if c.count == 16 {
            simd_float4x4(columns: (
                SIMD4<Float>(c[0], c[1], c[2], c[3]),
                SIMD4<Float>(c[4], c[5], c[6], c[7]),
                SIMD4<Float>(c[8], c[9], c[10], c[11]),
                SIMD4<Float>(c[12], c[13], c[14], c[15])
            ))
        } else {
            simd_float4x4(columns: (
                SIMD4<Float>(1, 0, 0, 0),
                SIMD4<Float>(0, 1, 0, 0),
                SIMD4<Float>(0, 0, 1, 0),
                SIMD4<Float>(prior.center.x, prior.center.y, prior.center.z, 1)
            ))
        }
        let uRaw = SIMD3(t.columns.0.x, t.columns.0.y, t.columns.0.z)
        let vRaw = SIMD3(t.columns.1.x, t.columns.1.y, t.columns.1.z)
        let nRaw = SIMD3(t.columns.2.x, t.columns.2.y, t.columns.2.z)
        let u = simd_length(uRaw) > 1e-4 ? simd_normalize(uRaw) : SIMD3<Float>(1, 0, 0)
        let v = simd_length(vRaw) > 1e-4 ? simd_normalize(vRaw) : SIMD3<Float>(0, 1, 0)
        let n = simd_length(nRaw) > 1e-4 ? simd_normalize(nRaw) : SIMD3<Float>(0, 0, 1)
        return LocalFrame(transform: t, axisU: u, axisV: v, normal: n)
    }

    private static func resolvedGeometry(
        for prior: RoomPlanPriorObject,
        semClass: SemanticClass,
        baseFrame: LocalFrame,
        roomCentroid: SIMD3<Float>
    ) -> ResolvedGeometry {
        let cat = prior.category.lowercased()
        let rawW = max(0.15, prior.dimensions.x)
        let rawH = max(0.15, prior.dimensions.y)
        let rawD = max(0.05, prior.dimensions.z)
        let corners = prior.polygonCorners

        // Horizontal tabletop (`table`) -> plane sits on top surface with vertical normal
        if cat == "table" {
            let up = baseFrame.axisV
            let topOrigin = prior.center + up * (rawH * 0.5)
            let hw = rawW * 0.5
            let hd = rawD * 0.5
            return ResolvedGeometry(
                origin: topOrigin,
                axisU: baseFrame.axisU,
                axisV: baseFrame.normal,
                normal: up,
                width: rawW,
                height: rawD,
                depth: rawH,
                minU: -hw,
                maxU: hw,
                minV: -hd,
                maxV: hd,
                polygon2D: [],
                objectDimensions: SIMD3(rawW, rawH, rawD),
                objectCenter: prior.center,
                objectTransform: baseFrame.transform
            )
        }

        // Compute bounds & polygon mask when iOS 17+ `polygonCorners` are present (fixes collapsed RoomPlan floors!)
        var minX = -rawW * 0.5
        var maxX = rawW * 0.5
        var minY = -rawH * 0.5
        var maxY = rawH * 0.5
        var origin = prior.center
        var poly2D: [SIMD2<Float>] = []
        var flipSign: Float = 1.0

        if corners.count >= 3 {
            minX = corners.map(\.x).min() ?? minX
            maxX = corners.map(\.x).max() ?? maxX
            minY = corners.map(\.y).min() ?? minY
            maxY = corners.map(\.y).max() ?? maxY
            let midX = (minX + maxX) * 0.5
            let midY = (minY + maxY) * 0.5
            let worldMid = baseFrame.transform * SIMD4<Float>(midX, midY, 0, 1)
            origin = SIMD3<Float>(worldMid.x, worldMid.y, worldMid.z)
            // Shift polygon into centered local UV coords
            poly2D = corners.map { SIMD2<Float>($0.x - midX, $0.y - midY) }
        }

        let w = max(0.15, maxX - minX)
        let h = max(0.15, maxY - minY)
        var u = baseFrame.axisU
        let v = baseFrame.axisV
        var n = baseFrame.normal

        if semClass == .wall {
            // RoomPlan +Z points inward toward the room; flip so +normal points outward into wall cavity
            if simd_dot(n, roomCentroid - origin) > 0 {
                n = -n
                u = -u
                flipSign = -1.0
            }
        } else if semClass == .floor {
            // Orient floor normal downward so slab thickness extrudes below finished floor elevation
            if simd_dot(n, SIMD3<Float>(0, -1, 0)) < 0 {
                n = -n
                u = -u
                flipSign = -1.0
            }
        }

        if flipSign < 0, !poly2D.isEmpty {
            poly2D = poly2D.map { SIMD2<Float>(-$0.x, $0.y) }
        }

        return ResolvedGeometry(
            origin: origin,
            axisU: u,
            axisV: v,
            normal: n,
            width: w,
            height: h,
            depth: rawD,
            minU: -w * 0.5,
            maxU: w * 0.5,
            minV: -h * 0.5,
            maxV: h * 0.5,
            polygon2D: poly2D,
            objectDimensions: SIMD3(rawW, rawH, rawD),
            objectCenter: prior.center,
            objectTransform: baseFrame.transform
        )
    }

    private static func makePlanarSummaryIfApplicable(
        for _: RoomPlanPriorObject,
        semClass: SemanticClass,
        geometry: ResolvedGeometry
    ) -> PlanarObjectSummary? {
        guard semClass == .wall || semClass == .floor || semClass == .surface else { return nil }
        var summary = PlanarObjectSummary(
            origin: geometry.origin,
            normal: geometry.normal,
            widthMeters: geometry.width,
            heightMeters: geometry.height,
            depthThicknessMeters: geometry.depth
        )
        summary.setLocalFrame(
            axisU: geometry.axisU,
            axisV: geometry.axisV,
            uRange: geometry.minU ... geometry.maxU,
            vRange: geometry.minV ... geometry.maxV
        )
        return summary
    }

    private static func synthesizeShellPoints(
        for geometry: ResolvedGeometry,
        isSurfacePrior: Bool,
        color: SIMD3<UInt8>,
        step: Float
    ) -> [PointVertex] {
        if isSurfacePrior {
            return synthesizePlanarSurfacePoints(for: geometry, color: color, step: step)
        }
        return synthesizeOrientedBoxPoints(
            geometry: geometry,
            color: color,
            step: step
        )
    }

    private static func synthesizePlanarSurfacePoints(
        for g: ResolvedGeometry,
        color: SIMD3<UInt8>,
        step: Float
    ) -> [PointVertex] {
        let nx = max(2, min(52, Int((g.width / step).rounded())))
        let ny = max(2, min(44, Int((g.height / step).rounded())))
        let halfD = g.depth * 0.5
        let usePoly = g.polygon2D.count >= 3
        var out: [PointVertex] = []
        out.reserveCapacity((nx + 1) * (ny + 1))
        for ix in 0 ... nx {
            let u = g.minU + (Float(ix) / Float(nx)) * g.width
            for iy in 0 ... ny {
                let v = g.minV + (Float(iy) / Float(ny)) * g.height
                if usePoly, !pointInPolygon(SIMD2(u, v), polygon: g.polygon2D) {
                    continue
                }
                let base = g.origin + g.axisU * u + g.axisV * v
                let p0 = base
                out.append(PointVertex(x: p0.x, y: p0.y, z: p0.z, r: color.x, g: color.y, b: color.z, confidence: 2))
                if halfD >= 0.03 {
                    let pBack = base + g.normal * g.depth
                    out.append(PointVertex(x: pBack.x, y: pBack.y, z: pBack.z, r: color.x, g: color.y, b: color.z, confidence: 2))
                }
            }
        }
        if out.isEmpty {
            let p = g.origin
            out.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.x, g: color.y, b: color.z, confidence: 2))
        }
        return out
    }

    private static func synthesizeOrientedBoxPoints(
        geometry g: ResolvedGeometry,
        color: SIMD3<UInt8>,
        step: Float
    ) -> [PointVertex] {
        // Recover true 3D local box dimensions along transform columns (X, Y, Z)
        let transform = g.objectTransform
        let u = SIMD3(transform.columns.0.x, transform.columns.0.y, transform.columns.0.z)
        let v = SIMD3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z)
        let n = SIMD3(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)
        let dimX = max(0.08, g.objectDimensions.x)
        let dimY = max(0.08, g.objectDimensions.y)
        let dimZ = max(0.08, g.objectDimensions.z)
        let hx = dimX * 0.5
        let hy = dimY * 0.5
        let hz = dimZ * 0.5
        let origin = g.objectCenter
        let nu = max(2, min(18, Int((dimX / step).rounded())))
        let nv = max(2, min(18, Int((dimY / step).rounded())))
        let nw = max(2, min(18, Int((dimZ / step).rounded())))
        let uDir = simd_length(u) > 1e-4 ? simd_normalize(u) : SIMD3<Float>(1, 0, 0)
        let vDir = simd_length(v) > 1e-4 ? simd_normalize(v) : SIMD3<Float>(0, 1, 0)
        let nDir = simd_length(n) > 1e-4 ? simd_normalize(n) : SIMD3<Float>(0, 0, 1)

        var out: [PointVertex] = []
        // Front / Back (±Z)
        for ix in 0 ... nu {
            let x = -hx + Float(ix) / Float(nu) * dimX
            for iy in 0 ... nv {
                let y = -hy + Float(iy) / Float(nv) * dimY
                for z in [-hz, hz] {
                    let p = origin + uDir * x + vDir * y + nDir * z
                    out.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.x, g: color.y, b: color.z, confidence: 2))
                }
            }
        }
        // Left / Right (±X)
        for iz in 1 ..< nw {
            let z = -hz + Float(iz) / Float(nw) * dimZ
            for iy in 0 ... nv {
                let y = -hy + Float(iy) / Float(nv) * dimY
                for x in [-hx, hx] {
                    let p = origin + uDir * x + vDir * y + nDir * z
                    out.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.x, g: color.y, b: color.z, confidence: 2))
                }
            }
        }
        // Top / Bottom (±Y)
        for ix in 1 ..< nu {
            let x = -hx + Float(ix) / Float(nu) * dimX
            for iz in 1 ..< nw {
                let z = -hz + Float(iz) / Float(nw) * dimZ
                for y in [-hy, hy] {
                    let p = origin + uDir * x + vDir * y + nDir * z
                    out.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.x, g: color.y, b: color.z, confidence: 2))
                }
            }
        }
        return out
    }

    public static func pointInPolygon(_ p: SIMD2<Float>, polygon: [SIMD2<Float>]) -> Bool {
        guard polygon.count >= 3 else { return true }
        var inside = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let pi = polygon[i]
            let pj = polygon[j]
            let crosses = (pi.y > p.y) != (pj.y > p.y)
            if crosses {
                let xIntersect = (pj.x - pi.x) * (p.y - pi.y) / ((pj.y - pi.y) + 1e-9) + pi.x
                if p.x < xIntersect { inside.toggle() }
            }
            j = i
        }
        return inside
    }

    private static func buildOpenings(
        from openingPriors: [RoomPlanPriorObject],
        walls: [PointGroup],
        floorY: Float,
        jobsite: JobsiteMetadata,
        template: IFCSchemaTemplate?
    ) -> (openings: [WallOpening3D], openingAreaByWall: [UUID: Float]) {
        var openings: [WallOpening3D] = []
        var prefixSeq: [String: Int] = [:]
        var openingAreaByWall: [UUID: Float] = [:]

        for opPrior in openingPriors {
            let opClass: SemanticClass = opPrior.category.lowercased() == "window" ? .window : .door
            let prefix = opPrior.ifcMarkPrefix
            let seq = (prefixSeq[prefix] ?? 0) + 1
            prefixSeq[prefix] = seq
            let host = nearestHostWall(for: opPrior, walls: walls)
            let frame = orthonormalFrame(from: opPrior)
            let w = max(0.30, opPrior.dimensions.x)
            let h = max(0.30, opPrior.dimensions.y)
            let hw = w * 0.5
            let hh = h * 0.5
            let center = opPrior.center
            let corners: [SIMD3<Float>] = [
                center - frame.axisU * hw - frame.axisV * hh,
                center + frame.axisU * hw - frame.axisV * hh,
                center + frame.axisU * hw + frame.axisV * hh,
                center - frame.axisU * hw + frame.axisV * hh,
            ]
            let sillAFF = max(0.0, (center.y - hh) - floorY)
            let headerAFF = max(sillAFF + 0.1, (center.y + hh) - floorY)
            let (leftOff, rightOff) = cornerOffsets(for: opPrior, in: host)
            let parentName = host?.name ?? "Unassigned Wall"
            let mark = String(format: "%@-%02d", prefix, seq)
            let name = "\(opPrior.ifcEntityHint) [\(opPrior.ifcPredefinedType)] - \(mark)"

            var opening = WallOpening3D(
                name: name,
                parentWallName: parentName,
                parentWallGroupID: host?.id,
                openingClass: opClass,
                widthMeters: w,
                heightMeters: h,
                sillHeightAFFMeters: sillAFF,
                headerHeightAFFMeters: headerAFF,
                distanceFromLeftCornerMeters: leftOff,
                distanceFromRightCornerMeters: rightOff,
                corners: corners
            )
            var opProfile = IFCBIMProfile.makeForOpening(opening, sequenceIndex: seq, jobsite: jobsite)
            opProfile.ifcEntity = opPrior.ifcEntityHint
            opProfile.predefinedType = opPrior.ifcPredefinedType
            opProfile.tag = mark
            if let template {
                opProfile = template.apply(to: opProfile, semanticClass: opClass, overwriteExisting: false)
            }
            opening.bimProfile = opProfile
            if let host {
                opening = opening.projected(onto: host, floorElevationY: floorY)
            }
            openings.append(opening)
            if let hostID = host?.id {
                openingAreaByWall[hostID, default: 0] += w * h
            }
        }
        return (openings, openingAreaByWall)
    }

    private static func nearestHostWall(for opening: RoomPlanPriorObject, walls: [PointGroup]) -> PointGroup? {
        var best: (wall: PointGroup, dist: Float)?
        for wall in walls {
            guard let s = wall.planeSummary else { continue }
            let n = simd_length(s.normal) > 1e-5 ? simd_normalize(s.normal) : SIMD3<Float>(0, 0, 1)
            let d = abs(simd_dot(opening.center - s.origin, n))
            guard d <= 0.45 else { continue }
            if best == nil || d < best!.dist {
                best = (wall, d)
            }
        }
        return best?.wall
    }

    private static func cornerOffsets(for opening: RoomPlanPriorObject, in wall: PointGroup?) -> (Float, Float) {
        guard let wall, let s = wall.planeSummary else { return (0.0, 0.0) }
        let frame = s.resolvedLocalFrame(fallbackBounds: wall.bounds)
        let uCenter = simd_dot(opening.center - s.origin, frame.axisU)
        let hw = opening.dimensions.x * 0.5
        let left = max(0.0, (uCenter - hw) - frame.minU)
        let right = max(0.0, frame.maxU - (uCenter + hw))
        return (left, right)
    }

    // MARK: - Stage 2 Gravity-Leveled Alignment & Point Re-Binding

    private static func solveGravityRigidAlignment(
        planarGroups: [PointGroup],
        lidarSample: [SIMD3<Float>]
    ) -> AlignmentSolution {
        // Require at least 2 planar envelope surfaces and >= 100 real LiDAR points so sparse MEP spot scans never drag a locked ARWorldMap envelope
        guard planarGroups.count >= 2, lidarSample.count >= 100 else {
            return AlignmentSolution(yawRad: 0, translation: .zero, didRealign: false)
        }
        let idStats = evaluateAlignment(planarGroups: planarGroups, lidarSample: lidarSample, yawRad: 0, translation: .zero)
        let rpFloorY = planarGroups.filter { $0.semanticClass == .floor }.compactMap { $0.planeSummary?.originY }.min()
            ?? planarGroups.compactMap { $0.bounds?.minY }.min() ?? 0
        let sortedY = lidarSample.map(\.y).sorted()
        let lidarFloorY = sortedY[min(sortedY.count - 1, max(0, Int(Float(sortedY.count) * 0.05)))]
        let deltaY = lidarFloorY - rpFloorY

        let rpCenterXZ = boundsCenterXZ(of: planarGroups.compactMap(\.bounds))
        let lidarCenterXZ = boundsCenterXZ(of: lidarSample)

        var bestYaw: Float = 0
        var bestTrans = SIMD3<Float>(0, deltaY, 0)
        var bestStats = evaluateAlignment(planarGroups: planarGroups, lidarSample: lidarSample, yawRad: 0, translation: bestTrans)

        let useGlobalSearch = idStats.inlierRatio < 0.45
        let yawRangeDeg: StrideThrough<Float> = useGlobalSearch
            ? stride(from: -180.0, through: 175.0, by: 5.0)
            : stride(from: -12.0, through: 12.0, by: 2.0)

        for yawDeg in yawRangeDeg {
            let yawRad = yawDeg * .pi / 180.0
            let rotatedRP = rotateXZ(rpCenterXZ, yawRad: yawRad)
            let tx = lidarCenterXZ.x - rotatedRP.x
            let tz = lidarCenterXZ.y - rotatedRP.y
            let trans = SIMD3<Float>(tx, deltaY, tz)
            let stats = evaluateAlignment(planarGroups: planarGroups, lidarSample: lidarSample, yawRad: yawRad, translation: trans)
            if stats.isBetter(than: bestStats) {
                bestStats = stats
                bestYaw = yawRad
                bestTrans = trans
            }
        }

        // Fine polish around winning yaw (±2° in 0.5° steps) and XZ (±0.15m in 0.05m steps)
        let coarseYaw = bestYaw
        for dYawDeg in stride(from: Float(-2.0), through: 2.0, by: 0.5) {
            let yawRad = coarseYaw + dYawDeg * .pi / 180.0
            let stats = evaluateAlignment(planarGroups: planarGroups, lidarSample: lidarSample, yawRad: yawRad, translation: bestTrans)
            if stats.isBetter(than: bestStats) {
                bestStats = stats
                bestYaw = yawRad
            }
        }

        let coarseTrans = bestTrans
        for dx in stride(from: Float(-0.15), through: 0.15, by: 0.05) {
            for dz in stride(from: Float(-0.15), through: 0.15, by: 0.05) {
                let trans = coarseTrans + SIMD3<Float>(dx, 0, dz)
                let stats = evaluateAlignment(planarGroups: planarGroups, lidarSample: lidarSample, yawRad: bestYaw, translation: trans)
                if stats.isBetter(than: bestStats) {
                    bestStats = stats
                    bestTrans = trans
                }
            }
        }

        let improvedRatio = bestStats.inlierRatio > idStats.inlierRatio + 0.03
        let improvedResidual = idStats.medianResidual > 0.005 && bestStats.medianResidual < idStats.medianResidual * 0.85
        if improvedRatio || improvedResidual {
            return AlignmentSolution(yawRad: bestYaw, translation: bestTrans, didRealign: true)
        }
        return AlignmentSolution(yawRad: 0, translation: .zero, didRealign: false)
    }

    private struct AlignmentStats {
        let inlierRatio: Float
        let medianResidual: Float

        func isBetter(than other: AlignmentStats) -> Bool {
            if abs(inlierRatio - other.inlierRatio) > 0.015 {
                return inlierRatio > other.inlierRatio
            }
            return medianResidual < other.medianResidual
        }
    }

    private static func evaluateAlignment(
        planarGroups: [PointGroup],
        lidarSample: [SIMD3<Float>],
        yawRad: Float,
        translation: SIMD3<Float>
    ) -> AlignmentStats {
        let invYaw = -yawRad
        var inliers = 0
        var residuals: [Float] = []
        residuals.reserveCapacity(lidarSample.count)

        for pt in lidarSample {
            // Pull LiDAR point into RoomPlan frame (inverse of rigid transform)
            let localPt = rotateY(pt - translation, yawRad: invYaw)
            var minDist = Float.greatestFiniteMagnitude
            for grp in planarGroups {
                guard let s = grp.planeSummary else { continue }
                let n = simd_length(s.normal) > 1e-5 ? simd_normalize(s.normal) : SIMD3<Float>(0, 0, 1)
                let rel = localPt - s.origin
                let perp = abs(simd_dot(rel, n))
                if perp >= minDist { continue }
                let frame = s.resolvedLocalFrame(fallbackBounds: grp.bounds)
                let u = simd_dot(rel, frame.axisU)
                let v = simd_dot(rel, frame.axisV)
                let pad: Float = 0.12
                if u >= frame.minU - pad, u <= frame.maxU + pad,
                   v >= frame.minV - pad, v <= frame.maxV + pad {
                    minDist = perp
                }
            }
            if minDist < Float.greatestFiniteMagnitude {
                residuals.append(minDist)
                if minDist <= 0.10 {
                    inliers += 1
                }
            } else {
                residuals.append(0.50)
            }
        }
        residuals.sort()
        let median = residuals.isEmpty ? 0.50 : residuals[residuals.count / 2]
        let ratio = lidarSample.isEmpty ? 0 : Float(inliers) / Float(lidarSample.count)
        return AlignmentStats(inlierRatio: ratio, medianResidual: median)
    }

    private static func matchGroupIndex(for point: SIMD3<Float>, groups: [PointGroup]) -> GroupMatch? {
        var best: GroupMatch?
        for idx in groups.indices {
            let grp = groups[idx]
            if let s = grp.planeSummary {
                let n = simd_length(s.normal) > 1e-5 ? simd_normalize(s.normal) : SIMD3<Float>(0, 0, 1)
                let rel = point - s.origin
                let signed = simd_dot(rel, n)
                let perp = abs(signed)
                guard perp <= 0.10 else { continue }
                let frame = s.resolvedLocalFrame(fallbackBounds: grp.bounds)
                let u = simd_dot(rel, frame.axisU)
                let v = simd_dot(rel, frame.axisV)
                let pad: Float = 0.06
                if u >= frame.minU - pad, u <= frame.maxU + pad,
                   v >= frame.minV - pad, v <= frame.maxV + pad {
                    let bias: Float = grp.semanticClass == .wall ? -0.01 : 0
                    let score = perp + bias
                    if best == nil || score < best!.score {
                        best = GroupMatch(index: idx, score: score, signedPlaneOffset: signed)
                    }
                }
            } else if let obb = grp.orientedBox {
                if obb.contains(point, padding: 0.06) {
                    let score = simd_distance(point, obb.center) * 0.05 + 0.035
                    if best == nil || score < best!.score {
                        best = GroupMatch(index: idx, score: score, signedPlaneOffset: nil)
                    }
                }
            } else if let b = grp.bounds {
                let pad: Float = 0.06
                if point.x >= b.minX - pad, point.x <= b.maxX + pad,
                   point.y >= b.minY - pad, point.y <= b.maxY + pad,
                   point.z >= b.minZ - pad, point.z <= b.maxZ + pad {
                    let score = simd_distance(point, b.center) * 0.05 + 0.04
                    if best == nil || score < best!.score {
                        best = GroupMatch(index: idx, score: score, signedPlaneOffset: nil)
                    }
                }
            }
        }
        return best
    }

    private static func transformGroup(_ group: PointGroup, yawRad: Float, translation: SIMD3<Float>) -> PointGroup {
        var updated = group
        if var s = group.planeSummary {
            let oldFrame = s.resolvedLocalFrame(fallbackBounds: group.bounds)
            let newOrigin = rotateY(s.origin, yawRad: yawRad) + translation
            let newNormal = simd_normalize(rotateY(s.normal, yawRad: yawRad))
            s.originX = newOrigin.x
            s.originY = newOrigin.y
            s.originZ = newOrigin.z
            s.normalX = newNormal.x
            s.normalY = newNormal.y
            s.normalZ = newNormal.z
            let newU = simd_normalize(rotateY(oldFrame.axisU, yawRad: yawRad))
            let newV = simd_normalize(rotateY(oldFrame.axisV, yawRad: yawRad))
            s.setLocalFrame(axisU: newU, axisV: newV, uRange: oldFrame.minU ... oldFrame.maxU, vRange: oldFrame.minV ... oldFrame.maxV)
            updated.planeSummary = s
        }
        if let obb = group.orientedBox {
            let rotated = obb.rotated(yawRad: yawRad, translation: translation)
            updated.orientedBox = rotated
            let corners = rotated.worldCorners()
            if let first = corners.first {
                var newBox = BoundingBox3D(min: first, max: first)
                for c in corners.dropFirst() {
                    newBox.expand(toInclude: c)
                }
                updated.bounds = newBox
            }
        } else if let b = group.bounds {
            let corners: [SIMD3<Float>] = [
                SIMD3(b.minX, b.minY, b.minZ), SIMD3(b.maxX, b.minY, b.minZ),
                SIMD3(b.minX, b.maxY, b.minZ), SIMD3(b.maxX, b.maxY, b.minZ),
                SIMD3(b.minX, b.minY, b.maxZ), SIMD3(b.maxX, b.minY, b.maxZ),
                SIMD3(b.minX, b.maxY, b.maxZ), SIMD3(b.maxX, b.maxY, b.maxZ),
            ].map { rotateY($0, yawRad: yawRad) + translation }
            if let first = corners.first {
                var newBox = BoundingBox3D(min: first, max: first)
                for c in corners.dropFirst() {
                    newBox.expand(toInclude: c)
                }
                updated.bounds = newBox
            }
        }
        return updated
    }

    private static func transformOpening(
        _ opening: WallOpening3D,
        yawRad: Float,
        translation: SIMD3<Float>,
        groups: [PointGroup]
    ) -> WallOpening3D {
        let newCorners = opening.corners.map { rotateY($0, yawRad: yawRad) + translation }
        let floorY = groups.filter { $0.semanticClass == .floor }.compactMap { $0.planeSummary?.originY }.min() ?? 0
        let sillAFF: Float
        let headerAFF: Float
        if let minY = newCorners.map(\.y).min(), let maxY = newCorners.map(\.y).max() {
            sillAFF = max(0, minY - floorY)
            headerAFF = max(sillAFF + 0.1, maxY - floorY)
        } else {
            sillAFF = opening.sillHeightAFFMeters
            headerAFF = opening.headerHeightAFFMeters
        }
        return WallOpening3D(
            id: opening.id,
            name: opening.name,
            parentWallName: opening.parentWallName,
            parentWallGroupID: opening.parentWallGroupID,
            openingClass: opening.openingClass,
            widthMeters: opening.widthMeters,
            heightMeters: opening.heightMeters,
            sillHeightAFFMeters: sillAFF,
            headerHeightAFFMeters: headerAFF,
            distanceFromLeftCornerMeters: opening.distanceFromLeftCornerMeters,
            distanceFromRightCornerMeters: opening.distanceFromRightCornerMeters,
            corners: newCorners,
            bimProfile: opening.bimProfile
        )
    }

    private static func transformPointVertex(_ pt: PointVertex, yawRad: Float, translation: SIMD3<Float>) -> PointVertex {
        let p = rotateY(pt.position, yawRad: yawRad) + translation
        return PointVertex(x: p.x, y: p.y, z: p.z, r: pt.r, g: pt.g, b: pt.b, confidence: pt.confidence)
    }

    private static func rotateY(_ v: SIMD3<Float>, yawRad: Float) -> SIMD3<Float> {
        let c = cos(yawRad)
        let s = sin(yawRad)
        return SIMD3<Float>(c * v.x + s * v.z, v.y, -s * v.x + c * v.z)
    }

    private static func rotateXZ(_ v: SIMD2<Float>, yawRad: Float) -> SIMD2<Float> {
        let c = cos(yawRad)
        let s = sin(yawRad)
        return SIMD2<Float>(c * v.x + s * v.y, -s * v.x + c * v.y)
    }

    private static func boundsCenterXZ(of boxes: [BoundingBox3D]) -> SIMD2<Float> {
        guard !boxes.isEmpty else { return .zero }
        let minX = boxes.map(\.minX).min() ?? 0
        let maxX = boxes.map(\.maxX).max() ?? 0
        let minZ = boxes.map(\.minZ).min() ?? 0
        let maxZ = boxes.map(\.maxZ).max() ?? 0
        return SIMD2((minX + maxX) * 0.5, (minZ + maxZ) * 0.5)
    }

    private static func boundsCenterXZ(of pts: [SIMD3<Float>]) -> SIMD2<Float> {
        guard !pts.isEmpty else { return .zero }
        let minX = pts.map(\.x).min() ?? 0
        let maxX = pts.map(\.x).max() ?? 0
        let minZ = pts.map(\.z).min() ?? 0
        let maxZ = pts.map(\.z).max() ?? 0
        return SIMD2((minX + maxX) * 0.5, (minZ + maxZ) * 0.5)
    }

    private static func subsample(_ points: [PointVertex], maxCount: Int) -> [SIMD3<Float>] {
        guard !points.isEmpty else { return [] }
        let step = max(1, points.count / max(1, maxCount))
        var out: [SIMD3<Float>] = []
        out.reserveCapacity(min(points.count, maxCount + 16))
        for i in stride(from: 0, to: points.count, by: step) {
            out.append(points[i].position)
        }
        return out
    }
}
