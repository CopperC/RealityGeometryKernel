import Foundation
import simd

public enum AutoClassifyTolerancePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case strict = "Strict"
    case balanced = "Balanced"
    case exploratory = "Exploratory"

    public var id: String { rawValue }

    public var planeSlabMeters: Float {
        switch self {
        case .strict: 0.055
        case .balanced: 0.085
        case .exploratory: 0.115
        }
    }

    public var analysisVoxelMeters: Float {
        switch self {
        case .strict: 0.055
        case .balanced: 0.065
        case .exploratory: 0.075
        }
    }
}

public struct AutoClassifyConfig: Equatable, Codable, Sendable {
    public var tolerance: AutoClassifyTolerancePreset
    public var includeArchShell: Bool
    public var includeOpeningsAndTrim: Bool
    public var includeMEPAndPenetrations: Bool
    public var includeSurfacesAndObjects: Bool
    public var minConfidencePercent: Int

    public init(
        tolerance: AutoClassifyTolerancePreset = .balanced,
        includeArchShell: Bool = true,
        includeOpeningsAndTrim: Bool = true,
        includeMEPAndPenetrations: Bool = true,
        includeSurfacesAndObjects: Bool = true,
        minConfidencePercent: Int = 45
    ) {
        self.tolerance = tolerance
        self.includeArchShell = includeArchShell
        self.includeOpeningsAndTrim = includeOpeningsAndTrim
        self.includeMEPAndPenetrations = includeMEPAndPenetrations
        self.includeSurfacesAndObjects = includeSurfacesAndObjects
        self.minConfidencePercent = minConfidencePercent
    }
}

public enum AutoClassifyCandidatePayload: Sendable {
    case planarGroup(PointGroup, pointIndices: [Int])
    case opening(WallOpening3D)
    case mepRun(MEPRunPrimitive3D, pointIndices: [Int])
    case penetration(Penetration3D)
}

public struct AutoClassifyCandidate: Identifiable, Sendable {
    public let id: UUID
    public var displayName: String
    public let semanticClass: SemanticClass
    public let confidencePercent: Int
    public let constraintBadges: [String]
    public let pointCount: Int
    public var isSelected: Bool
    public let payload: AutoClassifyCandidatePayload

    public init(
        id: UUID = UUID(),
        displayName: String,
        semanticClass: SemanticClass,
        confidencePercent: Int,
        constraintBadges: [String],
        pointCount: Int,
        isSelected: Bool = true,
        payload: AutoClassifyCandidatePayload
    ) {
        self.id = id
        self.displayName = displayName
        self.semanticClass = semanticClass
        self.confidencePercent = max(0, min(100, confidencePercent))
        self.constraintBadges = constraintBadges
        self.pointCount = pointCount
        self.isSelected = isSelected
        self.payload = payload
    }

    public var highlightPointIndices: [Int] {
        switch payload {
        case let .planarGroup(_, indices): indices
        case let .mepRun(_, indices): indices
        case .opening, .penetration: []
        }
    }
}

public struct AutoClassifyProposal: Sendable {
    public let candidates: [AutoClassifyCandidate]
    public let dominantAzimuthDegrees: Double
    public let finishedFloorY: Float?
    public let primaryCeilingY: Float?
    public let elapsedSeconds: Double
    public let totalAnalyzedPoints: Int
    public let classifiedPointCoverageRatio: Float
    public let topologyGraph: SceneTopologyGraph?

    public init(
        candidates: [AutoClassifyCandidate],
        dominantAzimuthDegrees: Double,
        finishedFloorY: Float?,
        primaryCeilingY: Float?,
        elapsedSeconds: Double,
        totalAnalyzedPoints: Int,
        classifiedPointCoverageRatio: Float,
        topologyGraph: SceneTopologyGraph? = nil
    ) {
        self.candidates = candidates
        self.dominantAzimuthDegrees = dominantAzimuthDegrees
        self.finishedFloorY = finishedFloorY
        self.primaryCeilingY = primaryCeilingY
        self.elapsedSeconds = elapsedSeconds
        self.totalAnalyzedPoints = totalAnalyzedPoints
        self.classifiedPointCoverageRatio = classifiedPointCoverageRatio
        self.topologyGraph = topologyGraph
    }
}

/// 6-stage deterministic constraint-graph Auto-Classifier:
/// Stage 0: Voxel-PCA normals + dominant orthogonal azimuth frame
/// Stage 1: Horizontal datums (`IfcSlab` floor & `IfcCovering` ceilings)
/// Stage 2: Constrained vertical walls (`IfcWall`) + outward `+Normal` + corner topology
/// Stage 3: Wall-hosted openings (`IfcDoor`/`IfcWindow`) & wall-anchored trim (`IfcMember`)
/// Stage 4: Residual 3D clusters -> linear MEP (`IfcPipeSegment`/`IfcCableCarrierSegment`/`IfcDuctSegment`) + penetrations
/// Stage 5: Floor-supported interior clusters -> surfaces (`IfcFurnishingElement`) & objects (`IfcBuildingElementProxy`)
public struct AutoClassifyPriors: Sendable {
    public let topology: SceneTopologyGraph?
    public let mesh: ReconstructedMesh?
    public let roomPlanPriors: [RoomPlanPriorObject]

    public init(
        topology: SceneTopologyGraph? = nil,
        mesh: ReconstructedMesh? = nil,
        roomPlanPriors: [RoomPlanPriorObject] = []
    ) {
        self.topology = topology
        self.mesh = mesh
        self.roomPlanPriors = roomPlanPriors
    }
}

public enum SpatialAutoClassifier {
    private struct VoxelKey3D: Hashable {
        let x: Int32
        let y: Int32
        let z: Int32
    }

    private struct CellKey2D: Hashable {
        let u: Int32
        let v: Int32
    }

    private struct AnalysisVoxel {
        let key: VoxelKey3D
        let centroid: SIMD3<Float>
        var allPointIndices: [Int]
        var highConfCount: Int
        var normal: SIMD3<Float> = .zero
        var planarity: Float = 0
        var linearity: Float = 0
        var consumed = false
    }

    private struct StageContext {
        let points: [PointVertex]
        let jobsite: JobsiteMetadata
        let config: AutoClassifyConfig
        let slabTol: Float
        let voxelSize: Float
        let floorY: Float
        let ceilingY: Float?
    }

    public static func classify(
        points: [PointVertex],
        jobsite: JobsiteMetadata = JobsiteMetadata(),
        config: AutoClassifyConfig = AutoClassifyConfig(),
        topology: SceneTopologyGraph? = nil
    ) -> AutoClassifyProposal {
        classify(
            points: points,
            jobsite: jobsite,
            config: config,
            priors: AutoClassifyPriors(topology: topology)
        )
    }

    public static func classify(
        points: [PointVertex],
        jobsite: JobsiteMetadata = JobsiteMetadata(),
        config: AutoClassifyConfig = AutoClassifyConfig(),
        priors: AutoClassifyPriors
    ) -> AutoClassifyProposal {
        let startTime = CFAbsoluteTimeGetCurrent()
        let topology = priors.topology
        guard points.count >= 120 else {
            return AutoClassifyProposal(
                candidates: [],
                dominantAzimuthDegrees: 0,
                finishedFloorY: nil,
                primaryCeilingY: nil,
                elapsedSeconds: CFAbsoluteTimeGetCurrent() - startTime,
                totalAnalyzedPoints: points.count,
                classifiedPointCoverageRatio: 0,
                topologyGraph: topology
            )
        }

        let voxelSize = config.tolerance.analysisVoxelMeters
        let slabTol = config.tolerance.planeSlabMeters
        let baseTopology = topology ?? SceneTopologyGraph.build(points: points, voxelSize: voxelSize)
        let resolvedTopology = (priors.mesh != nil || !priors.roomPlanPriors.isEmpty)
            ? SceneTopologyGraph.attachNeuralPriors(to: baseTopology, mesh: priors.mesh, roomPlanPriors: priors.roomPlanPriors)
            : baseTopology
        var voxels = buildAnalysisVoxels(points: points, voxelSize: voxelSize)
        var keyToIndex: [VoxelKey3D: Int] = Dictionary(minimumCapacity: voxels.count)
        for idx in voxels.indices {
            keyToIndex[voxels[idx].key] = idx
        }
        computeVoxelPCANormals(voxels: &voxels, keyToIndex: keyToIndex)
        let dominantAzimuthDeg = estimateDominantAzimuthDegrees(from: voxels)

        var candidates: [AutoClassifyCandidate] = []
        var proposedWalls: [PointGroup] = []
        var proposedHostGroups: [PointGroup] = []
        var classCounters: [SemanticClass: Int] = [:]

        func nextSeq(for semanticClass: SemanticClass) -> Int {
            let next = (classCounters[semanticClass] ?? 0) + 1
            classCounters[semanticClass] = next
            return next
        }

        let scanBounds = BoundingBox3D.compute(from: points)
        var floorY: Float = scanBounds.minY
        var ceilingY: Float?

        // Stage 1: Horizontal Datums (Floor & Ceilings)
        let hDatums = extractHorizontalDatums(voxels: &voxels, points: points, scanBounds: scanBounds, slabTol: slabTol)
        if let f = hDatums.floorY {
            floorY = f
        }
        ceilingY = hDatums.primaryCeilingY

        let ctx = StageContext(
            points: points,
            jobsite: jobsite,
            config: config,
            slabTol: slabTol,
            voxelSize: voxelSize,
            floorY: floorY,
            ceilingY: ceilingY
        )

        if config.includeArchShell {
            for planeHit in hDatums.floorPlanes {
                let seq = nextSeq(for: .floor)
                let cand = makePlanarCandidate(hit: planeHit, semanticClass: .floor, seq: seq, ctx: ctx)
                if cand.confidencePercent >= config.minConfidencePercent {
                    candidates.append(cand)
                    if case let .planarGroup(grp, _) = cand.payload {
                        proposedHostGroups.append(grp)
                    }
                }
            }
            for planeHit in hDatums.ceilingPlanes {
                let seq = nextSeq(for: .ceiling)
                let cand = makePlanarCandidate(hit: planeHit, semanticClass: .ceiling, seq: seq, ctx: ctx)
                if cand.confidencePercent >= config.minConfidencePercent {
                    candidates.append(cand)
                    if case let .planarGroup(grp, _) = cand.payload {
                        proposedHostGroups.append(grp)
                    }
                }
            }
        }

        // Stage 2: Constrained Vertical Envelope (Walls)
        let wallHits = extractVerticalWalls(voxels: &voxels, dominantAzimuthDeg: dominantAzimuthDeg, ctx: ctx)
        let roomHeight = max(1.0, (ceilingY ?? scanBounds.maxY) - floorY)
        if config.includeArchShell {
            var wallGroupsTemp: [(PlaneCandidateHit, PointGroup)] = []
            for hit in wallHits {
                // Holistic convex freestanding + Apple Neural Prior guard: keep compact cube/cabinet/table faces for Stage 5 Objects
                if let matched = matchingTopologyPatch(for: hit.summary, in: resolvedTopology) {
                    let isFreestandingCube = matched.role == .freestandingFace
                        && matched.convexEdgeCount >= 2
                        && matched.heightMeters < roomHeight * 0.72
                    let isCabinetOrFurniture = matched.appleMeshClass == .table
                        || matched.appleMeshClass == .seat
                        || (matched.roomPlanCategory?.lowercased() == "storage")
                    if isFreestandingCube || isCabinetOrFurniture {
                        let pointSet = Set(hit.pointIndices)
                        for vIdx in voxels.indices where voxels[vIdx].consumed && voxels[vIdx].allPointIndices.contains(where: { pointSet.contains($0) }) {
                            voxels[vIdx].consumed = false
                        }
                        continue
                    }
                }
                let seq = nextSeq(for: .wall)
                let cand = makePlanarCandidate(hit: hit, semanticClass: .wall, seq: seq, ctx: ctx)
                if case let .planarGroup(grp, _) = cand.payload {
                    wallGroupsTemp.append((hit, grp))
                    proposedWalls.append(grp)
                    proposedHostGroups.append(grp)
                    candidates.append(cand)
                }
            }
            // Enrich wall badges with structural corner intersections
            let edges = StructuralIntersectionEngine.computeEdges(from: proposedWalls + proposedHostGroups.filter { $0.semanticClass != .wall })
            for i in candidates.indices where candidates[i].semanticClass == .wall {
                if case let .planarGroup(grp, _) = candidates[i].payload {
                    let cornerCount = edges.count {
                        $0.kind == .verticalWallCorner && ($0.groupAID == grp.id || $0.groupBID == grp.id)
                    }
                    if cornerCount > 0 {
                        var badges = candidates[i].constraintBadges
                        badges.append(cornerCount == 1 ? "1 Wall Corner" : "\(cornerCount) Wall Corners")
                        let boosted = min(98, candidates[i].confidencePercent + cornerCount * 4)
                        candidates[i] = AutoClassifyCandidate(
                            id: candidates[i].id,
                            displayName: candidates[i].displayName,
                            semanticClass: .wall,
                            confidencePercent: boosted,
                            constraintBadges: badges,
                            pointCount: candidates[i].pointCount,
                            isSelected: candidates[i].isSelected,
                            payload: candidates[i].payload
                        )
                    }
                }
            }
            _ = wallGroupsTemp
        }

        // Stage 3: Wall-Hosted Openings (Doors / Windows) & Wall-Anchored Trim
        if config.includeOpeningsAndTrim, !proposedWalls.isEmpty {
            let openingCandidates = extractOpenings(walls: proposedWalls, ctx: ctx)
            candidates.append(contentsOf: openingCandidates)

            let trimHits = extractWallAnchoredTrim(voxels: &voxels, walls: proposedWalls, ctx: ctx)
            for hit in trimHits {
                let seq = nextSeq(for: .trim)
                let cand = makePlanarCandidate(hit: hit, semanticClass: .trim, seq: seq, ctx: ctx)
                if cand.confidencePercent >= config.minConfidencePercent {
                    candidates.append(cand)
                }
            }
        }

        // Stages 4 & 5: Residual 3D Connected Components -> MEP + Penetrations, then Surfaces & Objects
        if config.includeMEPAndPenetrations || config.includeSurfacesAndObjects {
            let clusters = clusterRemainingVoxels(voxels: voxels, keyToIndex: keyToIndex, minVoxels: 10)
            var detectedMEPRuns: [MEPRunPrimitive3D] = []

            for clusterVoxelIndices in clusters {
                if config.includeMEPAndPenetrations,
                   let mepCand = tryClassifyMEPCluster(
                       voxelIndices: clusterVoxelIndices,
                       voxels: &voxels,
                       nextSeq: nextSeq,
                       ctx: ctx
                   ) {
                    if mepCand.confidencePercent >= config.minConfidencePercent {
                        candidates.append(mepCand)
                        if case let .mepRun(run, _) = mepCand.payload {
                            detectedMEPRuns.append(run)
                        }
                    }
                    continue
                }

                if config.includeSurfacesAndObjects,
                   let objHit = tryClassifyInteriorCluster(
                       voxelIndices: clusterVoxelIndices,
                       voxels: &voxels,
                       ctx: ctx
                   ) {
                    let seq = nextSeq(for: objHit.semanticClass)
                    let cand = makePlanarCandidate(hit: objHit.planeHit, semanticClass: objHit.semanticClass, seq: seq, ctx: ctx)
                    if cand.confidencePercent >= config.minConfidencePercent {
                        candidates.append(cand)
                    }
                }
            }

            if config.includeMEPAndPenetrations, !detectedMEPRuns.isEmpty, !proposedHostGroups.isEmpty {
                let pens = MEPPrimitiveEngine.detectPenetrations(runs: detectedMEPRuns, hostGroups: proposedHostGroups, floorElevationY: floorY)
                for (idx, pen) in pens.enumerated() {
                    var penCopy = pen
                    var profile = IFCBIMProfile.makeForPenetration(pen, sequenceIndex: idx + 1, jobsite: jobsite)
                    profile.apsReadiness = APSAutomationReadiness(authoringIntent: .createNew, infillStatus: .needsOfficeInfill)
                    penCopy.bimProfile = profile
                    candidates.append(AutoClassifyCandidate(
                        displayName: "\(profile.ifcEntity) [\(profile.predefinedType)] - \(profile.tag) • \(pen.mepRunName) → \(pen.hostPlaneName)",
                        semanticClass: .penetration,
                        confidencePercent: 88,
                        constraintBadges: [
                            "MEP × Host Intersection",
                            String(format: "AFF %.2f m", pen.elevationAFFMeters ?? 0),
                        ],
                        pointCount: 0,
                        isSelected: true,
                        payload: .penetration(penCopy)
                    ))
                }
            }
        }

        // Stage 5B: Direct IFC staging candidates for RoomPlan cabinetry/fixtures/appliances
        if config.includeSurfacesAndObjects, !priors.roomPlanPriors.isEmpty {
            let skipCats: Set = ["wall", "floor", "ceiling", "door", "window", "opening"]
            for obj in priors.roomPlanPriors where !skipCats.contains(obj.category.lowercased()) {
                let semClass = obj.suggestedSemanticClass
                let seq = nextSeq(for: semClass)
                let groupID = UUID()
                let b = obj.bounds
                let summary = PlanarObjectSummary(
                    origin: obj.center,
                    normal: SIMD3<Float>(0, 1, 0),
                    widthMeters: obj.dimX,
                    heightMeters: obj.dimZ,
                    depthThicknessMeters: obj.dimY
                )
                var profile = IFCBIMProfile.makeDefault(
                    context: IFCBIMProfile.BuildContext(
                        groupID: groupID,
                        semanticClass: semClass,
                        sequenceIndex: seq,
                        planeSummary: summary,
                        jobsite: jobsite,
                        floorElevationY: floorY
                    )
                )
                profile.ifcEntity = obj.ifcEntityHint
                profile.predefinedType = obj.ifcPredefinedType
                profile.tag = String(format: "%@-%02d", obj.ifcMarkPrefix, seq)
                profile.objectType = obj.displayTitle
                profile.apsReadiness = APSAutomationReadiness(authoringIntent: .createNew, infillStatus: .needsOfficeInfill)
                let name = obj.ifcStandardDisplayName(sequenceIndex: seq)
                let group = PointGroup(
                    id: groupID,
                    name: name,
                    semanticClass: semClass,
                    primitiveKind: .plane,
                    pointCount: 0,
                    bounds: b,
                    planeSummary: summary,
                    bimProfile: profile
                )
                candidates.append(AutoClassifyCandidate(
                    displayName: name,
                    semanticClass: semClass,
                    confidencePercent: max(68, Int((obj.confidence * 100).rounded())),
                    constraintBadges: ["Apple RoomPlan", obj.ifcEntityHint],
                    pointCount: 0,
                    isSelected: true,
                    payload: .planarGroup(group, pointIndices: [])
                ))
            }
        }

        // Enrich planar candidates with holistic dihedral/silhouette edge badges + Neural Engine tags
        for i in candidates.indices {
            if case let .planarGroup(grp, _) = candidates[i].payload,
               let summary = grp.planeSummary,
               let matched = matchingTopologyPatch(for: summary, in: resolvedTopology) {
                var badges = candidates[i].constraintBadges
                if let mCls = matched.appleMeshClass, mCls != .none {
                    badges.append("AR: \(mCls.displayTitle)")
                }
                if let rpCat = matched.roomPlanCategory {
                    badges.append("RoomPlan: \(rpCat.capitalized)")
                }
                if let clusterID = matched.visualSignature?.visualClusterID {
                    badges.append("Visual Group #\(clusterID)")
                }
                if let ocrTag = matched.visualSignature?.ocrTextTags.first {
                    badges.append("Tag: \(ocrTag)")
                }
                if matched.convexEdgeCount > 0 {
                    badges.append(matched.convexEdgeCount == 1 ? "1 Exterior Corner" : "\(matched.convexEdgeCount) Exterior Corners")
                }
                if matched.concaveEdgeCount > 0 {
                    badges.append(matched.concaveEdgeCount == 1 ? "1 Interior Corner" : "\(matched.concaveEdgeCount) Interior Corners")
                }
                if matched.freeEdgeCount > 0 {
                    badges.append(matched.freeEdgeCount == 1 ? "1 Free Edge" : "\(matched.freeEdgeCount) Free Edges")
                }
                candidates[i] = AutoClassifyCandidate(
                    id: candidates[i].id,
                    displayName: candidates[i].displayName,
                    semanticClass: candidates[i].semanticClass,
                    confidencePercent: candidates[i].confidencePercent,
                    constraintBadges: badges,
                    pointCount: candidates[i].pointCount,
                    isSelected: candidates[i].isSelected,
                    payload: candidates[i].payload
                )
            }
        }

        // Compute coverage ratio across unique classified points
        var coveredSet = Set<Int>()
        for cand in candidates {
            for idx in cand.highlightPointIndices {
                coveredSet.insert(idx)
            }
        }
        let coverage = points.isEmpty ? 0 : Float(coveredSet.count) / Float(points.count)
        let filtered = candidates.filter { $0.confidencePercent >= config.minConfidencePercent }

        return AutoClassifyProposal(
            candidates: filtered.sorted { lhs, rhs in
                if lhs.semanticClass.rawValue != rhs.semanticClass.rawValue {
                    return lhs.semanticClass.rawValue < rhs.semanticClass.rawValue
                }
                return lhs.confidencePercent > rhs.confidencePercent
            },
            dominantAzimuthDegrees: dominantAzimuthDeg,
            finishedFloorY: hDatums.floorY,
            primaryCeilingY: ceilingY,
            elapsedSeconds: CFAbsoluteTimeGetCurrent() - startTime,
            totalAnalyzedPoints: points.count,
            classifiedPointCoverageRatio: coverage,
            topologyGraph: resolvedTopology
        )
    }

    private static func matchingTopologyPatch(
        for summary: PlanarObjectSummary,
        in topology: SceneTopologyGraph
    ) -> TopologicalPatch? {
        let sNormal = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 1, 0)
        var best: TopologicalPatch?
        var bestDist: Float = 0.14
        for patch in topology.patches {
            guard abs(simd_dot(patch.normal, sNormal)) >= 0.90 else { continue }
            let d = abs(simd_dot(summary.origin - patch.origin, patch.normal))
            guard d <= bestDist else { continue }
            let rel = summary.origin - patch.origin
            let u = simd_dot(rel, patch.axisU)
            let v = simd_dot(rel, patch.axisV)
            guard u >= patch.minU - 0.35, u <= patch.maxU + 0.35,
                  v >= patch.minV - 0.35, v <= patch.maxV + 0.35 else {
                continue
            }
            bestDist = d
            best = patch
        }
        return best
    }

    // MARK: - Stage 0: Voxels, PCA Normals & Dominant Azimuth

    @inline(__always)
    private static func packVoxelKey(ix: Int32, iy: Int32, iz: Int32) -> Int64 {
        let bx = Int64(ix) &+ 1_048_576
        let by = Int64(iy) &+ 1_048_576
        let bz = Int64(iz) &+ 1_048_576
        return (bx << 42) | (by << 21) | bz
    }

    private static let neighborDeltas27: [Int64] = {
        let strideX = Int64(1) << 42
        let strideY = Int64(1) << 21
        var out: [Int64] = []
        out.reserveCapacity(27)
        for dx in Int64(-1) ... Int64(1) {
            for dy in Int64(-1) ... Int64(1) {
                for dz in Int64(-1) ... Int64(1) {
                    out.append(dx * strideX + dy * strideY + dz)
                }
            }
        }
        return out
    }()

    private static func buildAnalysisVoxels(points: [PointVertex], voxelSize: Float) -> [AnalysisVoxel] {
        let inv = 1.0 / max(0.03, voxelSize)
        struct Accumulator {
            var key: VoxelKey3D
            var sum = SIMD3<Double>.zero
            var weightCount: Int = 0
            var allSum = SIMD3<Double>.zero
            var allIndices: [Int] = []
        }

        var keyToSlot: [Int64: Int] = Dictionary(minimumCapacity: points.count / 6)
        var accs: [Accumulator] = []
        accs.reserveCapacity(points.count / 6)

        for (idx, pt) in points.enumerated() {
            let ix = Int32(floor(pt.x * inv))
            let iy = Int32(floor(pt.y * inv))
            let iz = Int32(floor(pt.z * inv))
            let packed = packVoxelKey(ix: ix, iy: iy, iz: iz)
            let slot: Int
            if let existing = keyToSlot[packed] {
                slot = existing
            } else {
                slot = accs.count
                keyToSlot[packed] = slot
                accs.append(Accumulator(key: VoxelKey3D(x: ix, y: iy, z: iz)))
            }
            let pos = SIMD3<Double>(Double(pt.x), Double(pt.y), Double(pt.z))
            accs[slot].allSum += pos
            accs[slot].allIndices.append(idx)
            if pt.confidence >= 1 {
                accs[slot].sum += pos
                accs[slot].weightCount += 1
            }
        }

        var voxels: [AnalysisVoxel] = []
        voxels.reserveCapacity(accs.count)
        for acc in accs {
            let avg = acc.weightCount > 0 ? acc.sum / Double(acc.weightCount) : acc.allSum / Double(max(1, acc.allIndices.count))
            voxels.append(AnalysisVoxel(
                key: acc.key,
                centroid: SIMD3<Float>(Float(avg.x), Float(avg.y), Float(avg.z)),
                allPointIndices: acc.allIndices,
                highConfCount: acc.weightCount
            ))
        }
        return voxels
    }

    private struct CovarianceAccum3D {
        var count = 0
        var sum = SIMD3<Double>.zero
        var xx = 0.0
        var xy = 0.0
        var xz = 0.0
        var yy = 0.0
        var yz = 0.0
        var zz = 0.0

        mutating func add(_ c: SIMD3<Float>) {
            let x = Double(c.x), y = Double(c.y), z = Double(c.z)
            sum.x += x; sum.y += y; sum.z += z
            xx += x * x; xy += x * y; xz += x * z
            yy += y * y; yz += y * z; zz += z * z
            count += 1
        }
    }

    private static func fastStackEigen3x3(_ m: CovarianceAccum3D) -> (l0: Double, l1: Double, l2: Double, smallestVec: SIMD3<Float>) {
        let invN = 1.0 / Double(m.count)
        let mx = m.sum.x * invN
        let my = m.sum.y * invN
        let mz = m.sum.z * invN

        var a00 = m.xx - m.sum.x * mx
        var a01 = m.xy - m.sum.x * my
        var a02 = m.xz - m.sum.x * mz
        var a11 = m.yy - m.sum.y * my
        var a12 = m.yz - m.sum.y * mz
        var a22 = m.zz - m.sum.z * mz

        var v00 = 1.0, v01 = 0.0, v02 = 0.0
        var v10 = 0.0, v11 = 1.0, v12 = 0.0
        var v20 = 0.0, v21 = 0.0, v22 = 1.0

        for _ in 0 ..< 6 {
            if abs(a01) >= 1e-12 {
                let tau = (a11 - a00) / (2.0 * a01)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t)
                let s = t * c
                let tA = t * a01
                a00 -= tA; a11 += tA; a01 = 0.0
                let r0 = a02, r1 = a12
                a02 = c * r0 - s * r1; a12 = s * r0 + c * r1
                let u00 = v00, u01 = v01; v00 = c * u00 - s * u01; v01 = s * u00 + c * u01
                let u10 = v10, u11 = v11; v10 = c * u10 - s * u11; v11 = s * u10 + c * u11
                let u20 = v20, u21 = v21; v20 = c * u20 - s * u21; v21 = s * u20 + c * u21
            }
            if abs(a02) >= 1e-12 {
                let tau = (a22 - a00) / (2.0 * a02)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t)
                let s = t * c
                let tA = t * a02
                a00 -= tA; a22 += tA; a02 = 0.0
                let r0 = a01, r2 = a12
                a01 = c * r0 - s * r2; a12 = s * r0 + c * r2
                let u00 = v00, u02 = v02; v00 = c * u00 - s * u02; v02 = s * u00 + c * u02
                let u10 = v10, u12 = v12; v10 = c * u10 - s * u12; v12 = s * u10 + c * u12
                let u20 = v20, u22 = v22; v20 = c * u20 - s * u22; v22 = s * u20 + c * u22
            }
            if abs(a12) >= 1e-12 {
                let tau = (a22 - a11) / (2.0 * a12)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t)
                let s = t * c
                let tA = t * a12
                a11 -= tA; a22 += tA; a12 = 0.0
                let r1 = a01, r2 = a02
                a01 = c * r1 - s * r2; a02 = s * r1 + c * r2
                let u01 = v01, u02 = v02; v01 = c * u01 - s * u02; v02 = s * u01 + c * u02
                let u11 = v11, u12 = v12; v11 = c * u11 - s * u12; v12 = s * u11 + c * u12
                let u21 = v21, u22 = v22; v21 = c * u21 - s * u22; v22 = s * u21 + c * u22
            }
        }

        // Sort eigenvalues ascending while tracking smallest eigenvector column
        var e0 = a00, c0 = SIMD3<Double>(v00, v10, v20)
        var e1 = a11, c1 = SIMD3<Double>(v01, v11, v21)
        var e2 = a22, c2 = SIMD3<Double>(v02, v12, v22)
        if e0 > e1 { swap(&e0, &e1); swap(&c0, &c1) }
        if e1 > e2 { swap(&e1, &e2); swap(&c1, &c2) }
        if e0 > e1 { swap(&e0, &e1); swap(&c0, &c1) }
        let len = simd_length(c0)
        let nVec = len > 1e-9 ? SIMD3<Float>(Float(c0.x / len), Float(c0.y / len), Float(c0.z / len)) : SIMD3<Float>(0, 1, 0)
        return (e0 * invN, e1 * invN, e2 * invN, nVec)
    }

    private static func computeVoxelPCANormals(voxels: inout [AnalysisVoxel], keyToIndex: [VoxelKey3D: Int]) {
        var packedLookup: [Int64: Int] = Dictionary(minimumCapacity: keyToIndex.count)
        for (k, idx) in keyToIndex {
            packedLookup[packVoxelKey(ix: k.x, iy: k.y, iz: k.z)] = idx
        }
        let skipFringe = voxels.count > 12000
        let deltas = neighborDeltas27

        for i in voxels.indices {
            guard voxels[i].highConfCount > 0 else { continue }
            if skipFringe, voxels[i].allPointIndices.count <= 1 { continue }
            let k = voxels[i].key
            let baseKey = packVoxelKey(ix: k.x, iy: k.y, iz: k.z)
            var acc = CovarianceAccum3D()
            for delta in deltas {
                if let nIdx = packedLookup[baseKey &+ delta], voxels[nIdx].highConfCount > 0 {
                    acc.add(voxels[nIdx].centroid)
                }
            }
            guard acc.count >= 4 else { continue }
            let eig = fastStackEigen3x3(acc)
            let l0 = max(0, eig.l0)
            let l1 = max(1e-7, eig.l1)
            let l2 = max(1e-7, eig.l2)
            voxels[i].normal = eig.smallestVec
            voxels[i].planarity = Float((l1 - l0) / l2)
            voxels[i].linearity = Float((l2 - l1) / l2)
        }
    }

    private static func estimateDominantAzimuthDegrees(from voxels: [AnalysisVoxel]) -> Double {
        var bins = Array(repeating: 0, count: 180)
        for v in voxels where v.highConfCount > 0 && abs(v.normal.y) < 0.25 && v.planarity > 0.28 {
            let angle = atan2(Double(v.normal.z), Double(v.normal.x)) * 180.0 / .pi
            var folded = angle.truncatingRemainder(dividingBy: 180.0)
            if folded < 0 { folded += 180.0 }
            let bin = min(179, max(0, Int(folded.rounded()) % 180))
            bins[bin] += 1
        }
        // Fold orthogonal pairs (theta & theta+90) so dominant building grid locks cleanly
        var bestBin = 0
        var bestScore = -1
        for b in 0 ..< 90 {
            let ortho = b + 90
            let score = bins[b] + bins[(b + 1) % 180] + bins[(b + 179) % 180]
                + bins[ortho] + bins[(ortho + 1) % 180] + bins[(ortho + 179) % 180]
            if score > bestScore {
                bestScore = score
                bestBin = b
            }
        }
        return Double(bestBin)
    }

    // MARK: - Plane Candidate Helpers

    private struct PlaneCandidateHit {
        let summary: PlanarObjectSummary
        let pointIndices: [Int]
        let flatnessRMSMeters: Float
        let confidencePercent: Int
        let badges: [String]
    }

    private static func makePlanarCandidate(
        hit: PlaneCandidateHit,
        semanticClass: SemanticClass,
        seq: Int,
        ctx: StageContext
    ) -> AutoClassifyCandidate {
        let groupID = UUID()
        var profile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: groupID,
                semanticClass: semanticClass,
                sequenceIndex: seq,
                planeSummary: hit.summary,
                jobsite: ctx.jobsite,
                floorElevationY: ctx.floorY,
                flatnessRMSMeters: hit.flatnessRMSMeters
            )
        )
        profile.apsReadiness = APSAutomationReadiness(authoringIntent: .createNew, infillStatus: .needsOfficeInfill)
        let name = IFCBIMProfile.defaultGroupName(semanticClass: semanticClass, predefinedType: profile.predefinedType, mark: profile.tag)
        let selectedPts = hit.pointIndices.compactMap { $0 < ctx.points.count ? ctx.points[$0] : nil }
        let group = PointGroup(
            id: groupID,
            name: name,
            semanticClass: semanticClass,
            primitiveKind: .plane,
            pointCount: hit.pointIndices.count,
            bounds: BoundingBox3D.compute(from: selectedPts),
            planeSummary: hit.summary,
            bimProfile: profile
        )
        return AutoClassifyCandidate(
            displayName: name,
            semanticClass: semanticClass,
            confidencePercent: hit.confidencePercent,
            constraintBadges: hit.badges,
            pointCount: hit.pointIndices.count,
            isSelected: hit.confidencePercent >= 60,
            payload: .planarGroup(group, pointIndices: hit.pointIndices)
        )
    }

    // MARK: - Stage 1: Horizontal Datums (Floor & Ceilings)

    private struct HorizontalDatumResult {
        let floorY: Float?
        let primaryCeilingY: Float?
        let floorPlanes: [PlaneCandidateHit]
        let ceilingPlanes: [PlaneCandidateHit]
    }

    private static func extractHorizontalDatums(
        voxels: inout [AnalysisVoxel],
        points: [PointVertex],
        scanBounds: BoundingBox3D,
        slabTol: Float
    ) -> HorizontalDatumResult {
        let binSize: Float = 0.05
        let invBin = 1.0 / binSize
        var hist: [Int: [Int]] = [:]

        for idx in voxels.indices where voxels[idx].highConfCount > 0 && abs(voxels[idx].normal.y) > 0.80 && voxels[idx].planarity > 0.25 {
            let b = Int(floor(voxels[idx].centroid.y * invBin))
            hist[b, default: []].append(idx)
        }

        let scanH = max(0.5, scanBounds.size.y)
        let floorCutoffY = scanBounds.minY + scanH * 0.28

        // Floor peak (lowest strong bin)
        var bestFloorBin: Int?
        var bestFloorCount = 0
        for (bin, ids) in hist {
            let y = (Float(bin) + 0.5) * binSize
            if y <= floorCutoffY, ids.count > bestFloorCount, ids.count >= 25 {
                bestFloorCount = ids.count
                bestFloorBin = bin
            }
        }

        var floorY: Float?
        var floorPlanes: [PlaneCandidateHit] = []
        if let fBin = bestFloorBin {
            let approxY = (Float(fBin) + 0.5) * binSize
            var inliers: [Int] = []
            for idx in voxels.indices where !voxels[idx].consumed && voxels[idx].highConfCount > 0 && abs(voxels[idx].centroid.y - approxY) <= slabTol {
                if abs(voxels[idx].normal.y) > 0.70 || voxels[idx].planarity > 0.20 {
                    inliers.append(idx)
                }
            }
            if let fit = fitHorizontalSlab(voxels: &voxels, voxelIndices: inliers, outwardNormalY: -1.0, badge: "Finished Floor Datum") {
                floorY = fit.summary.origin.y
                floorPlanes.append(fit)
            }
        }

        let refFloor = floorY ?? scanBounds.minY
        // Ceiling peaks (up to 2 distinct levels >= FFE + 2.0m, separated by >= 0.25m)
        var ceilCandidates = hist.compactMap { bin, ids -> (bin: Int, y: Float, count: Int)? in
            let y = (Float(bin) + 0.5) * binSize
            guard y >= refFloor + 2.0, ids.count >= 25 else { return nil }
            return (bin, y, ids.count)
        }
        ceilCandidates.sort { $0.count > $1.count }

        var chosenCeilYs: [Float] = []
        var ceilingPlanes: [PlaneCandidateHit] = []
        for peak in ceilCandidates where chosenCeilYs.count < 2 {
            if chosenCeilYs.contains(where: { abs($0 - peak.y) < 0.25 }) { continue }
            var inliers: [Int] = []
            for idx in voxels.indices where !voxels[idx].consumed && voxels[idx].highConfCount > 0 && abs(voxels[idx].centroid.y - peak.y) <= slabTol {
                if abs(voxels[idx].normal.y) > 0.65 {
                    inliers.append(idx)
                }
            }
            let components = connectedComponents2D(indices: inliers, voxels: voxels, cellSize: 0.28) { p in
                SIMD2(p.x, p.z)
            }
            var acceptedAny = false
            for comp in components where comp.count >= 25 {
                let badge = chosenCeilYs.isEmpty ? "Primary Ceiling Datum" : "Secondary / Deck Ceiling"
                if let fit = fitHorizontalSlab(voxels: &voxels, voxelIndices: comp, outwardNormalY: 1.0, badge: badge) {
                    ceilingPlanes.append(fit)
                    acceptedAny = true
                }
            }
            if acceptedAny {
                chosenCeilYs.append(peak.y)
            }
        }

        _ = points
        return HorizontalDatumResult(
            floorY: floorY,
            primaryCeilingY: chosenCeilYs.min(),
            floorPlanes: floorPlanes,
            ceilingPlanes: ceilingPlanes
        )
    }

    private static func fitHorizontalSlab(
        voxels: inout [AnalysisVoxel],
        voxelIndices: [Int],
        outwardNormalY: Float,
        badge: String
    ) -> PlaneCandidateHit? {
        guard voxelIndices.count >= 20 else { return nil }
        let centroids = voxelIndices.map { voxels[$0].centroid }
        let eigen = SpatialRelationshipEngine.computeEigenDecomposition(of: centroids)
        var n = eigen.eigenvectors[0]
        if n.y * outwardNormalY < 0 { n = -n }
        let origin = eigen.centroid
        let refX = SIMD3<Float>(1, 0, 0)
        let uRaw = refX - n * simd_dot(refX, n)
        let axisU = simd_length(uRaw) > 1e-4 ? simd_normalize(uRaw) : SIMD3<Float>(0, 0, 1)
        let axisV = simd_normalize(simd_cross(n, axisU))

        var minU = Float.greatestFiniteMagnitude, maxU = -Float.greatestFiniteMagnitude
        var minV = Float.greatestFiniteMagnitude, maxV = -Float.greatestFiniteMagnitude
        var sumSq: Double = 0
        var allPoints: [Int] = []
        for idx in voxelIndices {
            let p = voxels[idx].centroid
            let rel = p - origin
            let d = Double(simd_dot(rel, n))
            sumSq += d * d
            let u = simd_dot(rel, axisU)
            let v = simd_dot(rel, axisV)
            minU = min(minU, u); maxU = max(maxU, u)
            minV = min(minV, v); maxV = max(maxV, v)
            allPoints.append(contentsOf: voxels[idx].allPointIndices)
            voxels[idx].consumed = true
        }
        let rms = Float(sqrt(sumSq / Double(voxelIndices.count)))
        let width = maxU - minU
        let height = maxV - minV
        guard width >= 0.6, height >= 0.6 else { return nil }

        var summary = PlanarObjectSummary(origin: origin, normal: n, widthMeters: width, heightMeters: height, depthThicknessMeters: rms * 2.0)
        summary.setLocalFrame(axisU: axisU, axisV: axisV, uRange: minU ... maxU, vRange: minV ... maxV)
        let conf = max(55, min(97, Int(95 - rms * 420)))
        return PlaneCandidateHit(
            summary: summary,
            pointIndices: allPoints,
            flatnessRMSMeters: rms,
            confidencePercent: conf,
            badges: [
                badge,
                String(format: "RMS %.1f cm", rms * 100),
            ]
        )
    }

    // MARK: - Stage 2: Constrained Vertical Envelope (Walls)

    private static func extractVerticalWalls(
        voxels: inout [AnalysisVoxel],
        dominantAzimuthDeg: Double,
        ctx: StageContext
    ) -> [PlaneCandidateHit] {
        let thetaRad = Float(dominantAzimuthDeg * .pi / 180.0)
        let axes: [(dir: SIMD3<Float>, tag: String)] = [
            (SIMD3(cos(thetaRad), 0, sin(thetaRad)), "Grid X"),
            (SIMD3(-sin(thetaRad), 0, cos(thetaRad)), "Grid Y"),
        ]
        let clearHeight = max(2.2, (ctx.ceilingY ?? (ctx.floorY + 3.0)) - ctx.floorY)
        let minHeight = min(1.60, clearHeight * 0.55)
        var hits: [PlaneCandidateHit] = []
        let distBin: Float = 0.06
        let invBin = 1.0 / distBin

        for axisSpec in axes {
            var hist: [Int: [Int]] = [:]
            for idx in voxels.indices where !voxels[idx].consumed && voxels[idx].highConfCount > 0 && abs(voxels[idx].normal.y) < 0.30 && voxels[idx].planarity > 0.22 {
                let alignment = abs(simd_dot(voxels[idx].normal, axisSpec.dir))
                guard alignment >= 0.90 else { continue }
                let d = simd_dot(voxels[idx].centroid, axisSpec.dir)
                hist[Int(floor(d * invBin)), default: []].append(idx)
            }

            let sortedBins = hist.filter { $0.value.count >= 25 }.sorted { $0.value.count > $1.value.count }
            var visitedDistances: [Float] = []

            for (bin, _) in sortedBins {
                let approxD = (Float(bin) + 0.5) * distBin
                if visitedDistances.contains(where: { abs($0 - approxD) < 0.28 }) { continue }

                var slice: [Int] = []
                for idx in voxels.indices where !voxels[idx].consumed && voxels[idx].highConfCount > 0 {
                    // Only gather voxels whose surface normal actually aligns with this wall axis
                    // (prevents cross-corridor slicing walls on noisy/rotated rooms!)
                    guard abs(voxels[idx].normal.y) < 0.35,
                          voxels[idx].planarity >= 0.18,
                          abs(simd_dot(voxels[idx].normal, axisSpec.dir)) >= 0.72 else {
                        continue
                    }
                    let d = simd_dot(voxels[idx].centroid, axisSpec.dir)
                    if abs(d - approxD) <= ctx.slabTol {
                        slice.append(idx)
                    }
                }
                guard slice.count >= 25 else { continue }

                let wallTangent = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), axisSpec.dir))
                let comps = connectedComponents2D(indices: slice, voxels: voxels, cellSize: 0.26) { p in
                    SIMD2(simd_dot(p, wallTangent), p.y)
                }

                for comp in comps where comp.count >= 35 {
                    let centroids = comp.map { voxels[$0].centroid }
                    let eigen = SpatialRelationshipEngine.computeEigenDecomposition(of: centroids)
                    var n = eigen.eigenvectors[0]
                    // Force horizontal normal stability on tall vertical walls
                    n.y = 0
                    let nLen = simd_length(n)
                    guard nLen > 0.5 else { continue }
                    n /= nLen
                    // Reject tilted / cross-room false fits
                    guard abs(simd_dot(n, axisSpec.dir)) >= 0.85 else { continue }
                    let origin = eigen.centroid

                    let axisV = SIMD3<Float>(0, 1, 0)
                    let axisU = simd_normalize(simd_cross(axisV, n))

                    var minU = Float.greatestFiniteMagnitude, maxU = -Float.greatestFiniteMagnitude
                    var minV = Float.greatestFiniteMagnitude, maxV = -Float.greatestFiniteMagnitude
                    var sumSq: Double = 0
                    for idx in comp {
                        let rel = voxels[idx].centroid - origin
                        let d = Double(simd_dot(rel, n))
                        sumSq += d * d
                        let u = simd_dot(rel, axisU)
                        let v = simd_dot(rel, axisV)
                        minU = min(minU, u); maxU = max(maxU, u)
                        minV = min(minV, v); maxV = max(maxV, v)
                    }
                    let width = maxU - minU
                    let height = maxV - minV
                    let worldBot = origin.y + minV
                    let worldTop = origin.y + maxV
                    let isGrounded = abs(worldBot - ctx.floorY) <= 0.45
                    let touchesCeiling = ctx.ceilingY.map { abs(worldTop - $0) <= 0.45 } ?? false
                    let rmsCheck = Float(sqrt(sumSq / Double(comp.count)))
                    let fillRatio = Float(comp.count) * (ctx.voxelSize * ctx.voxelSize) / max(0.05, width * height)

                    // Guard against sparse window-ray fans & thick non-planar drift blobs
                    guard width >= 0.85,
                          height >= minHeight,
                          isGrounded || touchesCeiling,
                          fillRatio >= 0.14,
                          rmsCheck <= max(0.055, ctx.slabTol * 0.85) else {
                        continue
                    }

                    // Snap top/bottom to architectural datums when close
                    var badges = [axisSpec.tag]
                    if abs(worldBot - ctx.floorY) <= 0.20 {
                        minV = ctx.floorY - origin.y
                        badges.append("Floor-Anchored")
                    }
                    if let ceilY = ctx.ceilingY, abs(worldTop - ceilY) <= 0.25 {
                        maxV = ceilY - origin.y
                        badges.append("Ceiling-Snapped")
                    }

                    // Outward +Normal via two-sided cloud split check
                    let oriented = SpatialRelationshipEngine.orientNormalAwayFromInterior(
                        normal: n,
                        origin: origin,
                        interiorCentroid: SIMD3(0, ctx.floorY + clearHeight * 0.5, 0)
                    )
                    var model = PlanarSelectionModel(
                        mode: .fivePoint,
                        pickedPoints: [],
                        innerPickedPoints: [],
                        primaryAuxPickedPoints: [],
                        secondaryAuxPickedPoints: [],
                        origin: origin,
                        normal: oriented,
                        axisU: simd_dot(oriented, n) < 0 ? -axisU : axisU,
                        axisV: axisV,
                        ap1Offset: -ctx.slabTol,
                        ap2Offset: ctx.slabTol,
                        ap3Offset: nil,
                        ap4Offset: nil,
                        minU: simd_dot(oriented, n) < 0 ? -maxU : minU,
                        maxU: simd_dot(oriented, n) < 0 ? -minU : maxU,
                        minV: minV,
                        maxV: maxV,
                        useSeededConnectedBounds: true,
                        zoneMode: .fullEnvelope,
                        polarity: .inner,
                        invertScope: .wholeScan,
                        parentScopeBounds: nil,
                        confidenceRating: .notApplicable,
                        coreIndices: [],
                        fringeIndices: [],
                        outerFootprintIndices: [],
                        invertedIndices: []
                    )
                    SpatialRelationshipEngine.orientPlanarSelection(&model, in: ctx.points, viewerPosition: nil)

                    let rms = Float(sqrt(sumSq / Double(comp.count)))
                    var allIndices: [Int] = []
                    for idx in comp {
                        allIndices.append(contentsOf: voxels[idx].allPointIndices)
                        voxels[idx].consumed = true
                    }
                    var summary = PlanarObjectSummary(
                        origin: model.origin,
                        normal: model.normal,
                        widthMeters: model.widthMeters,
                        heightMeters: model.heightMeters,
                        depthThicknessMeters: rms * 2.0
                    )
                    summary.setLocalFrame(axisU: model.axisU, axisV: model.axisV, uRange: model.minU ... model.maxU, vRange: model.minV ... model.maxV)
                    badges.append(String(format: "RMS %.1f cm", rms * 100))
                    let conf = max(55, min(94, Int(90 - rms * 380 + (isGrounded ? 4 : 0))))
                    hits.append(PlaneCandidateHit(summary: summary, pointIndices: allIndices, flatnessRMSMeters: rms, confidencePercent: conf, badges: badges))
                    visitedDistances.append(approxD)
                }
            }
        }
        return deduplicateOverlappingWalls(hits)
    }

    private static func deduplicateOverlappingWalls(_ hits: [PlaneCandidateHit]) -> [PlaneCandidateHit] {
        let sorted = hits.sorted { $0.pointIndices.count > $1.pointIndices.count }
        var kept: [PlaneCandidateHit] = []
        for cand in sorted {
            let cs = cand.summary
            let cFrame = cs.resolvedLocalFrame(fallbackBounds: nil)
            let cAxisU = cFrame.axisU
            let cMinU = cFrame.minU
            let cMaxU = cFrame.maxU
            let cCenter = cs.origin + cAxisU * ((cMinU + cMaxU) * 0.5)
            let cHalfW = max(0.05, cs.widthMeters * 0.5)

            var isDuplicate = false
            for ref in kept {
                let rs = ref.summary
                guard abs(simd_dot(cs.normal, rs.normal)) > 0.92 else { continue }
                let planeOffset = abs(simd_dot(cCenter - rs.origin, rs.normal))
                guard planeOffset < 0.22 else { continue }
                let rFrame = rs.resolvedLocalFrame(fallbackBounds: nil)
                let rAxisU = rFrame.axisU
                let rMinU = rFrame.minU
                let rMaxU = rFrame.maxU
                let projCenter = simd_dot(cCenter - rs.origin, rAxisU)
                let ovMin = max(rMinU, projCenter - cHalfW)
                let ovMax = min(rMaxU, projCenter + cHalfW)
                let overlap = max(0, ovMax - ovMin)
                let shorter = max(0.1, min(cs.widthMeters, rs.widthMeters))
                if overlap / shorter > 0.40 {
                    isDuplicate = true
                    break
                }
            }
            if !isDuplicate {
                kept.append(cand)
            }
        }
        return kept
    }

    // MARK: - Stage 3: Wall-Hosted Openings & Wall-Anchored Trim

    private static func extractOpenings(walls: [PointGroup], ctx: StageContext) -> [AutoClassifyCandidate] {
        var results: [AutoClassifyCandidate] = []
        for wall in walls {
            guard let s = wall.planeSummary, let b = wall.bounds else { continue }
            let frame = s.resolvedLocalFrame(fallbackBounds: b)
            let localCloud = ctx.points.filter { pt in
                pt.x >= b.minX - 0.2 && pt.x <= b.maxX + 0.2
                    && pt.y >= b.minY - 0.2 && pt.y <= b.maxY + 0.2
                    && pt.z >= b.minZ - 0.2 && pt.z <= b.maxZ + 0.2
            }
            guard localCloud.count >= 50 else { continue }
            let model = PlanarSelectionModel(
                mode: .fivePoint,
                pickedPoints: [],
                innerPickedPoints: [],
                primaryAuxPickedPoints: [],
                secondaryAuxPickedPoints: [],
                origin: s.origin,
                normal: s.normal,
                axisU: frame.axisU,
                axisV: frame.axisV,
                ap1Offset: -ctx.slabTol,
                ap2Offset: ctx.slabTol,
                ap3Offset: nil,
                ap4Offset: nil,
                minU: frame.minU,
                maxU: frame.maxU,
                minV: frame.minV,
                maxV: frame.maxV,
                useSeededConnectedBounds: true,
                zoneMode: .fullEnvelope,
                polarity: .inner,
                invertScope: .wholeScan,
                parentScopeBounds: nil,
                confidenceRating: .notApplicable,
                coreIndices: [],
                fringeIndices: [],
                outerFootprintIndices: [],
                invertedIndices: []
            )
            let detected = WallOpeningDetector.detectOpenings(
                on: model,
                in: localCloud,
                wallName: wall.name,
                wallGroupID: wall.id,
                floorElevationY: ctx.floorY
            )
            for (idx, opening) in detected.enumerated() {
                var copy = opening
                var profile = IFCBIMProfile.makeForOpening(opening, sequenceIndex: idx + 1, jobsite: ctx.jobsite)
                profile.apsReadiness = APSAutomationReadiness(authoringIntent: .createNew, infillStatus: .needsOfficeInfill)
                copy.bimProfile = profile
                let sillBadge = String(format: "Sill %.2f m AFF", opening.sillHeightAFFMeters)
                results.append(AutoClassifyCandidate(
                    displayName: "\(profile.ifcEntity) [\(profile.predefinedType)] - \(profile.tag) • \(wall.name)",
                    semanticClass: opening.openingClass,
                    confidencePercent: 78,
                    constraintBadges: ["Wall-Hosted Void", sillBadge],
                    pointCount: 0,
                    isSelected: true,
                    payload: .opening(copy)
                ))
            }
        }
        return results
    }

    private static func extractWallAnchoredTrim(
        voxels: inout [AnalysisVoxel],
        walls: [PointGroup],
        ctx: StageContext
    ) -> [PlaneCandidateHit] {
        var hits: [PlaneCandidateHit] = []
        for wall in walls {
            guard let s = wall.planeSummary else { continue }
            let frame = s.resolvedLocalFrame(fallbackBounds: wall.bounds)
            var nearVoxels: [Int] = []
            for idx in voxels.indices where !voxels[idx].consumed && voxels[idx].highConfCount > 0 {
                let rel = voxels[idx].centroid - s.origin
                let d = simd_dot(rel, s.normal)
                // Protrudes 2–16 cm inward from the scanned wall face (opposite +Normal)
                guard d <= -0.02, d >= -0.16 else { continue }
                let u = simd_dot(rel, frame.axisU)
                let v = simd_dot(rel, frame.axisV)
                if u >= frame.minU - 0.1, u <= frame.maxU + 0.1, v >= frame.minV - 0.1, v <= frame.maxV + 0.1 {
                    nearVoxels.append(idx)
                }
            }
            let comps = connectedComponents2D(indices: nearVoxels, voxels: voxels, cellSize: 0.16) { p in
                let rel = p - s.origin
                return SIMD2(simd_dot(rel, frame.axisU), simd_dot(rel, frame.axisV))
            }
            for comp in comps where comp.count >= 8 {
                var minU = Float.greatestFiniteMagnitude, maxU = -Float.greatestFiniteMagnitude
                var minV = Float.greatestFiniteMagnitude, maxV = -Float.greatestFiniteMagnitude
                var allPts: [Int] = []
                for idx in comp {
                    let rel = voxels[idx].centroid - s.origin
                    let u = simd_dot(rel, frame.axisU)
                    let v = simd_dot(rel, frame.axisV)
                    minU = min(minU, u); maxU = max(maxU, u)
                    minV = min(minV, v); maxV = max(maxV, v)
                }
                let w = maxU - minU
                let h = maxV - minV
                let maxDim = max(w, h)
                let minDim = min(w, h)
                guard minDim >= 0.08, (w * h) >= 0.08, maxDim >= 0.55, minDim <= 0.24, maxDim / max(0.01, minDim) >= 3.0 else { continue }
                for idx in comp {
                    allPts.append(contentsOf: voxels[idx].allPointIndices)
                    voxels[idx].consumed = true
                }
                var summary = PlanarObjectSummary(origin: s.origin, normal: s.normal, widthMeters: w, heightMeters: h, depthThicknessMeters: 0.04)
                summary.setLocalFrame(axisU: frame.axisU, axisV: frame.axisV, uRange: minU ... maxU, vRange: minV ... maxV)
                hits.append(PlaneCandidateHit(
                    summary: summary,
                    pointIndices: allPts,
                    flatnessRMSMeters: 0.015,
                    confidencePercent: 66,
                    badges: ["Wall-Anchored Strip", wall.name]
                ))
            }
        }
        return hits
    }

    // MARK: - Stages 4 & 5: Residual 3D Components -> MEP & Interior Objects

    private static func tryClassifyMEPCluster(
        voxelIndices: [Int],
        voxels: inout [AnalysisVoxel],
        nextSeq: (SemanticClass) -> Int,
        ctx: StageContext
    ) -> AutoClassifyCandidate? {
        guard voxelIndices.count >= 10 else { return nil }
        let pts = voxelIndices.map { voxels[$0].centroid }
        let eigen = SpatialRelationshipEngine.computeEigenDecomposition(of: pts)
        let axis = eigen.eigenvectors[2]
        let u = eigen.eigenvectors[1]
        let v = eigen.eigenvectors[0]
        let center = eigen.centroid

        var minT = Float.greatestFiniteMagnitude, maxT = -Float.greatestFiniteMagnitude
        var minU = Float.greatestFiniteMagnitude, maxU = -Float.greatestFiniteMagnitude
        var minV = Float.greatestFiniteMagnitude, maxV = -Float.greatestFiniteMagnitude
        var minY = Float.greatestFiniteMagnitude
        var radialDists: [Float] = []
        radialDists.reserveCapacity(pts.count)

        for p in pts {
            let rel = p - center
            let t = simd_dot(rel, axis)
            let pu = simd_dot(rel, u)
            let pv = simd_dot(rel, v)
            minT = min(minT, t); maxT = max(maxT, t)
            minU = min(minU, pu); maxU = max(maxU, pu)
            minV = min(minV, pv); maxV = max(maxV, pv)
            minY = min(minY, p.y)
            radialDists.append(sqrt(pu * pu + pv * pv))
        }

        let length = maxT - minT
        let width = max(0.03, maxU - minU)
        let height = max(0.03, maxV - minV)
        let crossMax = max(width, height)
        let crossMin = min(width, height)
        let aspect = length / max(0.05, crossMax)
        let clearHeight = max(2.2, (ctx.ceilingY ?? (ctx.floorY + 3.0)) - ctx.floorY)
        let isVerticalRiser = abs(axis.y) > 0.85 && length >= 1.4
        let isOverhead = minY - ctx.floorY >= 1.55

        guard length >= 0.85, aspect >= 2.3, isOverhead || isVerticalRiser else { return nil }

        let sortedR = radialDists.sorted()
        let medianR = sortedR[sortedR.count / 2]
        let q1R = sortedR[sortedR.count / 4]
        let q3R = sortedR[(sortedR.count * 3) / 4]
        let start = center + axis * minT
        let end = center + axis * maxT
        let centerlineY = (start.y + end.y) * 0.5
        let seq: Int
        let run: MEPRunPrimitive3D
        let badges: [String]
        let confidence: Int

        if crossMax <= 0.24 {
            let minPipeAspect: Float = crossMax <= 0.12 ? 2.6 : 3.2
            guard aspect >= minPipeAspect else { return nil }
            if isVerticalRiser, crossMax > 0.20 { return nil }
            // Cylindrical radial tightness check (rejects messy wall/cabinet edge scraps)
            guard (q3R - q1R) / max(0.02, medianR) <= 0.85 else { return nil }

            let radius = max(0.015, min(0.12, medianR))
            let semClass: SemanticClass = radius <= 0.036 ? .conduit : .pipe
            seq = nextSeq(semClass)
            let tradeLabel = semClass == .conduit
                ? String(format: "%.0f mm Conduit", radius * 2000)
                : String(format: "%.1f\" Pipe", radius * 2.0 * 39.3701)
            let runName = semClass == .conduit
                ? String(format: "IfcCableCarrierSegment [CONDUITSEGMENT] - CND-%02d", seq)
                : String(format: "IfcPipeSegment [RIGIDSEGMENT] - P-%02d", seq)
            run = MEPRunPrimitive3D(
                name: runName,
                semanticClass: semClass,
                kind: .cylinder,
                start: start,
                end: end,
                axis: axis,
                radiusMeters: radius,
                widthMeters: radius * 2.0,
                heightMeters: radius * 2.0,
                centerlineElevationAFFMeters: centerlineY - ctx.floorY,
                bottomElevationAFFMeters: centerlineY - radius - ctx.floorY,
                pointCount: voxelIndices.reduce(0) { $0 + voxels[$1].allPointIndices.count },
                tradeSizeLabel: tradeLabel
            )
            badges = [isVerticalRiser ? "Vertical Riser" : "Overhead Linear Run", tradeLabel]
            confidence = min(90, Int(62 + min(26, aspect * 3.0)))
        } else if crossMax <= 0.90 {
            // Strict overhead horizontal rectangular duct guards (prevents residential cabinet/wall-corner false positives!)
            guard minY - ctx.floorY >= min(1.90, clearHeight * 0.68),
                  abs(axis.y) < 0.35,
                  aspect >= 2.5,
                  crossMin >= 0.14 else {
                return nil
            }
            let faceAlignedCount = voxelIndices.count { idx in
                voxels[idx].planarity > 0.20 && abs(simd_dot(voxels[idx].normal, axis)) < 0.42
            }
            guard Float(faceAlignedCount) / Float(max(1, voxelIndices.count)) >= 0.40 else {
                return nil
            }
            seq = nextSeq(.duct)
            let dimsLabel = String(format: "%.0f×%.0f cm", width * 100, height * 100)
            run = MEPRunPrimitive3D(
                name: String(format: "IfcDuctSegment [RIGIDSEGMENT] - D-%02d", seq),
                semanticClass: .duct,
                kind: .rectangularDuct,
                start: start,
                end: end,
                axis: axis,
                radiusMeters: crossMax * 0.5,
                widthMeters: width,
                heightMeters: height,
                centerlineElevationAFFMeters: centerlineY - ctx.floorY,
                bottomElevationAFFMeters: centerlineY - height * 0.5 - ctx.floorY,
                pointCount: voxelIndices.reduce(0) { $0 + voxels[$1].allPointIndices.count },
                tradeSizeLabel: dimsLabel
            )
            badges = ["Overhead Duct", dimsLabel]
            confidence = min(86, Int(58 + min(24, aspect * 2.6)))
        } else {
            return nil
        }

        var enriched = run
        var profile = IFCBIMProfile.makeForMEPRun(run, sequenceIndex: seq, jobsite: ctx.jobsite)
        profile.apsReadiness = APSAutomationReadiness(authoringIntent: .createNew, infillStatus: .needsOfficeInfill)
        enriched.bimProfile = profile

        var allPts: [Int] = []
        for idx in voxelIndices {
            allPts.append(contentsOf: voxels[idx].allPointIndices)
            voxels[idx].consumed = true
        }
        return AutoClassifyCandidate(
            displayName: "\(enriched.name) (\(enriched.tradeSizeLabel))",
            semanticClass: enriched.semanticClass,
            confidencePercent: confidence,
            constraintBadges: badges,
            pointCount: allPts.count,
            isSelected: confidence >= 60,
            payload: .mepRun(enriched, pointIndices: allPts)
        )
    }

    private static func tryClassifyInteriorCluster(
        voxelIndices: [Int],
        voxels: inout [AnalysisVoxel],
        ctx: StageContext
    ) -> (semanticClass: SemanticClass, planeHit: PlaneCandidateHit)? {
        guard voxelIndices.count >= 18 else { return nil }
        var minP = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maxP = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        var topFlatCount = 0
        var topTotalCount = 0
        for idx in voxelIndices {
            let p = voxels[idx].centroid
            minP = simd_min(minP, p)
            maxP = simd_max(maxP, p)
        }
        let span = maxP - minP
        let footprint = span.x * span.z
        guard minP.y <= ctx.floorY + 0.55, footprint >= 0.20 else { return nil }

        for idx in voxelIndices where voxels[idx].centroid.y >= maxP.y - 0.12 {
            topTotalCount += 1
            if abs(voxels[idx].normal.y) > 0.65 {
                topFlatCount += 1
            }
        }
        let topHeightAFF = maxP.y - ctx.floorY
        let topFlatRatio = topTotalCount > 0 ? Float(topFlatCount) / Float(topTotalCount) : 0
        var allPts: [Int] = []
        for idx in voxelIndices {
            allPts.append(contentsOf: voxels[idx].allPointIndices)
            voxels[idx].consumed = true
        }

        if topHeightAFF >= 0.55, topHeightAFF <= 1.15, topFlatRatio >= 0.22 {
            let origin = SIMD3<Float>((minP.x + maxP.x) * 0.5, maxP.y, (minP.z + maxP.z) * 0.5)
            var summary = PlanarObjectSummary(origin: origin, normal: SIMD3(0, -1, 0), widthMeters: span.x, heightMeters: span.z, depthThicknessMeters: min(0.08, topHeightAFF))
            summary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 0, 1), uRange: -span.x * 0.5 ... span.x * 0.5, vRange: -span.z * 0.5 ... span.z * 0.5)
            return (.surface, PlaneCandidateHit(
                summary: summary,
                pointIndices: allPts,
                flatnessRMSMeters: 0.018,
                confidencePercent: 72,
                badges: ["Floor-Supported", String(format: "Top %.2f m AFF", topHeightAFF)]
            ))
        }

        if span.y >= 0.75 {
            let origin = SIMD3<Float>((minP.x + maxP.x) * 0.5, (minP.y + maxP.y) * 0.5, maxP.z)
            let n = SIMD3<Float>(0, 0, -1)
            var summary = PlanarObjectSummary(origin: origin, normal: n, widthMeters: span.x, heightMeters: span.y, depthThicknessMeters: span.z)
            summary.setLocalFrame(axisU: SIMD3(-1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -span.x * 0.5 ... span.x * 0.5, vRange: -span.y * 0.5 ... span.y * 0.5)
            return (.object, PlaneCandidateHit(
                summary: summary,
                pointIndices: allPts,
                flatnessRMSMeters: 0.03,
                confidencePercent: 64,
                badges: ["Floor-Supported Volume", String(format: "H %.2f m", span.y)]
            ))
        }
        return nil
    }

    // MARK: - Spatial Connected Components

    private static func connectedComponents2D(
        indices: [Int],
        voxels: [AnalysisVoxel],
        cellSize: Float,
        project: (SIMD3<Float>) -> SIMD2<Float>
    ) -> [[Int]] {
        let inv = 1.0 / max(0.05, cellSize)
        var grid: [CellKey2D: [Int]] = [:]
        for idx in indices {
            let uv = project(voxels[idx].centroid)
            let key = CellKey2D(u: Int32(floor(uv.x * inv)), v: Int32(floor(uv.y * inv)))
            grid[key, default: []].append(idx)
        }

        var visitedCells = Set<CellKey2D>()
        var components: [[Int]] = []
        for startKey in grid.keys where !visitedCells.contains(startKey) {
            var queue = [startKey]
            visitedCells.insert(startKey)
            var comp: [Int] = []
            var head = 0
            while head < queue.count {
                let curr = queue[head]
                head += 1
                if let members = grid[curr] {
                    comp.append(contentsOf: members)
                }
                for du in Int32(-1) ... Int32(1) {
                    for dv in Int32(-1) ... Int32(1) {
                        if du == 0 && dv == 0 { continue }
                        let nb = CellKey2D(u: curr.u + du, v: curr.v + dv)
                        if grid[nb] != nil, !visitedCells.contains(nb) {
                            visitedCells.insert(nb)
                            queue.append(nb)
                        }
                    }
                }
            }
            components.append(comp)
        }
        return components
    }

    private static func clusterRemainingVoxels(
        voxels: [AnalysisVoxel],
        keyToIndex: [VoxelKey3D: Int],
        minVoxels: Int
    ) -> [[Int]] {
        var visited = Set<Int>()
        var clusters: [[Int]] = []
        for startIdx in voxels.indices where !voxels[startIdx].consumed && voxels[startIdx].highConfCount > 0 && !visited.contains(startIdx) {
            var queue = [startIdx]
            visited.insert(startIdx)
            var head = 0
            while head < queue.count {
                let curr = queue[head]
                head += 1
                let k = voxels[curr].key
                for dx in Int32(-1) ... Int32(1) {
                    for dy in Int32(-1) ... Int32(1) {
                        for dz in Int32(-1) ... Int32(1) {
                            if dx == 0 && dy == 0 && dz == 0 { continue }
                            if let nbIdx = keyToIndex[VoxelKey3D(x: k.x + dx, y: k.y + dy, z: k.z + dz)],
                               !voxels[nbIdx].consumed,
                               voxels[nbIdx].highConfCount > 0,
                               !visited.contains(nbIdx) {
                                visited.insert(nbIdx)
                                queue.append(nbIdx)
                            }
                        }
                    }
                }
            }
            if queue.count >= minVoxels {
                clusters.append(queue)
            }
        }
        return clusters
    }
}
