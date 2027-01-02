import Foundation
import simd

/// Right-handed Z-Up orthonormal local placement frame (`IfcAxis2Placement3D` / STEP `AXIS2_PLACEMENT_3D`).
public struct LocalPlacement3D: Codable, Equatable, Hashable, Sendable {
    public var originX: Double
    public var originY: Double
    public var originZ: Double
    public var axisZX: Double
    public var axisZY: Double
    public var axisZZ: Double
    public var refDirXX: Double
    public var refDirXY: Double
    public var refDirXZ: Double

    public static let identity = LocalPlacement3D(
        origin: .zero,
        axisZ: SIMD3<Double>(0, 0, 1),
        refDirectionX: SIMD3<Double>(1, 0, 0)
    )

    public init(origin: SIMD3<Double>, axisZ: SIMD3<Double>, refDirectionX: SIMD3<Double>) {
        let zNorm = simd_length(axisZ) > 1e-9 ? simd_normalize(axisZ) : SIMD3<Double>(0, 0, 1)
        // Gram-Schmidt orthogonalize refDirectionX against axisZ
        var xRaw = refDirectionX - zNorm * simd_dot(refDirectionX, zNorm)
        if simd_length(xRaw) < 1e-6 {
            let fallback = abs(zNorm.z) < 0.85 ? SIMD3<Double>(0, 0, 1) : SIMD3<Double>(1, 0, 0)
            xRaw = simd_cross(fallback, zNorm)
        }
        let xNorm = simd_normalize(xRaw)

        originX = origin.x
        originY = origin.y
        originZ = origin.z
        axisZX = zNorm.x
        axisZY = zNorm.y
        axisZZ = zNorm.z
        refDirXX = xNorm.x
        refDirXY = xNorm.y
        refDirXZ = xNorm.z
    }

    public var origin: SIMD3<Double> { SIMD3<Double>(originX, originY, originZ) }
    public var axisZ: SIMD3<Double> { simd_normalize(SIMD3<Double>(axisZX, axisZY, axisZZ)) }
    public var refDirectionX: SIMD3<Double> { simd_normalize(SIMD3<Double>(refDirXX, refDirXY, refDirXZ)) }
    public var axisY: SIMD3<Double> { simd_normalize(simd_cross(axisZ, refDirectionX)) }

    public func toMatrix4x4() -> simd_double4x4 {
        let x = refDirectionX
        let y = axisY
        let z = axisZ
        let o = origin
        return simd_double4x4(
            SIMD4<Double>(x.x, x.y, x.z, 0),
            SIMD4<Double>(y.x, y.y, y.z, 0),
            SIMD4<Double>(z.x, z.y, z.z, 0),
            SIMD4<Double>(o.x, o.y, o.z, 1)
        )
    }

    public func composed(with childRelative: LocalPlacement3D) -> LocalPlacement3D {
        let m = toMatrix4x4() * childRelative.toMatrix4x4()
        let o = SIMD3<Double>(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        let x = SIMD3<Double>(m.columns.0.x, m.columns.0.y, m.columns.0.z)
        let z = SIMD3<Double>(m.columns.2.x, m.columns.2.y, m.columns.2.z)
        return LocalPlacement3D(origin: o, axisZ: z, refDirectionX: x)
    }

    /// Computes the exact relative transform `parent⁻¹ * child` so child coordinates sit inside parent's frame.
    public static func relative(childWorld: LocalPlacement3D, parentWorld: LocalPlacement3D) -> LocalPlacement3D {
        let m = parentWorld.toMatrix4x4().inverse * childWorld.toMatrix4x4()
        let o = SIMD3<Double>(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        let x = SIMD3<Double>(m.columns.0.x, m.columns.0.y, m.columns.0.z)
        let z = SIMD3<Double>(m.columns.2.x, m.columns.2.y, m.columns.2.z)
        return LocalPlacement3D(origin: o, axisZ: z, refDirectionX: x)
    }
}

/// Canonical parametric swept solid shared 1:1 between IFC4 (`IfcExtrudedAreaSolid`) and STEP AP242 B-Rep (`MANIFOLD_SOLID_BREP`).
/// Convention: profile centered at local `(0, 0)` in XY, extruded along local `+Z` from `0` to `+lengthZ/heightZ`.
public enum ParametricSolid3D: Codable, Equatable, Hashable, Sendable {
    case extrudedBox(lengthX: Double, widthY: Double, heightZ: Double)
    case extrudedCylinder(radius: Double, lengthZ: Double)
}

/// Recursive manufactured child component / sub-assembly (e.g., screws -> plate -> doorknob -> door -> wall).
public struct ChildAssemblyComponent: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var globalId: String
    public var name: String
    public var ifcEntity: String
    public var partNumber: String
    public var cadSourceRef: String
    public var material: String
    public var relativePlacement: LocalPlacement3D
    public var solid: ParametricSolid3D
    public var apsReadiness: APSAutomationReadiness
    public var children: [ChildAssemblyComponent]

    public init(
        id: UUID = UUID(),
        globalId: String? = nil,
        name: String,
        ifcEntity: String = "IfcElementAssembly",
        partNumber: String = "",
        cadSourceRef: String = "",
        material: String = "",
        relativePlacement: LocalPlacement3D = .identity,
        solid: ParametricSolid3D,
        apsReadiness: APSAutomationReadiness = APSAutomationReadiness(authoringIntent: .referenceOnly, infillStatus: .fieldVerifiedReady),
        children: [ChildAssemblyComponent] = []
    ) {
        self.id = id
        self.globalId = globalId ?? IFCGlobalID.encode(uuid: id)
        self.name = name
        self.ifcEntity = ifcEntity
        self.partNumber = partNumber
        self.cadSourceRef = cadSourceRef
        self.material = material
        self.relativePlacement = relativePlacement
        self.solid = solid
        self.apsReadiness = apsReadiness
        self.children = children
    }
}

public struct BIMExportContext: Sendable {
    public let metadata: ScanMetadata
    public let groups: [PointGroup]
    public let openings: [WallOpening3D]
    public let mepRuns: [MEPRunPrimitive3D]
    public let penetrations: [Penetration3D]
    public let qaReport: ScanToBIMQAReport?
    public let inferredRelationships: [IFCInferredRelationship]

    public init(
        metadata: ScanMetadata,
        groups: [PointGroup] = [],
        openings: [WallOpening3D] = [],
        mepRuns: [MEPRunPrimitive3D] = [],
        penetrations: [Penetration3D] = [],
        qaReport: ScanToBIMQAReport? = nil,
        inferredRelationships: [IFCInferredRelationship] = []
    ) {
        self.metadata = metadata
        self.groups = groups
        self.openings = openings
        self.mepRuns = mepRuns
        self.penetrations = penetrations
        self.qaReport = qaReport
        self.inferredRelationships = inferredRelationships
    }
}

public struct BIMAssemblyNode: Identifiable, Sendable {
    public let id: UUID
    public let globalId: String
    public let name: String
    public let ifcEntity: String
    public let predefinedType: String
    public let objectType: String
    public let tag: String
    public let semanticClass: SemanticClass
    public let worldPlacement: LocalPlacement3D
    public let relativePlacement: LocalPlacement3D
    public let solid: ParametricSolid3D?
    public let bimProfile: IFCBIMProfile?
    public let partNumber: String?
    public let cadSourceRef: String?
    public let material: String?
    public let isVoidOpening: Bool
    public let fillsOpeningID: UUID?
    public let voidsHostID: UUID?
    public let apsReadiness: APSAutomationReadiness?
    public var children: [BIMAssemblyNode]
}

public struct BIMAssemblyTree: Sendable {
    public let projectName: String
    public let siteName: String
    public let buildingName: String
    public let storeyName: String
    public let spaceName: String?
    public let storeyElevationMeters: Double
    public let spatialReference: SpatialReferenceSystem
    public let formaContext: FormaProjectContext
    public let captureQuality: CaptureQualitySummary?
    public let qaReport: ScanToBIMQAReport?
    public let inferredRelationships: [IFCInferredRelationship]
    public let elements: [BIMAssemblyNode]
}

/// Builds a single nested Z-Up assembly tree shared by both IFC4 (`.ifc`) and STEP AP242 (`.stp`).
public enum BIMAssemblyTreeBuilder {
    public static func build(from context: BIMExportContext) -> BIMAssemblyTree {
        let meta = context.metadata
        let jobsite = meta.jobsite
        let forma = jobsite.formaContext ?? FormaProjectContext(
            formaProjectName: jobsite.projectName.isEmpty ? meta.name : jobsite.projectName,
            revitCloudModelName: meta.name
        )
        let projectName = forma.formaProjectName.isEmpty ? (jobsite.projectName.isEmpty ? meta.name : jobsite.projectName) : forma.formaProjectName
        let buildingName = jobsite.projectName.isEmpty ? "Building 1" : jobsite.projectName
        let storeyName = jobsite.buildingLevel.isEmpty ? "Level 1" : jobsite.buildingLevel
        let trimmedZone = jobsite.roomZone.trimmingCharacters(in: .whitespacesAndNewlines)
        let spaceName = trimmedZone.isEmpty ? nil : trimmedZone
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: context.groups, fallbackMinY: meta.bounds.minY) ?? 0.0
        let storeyElevation = Double(floorY)
        let storeyWorld = LocalPlacement3D(origin: SIMD3<Double>(0, 0, storeyElevation), axisZ: SIMD3(0, 0, 1), refDirectionX: SIMD3(1, 0, 0))

        var topElements: [BIMAssemblyNode] = []
        var consumedOpeningIDs = Set<UUID>()
        var consumedPenIDs = Set<UUID>()

        // 1. Groups (Walls, Floors, Ceilings, Surfaces) + hosted Void Openings + Doors/Windows + Penetrations + MCAD children
        for (idx, group) in context.groups.enumerated() {
            let profile = group.bimProfile ?? IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: group.semanticClass,
                    sequenceIndex: idx + 1,
                    planeSummary: group.planeSummary,
                    jobsite: jobsite,
                    floorElevationY: floorY
                )
            )
            let (worldPlacement, solid) = resolveGroupGeometry(group: group, profile: profile, fallbackFloorY: floorY)
            let relPlacement = LocalPlacement3D.relative(childWorld: worldPlacement, parentWorld: storeyWorld)

            var children: [BIMAssemblyNode] = []

            if group.semanticClass == .wall {
                let wallThickness = Double(profile.revitWall?.nominalThicknessMeters ?? 0.1524)

                // Hosted Doors / Windows -> IfcOpeningElement void -> IfcDoor/IfcWindow filler
                let hostedOpenings = context.openings.filter {
                    $0.parentWallGroupID == group.id || $0.parentWallName == group.name
                }
                for (oIdx, opening) in hostedOpenings.enumerated() {
                    consumedOpeningIDs.insert(opening.id)
                    let openProfile = opening.bimProfile ?? IFCBIMProfile.makeForOpening(opening, sequenceIndex: oIdx + 1, jobsite: jobsite)
                    let openWorld = resolveOpeningWorldPlacement(opening: opening, wallWorld: worldPlacement)
                    let openRel = LocalPlacement3D.relative(childWorld: openWorld, parentWorld: worldPlacement)
                    let voidSolid = ParametricSolid3D.extrudedBox(
                        lengthX: max(0.05, Double(opening.widthMeters)),
                        widthY: wallThickness + 0.04,
                        heightZ: max(0.05, Double(opening.heightMeters))
                    )
                    if openProfile.ifcEntity.uppercased() == "IFCOPENINGELEMENT" {
                        children.append(BIMAssemblyNode(
                            id: opening.id,
                            globalId: openProfile.globalId,
                            name: opening.name,
                            ifcEntity: "IfcOpeningElement",
                            predefinedType: openProfile.predefinedType,
                            objectType: openProfile.objectType,
                            tag: openProfile.tag,
                            semanticClass: opening.openingClass,
                            worldPlacement: openWorld,
                            relativePlacement: openRel,
                            solid: voidSolid,
                            bimProfile: openProfile,
                            partNumber: nil,
                            cadSourceRef: nil,
                            material: nil,
                            isVoidOpening: true,
                            fillsOpeningID: nil,
                            voidsHostID: group.id,
                            apsReadiness: openProfile.apsReadiness,
                            children: []
                        ))
                        continue
                    }
                    let fillerSolid = ParametricSolid3D.extrudedBox(
                        lengthX: max(0.05, Double(opening.widthMeters)),
                        widthY: max(0.04, min(0.06, wallThickness * 0.4)),
                        heightZ: max(0.05, Double(opening.heightMeters))
                    )
                    let fillerChildren = buildChildComponents(openProfile.childComponents, parentWorld: openWorld)
                    let fillerNode = BIMAssemblyNode(
                        id: opening.id,
                        globalId: openProfile.globalId,
                        name: opening.name,
                        ifcEntity: openProfile.ifcEntity,
                        predefinedType: openProfile.predefinedType,
                        objectType: openProfile.objectType,
                        tag: openProfile.tag,
                        semanticClass: opening.openingClass,
                        worldPlacement: openWorld,
                        relativePlacement: .identity,
                        solid: fillerSolid,
                        bimProfile: openProfile,
                        partNumber: nil,
                        cadSourceRef: nil,
                        material: nil,
                        isVoidOpening: false,
                        fillsOpeningID: opening.id,
                        voidsHostID: nil,
                        apsReadiness: openProfile.apsReadiness,
                        children: fillerChildren
                    )
                    let voidID = UUID()
                    children.append(BIMAssemblyNode(
                        id: voidID,
                        globalId: IFCGlobalID.encode(uuid: voidID),
                        name: "Void - \(opening.name)",
                        ifcEntity: "IfcOpeningElement",
                        predefinedType: "OPENING",
                        objectType: "IfcOpeningElement:WallVoid",
                        tag: "VO-\(openProfile.tag)",
                        semanticClass: .penetration,
                        worldPlacement: openWorld,
                        relativePlacement: openRel,
                        solid: voidSolid,
                        bimProfile: nil,
                        partNumber: nil,
                        cadSourceRef: nil,
                        material: nil,
                        isVoidOpening: true,
                        fillsOpeningID: nil,
                        voidsHostID: group.id,
                        apsReadiness: openProfile.apsReadiness,
                        children: [fillerNode]
                    ))
                }

                // Hosted MEP Penetrations -> IfcOpeningElement void
                let hostedPens = context.penetrations.filter {
                    $0.hostPlaneGroupID == group.id || $0.hostPlaneName == group.name
                }
                for (pIdx, pen) in hostedPens.enumerated() {
                    consumedPenIDs.insert(pen.id)
                    let penProfile = pen.bimProfile ?? IFCBIMProfile.makeForPenetration(pen, sequenceIndex: pIdx + 1, jobsite: jobsite)
                    let penCenter = SpatialReferenceSystem.arkitToLocalZUp(pen.position)
                    let penNormal = zUpDirection(pen.hostNormal)
                    let penH = Double(pen.openingHeightMeters ?? pen.openingDiameterOrWidthMeters)
                    let penW = Double(pen.openingDiameterOrWidthMeters)
                    let penOrigin = penCenter - SIMD3<Double>(0, 0, penH * 0.5)
                    let penWorld = LocalPlacement3D(
                        origin: penOrigin,
                        axisZ: SIMD3(0, 0, 1),
                        refDirectionX: simd_cross(SIMD3(0, 0, 1), penNormal)
                    )
                    let penRel = LocalPlacement3D.relative(childWorld: penWorld, parentWorld: worldPlacement)
                    let penSolid: ParametricSolid3D = pen.openingHeightMeters == nil
                        ? .extrudedCylinder(radius: max(0.015, penW * 0.5), lengthZ: wallThickness + 0.04)
                        : .extrudedBox(lengthX: max(0.04, penW), widthY: wallThickness + 0.04, heightZ: max(0.04, penH))

                    children.append(BIMAssemblyNode(
                        id: pen.id,
                        globalId: penProfile.globalId,
                        name: "Penetration - \(pen.mepRunName)",
                        ifcEntity: "IfcOpeningElement",
                        predefinedType: "OPENING",
                        objectType: penProfile.objectType,
                        tag: penProfile.tag,
                        semanticClass: .penetration,
                        worldPlacement: penWorld,
                        relativePlacement: penRel,
                        solid: penSolid,
                        bimProfile: penProfile,
                        partNumber: nil,
                        cadSourceRef: nil,
                        material: nil,
                        isVoidOpening: true,
                        fillsOpeningID: nil,
                        voidsHostID: group.id,
                        apsReadiness: penProfile.apsReadiness,
                        children: buildChildComponents(penProfile.childComponents, parentWorld: penWorld)
                    ))
                }
            }

            // Recursive manufactured MCAD child components on host wall/slab/surface
            children.append(contentsOf: buildChildComponents(profile.childComponents, parentWorld: worldPlacement))

            topElements.append(BIMAssemblyNode(
                id: group.id,
                globalId: profile.globalId,
                name: group.name,
                ifcEntity: profile.ifcEntity,
                predefinedType: profile.predefinedType,
                objectType: profile.objectType,
                tag: profile.tag,
                semanticClass: group.semanticClass,
                worldPlacement: worldPlacement,
                relativePlacement: relPlacement,
                solid: solid,
                bimProfile: profile,
                partNumber: nil,
                cadSourceRef: nil,
                material: profile.revitWall?.structuralMaterial ?? profile.slabCovering?.finishMaterial,
                isVoidOpening: false,
                fillsOpeningID: nil,
                voidsHostID: nil,
                apsReadiness: profile.apsReadiness,
                children: children
            ))
        }

        // 2. Unhosted Openings (fallback so nothing is silently dropped)
        for (idx, opening) in context.openings.enumerated() where !consumedOpeningIDs.contains(opening.id) {
            let profile = opening.bimProfile ?? IFCBIMProfile.makeForOpening(opening, sequenceIndex: idx + 1, jobsite: jobsite)
            let world = resolveOpeningWorldPlacement(opening: opening, wallWorld: storeyWorld)
            let solid = ParametricSolid3D.extrudedBox(
                lengthX: max(0.05, Double(opening.widthMeters)),
                widthY: 0.08,
                heightZ: max(0.05, Double(opening.heightMeters))
            )
            topElements.append(BIMAssemblyNode(
                id: opening.id,
                globalId: profile.globalId,
                name: opening.name,
                ifcEntity: profile.ifcEntity,
                predefinedType: profile.predefinedType,
                objectType: profile.objectType,
                tag: profile.tag,
                semanticClass: opening.openingClass,
                worldPlacement: world,
                relativePlacement: LocalPlacement3D.relative(childWorld: world, parentWorld: storeyWorld),
                solid: solid,
                bimProfile: profile,
                partNumber: nil,
                cadSourceRef: nil,
                material: nil,
                isVoidOpening: false,
                fillsOpeningID: nil,
                voidsHostID: nil,
                apsReadiness: profile.apsReadiness,
                children: buildChildComponents(profile.childComponents, parentWorld: world)
            ))
        }

        // 3. MEP Runs (Pipes, Conduits, Rectangular Ducts)
        for (idx, run) in context.mepRuns.enumerated() {
            let profile = run.bimProfile ?? IFCBIMProfile.makeForMEPRun(run, sequenceIndex: idx + 1, jobsite: jobsite)
            let startZ = SpatialReferenceSystem.arkitToLocalZUp(run.start)
            let endZ = SpatialReferenceSystem.arkitToLocalZUp(run.end)
            let axisVec = endZ - startZ
            let length = max(0.05, simd_length(axisVec))
            let dirZ = axisVec / length
            let refUp = abs(dirZ.z) < 0.85 ? SIMD3<Double>(0, 0, 1) : SIMD3<Double>(1, 0, 0)
            let dirX = simd_normalize(simd_cross(refUp, dirZ))
            let world = LocalPlacement3D(origin: startZ, axisZ: dirZ, refDirectionX: dirX)
            let solid: ParametricSolid3D = run.kind == .cylinder
                ? .extrudedCylinder(radius: max(0.01, Double(run.radiusMeters)), lengthZ: length)
                : .extrudedBox(lengthX: max(0.04, Double(run.widthMeters)), widthY: max(0.04, Double(run.heightMeters)), heightZ: length)
            topElements.append(BIMAssemblyNode(
                id: run.id,
                globalId: profile.globalId,
                name: run.name,
                ifcEntity: profile.ifcEntity,
                predefinedType: profile.predefinedType,
                objectType: profile.objectType,
                tag: profile.tag,
                semanticClass: run.semanticClass,
                worldPlacement: world,
                relativePlacement: LocalPlacement3D.relative(childWorld: world, parentWorld: storeyWorld),
                solid: solid,
                bimProfile: profile,
                partNumber: nil,
                cadSourceRef: nil,
                material: profile.mep?.material,
                isVoidOpening: false,
                fillsOpeningID: nil,
                voidsHostID: nil,
                apsReadiness: profile.apsReadiness,
                children: buildChildComponents(profile.childComponents, parentWorld: world)
            ))
        }

        // 4. Unhosted Penetrations
        for (idx, pen) in context.penetrations.enumerated() where !consumedPenIDs.contains(pen.id) {
            let profile = pen.bimProfile ?? IFCBIMProfile.makeForPenetration(pen, sequenceIndex: idx + 1, jobsite: jobsite)
            let center = SpatialReferenceSystem.arkitToLocalZUp(pen.position)
            let world = LocalPlacement3D(origin: center, axisZ: SIMD3(0, 0, 1), refDirectionX: SIMD3(1, 0, 0))
            let w = max(0.04, Double(pen.openingDiameterOrWidthMeters))
            let h = max(0.04, Double(pen.openingHeightMeters ?? pen.openingDiameterOrWidthMeters))
            topElements.append(BIMAssemblyNode(
                id: pen.id,
                globalId: profile.globalId,
                name: "Penetration - \(pen.mepRunName)",
                ifcEntity: "IfcOpeningElement",
                predefinedType: "OPENING",
                objectType: profile.objectType,
                tag: profile.tag,
                semanticClass: .penetration,
                worldPlacement: world,
                relativePlacement: LocalPlacement3D.relative(childWorld: world, parentWorld: storeyWorld),
                solid: .extrudedBox(lengthX: w, widthY: 0.16, heightZ: h),
                bimProfile: profile,
                partNumber: nil,
                cadSourceRef: nil,
                material: nil,
                isVoidOpening: false,
                fillsOpeningID: nil,
                voidsHostID: nil,
                apsReadiness: profile.apsReadiness,
                children: buildChildComponents(profile.childComponents, parentWorld: world)
            ))
        }

        return BIMAssemblyTree(
            projectName: projectName,
            siteName: "\(buildingName) Site",
            buildingName: buildingName,
            storeyName: storeyName,
            spaceName: spaceName,
            storeyElevationMeters: storeyElevation,
            spatialReference: meta.spatialReference,
            formaContext: forma,
            captureQuality: meta.captureQuality,
            qaReport: context.qaReport,
            inferredRelationships: context.inferredRelationships.isEmpty && context.groups.count >= 2
                ? IFCConstraintSolver.analyze(groups: context.groups, scanPoints: []).relationships
                : context.inferredRelationships,
            elements: topElements
        )
    }

    private static func zUpDirection(_ v: SIMD3<Float>) -> SIMD3<Double> {
        let d = SpatialReferenceSystem.arkitToLocalZUp(v)
        return simd_length(d) > 1e-6 ? simd_normalize(d) : SIMD3<Double>(0, 1, 0)
    }

    private static func resolveGroupGeometry(
        group: PointGroup,
        profile: IFCBIMProfile,
        fallbackFloorY: Float
    ) -> (LocalPlacement3D, ParametricSolid3D) {
        if let summary = group.planeSummary {
            let cornersARKit = summary.worldQuadCorners(atNormalOffset: 0, fallbackBounds: group.bounds)
            let corners = cornersARKit.map { SpatialReferenceSystem.arkitToLocalZUp($0) }
            let nZ = zUpDirection(summary.normal)
            if group.semanticClass == .wall, corners.count == 4 {
                let bl = corners[0]
                let br = corners[1]
                let tr = corners[2]
                let botMid = (bl + br) * 0.5
                let lenVec = br - bl
                let length = max(0.1, simd_length(lenVec))
                let height = max(0.1, simd_distance(br, tr))
                let thickness = max(0.02, Double(profile.revitWall?.nominalThicknessMeters ?? 0.1524))
                let locLine = profile.revitWall?.locationLine ?? .finishFaceInterior
                let (minOff, maxOff) = locLine.extrusionOffsets(thicknessMeters: Float(thickness))
                let centerShift = Double((minOff + maxOff) * 0.5)
                let origin = botMid + nZ * centerShift
                let dirX = lenVec / length
                return (
                    LocalPlacement3D(origin: origin, axisZ: SIMD3(0, 0, 1), refDirectionX: dirX),
                    .extrudedBox(lengthX: length, widthY: thickness, heightZ: height)
                )
            } else if corners.count == 4 {
                let c = (corners[0] + corners[2]) * 0.5
                let w = max(0.1, simd_distance(corners[0], corners[1]))
                let d = max(0.1, simd_distance(corners[1], corners[2]))
                let defaultT = group.semanticClass.defaultExtrusionThicknessMeters
                let resolvedT: Float = profile.slabCovering?.nominalThicknessMeters
                    ?? (summary.depthThicknessMeters > 0.01 ? summary.depthThicknessMeters : defaultT)
                let t = max(0.02, Double(resolvedT))
                let dirX = simd_normalize(corners[1] - corners[0])
                if abs(nZ.z) > 0.78 {
                    let origin = nZ.z < 0 ? c - SIMD3(0, 0, t) : c
                    return (
                        LocalPlacement3D(origin: origin, axisZ: SIMD3(0, 0, 1), refDirectionX: dirX),
                        .extrudedBox(lengthX: w, widthY: d, heightZ: t)
                    )
                } else {
                    return (
                        LocalPlacement3D(origin: c, axisZ: nZ, refDirectionX: dirX),
                        .extrudedBox(lengthX: w, widthY: d, heightZ: t)
                    )
                }
            }
        }

        let b = group.bounds ?? BoundingBox3D(min: SIMD3(0, fallbackFloorY, 0), max: SIMD3(1, fallbackFloorY + 1, 1))
        let minZ = SpatialReferenceSystem.arkitToLocalZUp(SIMD3<Float>(b.minX, b.minY, b.minZ))
        let maxZ = SpatialReferenceSystem.arkitToLocalZUp(SIMD3<Float>(b.maxX, b.maxY, b.maxZ))
        let lx = max(0.1, abs(maxZ.x - minZ.x))
        let wy = max(0.1, abs(maxZ.y - minZ.y))
        let hz = max(0.1, abs(maxZ.z - minZ.z))
        let origin = SIMD3<Double>((minZ.x + maxZ.x) * 0.5, (minZ.y + maxZ.y) * 0.5, min(minZ.z, maxZ.z))
        return (LocalPlacement3D(origin: origin, axisZ: SIMD3(0, 0, 1), refDirectionX: SIMD3(1, 0, 0)), .extrudedBox(lengthX: lx, widthY: wy, heightZ: hz))
    }

    private static func resolveOpeningWorldPlacement(opening: WallOpening3D, wallWorld: LocalPlacement3D) -> LocalPlacement3D {
        guard opening.corners.count == 4 else { return wallWorld }
        let bl = SpatialReferenceSystem.arkitToLocalZUp(opening.corners[0])
        let br = SpatialReferenceSystem.arkitToLocalZUp(opening.corners[1])
        let botMid = (bl + br) * 0.5
        let dirX = simd_length(br - bl) > 1e-5 ? simd_normalize(br - bl) : wallWorld.refDirectionX
        return LocalPlacement3D(origin: botMid, axisZ: SIMD3(0, 0, 1), refDirectionX: dirX)
    }

    private static func buildChildComponents(_ components: [ChildAssemblyComponent], parentWorld: LocalPlacement3D) -> [BIMAssemblyNode] {
        components.map { comp in
            let world = parentWorld.composed(with: comp.relativePlacement)
            return BIMAssemblyNode(
                id: comp.id,
                globalId: comp.globalId,
                name: comp.name,
                ifcEntity: comp.ifcEntity,
                predefinedType: "NOTDEFINED",
                objectType: comp.partNumber.isEmpty ? comp.ifcEntity : comp.partNumber,
                tag: comp.partNumber,
                semanticClass: .object,
                worldPlacement: world,
                relativePlacement: comp.relativePlacement,
                solid: comp.solid,
                bimProfile: nil,
                partNumber: comp.partNumber,
                cadSourceRef: comp.cadSourceRef,
                material: comp.material,
                isVoidOpening: false,
                fillsOpeningID: nil,
                voidsHostID: nil,
                apsReadiness: comp.apsReadiness,
                children: buildChildComponents(comp.children, parentWorld: world)
            )
        }
    }
}
