import Foundation
import RealityGeometryCore
import simd

/// Pure-Swift ISO 10303-21 **IFC4** exporter aligned with Autodesk Revit, Forma Data Management,
/// Revit Cloud Worksharing, Civil 3D, and AEC Data Model.
public enum IFC4Exporter {
    public static func encode(context: BIMExportContext) -> Data {
        encode(tree: BIMAssemblyTreeBuilder.build(from: context))
    }

    public static func encode(tree: BIMAssemblyTree) -> Data {
        let writer = STEPFileWriter()
        let builder = IFC4Builder(writer: writer, tree: tree)
        return builder.emit()
    }
}

private final class IFC4Builder {
    let w: STEPFileWriter
    let tree: BIMAssemblyTree
    var ownerHistoryID = 0
    var bodyContextID = 0
    var worldPlacementID = 0

    init(writer: STEPFileWriter, tree: BIMAssemblyTree) {
        w = writer
        self.tree = tree
    }

    func emit() -> Data {
        // 1. OwnerHistory
        let person = w.add("IFCPERSON($,'FieldTech','AEC',$,$,$,$,$)")
        let org = w.add("IFCORGANIZATION($,'AEC Field Reality Capture','Handset LiDAR Scan-to-BIM',$,$)")
        let personOrg = w.add("IFCPERSONANDORGANIZATION(#\(person),#\(org),$)")
        let app = w.add("IFCAPPLICATION(#\(org),'1.0.0','Field Reality Capture','FRC_IOS')")
        let nowEpoch = Int(Date().timeIntervalSince1970)
        ownerHistoryID = w.add("IFCOWNERHISTORY(#\(personOrg),#\(app),$,.ADDED.,\(nowEpoch),$,$,\(nowEpoch))")

        // 2. Units (SI metres for geometry; projected CRS unit explicitly declared on IfcProjectedCRS)
        let lenUnit = w.add("IFCSIUNIT(*,.LENGTHUNIT.,$,.METRE.)")
        let areaUnit = w.add("IFCSIUNIT(*,.AREAUNIT.,$,.SQUARE_METRE.)")
        let volUnit = w.add("IFCSIUNIT(*,.VOLUMEUNIT.,$,.CUBIC_METRE.)")
        let angUnit = w.add("IFCSIUNIT(*,.PLANEANGLEUNIT.,$,.RADIAN.)")
        let unitAssign = w.add("IFCUNITASSIGNMENT(\(STEPFileWriter.refList([lenUnit, areaUnit, volUnit, angUnit])))")

        // 3. Geometric Representation Context + 'Body' Subcontext
        let worldOrigin = w.add("IFCCARTESIANPOINT((0.,0.,0.))")
        let dirZ = w.add("IFCDIRECTION((0.,0.,1.))")
        let dirX = w.add("IFCDIRECTION((1.,0.,0.))")
        let worldAxis = w.add("IFCAXIS2PLACEMENT3D(#\(worldOrigin),#\(dirZ),#\(dirX))")
        worldPlacementID = w.add("IFCLOCALPLACEMENT($,#\(worldAxis))")
        let geomContext = w.add("IFCGEOMETRICREPRESENTATIONCONTEXT($,'Model',3,1.E-5,#\(worldAxis),$)")
        bodyContextID = w.add("IFCGEOMETRICREPRESENTATIONSUBCONTEXT('Body','Model',*,*,*,*,#\(geomContext),$,.MODEL_VIEW.,$)")

        // 4. First-Class Georeferencing: IfcProjectedCRS + IfcMapConversion
        let crs = tree.spatialReference
        let mapUnitID: Int
        if crs.linearUnit == .metre {
            mapUnitID = lenUnit
        } else {
            let dim = w.add("IFCDIMENSIONALEXPONENTS(1,0,0,0,0,0,0)")
            let ratio = w.add("IFCMEASUREWITHUNIT(IFCLENGTHMEASURE(\(STEPFileWriter.real(crs.linearUnit.metersPerUnit))),#\(lenUnit))")
            let unitName = crs.linearUnit == .usSurveyFoot ? "US SURVEY FOOT" : "FOOT"
            mapUnitID = w.add("IFCCONVERSIONBASEDUNIT(#\(dim),.LENGTHUNIT.,'\(unitName)',#\(ratio))")
        }
        let crsName = crs.epsgCode ?? crs.name
        let projectedCRS = w.add(
            "IFCPROJECTEDCRS(\(STEPFileWriter.quote(crsName)),\(STEPFileWriter.quote(crs.name)),\(STEPFileWriter.quote(crs.verticalDatum)),$,$,$,#\(mapUnitID))"
        )
        let mc = crs.mapConversion
        _ = w.add(
            "IFCMAPCONVERSION(#\(geomContext),#\(projectedCRS),\(STEPFileWriter.real(mc.eastings)),\(STEPFileWriter.real(mc.northings)),\(STEPFileWriter.real(mc.orthogonalHeight)),\(STEPFileWriter.real(mc.xAxisAbscissa)),\(STEPFileWriter.real(mc.xAxisOrdinate)),\(STEPFileWriter.real(mc.scale)))"
        )

        // 5. Spatial Hierarchy: IfcProject -> IfcSite -> IfcBuilding -> IfcBuildingStorey (-> IfcSpace)
        let projID = w.add(
            "IFCPROJECT(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),\(STEPFileWriter.quote(tree.projectName)),'AEC Field Reality Capture Scan-to-BIM',$,$,$,(#\(geomContext)),#\(unitAssign))"
        )
        attachProjectPropertySets(to: projID)

        let sitePlacement = makeLocalPlacement(parentID: worldPlacementID, placement: .identity)
        let siteID = w.add(
            "IFCSITE(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),\(STEPFileWriter.quote(tree.siteName)),$,$,#\(sitePlacement),$,$,.ELEMENT.,$,$,$,$,$)"
        )
        let bldgPlacement = makeLocalPlacement(parentID: sitePlacement, placement: .identity)
        let bldgID = w.add(
            "IFCBUILDING(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),\(STEPFileWriter.quote(tree.buildingName)),$,$,#\(bldgPlacement),$,$,.ELEMENT.,$,$,$)"
        )
        let storeyLocal = LocalPlacement3D(origin: SIMD3(0, 0, tree.storeyElevationMeters), axisZ: SIMD3(0, 0, 1), refDirectionX: SIMD3(1, 0, 0))
        let storeyPlacement = makeLocalPlacement(parentID: bldgPlacement, placement: storeyLocal)
        let storeyID = w.add(
            "IFCBUILDINGSTOREY(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),\(STEPFileWriter.quote(tree.storeyName)),$,$,#\(storeyPlacement),$,$,.ELEMENT.,\(STEPFileWriter.real(tree.storeyElevationMeters)))"
        )

        w.add("IFCRELAGGREGATES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(projID),(#\(siteID)))")
        w.add("IFCRELAGGREGATES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(siteID),(#\(bldgID)))")
        w.add("IFCRELAGGREGATES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(bldgID),(#\(storeyID)))")

        var emittedSpaceID: Int?
        if let spaceName = tree.spaceName {
            let spacePlacement = makeLocalPlacement(parentID: storeyPlacement, placement: .identity)
            let spaceID = w.add(
                "IFCSPACE(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),\(STEPFileWriter.quote(spaceName)),$,$,#\(spacePlacement),$,$,.ELEMENT.,.INTERNAL.,$)"
            )
            w.add("IFCRELAGGREGATES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(storeyID),(#\(spaceID)))")
            emittedSpaceID = spaceID
        }

        // 6. Emit Elements, Voids, Doors/Windows & Recursive Child MCAD Assemblies
        var containedProductIDs: [Int] = []
        var emittedByID: [UUID: Int] = [:]
        for node in tree.elements {
            let productID = emitNode(node, parentEntityID: storeyID, parentPlacementID: storeyPlacement)
            containedProductIDs.append(productID)
            emittedByID[node.id] = productID
        }
        if !containedProductIDs.isEmpty {
            w.add(
                "IFCRELCONTAINEDINSPATIALSTRUCTURE(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),'StoreyElements',$,\(STEPFileWriter.refList(containedProductIDs)),#\(storeyID))"
            )
        }

        // 7. Emit Explicit IFC4 Topological Relationships (Wall Joins, Slab/Beam Attachments, Space Boundaries)
        for rel in tree.inferredRelationships {
            guard let srcID = emittedByID[rel.sourceGroupID],
                  let dstID = emittedByID[rel.targetGroupID] else { continue }
            let relGID = STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))
            let relName = STEPFileWriter.quote("\(rel.sourceName) <-> \(rel.targetName)")
            switch rel.kind {
            case .relConnectsPathElements:
                let isEnd = rel.connectionType.hasPrefix("ATEND")
                let c1 = isEnd ? ".ATEND." : ".ATPATH."
                let c2 = isEnd ? ".ATEND." : ".ATSTART."
                w.add("IFCRELCONNECTSPATHELEMENTS(\(relGID),#\(ownerHistoryID),\(relName),$,$,#\(srcID),#\(dstID),(),(),\(c1),\(c2))")
            case .relConnectsElements:
                w.add("IFCRELCONNECTSELEMENTS(\(relGID),#\(ownerHistoryID),\(relName),\(STEPFileWriter.quote(rel.connectionType)),$,#\(srcID),#\(dstID))")
            case .relSpaceBoundary, .relVoidsElement:
                break
            }
        }
        if let spaceID = emittedSpaceID {
            for node in tree.elements where [.wall, .curtainWall, .floor, .ceiling].contains(node.semanticClass) {
                guard let elemID = emittedByID[node.id] else { continue }
                let sbGID = STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))
                w.add("IFCRELSPACEBOUNDARY(\(sbGID),#\(ownerHistoryID),'1stLevel',$,#\(spaceID),#\(elemID),$,.PHYSICAL.,.INTERNAL.)")
            }
        }

        let header = STEPHeaderInfo(
            description: [
                "ViewDefinition [DesignTransferView_V1.0]",
                "FormaProject:\(tree.formaContext.formaProjectName)",
                "CRS:\(tree.spatialReference.shortBadge)",
            ],
            fileName: "\(tree.projectName).ifc",
            schema: "IFC4"
        )
        return w.buildData(header: header)
    }

    private func attachProjectPropertySets(to projectID: Int) {
        let forma = tree.formaContext
        let formaProps = [
            makeTextProp("FormaProjectName", forma.formaProjectName),
            makeTextProp("FormaHubOrAccount", forma.formaHubOrAccount),
            makeTextProp("RevitCloudModelName", forma.revitCloudModelName),
            makeTextProp("RevitWorksetName", forma.revitWorksetName),
            makeBoolProp("AECDataModelSyncEnabled", forma.aecDataModelSyncEnabled),
        ]
        attachPropertySet(name: "Pset_FormaProjectContext", properties: formaProps, to: projectID)

        let crs = tree.spatialReference
        let matrixText = crs.zUpToTargetMatrix4x4().map(STEPFileWriter.real).joined(separator: ",")
        let geoProps = [
            makeTextProp("WKT2", crs.wkt2),
            makeTextProp("LoGeoRefLevel", crs.loGeoRefLevel.rawValue),
            makeTextProp("LinearUnit", crs.linearUnit.displayName),
            makeTextProp("LMVRefPointTransform", matrixText),
        ]
        attachPropertySet(name: "Pset_GeoreferencingWKT2", properties: geoProps, to: projectID)

        if let q = tree.captureQuality {
            let capProps = [
                makeTextProp("LightingQuality", q.lightingQuality.rawValue),
                makeBoolProp("IsTexturedMeshEligible", q.isTexturedMeshEligible),
                makeTextProp("CaptureProfile", q.captureProfileName),
                makeBoolProp("UsedGravityAndHeading", q.usedGravityAndHeading),
                makeTextProp("PeakThermalState", q.peakThermalState),
            ]
            attachPropertySet(name: "Pset_CaptureQuality", properties: capProps, to: projectID)
        }

        if let qa = tree.qaReport {
            var qaProps = [
                makeTextProp("ReferenceModel", qa.referenceFilename),
                makeTextProp("OverallLOA", qa.overallLOA.rawValue),
                makeRealProp("GlobalRMSMeters", Double(qa.globalRMSMeters)),
                makeRealProp("GlobalP95AbsMeters", Double(qa.globalP95AbsMeters)),
                makeRealProp("OverallCoverageRatio", Double(qa.overallCoveragePercentage)),
                makeTextProp("VerifiedElements", "\(qa.verifiedCount)"),
                makeTextProp("OutOfToleranceElements", "\(qa.outOfToleranceCount)"),
                makeTextProp("OccludedElements", "\(qa.occludedCount)"),
                makeTextProp("MissingElements", "\(qa.missingCount)"),
            ]
            if let tol = qa.customToleranceMeters {
                qaProps.append(makeRealProp("CustomToleranceMeters", Double(tol)))
            }
            attachPropertySet(name: "Pset_ScanToBIMAccuracy", properties: qaProps, to: projectID)
        }
    }

    private func emitNode(_ node: BIMAssemblyNode, parentEntityID: Int, parentPlacementID: Int) -> Int {
        let placementID = makeLocalPlacement(parentID: parentPlacementID, placement: node.relativePlacement)
        let shapeID = node.solid.map { makeShape(for: $0) }
        let gid = STEPFileWriter.quote(node.globalId)
        let name = STEPFileWriter.quote(node.name)
        let objType = STEPFileWriter.quote(node.objectType)
        let tag = STEPFileWriter.quote(node.tag)
        let predef = node.predefinedType.isEmpty ? "NOTDEFINED" : node.predefinedType.uppercased()

        let entityID: Int
        switch node.ifcEntity.uppercased() {
        case "IFCWALL":
            entityID = w.add("IFCWALL(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCSLAB":
            entityID = w.add("IFCSLAB(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCCOVERING":
            entityID = w.add("IFCCOVERING(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCOPENINGELEMENT":
            entityID = w.add("IFCOPENINGELEMENT(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCDOOR":
            let h = node.bimProfile?.opening.map { STEPFileWriter.real(Double($0.heightMeters)) } ?? "$"
            let wd = node.bimProfile?.opening.map { STEPFileWriter.real(Double($0.widthMeters)) } ?? "$"
            entityID = w.add("IFCDOOR(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),\(h),\(wd),.\(predef).,$,$)")
        case "IFCWINDOW":
            let h = node.bimProfile?.opening.map { STEPFileWriter.real(Double($0.heightMeters)) } ?? "$"
            let wd = node.bimProfile?.opening.map { STEPFileWriter.real(Double($0.widthMeters)) } ?? "$"
            entityID = w.add("IFCWINDOW(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),\(h),\(wd),.\(predef).,$,$)")
        case "IFCPIPESEGMENT":
            entityID = w.add("IFCPIPESEGMENT(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCDUCTSEGMENT":
            entityID = w.add("IFCDUCTSEGMENT(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCCABLECARRIERSEGMENT":
            entityID = w.add("IFCCABLECARRIERSEGMENT(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCELEMENTASSEMBLY":
            entityID = w.add("IFCELEMENTASSEMBLY(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),$,.NOTDEFINED.)")
        case "IFCMECHANICALFASTENER":
            entityID = w.add("IFCMECHANICALFASTENER(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),$,$,.NOTDEFINED.)")
        case "IFCFURNITURE":
            entityID = w.add("IFCFURNITURE(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCSANITARYTERMINAL":
            entityID = w.add("IFCSANITARYTERMINAL(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCELECTRICAPPLIANCE":
            entityID = w.add("IFCELECTRICAPPLIANCE(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.\(predef).)")
        case "IFCSTAIRFLIGHT":
            entityID = w.add("IFCSTAIRFLIGHT(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),$,$,$,$,.\(predef).)")
        case "IFCFURNISHINGELEMENT":
            entityID = w.add("IFCFURNISHINGELEMENT(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag))")
        case "IFCMEMBER":
            entityID = w.add("IFCMEMBER(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.NOTDEFINED.)")
        default:
            entityID = w.add("IFCBUILDINGELEMENTPROXY(\(gid),#\(ownerHistoryID),\(name),$,\(objType),#\(placementID),\(STEPFileWriter.ref(shapeID)),\(tag),.NOTDEFINED.)")
        }

        attachNodePropertySets(node, entityID: entityID)

        // Emit children: void openings (IfcRelVoidsElement), fillings (IfcRelFillsElement), or MCAD assemblies (IfcRelAggregates)
        var aggregatedChildIDs: [Int] = []
        for child in node.children {
            let childID = emitNode(child, parentEntityID: entityID, parentPlacementID: placementID)
            if child.isVoidOpening {
                w.add("IFCRELVOIDSELEMENT(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(entityID),#\(childID))")
            } else if child.fillsOpeningID != nil {
                w.add("IFCRELFILLSELEMENT(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(entityID),#\(childID))")
            } else {
                aggregatedChildIDs.append(childID)
            }
        }
        if !aggregatedChildIDs.isEmpty {
            w.add("IFCRELAGGREGATES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,#\(entityID),\(STEPFileWriter.refList(aggregatedChildIDs)))")
        }

        return entityID
    }

    private func attachNodePropertySets(_ node: BIMAssemblyNode, entityID: Int) {
        if let profile = node.bimProfile {
            if let wc = profile.wallCommon {
                attachPropertySet(
                    name: "Pset_WallCommon",
                    properties: [
                        makeTextProp("Reference", wc.reference),
                        makeBoolProp("IsExternal", wc.isExternal),
                        makeBoolProp("LoadBearing", wc.loadBearing),
                        makeTextProp("FireRating", wc.fireRating),
                        makeTextProp("AcousticRating", wc.acousticRating),
                        makeTextProp("Status", wc.status.rawValue),
                        makeBoolProp("Compartmentation", wc.compartmentation),
                        makeBoolProp("ExtendToStructure", wc.extendToStructure),
                    ],
                    to: entityID
                )
            }
            if let qto = profile.wallQuantities {
                let qIDs = [
                    w.add("IFCQUANTITYLENGTH('Length',$,$,\(STEPFileWriter.real(Double(qto.lengthMeters))),$)"),
                    w.add("IFCQUANTITYLENGTH('Height',$,$,\(STEPFileWriter.real(Double(qto.heightMeters))),$)"),
                    w.add("IFCQUANTITYLENGTH('Width',$,$,\(STEPFileWriter.real(Double(qto.widthMeters))),$)"),
                    w.add("IFCQUANTITYAREA('GrossSideArea',$,$,\(STEPFileWriter.real(Double(qto.grossSideAreaSqM))),$)"),
                    w.add("IFCQUANTITYAREA('NetSideArea',$,$,\(STEPFileWriter.real(Double(qto.netSideAreaSqM))),$)"),
                    w.add("IFCQUANTITYVOLUME('GrossVolume',$,$,\(STEPFileWriter.real(Double(qto.grossVolumeCubicM))),$)"),
                    w.add("IFCQUANTITYVOLUME('NetVolume',$,$,\(STEPFileWriter.real(Double(qto.netVolumeCubicM))),$)"),
                ]
                let elQty = w.add("IFCELEMENTQUANTITY(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),'Qto_WallBaseQuantities',$,$,\(STEPFileWriter.refList(qIDs)))")
                w.add("IFCRELDEFINESBYPROPERTIES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,(#\(entityID)),#\(elQty))")
            }
            if let revit = profile.revitWall {
                attachPropertySet(
                    name: "Pset_Revit_WallConstraints",
                    properties: [
                        makeTextProp("FamilyName", revit.familyName),
                        makeTextProp("TypeName", revit.typeName),
                        makeTextProp("LocationLine", revit.locationLine.rawValue),
                        makeRealProp("NominalThicknessMeters", Double(revit.nominalThicknessMeters)),
                        makeTextProp("BaseConstraintLevel", revit.baseConstraintLevel),
                        makeRealProp("BaseOffsetMeters", Double(revit.baseOffsetMeters)),
                        makeTextProp("TopConstraint", revit.topConstraint),
                        makeTextProp("PhaseCreated", revit.phaseCreated),
                        makeBoolProp("RoomBounding", revit.roomBounding),
                        makeTextProp("StructuralMaterial", revit.structuralMaterial),
                    ],
                    to: entityID
                )
            }
            if let slab = profile.slabCovering {
                let psetName = node.semanticClass == .floor ? "Pset_SlabCommon" : "Pset_CoveringCommon"
                attachPropertySet(
                    name: psetName,
                    properties: [
                        makeTextProp("Reference", slab.revitObjectType),
                        makeBoolProp("IsExternal", slab.isExternal),
                        makeBoolProp("LoadBearing", slab.loadBearing),
                        makeTextProp("FinishMaterial", slab.finishMaterial),
                        makeTextProp("Status", slab.status.rawValue),
                    ],
                    to: entityID
                )
            }
            if let op = profile.opening, !op.isPenetration {
                let psetName = node.semanticClass == .door ? "Pset_DoorCommon" : "Pset_WindowCommon"
                attachPropertySet(
                    name: psetName,
                    properties: [
                        makeTextProp("Reference", op.revitObjectType),
                        makeTextProp("FireRating", op.fireRating),
                        makeTextProp("Status", op.status.rawValue),
                        makeTextProp("HostWallName", op.hostWallName),
                    ],
                    to: entityID
                )
            }
            if let mep = profile.mep {
                let psetName = switch node.semanticClass {
                case .pipe: "Pset_PipeSegmentTypeCommon"
                case .duct: "Pset_DuctSegmentTypeCommon"
                default: "Pset_CableCarrierSegmentTypeCommon"
                }
                attachPropertySet(
                    name: psetName,
                    properties: [
                        makeTextProp("SystemClassification", mep.systemClassification),
                        makeTextProp("NominalSize", mep.nominalSizeLabel),
                        makeTextProp("Material", mep.material),
                        makeRealProp("InsulationThicknessMeters", Double(mep.insulationThicknessMeters)),
                        makeTextProp("Status", mep.status.rawValue),
                    ],
                    to: entityID
                )
            }
            // Grouped Custom / Revit Shared Parameters
            let grouped = Dictionary(grouping: profile.customParameters) { $0.propertySetName }
            for (psetName, params) in grouped.sorted(by: { $0.key < $1.key }) {
                let props = params.map { makeTextProp($0.name, $0.value) }
                attachPropertySet(name: psetName, properties: props, to: entityID)
            }
        }

        if let pn = node.partNumber, !pn.isEmpty || !(node.cadSourceRef ?? "").isEmpty {
            attachPropertySet(
                name: "Pset_ManufacturingLink",
                properties: [
                    makeTextProp("PartNumber", pn),
                    makeTextProp("CADSourceRef", node.cadSourceRef ?? ""),
                    makeTextProp("Material", node.material ?? ""),
                ],
                to: entityID
            )
        }

        if let aps = node.apsReadiness {
            attachPropertySet(
                name: "Pset_APSAutomationReadiness",
                properties: [
                    makeTextProp("AuthoringIntent", aps.authoringIntent.rawValue),
                    makeTextProp("InfillStatus", aps.infillStatus.rawValue),
                    makeTextProp("FieldsNeedingInfill", aps.fieldsNeedingInfill.joined(separator: "; ")),
                    makeTextProp("AutomationNotes", aps.automationNotes),
                ],
                to: entityID
            )
        }
    }

    private func makeLocalPlacement(parentID: Int, placement: LocalPlacement3D) -> Int {
        let o = placement.origin
        let z = placement.axisZ
        let x = placement.refDirectionX
        let pt = w.add("IFCCARTESIANPOINT((\(STEPFileWriter.real(o.x)),\(STEPFileWriter.real(o.y)),\(STEPFileWriter.real(o.z))))")
        let dZ = w.add("IFCDIRECTION((\(STEPFileWriter.real(z.x)),\(STEPFileWriter.real(z.y)),\(STEPFileWriter.real(z.z))))")
        let dX = w.add("IFCDIRECTION((\(STEPFileWriter.real(x.x)),\(STEPFileWriter.real(x.y)),\(STEPFileWriter.real(x.z))))")
        let ax = w.add("IFCAXIS2PLACEMENT3D(#\(pt),#\(dZ),#\(dX))")
        return w.add("IFCLOCALPLACEMENT(#\(parentID),#\(ax))")
    }

    private func makeShape(for solid: ParametricSolid3D) -> Int {
        let origin2 = w.add("IFCCARTESIANPOINT((0.,0.))")
        let dir2 = w.add("IFCDIRECTION((1.,0.))")
        let pos2 = w.add("IFCAXIS2PLACEMENT2D(#\(origin2),#\(dir2))")
        let origin3 = w.add("IFCCARTESIANPOINT((0.,0.,0.))")
        let z3 = w.add("IFCDIRECTION((0.,0.,1.))")
        let x3 = w.add("IFCDIRECTION((1.,0.,0.))")
        let pos3 = w.add("IFCAXIS2PLACEMENT3D(#\(origin3),#\(z3),#\(x3))")
        let extDir = w.add("IFCDIRECTION((0.,0.,1.))")

        let solidID: Int = switch solid {
        case let .extrudedBox(lx, wy, hz):
            {
                let profile = w.add("IFCRECTANGLEPROFILEDEF(.AREA.,$,#\(pos2),\(STEPFileWriter.real(lx)),\(STEPFileWriter.real(wy)))")
                return w.add("IFCEXTRUDEDAREASOLID(#\(profile),#\(pos3),#\(extDir),\(STEPFileWriter.real(hz)))")
            }()
        case let .extrudedCylinder(r, lz):
            {
                let profile = w.add("IFCCIRCLEPROFILEDEF(.AREA.,$,#\(pos2),\(STEPFileWriter.real(r)))")
                return w.add("IFCEXTRUDEDAREASOLID(#\(profile),#\(pos3),#\(extDir),\(STEPFileWriter.real(lz)))")
            }()
        }
        let shapeRep = w.add("IFCSHAPEREPRESENTATION(#\(bodyContextID),'Body','SweptSolid',(#\(solidID)))")
        return w.add("IFCPRODUCTDEFINITIONSHAPE($,$,(#\(shapeRep)))")
    }

    private func attachPropertySet(name: String, properties: [Int], to entityID: Int) {
        guard !properties.isEmpty else { return }
        let pset = w.add(
            "IFCPROPERTYSET(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),\(STEPFileWriter.quote(name)),$,\(STEPFileWriter.refList(properties)))"
        )
        w.add("IFCRELDEFINESBYPROPERTIES(\(STEPFileWriter.quote(IFCGlobalID.encode(uuid: UUID()))),#\(ownerHistoryID),$,$,(#\(entityID)),#\(pset))")
    }

    private func makeTextProp(_ name: String, _ value: String) -> Int {
        w.add("IFCPROPERTYSINGLEVALUE(\(STEPFileWriter.quote(name)),$,IFCTEXT(\(STEPFileWriter.quote(value))),$)")
    }

    private func makeRealProp(_ name: String, _ value: Double) -> Int {
        w.add("IFCPROPERTYSINGLEVALUE(\(STEPFileWriter.quote(name)),$,IFCREAL(\(STEPFileWriter.real(value))),$)")
    }

    private func makeBoolProp(_ name: String, _ value: Bool) -> Int {
        w.add("IFCPROPERTYSINGLEVALUE(\(STEPFileWriter.quote(name)),$,IFCBOOLEAN(\(STEPFileWriter.bool(value))),$)")
    }
}
