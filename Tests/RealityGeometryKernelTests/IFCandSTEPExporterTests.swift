import Foundation
@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class IFCandSTEPExporterTests: XCTestCase {
    private func makeUnifiedExportContext() -> BIMExportContext {
        var crs = SpatialReferenceSystem()
        crs.applyPreset(.nad83CAZone3ftUS)
        crs.mapConversion.eastings = 6_010_000.0
        crs.mapConversion.northings = 2_130_000.0
        crs.mapConversion.orthogonalHeight = 120.0
        crs.mapConversion.trueNorthAzimuthDegrees = 15.0
        crs.loGeoRefLevel = .loGeoRef50

        let forma = FormaProjectContext(
            formaProjectName: "Forma Hospital Tower",
            formaHubOrAccount: "ACME AEC Hub",
            revitCloudModelName: "Tower_Arch_Central.rvt",
            revitWorksetName: "Existing Conditions - Field Capture",
            aecDataModelSyncEnabled: true
        )
        let jobsite = JobsiteMetadata(
            projectName: "Hospital Tower",
            buildingLevel: "Level 2",
            roomZone: "Room 204",
            trade: .architectural,
            formaContext: forma
        )
        let pts = [
            PointVertex(x: -2.0, y: 0.0, z: -1.8, r: 200, g: 200, b: 200, confidence: 2),
            PointVertex(x: 2.0, y: 2.8, z: 1.8, r: 200, g: 200, b: 200, confidence: 2),
        ]
        let quality = CaptureQualitySummary(lightingQuality: .optimal, captureProfileName: CaptureProfile.standardRoom.rawValue)
        let meta = ScanMetadata(
            name: "Room 204 Scan",
            voxelSizeMeters: 0.02,
            rawPointCount: pts.count,
            bounds: BoundingBox3D.compute(from: pts),
            spatialReference: crs,
            jobsite: jobsite,
            captureQuality: quality
        )

        // Wall (IfcWall)
        let wallID = UUID()
        var wallSummary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.4, -1.8),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 4.0,
            heightMeters: 2.8,
            depthThicknessMeters: 0.025
        )
        wallSummary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2 ... 2, vRange: -1.4 ... 1.4)
        var wallProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: wallID,
                semanticClass: .wall,
                sequenceIndex: 1,
                planeSummary: wallSummary,
                jobsite: jobsite,
                floorElevationY: 0.0,
                deductedOpeningAreaSqM: 1.89
            )
        )
        wallProfile.customParameters.append(
            CustomBIMParameter(propertySetName: "Revit_Shared_Params", name: "Survey_Crew", value: "Crew A", dataType: .text)
        )
        let wallGroup = PointGroup(
            id: wallID,
            name: "IfcWall [STANDARD] - W-01",
            semanticClass: .wall,
            pointCount: 1500,
            planeSummary: wallSummary,
            bimProfile: wallProfile
        )

        // Floor slab (IfcSlab)
        let floorID = UUID()
        var floorSummary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 0, 0),
            normal: SIMD3<Float>(0, 1, 0),
            widthMeters: 4.0,
            heightMeters: 3.6,
            depthThicknessMeters: 0.02
        )
        floorSummary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 0, -1), uRange: -2 ... 2, vRange: -1.8 ... 1.8)
        let floorGroup = PointGroup(
            id: floorID,
            name: "IfcSlab [FLOOR] - FL-01",
            semanticClass: .floor,
            pointCount: 1200,
            planeSummary: floorSummary
        )

        // Door inside Wall -> Doorknob Assembly -> Mounting Plate + Screw
        let screw = ChildAssemblyComponent(
            name: "M4 Machine Screw",
            ifcEntity: "IfcMechanicalFastener",
            partNumber: "SCR-M4-16",
            cadSourceRef: "Fusion:Hardware/SCR-M4.f3d",
            material: "Stainless Steel 304",
            relativePlacement: LocalPlacement3D(origin: SIMD3(0.02, 0.0, 0.01), axisZ: SIMD3(0, 1, 0), refDirectionX: SIMD3(1, 0, 0)),
            solid: .extrudedCylinder(radius: 0.002, lengthZ: 0.016)
        )
        let plate = ChildAssemblyComponent(
            name: "Escutcheon Plate",
            ifcEntity: "IfcElementAssembly",
            partNumber: "PLT-ESC-01",
            cadSourceRef: "Inventor:DoorHW/Plate.ipt",
            material: "Brushed Nickel",
            relativePlacement: LocalPlacement3D(origin: SIMD3(0.32, 0.03, 0.96), axisZ: SIMD3(0, 0, 1), refDirectionX: SIMD3(1, 0, 0)),
            solid: .extrudedBox(lengthX: 0.07, widthY: 0.006, heightZ: 0.16),
            children: [screw]
        )
        let knob = ChildAssemblyComponent(
            name: "Lever Doorknob Assembly",
            ifcEntity: "IfcElementAssembly",
            partNumber: "HW-KNOB-101",
            cadSourceRef: "Fusion:DoorHW/KnobAssy.f3d",
            material: "Brushed Nickel",
            relativePlacement: LocalPlacement3D(origin: SIMD3(0.0, 0.04, 0.08), axisZ: SIMD3(0, 1, 0), refDirectionX: SIMD3(1, 0, 0)),
            solid: .extrudedCylinder(radius: 0.026, lengthZ: 0.065),
            children: [plate]
        )

        var door = WallOpening3D(
            name: "IfcDoor [DOOR] - D-01",
            parentWallName: wallGroup.name,
            parentWallGroupID: wallID,
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 0.5,
            distanceFromRightCornerMeters: 2.6,
            corners: [
                SIMD3<Float>(-1.5, 0.0, -1.8),
                SIMD3<Float>(-0.6, 0.0, -1.8),
                SIMD3<Float>(-0.6, 2.1, -1.8),
                SIMD3<Float>(-1.5, 2.1, -1.8),
            ]
        )
        var doorProfile = IFCBIMProfile.makeForOpening(door, sequenceIndex: 1, jobsite: jobsite)
        doorProfile.childComponents = [knob]
        door.bimProfile = doorProfile

        // MEP Pipe & Duct
        let pipe = MEPRunPrimitive3D(
            name: "Main 4\" Pipe",
            semanticClass: .pipe,
            kind: .cylinder,
            start: SIMD3<Float>(-1.5, 2.2, -1.8),
            end: SIMD3<Float>(1.5, 2.2, -1.8),
            axis: SIMD3<Float>(1, 0, 0),
            radiusMeters: 0.057,
            widthMeters: 0.114,
            heightMeters: 0.114,
            centerlineElevationAFFMeters: 2.2,
            bottomElevationAFFMeters: 2.143,
            pointCount: 120,
            tradeSizeLabel: "4\""
        )
        let duct = MEPRunPrimitive3D(
            name: "Supply Duct",
            semanticClass: .duct,
            kind: .rectangularDuct,
            start: SIMD3<Float>(-1.5, 2.5, 0.0),
            end: SIMD3<Float>(1.5, 2.5, 0.0),
            axis: SIMD3<Float>(1, 0, 0),
            radiusMeters: 0.225,
            widthMeters: 0.45,
            heightMeters: 0.30,
            centerlineElevationAFFMeters: 2.5,
            bottomElevationAFFMeters: 2.35,
            pointCount: 200,
            tradeSizeLabel: "45×30 cm"
        )
        let pen = Penetration3D(
            mepRunID: pipe.id,
            mepRunName: pipe.name,
            mepClass: .pipe,
            hostPlaneName: wallGroup.name,
            hostPlaneGroupID: wallID,
            position: SIMD3<Float>(0.5, 2.2, -1.8),
            hostNormal: SIMD3<Float>(0, 0, 1),
            openingDiameterOrWidthMeters: 0.13,
            openingHeightMeters: nil,
            elevationAFFMeters: 2.2,
            nearestCornerOffsetMeters: 1.5
        )

        return BIMExportContext(
            metadata: meta,
            groups: [wallGroup, floorGroup],
            openings: [door],
            mepRuns: [pipe, duct],
            penetrations: [pen]
        )
    }

    func testLocalPlacementRelativeRoundTrip() {
        let parent = LocalPlacement3D(
            origin: SIMD3<Double>(2.0, -3.5, 1.2),
            axisZ: SIMD3<Double>(0, 0, 1),
            refDirectionX: SIMD3<Double>(0.8, 0.6, 0)
        )
        let childWorld = LocalPlacement3D(
            origin: SIMD3<Double>(4.1, -1.0, 2.3),
            axisZ: SIMD3<Double>(0, 1, 0),
            refDirectionX: SIMD3<Double>(-0.6, 0, 0.8)
        )
        let rel = LocalPlacement3D.relative(childWorld: childWorld, parentWorld: parent)
        let reconstructed = parent.composed(with: rel)

        XCTAssertEqual(reconstructed.origin.x, childWorld.origin.x, accuracy: 1e-6)
        XCTAssertEqual(reconstructed.origin.y, childWorld.origin.y, accuracy: 1e-6)
        XCTAssertEqual(reconstructed.origin.z, childWorld.origin.z, accuracy: 1e-6)
        XCTAssertEqual(simd_dot(reconstructed.axisZ, childWorld.axisZ), 1.0, accuracy: 1e-6)
        XCTAssertEqual(simd_dot(reconstructed.refDirectionX, childWorld.refDirectionX), 1.0, accuracy: 1e-6)
    }

    func testIFC4ExporterProducesValidNestedHierarchyCRSFormaAndMCAD() throws {
        let ctx = makeUnifiedExportContext()
        let data = IFC4Exporter.encode(context: ctx)
        let text = try XCTUnwrap(String(bytes: data, encoding: .utf8))

        XCTAssertTrue(text.hasPrefix("ISO-10303-21;"))
        XCTAssertTrue(text.hasSuffix("END-ISO-10303-21;\n"))
        XCTAssertTrue(text.contains("FILE_SCHEMA(('IFC4'));"))
        XCTAssertTrue(text.contains("IFCPROJECTEDCRS('EPSG:2227'"))
        XCTAssertTrue(text.contains("IFCMAPCONVERSION("))
        XCTAssertTrue(text.contains("Pset_GeoreferencingWKT2"))
        XCTAssertTrue(text.contains("Pset_FormaProjectContext"))
        XCTAssertTrue(text.contains("Forma Hospital Tower"))
        XCTAssertTrue(text.contains("Pset_CaptureQuality"))
        XCTAssertTrue(text.contains("Pset_APSAutomationReadiness"))
        XCTAssertTrue(text.contains("Qto_WallBaseQuantities"))
        XCTAssertTrue(text.contains("Revit_Shared_Params"))
        XCTAssertTrue(text.contains("IFCWALL("))
        XCTAssertTrue(text.contains("IFCSLAB("))
        XCTAssertTrue(text.contains("IFCOPENINGELEMENT("))
        XCTAssertTrue(text.contains("IFCRELVOIDSELEMENT("))
        XCTAssertTrue(text.contains("IFCDOOR("))
        XCTAssertTrue(text.contains("IFCRELFILLSELEMENT("))
        XCTAssertTrue(text.contains("IFCPIPESEGMENT("))
        XCTAssertTrue(text.contains("IFCDUCTSEGMENT("))
        XCTAssertTrue(text.contains("IFCELEMENTASSEMBLY("))
        XCTAssertTrue(text.contains("IFCMECHANICALFASTENER("))
        XCTAssertTrue(text.contains("Pset_ManufacturingLink"))
        XCTAssertTrue(text.contains("SCR-M4-16"))
    }

    func testSTEPAP242ExporterProducesWatertightBRepAndNestedAssemblies() throws {
        let ctx = makeUnifiedExportContext()
        let data = STEPAP242Exporter.encode(context: ctx)
        let text = try XCTUnwrap(String(bytes: data, encoding: .utf8))

        XCTAssertTrue(text.hasPrefix("ISO-10303-21;"))
        XCTAssertTrue(text.hasSuffix("END-ISO-10303-21;\n"))
        XCTAssertTrue(text.contains("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"))
        XCTAssertTrue(text.contains("MANIFOLD_SOLID_BREP("))
        XCTAssertTrue(text.contains("CLOSED_SHELL("))
        XCTAssertTrue(text.contains("PLANE("))
        XCTAssertTrue(text.contains("CYLINDRICAL_SURFACE("))
        XCTAssertTrue(text.contains("NEXT_ASSEMBLY_USAGE_OCCURRENCE("))
        XCTAssertTrue(text.contains("ITEM_DEFINED_TRANSFORMATION("))
        XCTAssertTrue(text.contains("WKT2_CRS"))
        XCTAssertTrue(text.contains("EPSG"))
        XCTAssertTrue(text.contains("Lever Doorknob Assembly"))
        XCTAssertTrue(text.contains("M4 Machine Screw"))
    }

    func testUploadPackageBundlesIFC4STEPAndWKT2WithVerifiedChecksums() throws {
        let ctx = makeUnifiedExportContext()
        let pts = [
            PointVertex(x: 0, y: 0, z: -1.8, r: 200, g: 200, b: 200, confidence: 2),
            PointVertex(x: 1, y: 2, z: -1.8, r: 180, g: 180, b: 180, confidence: 2),
        ]
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent("IFCStepPkg-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staging) }

        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: ctx.metadata,
                points: pts,
                groups: ctx.groups,
                wallOpenings: ctx.openings,
                mepRuns: ctx.mepRuns,
                formats: [.ifc, .step, .las],
                stagingRoot: staging
            )
        )
        let formats = Set(pkg.manifest.artifacts.map(\.format))
        XCTAssertTrue(formats.contains("ifc"))
        XCTAssertTrue(formats.contains("step"))
        XCTAssertTrue(formats.contains("las"))
        XCTAssertTrue(formats.contains("wkt2"))
        for art in pkg.manifest.artifacts {
            XCTAssertEqual(art.sha256Hex.count, 64)
            let url = pkg.packageDirectory.appendingPathComponent(art.filename)
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        }
    }
}
