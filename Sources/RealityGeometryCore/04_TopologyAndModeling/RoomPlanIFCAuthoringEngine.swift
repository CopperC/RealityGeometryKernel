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

        let floorY = bodyPriors
            .filter { $0.category.lowercased() == "floor" }
            .map(\.center.y)
            .min() ?? priors.map(\.bounds.minY).min() ?? 0.0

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

            let frame = orthonormalFrame(from: prior)
            let dims = prior.dimensions
            let w = max(0.15, dims.x)
            let h = max(0.15, dims.y)
            let d = max(0.05, dims.z)

            let shellPts = synthesizeObjectPoints(
                transform: frame.transform,
                dimensions: SIMD3(w, h, d),
                color: semClass.rgbColor,
                step: step
            )
            let groupBounds = BoundingBox3D.compute(from: shellPts)
            let planeSummary = makePlanarSummaryIfApplicable(
                for: prior,
                semClass: semClass,
                frame: frame,
                dimensions: SIMD3(w, h, d)
            )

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
                planeSummary: planeSummary,
                bimProfile: profile
            ))

            points.append(contentsOf: shellPts)
            labels.append(contentsOf: repeatElement(semClass.rawValue, count: shellPts.count))
            groupIndices.append(contentsOf: repeatElement(encodedID, count: shellPts.count))
        }

        // Materialize hosted Door / Window / Opening elements against their nearest wall group
        let walls = groups.filter { $0.semanticClass == .wall && $0.planeSummary != nil }
        var openings: [WallOpening3D] = []
        var openingSeq: [SemanticClass: Int] = [:]
        var openingAreaByWall: [UUID: Float] = [:]

        for opPrior in openingPriors {
            let opClass: SemanticClass = opPrior.category.lowercased() == "window" ? .window : .door
            let seq = (openingSeq[opClass] ?? 0) + 1
            openingSeq[opClass] = seq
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
            let mark = String(format: "%@-%02d", opClass == .window ? "WIN" : "D", seq)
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
            if let template {
                opProfile = template.apply(to: opProfile, semanticClass: opClass, overwriteExisting: false)
            }
            opening.bimProfile = opProfile
            openings.append(opening)
            if let hostID = host?.id {
                openingAreaByWall[hostID, default: 0] += w * h
            }
        }

        // Refresh wall base quantities after deducting hosted doors & windows
        for i in groups.indices where groups[i].semanticClass == .wall {
            let deducted = openingAreaByWall[groups[i].id] ?? 0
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
            openings: openings
        )
    }

    private struct LocalFrame {
        let transform: simd_float4x4
        let axisU: SIMD3<Float>
        let axisV: SIMD3<Float>
        let normal: SIMD3<Float>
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

    private static func makePlanarSummaryIfApplicable(
        for prior: RoomPlanPriorObject,
        semClass: SemanticClass,
        frame: LocalFrame,
        dimensions: SIMD3<Float>
    ) -> PlanarObjectSummary? {
        guard semClass == .wall || semClass == .floor || semClass == .surface else { return nil }
        let hw = dimensions.x * 0.5
        let hh = dimensions.y * 0.5
        var summary = PlanarObjectSummary(
            origin: prior.center,
            normal: frame.normal,
            widthMeters: dimensions.x,
            heightMeters: dimensions.y,
            depthThicknessMeters: dimensions.z
        )
        summary.setLocalFrame(
            axisU: frame.axisU,
            axisV: frame.axisV,
            uRange: -hw ... hw,
            vRange: -hh ... hh
        )
        return summary
    }

    private static func synthesizeObjectPoints(
        transform: simd_float4x4,
        dimensions: SIMD3<Float>,
        color: SIMD3<UInt8>,
        step: Float
    ) -> [PointVertex] {
        let w = dimensions.x
        let h = dimensions.y
        let d = dimensions.z
        let nx = max(2, min(48, Int((w / step).rounded())))
        let ny = max(2, min(40, Int((h / step).rounded())))
        let halfW = w * 0.5
        let halfH = h * 0.5
        let halfD = d * 0.5
        var out: [PointVertex] = []
        out.reserveCapacity((nx + 1) * (ny + 1) * 2)
        for ix in 0 ... nx {
            let u = -halfW + (Float(ix) / Float(nx)) * w
            for iy in 0 ... ny {
                let v = -halfH + (Float(iy) / Float(ny)) * h
                for zOff in [halfD, -halfD] {
                    let world = transform * SIMD4<Float>(u, v, zOff, 1.0)
                    out.append(PointVertex(x: world.x, y: world.y, z: world.z, r: color.x, g: color.y, b: color.z, confidence: 2))
                }
            }
        }
        return out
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
}
