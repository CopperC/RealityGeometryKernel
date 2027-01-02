import Foundation
import simd

public struct IFCConstraintConfig: Equatable, Sendable {
    /// Maximum deviation from vertical for plumb snaps (walls, columns, doors, windows).
    public var plumbSnapDegrees: Float
    /// Maximum deviation from horizontal for level snaps (floors, ceilings, beams, footings).
    public var levelSnapDegrees: Float
    /// Maximum horizontal skew from the dominant Manhattan room/building frame (`0° / 90° / 180° / 270°`).
    public var manhattanSnapDegrees: Float
    /// Maximum plane offset between two parallel wall segments to snap collinear/coplanar.
    public var collinearOffsetMeters: Float
    /// Maximum gap between wall/column bottom-top and floor/ceiling datum to snap base/top constraints.
    public var baseTopSnapMeters: Float
    /// Maximum 2D endpoint distance for inferring `IfcRelConnectsPathElements` wall junctions.
    public var cornerJoinMaxGapMeters: Float
    /// Maximum permitted RMS increase (meters) against raw scan points before flagging as real as-built variance.
    public var maxAllowedRMSIncreaseMeters: Float

    public init(
        plumbSnapDegrees: Float = 1.5,
        levelSnapDegrees: Float = 1.5,
        manhattanSnapDegrees: Float = 2.5,
        collinearOffsetMeters: Float = 0.025,
        baseTopSnapMeters: Float = 0.04,
        cornerJoinMaxGapMeters: Float = 0.25,
        maxAllowedRMSIncreaseMeters: Float = 0.012
    ) {
        self.plumbSnapDegrees = max(0.1, plumbSnapDegrees)
        self.levelSnapDegrees = max(0.1, levelSnapDegrees)
        self.manhattanSnapDegrees = max(0.2, manhattanSnapDegrees)
        self.collinearOffsetMeters = max(0.005, collinearOffsetMeters)
        self.baseTopSnapMeters = max(0.005, baseTopSnapMeters)
        self.cornerJoinMaxGapMeters = max(0.05, cornerJoinMaxGapMeters)
        self.maxAllowedRMSIncreaseMeters = max(0.002, maxAllowedRMSIncreaseMeters)
    }
}

public enum IFCConstraintKind: String, Codable, Sendable {
    case plumb = "Plumb (Vertical)"
    case level = "Level (Horizontal)"
    case parallelOrthogonal = "Parallel / Orthogonal"
    case collinearCoplanar = "Collinear / Coplanar"
    case baseTopDatum = "Base / Top Datum"
}

public enum IFCConstraintStatus: String, Codable, Sendable {
    case verifiedRegularized = "Verified Regularized"
    case preservedVariance = "Preserved As-Built Variance"
}

public enum IFCRelationshipKind: String, Codable, Sendable {
    case relConnectsPathElements = "IfcRelConnectsPathElements"
    case relConnectsElements = "IfcRelConnectsElements"
    case relSpaceBoundary = "IfcRelSpaceBoundary"
    case relVoidsElement = "IfcRelVoidsElement"
}

public enum IFCCornerQualification: String, Codable, Sendable {
    case observedTight = "Observed Tight"
    case anticipatedOccluded = "Anticipated (Occluded)"
    case softOrDrifted = "Soft / Drifted"
}

public struct IFCConstraintProposal: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let groupID: UUID
    public let groupName: String
    public let kind: IFCConstraintKind
    public let summary: String
    public let measuredDeltaDegrees: Float
    public let asIsRMSMeters: Float
    public let regularizedRMSMeters: Float
    public let status: IFCConstraintStatus
    public let proposedSummary: PlanarObjectSummary

    public var rmsDeltaMeters: Float { regularizedRMSMeters - asIsRMSMeters }
    public var defaultAccepted: Bool { status == .verifiedRegularized }

    public init(
        id: UUID = UUID(),
        groupID: UUID,
        groupName: String,
        kind: IFCConstraintKind,
        summary: String,
        measuredDeltaDegrees: Float,
        asIsRMSMeters: Float,
        regularizedRMSMeters: Float,
        status: IFCConstraintStatus,
        proposedSummary: PlanarObjectSummary
    ) {
        self.id = id
        self.groupID = groupID
        self.groupName = groupName
        self.kind = kind
        self.summary = summary
        self.measuredDeltaDegrees = measuredDeltaDegrees
        self.asIsRMSMeters = asIsRMSMeters
        self.regularizedRMSMeters = regularizedRMSMeters
        self.status = status
        self.proposedSummary = proposedSummary
    }
}

public struct IFCInferredRelationship: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let kind: IFCRelationshipKind
    public let sourceGroupID: UUID
    public let targetGroupID: UUID
    public let sourceName: String
    public let targetName: String
    public let connectionType: String
    public let distanceMeters: Float
    /// Propagated intersection uncertainty `σ_corner = sqrt(RMS1² + RMS2²) / sin(θ)` (meters).
    public let cornerUncertaintyMeters: Float?
    public let observedCornerRMSMeters: Float?
    public let cornerQualification: IFCCornerQualification?

    public init(
        id: UUID = UUID(),
        kind: IFCRelationshipKind,
        sourceGroupID: UUID,
        targetGroupID: UUID,
        sourceName: String,
        targetName: String,
        connectionType: String,
        distanceMeters: Float,
        cornerUncertaintyMeters: Float? = nil,
        observedCornerRMSMeters: Float? = nil,
        cornerQualification: IFCCornerQualification? = nil
    ) {
        self.id = id
        self.kind = kind
        self.sourceGroupID = sourceGroupID
        self.targetGroupID = targetGroupID
        self.sourceName = sourceName
        self.targetName = targetName
        self.connectionType = connectionType
        self.distanceMeters = distanceMeters
        self.cornerUncertaintyMeters = cornerUncertaintyMeters
        self.observedCornerRMSMeters = observedCornerRMSMeters
        self.cornerQualification = cornerQualification
    }
}

public struct IFCRegularizationReport: Codable, Equatable, Sendable {
    public let dominantAzimuthDegrees: Float
    public let floorDatumY: Float?
    public let ceilingDatumY: Float?
    public let proposals: [IFCConstraintProposal]
    public let relationships: [IFCInferredRelationship]
    public let elapsedSeconds: Double

    public var verifiedCount: Int { proposals.count { $0.status == .verifiedRegularized } }
    public var varianceCount: Int { proposals.count { $0.status == .preservedVariance } }

    public init(
        dominantAzimuthDegrees: Float,
        floorDatumY: Float?,
        ceilingDatumY: Float?,
        proposals: [IFCConstraintProposal],
        relationships: [IFCInferredRelationship],
        elapsedSeconds: Double
    ) {
        self.dominantAzimuthDegrees = dominantAzimuthDegrees
        self.floorDatumY = floorDatumY
        self.ceilingDatumY = ceilingDatumY
        self.proposals = proposals
        self.relationships = relationships
        self.elapsedSeconds = elapsedSeconds
    }

    /// Applies accepted proposals non-destructively to `groups` and records As-Is vs. Regularized provenance.
    public func applyAccepted(to groups: [PointGroup], acceptedIDs: Set<UUID>? = nil) -> [PointGroup] {
        let activeProposals = proposals.filter { p in
            if let acceptedIDs {
                return acceptedIDs.contains(p.id)
            }
            return p.defaultAccepted
        }
        var byGroup: [UUID: IFCConstraintProposal] = [:]
        for p in activeProposals {
            byGroup[p.groupID] = p
        }
        return groups.map { group in
            guard let prop = byGroup[group.id] else { return group }
            var updated = group
            updated.planeSummary = prop.proposedSummary
            var profile = updated.bimProfile ?? IFCBIMProfile.makeDefault(
                context: .init(
                    groupID: updated.id,
                    semanticClass: updated.semanticClass,
                    sequenceIndex: 1,
                    planeSummary: prop.proposedSummary
                )
            )
            var params = profile.customParameters.filter {
                !["ConstraintStatus", "MeasuredSkewDeg", "AsIsRMS_mm", "RegularizedRMS_mm"].contains($0.name)
            }
            params.append(CustomBIMParameter(propertySetName: "Pset_ScanToBIMAccuracy", name: "ConstraintStatus", value: prop.status.rawValue, dataType: .text))
            params.append(CustomBIMParameter(propertySetName: "Pset_ScanToBIMAccuracy", name: "MeasuredSkewDeg", value: String(format: "%.2f", prop.measuredDeltaDegrees), dataType: .number))
            params.append(CustomBIMParameter(propertySetName: "Pset_ScanToBIMAccuracy", name: "AsIsRMS_mm", value: String(format: "%.1f", prop.asIsRMSMeters * 1000.0), dataType: .number))
            params.append(CustomBIMParameter(propertySetName: "Pset_ScanToBIMAccuracy", name: "RegularizedRMS_mm", value: String(format: "%.1f", prop.regularizedRMSMeters * 1000.0), dataType: .number))
            profile.customParameters = params
            updated.bimProfile = profile
            return updated
        }
    }

    /// Re-projects every wall-hosted opening flush onto its updated host wall plane after Phase E snaps.
    public func reprojectHostedOpenings(
        _ openings: [WallOpening3D],
        against updatedGroups: [PointGroup],
        floorElevationY: Float? = nil
    ) -> [WallOpening3D] {
        guard !openings.isEmpty else { return [] }
        let wallsByID = Dictionary(
            updatedGroups.filter { $0.semanticClass == .wall }.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let wallsByName = Dictionary(
            updatedGroups.filter { $0.semanticClass == .wall }.map { ($0.name, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let refFloor = floorElevationY ?? floorDatumY
        return openings.map { opening in
            let host = opening.parentWallGroupID.flatMap { wallsByID[$0] } ?? wallsByName[opening.parentWallName]
            guard let host else { return opening }
            return opening.projected(onto: host, floorElevationY: refFloor)
        }
    }
}

/// Deterministic BIM Regularization & IFC4 Relationship Physics Engine:
/// proposes plumb, level, parallel/orthogonal (Manhattan), collinear, and datum snaps,
/// cross-checks every proposal against the raw point cloud (never silently hiding real deviation),
/// and infers explicit IFC4 topological relationships (`IfcRelConnectsPathElements`, `IfcRelConnectsElements`, `IfcRelSpaceBoundary`).
public enum IFCConstraintSolver {
    public static func analyze(
        groups: [PointGroup],
        scanPoints: [PointVertex],
        config: IFCConstraintConfig = IFCConstraintConfig()
    ) -> IFCRegularizationReport {
        let start = CFAbsoluteTimeGetCurrent()
        let planarGroups = groups.filter { $0.planeSummary != nil }
        guard !planarGroups.isEmpty else {
            return IFCRegularizationReport(
                dominantAzimuthDegrees: 0,
                floorDatumY: nil,
                ceilingDatumY: nil,
                proposals: [],
                relationships: [],
                elapsedSeconds: CFAbsoluteTimeGetCurrent() - start
            )
        }

        // 1. Dominant horizontal building frame (weighted modulo-90° azimuth histogram)
        let dominantRad = estimateDominantAzimuth(groups: planarGroups)
        let dominantDeg = dominantRad * 180.0 / .pi

        // 2. Canonical floor & ceiling datums
        let floorDatum = planarGroups
            .filter { $0.semanticClass == .floor }
            .max(by: { ($0.planeSummary?.areaSquareMeters ?? 0) < ($1.planeSummary?.areaSquareMeters ?? 0) })?
            .planeSummary?.origin.y
        let ceilingDatum = planarGroups
            .filter { $0.semanticClass == .ceiling }
            .max(by: { ($0.planeSummary?.areaSquareMeters ?? 0) < ($1.planeSummary?.areaSquareMeters ?? 0) })?
            .planeSummary?.origin.y

        // 3. Propose geometric snaps & cross-check each against raw scan points
        var proposals: [IFCConstraintProposal] = []
        var workingSummaries: [UUID: PlanarObjectSummary] = [:]
        var faceRMSByGroupID: [UUID: Float] = [:]

        for group in planarGroups {
            guard let summary = group.planeSummary else { continue }
            let expect = IFC4EntityCatalog.container(for: group.semanticClass).geometryExpectation
            let rawNormal = simd_normalize(summary.normal)
            var snappedNormal = rawNormal
            var chosenKind: IFCConstraintKind?
            var maxDeltaDeg: Float = 0

            if expect.expectsLevel {
                let targetN = SIMD3<Float>(0, rawNormal.y >= 0 ? 1 : -1, 0)
                let deg = angleDegrees(rawNormal, targetN)
                if deg > 0.05, deg <= config.levelSnapDegrees {
                    snappedNormal = targetN
                    chosenKind = .level
                    maxDeltaDeg = deg
                }
            } else if expect.expectsPlumb {
                // First snap plumb (horizontal normal)
                let horiz = SIMD3<Float>(rawNormal.x, 0, rawNormal.z)
                let hLen = simd_length(horiz)
                if hLen > 0.25 {
                    let plumbN = horiz / hLen
                    let plumbDeg = angleDegrees(rawNormal, plumbN)
                    if plumbDeg > 0.05, plumbDeg <= config.plumbSnapDegrees {
                        snappedNormal = plumbN
                        chosenKind = .plumb
                        maxDeltaDeg = max(maxDeltaDeg, plumbDeg)
                    }
                    // Then snap to dominant Manhattan building frame (0°/90°/180°/270°)
                    if expect.participatesInManhattanFrame {
                        let az = atan2(plumbN.z, plumbN.x)
                        let snappedAz = snapToQuarterTurns(angle: az, frameOrigin: dominantRad)
                        let manhattanN = SIMD3<Float>(cos(snappedAz), 0, sin(snappedAz))
                        let yawDeg = angleDegrees(plumbN, manhattanN)
                        if yawDeg > 0.05, yawDeg <= config.manhattanSnapDegrees {
                            snappedNormal = manhattanN
                            chosenKind = .parallelOrthogonal
                            maxDeltaDeg = max(maxDeltaDeg, angleDegrees(rawNormal, manhattanN))
                        }
                    }
                }
            }

            // Build candidate regularized summary (including base/top datum snap if applicable)
            var proposed = summary
            var didDatumSnap = false
            if expect.snapsToFloorAndCeiling, let floorY = floorDatum {
                let frame = summary.resolvedLocalFrame(fallbackBounds: group.bounds)
                let bottomY = summary.origin.y + frame.minV * frame.axisV.y
                let gap = floorY - bottomY
                if abs(gap) > 0.004, abs(gap) <= config.baseTopSnapMeters {
                    proposed.originY += gap * 0.5
                    proposed.heightMeters = max(0.2, summary.heightMeters - gap)
                    didDatumSnap = true
                    if chosenKind == nil { chosenKind = .baseTopDatum }
                }
            }

            if chosenKind != nil {
                proposed = reframeSummary(proposed, newNormal: snappedNormal)
                let (asIsRMS, regRMS) = compareFaceRMS(
                    asIs: summary,
                    proposed: proposed,
                    groupBounds: group.bounds,
                    scanPoints: scanPoints
                )
                let deltaRMS = regRMS - asIsRMS
                let status: IFCConstraintStatus = (deltaRMS <= config.maxAllowedRMSIncreaseMeters)
                    ? .verifiedRegularized
                    : .preservedVariance

                let desc = switch chosenKind! {
                case .level:
                    String(format: "%.2f° tilt → Level (ΔRMS %+.1f mm)", maxDeltaDeg, deltaRMS * 1000.0)
                case .plumb:
                    String(format: "%.2f° lean → Plumb (ΔRMS %+.1f mm)", maxDeltaDeg, deltaRMS * 1000.0)
                case .parallelOrthogonal:
                    String(format: "%.2f° skew → Building Frame (ΔRMS %+.1f mm)", maxDeltaDeg, deltaRMS * 1000.0)
                case .baseTopDatum:
                    String(format: "Snapped base to Floor Datum (ΔRMS %+.1f mm)", deltaRMS * 1000.0)
                case .collinearCoplanar:
                    String(format: "Coplanar datum snap (ΔRMS %+.1f mm)", deltaRMS * 1000.0)
                }

                proposals.append(IFCConstraintProposal(
                    groupID: group.id,
                    groupName: group.name,
                    kind: chosenKind!,
                    summary: didDatumSnap && chosenKind != .baseTopDatum ? "\(desc) + Base Datum" : desc,
                    measuredDeltaDegrees: maxDeltaDeg,
                    asIsRMSMeters: asIsRMS,
                    regularizedRMSMeters: regRMS,
                    status: status,
                    proposedSummary: proposed
                ))
                workingSummaries[group.id] = (status == .verifiedRegularized) ? proposed : summary
                faceRMSByGroupID[group.id] = (status == .verifiedRegularized) ? regRMS : asIsRMS
            } else {
                workingSummaries[group.id] = summary
                faceRMSByGroupID[group.id] = compareFaceRMS(
                    asIs: summary,
                    proposed: summary,
                    groupBounds: group.bounds,
                    scanPoints: scanPoints
                ).asIsRMS
            }
        }

        // 3b. RMS-Qualified Collinear / Coplanar Wall Grouping (distinguishes split segments vs. real wall jogs)
        let wallGroups = planarGroups.filter { $0.semanticClass == .wall || $0.semanticClass == .curtainWall }
        var alreadyProposedCoplanar: Set<UUID> = []
        for i in 0 ..< wallGroups.count {
            let ga = wallGroups[i]
            guard let sa = workingSummaries[ga.id] else { continue }
            let na = simd_normalize(sa.normal)
            for j in (i + 1) ..< wallGroups.count {
                let gb = wallGroups[j]
                guard !alreadyProposedCoplanar.contains(gb.id),
                      let sb = workingSummaries[gb.id] else { continue }
                let nb = simd_normalize(sb.normal)
                guard abs(simd_dot(na, nb)) >= 0.995 else { continue }
                let planeOffset = abs(simd_dot(sb.origin - sa.origin, na))
                guard planeOffset > 0.003, planeOffset <= config.collinearOffsetMeters else { continue }

                let wa = max(0.25, sa.areaSquareMeters)
                let wb = max(0.25, sb.areaSquareMeters)
                let sharedShift = simd_dot(sb.origin - sa.origin, na) * (wa / (wa + wb))
                var shiftedB = sb
                shiftedB.originX -= na.x * sharedShift
                shiftedB.originY -= na.y * sharedShift
                shiftedB.originZ -= na.z * sharedShift

                let (asIsB, jointB) = compareFaceRMS(
                    asIs: sb,
                    proposed: shiftedB,
                    groupBounds: gb.bounds,
                    scanPoints: scanPoints
                )
                let rmsA = faceRMSByGroupID[ga.id] ?? 0
                let deltaRMS = jointB - max(rmsA, asIsB)
                let isSameWall = deltaRMS <= 0.004 && jointB <= 0.018
                let status: IFCConstraintStatus = isSameWall ? .verifiedRegularized : .preservedVariance
                let desc = isSameWall
                    ? String(format: "Coplanar w/ %@ (%.0f mm offset, joint RMS %.1f mm)", ga.name, planeOffset * 1000.0, jointB * 1000.0)
                    : String(format: "Real jog vs %@ (%.0f mm offset, joint RMS %.1f mm)", ga.name, planeOffset * 1000.0, jointB * 1000.0)

                proposals.append(IFCConstraintProposal(
                    groupID: gb.id,
                    groupName: gb.name,
                    kind: .collinearCoplanar,
                    summary: desc,
                    measuredDeltaDegrees: 0,
                    asIsRMSMeters: asIsB,
                    regularizedRMSMeters: jointB,
                    status: status,
                    proposedSummary: shiftedB
                ))
                alreadyProposedCoplanar.insert(gb.id)
                if isSameWall {
                    workingSummaries[gb.id] = shiftedB
                    faceRMSByGroupID[gb.id] = jointB
                }
            }
        }

        // 4. Infer explicit IFC4 topological relationships with σ_corner RMS qualification
        let relationships = inferRelationships(
            groups: planarGroups,
            summaries: workingSummaries,
            faceRMSByGroupID: faceRMSByGroupID,
            scanPoints: scanPoints,
            config: config
        )

        return IFCRegularizationReport(
            dominantAzimuthDegrees: dominantDeg,
            floorDatumY: floorDatum,
            ceilingDatumY: ceilingDatum,
            proposals: proposals,
            relationships: relationships,
            elapsedSeconds: CFAbsoluteTimeGetCurrent() - start
        )
    }

    // MARK: - Relationship Physics Inference

    private static func inferRelationships(
        groups: [PointGroup],
        summaries: [UUID: PlanarObjectSummary],
        faceRMSByGroupID: [UUID: Float],
        scanPoints: [PointVertex],
        config: IFCConstraintConfig
    ) -> [IFCInferredRelationship] {
        var rels: [IFCInferredRelationship] = []
        let walls = groups.filter { $0.semanticClass == .wall || $0.semanticClass == .curtainWall }

        // A. Wall-to-Wall corners & anticipated intersections -> IfcRelConnectsPathElements
        for i in 0 ..< walls.count {
            guard let sa = summaries[walls[i].id] else { continue }
            let fa = sa.resolvedLocalFrame(fallbackBounds: walls[i].bounds)
            let a0 = SIMD2<Float>(sa.origin.x + fa.axisU.x * fa.minU, sa.origin.z + fa.axisU.z * fa.minU)
            let a1 = SIMD2<Float>(sa.origin.x + fa.axisU.x * fa.maxU, sa.origin.z + fa.axisU.z * fa.maxU)
            let rmsA = faceRMSByGroupID[walls[i].id] ?? 0.008

            for j in (i + 1) ..< walls.count {
                guard let sb = summaries[walls[j].id] else { continue }
                let na = simd_normalize(sa.normal)
                let nb = simd_normalize(sb.normal)
                let dotN = abs(simd_dot(na, nb))
                // Non-parallel walls meet at corners / T-junctions
                guard dotN < 0.70 else { continue }
                let sinTheta = max(0.15, sqrt(max(0, 1.0 - dotN * dotN)))
                let rmsB = faceRMSByGroupID[walls[j].id] ?? 0.008
                let sigmaCorner = sqrt(rmsA * rmsA + rmsB * rmsB) / sinTheta

                let fb = sb.resolvedLocalFrame(fallbackBounds: walls[j].bounds)
                let b0 = SIMD2<Float>(sb.origin.x + fb.axisU.x * fb.minU, sb.origin.z + fb.axisU.z * fb.minU)
                let b1 = SIMD2<Float>(sb.origin.x + fb.axisU.x * fb.maxU, sb.origin.z + fb.axisU.z * fb.maxU)

                let dMin = min(
                    min(simd_distance(a0, b0), simd_distance(a0, b1)),
                    min(simd_distance(a1, b0), simd_distance(a1, b1))
                )
                let dSeg = min(
                    min(pointToSegment2D(a0, b0, b1), pointToSegment2D(a1, b0, b1)),
                    min(pointToSegment2D(b0, a0, a1), pointToSegment2D(b1, a0, a1))
                )
                let gap = min(dMin, dSeg)
                let maxCornerGap = max(config.cornerJoinMaxGapMeters, 0.35)
                if gap <= maxCornerGap {
                    let cornerXZ = intersectPlanesXZ(sa: sa, sb: sb)
                    let (cornerCount, cornerRMS) = cornerXZ.map {
                        measureCornerBandRMS(cornerXZ: $0, sa: sa, sb: sb, scanPoints: scanPoints)
                    } ?? (0, 0)

                    let qual: IFCCornerQualification = if cornerCount >= 8 {
                        (cornerRMS <= 0.015 && sigmaCorner <= 0.020) ? .observedTight : .softOrDrifted
                    } else if sigmaCorner <= 0.022, rmsA <= 0.015, rmsB <= 0.015 {
                        .anticipatedOccluded
                    } else {
                        .softOrDrifted
                    }

                    let connType = dMin <= config.cornerJoinMaxGapMeters ? "ATEND/ATEND" : "ATPATH"
                    rels.append(IFCInferredRelationship(
                        kind: .relConnectsPathElements,
                        sourceGroupID: walls[i].id,
                        targetGroupID: walls[j].id,
                        sourceName: walls[i].name,
                        targetName: walls[j].name,
                        connectionType: connType,
                        distanceMeters: gap,
                        cornerUncertaintyMeters: sigmaCorner,
                        observedCornerRMSMeters: cornerCount >= 8 ? cornerRMS : nil,
                        cornerQualification: qual
                    ))
                }
            }
        }

        // B. Wall/Column-to-Floor/Ceiling/Beam seams -> IfcRelConnectsElements with σ_seam RMS qualification
        let verticals = groups.filter { [.wall, .curtainWall, .column].contains($0.semanticClass) }
        let horizontals = groups.filter { [.floor, .ceiling, .roof, .beam].contains($0.semanticClass) }
        for vert in verticals {
            guard let sw = summaries[vert.id] else { continue }
            let fw = sw.resolvedLocalFrame(fallbackBounds: vert.bounds)
            let wMinY = sw.origin.y + min(fw.minV * fw.axisV.y, fw.maxV * fw.axisV.y)
            let wMaxY = sw.origin.y + max(fw.minV * fw.axisV.y, fw.maxV * fw.axisV.y)
            let nw = simd_normalize(sw.normal)
            let rmsW = faceRMSByGroupID[vert.id] ?? 0.008

            for horiz in horizontals {
                guard let ss = summaries[horiz.id] else { continue }
                let slabY = ss.origin.y
                let isBase = horiz.semanticClass == .floor
                let gap = isBase ? abs(wMinY - slabY) : abs(wMaxY - slabY)
                guard gap <= 0.25 else { continue }

                let ns = simd_normalize(ss.normal)
                let dotN = abs(simd_dot(nw, ns))
                let sinTheta = max(0.15, sqrt(max(0, 1.0 - dotN * dotN)))
                let rmsS = faceRMSByGroupID[horiz.id] ?? 0.008
                let sigmaSeam = sqrt(rmsW * rmsW + rmsS * rmsS) / sinTheta

                let (seamCount, seamRMS) = measureHorizontalSeamBandRMS(
                    verticalSummary: sw,
                    verticalBounds: vert.bounds,
                    horizontalSummary: ss,
                    scanPoints: scanPoints
                )
                let qual: IFCCornerQualification = if seamCount >= 8 {
                    (seamRMS <= 0.015 && sigmaSeam <= 0.020) ? .observedTight : .softOrDrifted
                } else if sigmaSeam <= 0.022, rmsW <= 0.015, rmsS <= 0.015 {
                    .anticipatedOccluded
                } else {
                    .softOrDrifted
                }

                let connType = if horiz.semanticClass == .beam {
                    "BEARING_SEAM"
                } else {
                    isBase ? "BASE_CONSTRAINT" : "TOP_CONSTRAINT"
                }
                rels.append(IFCInferredRelationship(
                    kind: .relConnectsElements,
                    sourceGroupID: vert.id,
                    targetGroupID: horiz.id,
                    sourceName: vert.name,
                    targetName: horiz.name,
                    connectionType: connType,
                    distanceMeters: gap,
                    cornerUncertaintyMeters: sigmaSeam,
                    observedCornerRMSMeters: seamCount >= 8 ? seamRMS : nil,
                    cornerQualification: qual
                ))
            }
        }

        return rels
    }

    // MARK: - Math Helpers

    private static func estimateDominantAzimuth(groups: [PointGroup]) -> Float {
        // Double-angle (4θ) circular mean handles 90° Manhattan symmetry cleanly!
        var sumCos: Double = 0
        var sumSin: Double = 0
        for g in groups {
            let expect = IFC4EntityCatalog.container(for: g.semanticClass).geometryExpectation
            guard expect.participatesInManhattanFrame, let s = g.planeSummary else { continue }
            let h = SIMD2<Float>(s.normal.x, s.normal.z)
            guard simd_length(h) > 0.25 else { continue }
            let theta = Double(atan2(h.y, h.x))
            let weight = Double(max(0.25, s.areaSquareMeters))
            sumCos += weight * cos(4.0 * theta)
            sumSin += weight * sin(4.0 * theta)
        }
        guard abs(sumCos) > 1e-6 || abs(sumSin) > 1e-6 else { return 0 }
        return Float(atan2(sumSin, sumCos) * 0.25)
    }

    private static func snapToQuarterTurns(angle: Float, frameOrigin: Float) -> Float {
        let step = Float.pi * 0.5
        let rel = angle - frameOrigin
        let k = (rel / step).rounded()
        return frameOrigin + k * step
    }

    private static func angleDegrees(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        let d = max(-1.0, min(1.0, simd_dot(simd_normalize(a), simd_normalize(b))))
        return acos(d) * 180.0 / .pi
    }

    private static func reframeSummary(_ s: PlanarObjectSummary, newNormal: SIMD3<Float>) -> PlanarObjectSummary {
        let n = simd_normalize(newNormal)
        let refUp = abs(n.y) < 0.90 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(0, 0, 1)
        let u = simd_normalize(simd_cross(refUp, n))
        var v = simd_normalize(simd_cross(u, n))
        if abs(n.y) < 0.90, v.y < 0 { v = -v }
        var out = s
        out.normalX = n.x
        out.normalY = n.y
        out.normalZ = n.z
        out.axisUX = u.x
        out.axisUY = u.y
        out.axisUZ = u.z
        out.axisVX = v.x
        out.axisVY = v.y
        out.axisVZ = v.z
        return out
    }

    /// Evaluates As-Is vs. Proposed RMS on the **same** wall-face inlier subset so rotating a plane
    /// never sweeps in perpendicular corner-wall points and falsely spikes `regRMS`.
    private static func compareFaceRMS(
        asIs: PlanarObjectSummary,
        proposed: PlanarObjectSummary,
        groupBounds: BoundingBox3D?,
        scanPoints: [PointVertex]
    ) -> (asIsRMS: Float, proposedRMS: Float) {
        guard !scanPoints.isEmpty else { return (0, 0) }
        let frame = asIs.resolvedLocalFrame(fallbackBounds: groupBounds)
        let nAsIs = simd_normalize(asIs.normal)
        let nProp = simd_normalize(proposed.normal)
        let slabHalf = min(0.08, max(0.04, asIs.depthThicknessMeters * 0.6))
        let inset: Float = 0.05
        let step = max(1, scanPoints.count / 30000)

        var sumSqAsIs: Double = 0
        var sumSqProp: Double = 0
        var count = 0
        for i in Swift.stride(from: 0, to: scanPoints.count, by: step) {
            let p = scanPoints[i].position
            let relAsIs = p - asIs.origin
            let dAsIs = simd_dot(relAsIs, nAsIs)
            guard abs(dAsIs) <= slabHalf else { continue }
            let u = simd_dot(relAsIs, frame.axisU)
            let v = simd_dot(relAsIs, frame.axisV)
            if u >= frame.minU + inset, u <= frame.maxU - inset,
               v >= frame.minV + inset, v <= frame.maxV - inset {
                let dProp = simd_dot(p - proposed.origin, nProp)
                sumSqAsIs += Double(dAsIs * dAsIs)
                sumSqProp += Double(dProp * dProp)
                count += 1
            }
        }
        guard count > 0 else { return (0, 0) }
        return (Float(sqrt(sumSqAsIs / Double(count))), Float(sqrt(sumSqProp / Double(count))))
    }

    private static func pointToSegment2D(_ p: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
        let ab = b - a
        let lenSq = simd_length_squared(ab)
        if lenSq < 1e-8 { return simd_distance(p, a) }
        let t = max(0, min(1, simd_dot(p - a, ab) / lenSq))
        return simd_distance(p, a + ab * t)
    }

    private static func intersectPlanesXZ(sa: PlanarObjectSummary, sb: PlanarObjectSummary) -> SIMD2<Float>? {
        let a1 = sa.normalX, b1 = sa.normalZ
        let c1 = a1 * sa.originX + b1 * sa.originZ
        let a2 = sb.normalX, b2 = sb.normalZ
        let c2 = a2 * sb.originX + b2 * sb.originZ
        let det = a1 * b2 - a2 * b1
        guard abs(det) > 1e-4 else { return nil }
        return SIMD2<Float>((c1 * b2 - c2 * b1) / det, (a1 * c2 - a2 * c1) / det)
    }

    private static func measureCornerBandRMS(
        cornerXZ: SIMD2<Float>,
        sa: PlanarObjectSummary,
        sb: PlanarObjectSummary,
        scanPoints: [PointVertex]
    ) -> (count: Int, rmsMeters: Float) {
        guard !scanPoints.isEmpty else { return (0, 0) }
        let na = simd_normalize(sa.normal)
        let nb = simd_normalize(sb.normal)
        let rSq: Float = 0.09 * 0.09
        let step = max(1, scanPoints.count / 30000)
        var sumSq: Double = 0
        var count = 0
        for i in Swift.stride(from: 0, to: scanPoints.count, by: step) {
            let p = scanPoints[i].position
            let dx = p.x - cornerXZ.x
            let dz = p.z - cornerXZ.y
            guard (dx * dx + dz * dz) <= rSq else { continue }
            let d = min(abs(simd_dot(p - sa.origin, na)), abs(simd_dot(p - sb.origin, nb)))
            sumSq += Double(d * d)
            count += 1
        }
        guard count > 0 else { return (0, 0) }
        return (count, Float(sqrt(sumSq / Double(count))))
    }

    private static func measureHorizontalSeamBandRMS(
        verticalSummary: PlanarObjectSummary,
        verticalBounds: BoundingBox3D?,
        horizontalSummary: PlanarObjectSummary,
        scanPoints: [PointVertex]
    ) -> (count: Int, rmsMeters: Float) {
        guard !scanPoints.isEmpty else { return (0, 0) }
        let frame = verticalSummary.resolvedLocalFrame(fallbackBounds: verticalBounds)
        let nw = simd_normalize(verticalSummary.normal)
        let nh = simd_normalize(horizontalSummary.normal)
        let rMax: Float = 0.09
        let step = max(1, scanPoints.count / 30000)
        var sumSq: Double = 0
        var count = 0
        for i in Swift.stride(from: 0, to: scanPoints.count, by: step) {
            let p = scanPoints[i].position
            let dH = abs(simd_dot(p - horizontalSummary.origin, nh))
            guard dH <= rMax else { continue }
            let relW = p - verticalSummary.origin
            let dW = abs(simd_dot(relW, nw))
            guard dW <= rMax else { continue }
            let u = simd_dot(relW, frame.axisU)
            guard u >= frame.minU, u <= frame.maxU else { continue }
            let d = min(dW, dH)
            sumSq += Double(d * d)
            count += 1
        }
        guard count > 0 else { return (0, 0) }
        return (count, Float(sqrt(sumSq / Double(count))))
    }
}
