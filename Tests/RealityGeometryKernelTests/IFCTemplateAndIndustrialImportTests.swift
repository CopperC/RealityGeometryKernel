import Foundation
@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class IFCTemplateAndIndustrialImportTests: XCTestCase {
    func testRevitIFC2x3AndIFC4ImportNormalizesReusableSchemaTemplate() throws {
        let revitIFCSample = """
        ISO-10303-21;
        HEADER;
        FILE_DESCRIPTION(('ViewDefinition [CoordinationView_V2.0]'),'2;1');
        FILE_NAME('Hospital_Standard.ifc','2026-12-30T00:00:00',('Architect'),('GC Corp'),'Revit 2026','Revit 2026','');
        FILE_SCHEMA(('IFC4'));
        ENDSEC;
        DATA;
        #1=IFCPROJECT('0123456789ABCDEFGH1234',$,'Metro Health Tower',$,$,$,$,$,$);
        #2=IFCBUILDING('1123456789ABCDEFGH1234',$,'West Wing',$,$,$,$,$,.ELEMENT.,$,$,$);
        #3=IFCBUILDINGSTOREY('2123456789ABCDEFGH1234',$,'Level 3',$,$,$,$,$,.ELEMENT.,9.0);
        #4=IFCPROJECTEDCRS('EPSG:2227','NAD83 CA Zone 3','NAD83','GRS80','US Survey Foot',$,$);
        #5=IFCMAPCONVERSION(#1,#4,6010000.,2130000.,120.,1.,0.,1.);
        #10=IFCWALL('3123456789ABCDEFGH1234',$,'Basic Wall:8" CMU 2-HR:101',$,'Basic Wall:8" CMU 2-HR',$,$,'W-01',.SOLIDWALL.);
        #11=IFCPROPERTYSINGLEVALUE('FireRating',$,IFCLABEL('2 HR'),$);
        #12=IFCPROPERTYSINGLEVALUE('LoadBearing',$,IFCBOOLEAN(.T.),$);
        #13=IFCPROPERTYSINGLEVALUE('GC_AssetCode',$,IFCLABEL('MH-WALL-2026'),$);
        #14=IFCPROPERTYSET('3223456789ABCDEFGH1234',$,'Pset_WallCommon',$,(#11,#12));
        #15=IFCPROPERTYSET('3323456789ABCDEFGH1234',$,'Contracted_GC_Params',$,(#13));
        #16=IFCRELDEFINESBYPROPERTIES('3423456789ABCDEFGH1234',$,$,$,(#10),#14);
        #17=IFCRELDEFINESBYPROPERTIES('3523456789ABCDEFGH1234',$,$,$,(#10),#15);
        ENDSEC;
        END-ISO-10303-21;
        """

        let template = try IFCSchemaTemplateImporter.importTemplate(
            from: Data(revitIFCSample.utf8),
            sourceFilename: "Hospital_Standard.ifc"
        )
        XCTAssertEqual(template.schemaTarget, .ifc4)
        XCTAssertEqual(template.defaultProjectName, "Metro Health Tower")
        XCTAssertEqual(template.defaultBuildingName, "West Wing")
        XCTAssertEqual(template.storeyLevels, ["Level 3"])
        XCTAssertEqual(template.defaultSpatialReference?.epsgCode, "EPSG:2227")

        let wallRule = try XCTUnwrap(template.classRule(for: .wall))
        XCTAssertTrue(wallRule.availableObjectTypes.contains("Basic Wall:8\" CMU 2-HR"))
        XCTAssertEqual(wallRule.defaultPredefinedType, "SOLIDWALL")

        let fireRule = try XCTUnwrap(template.propertyRules.first { $0.propertyName == "FireRating" })
        XCTAssertEqual(fireRule.defaultValue, "2 HR")
        XCTAssertTrue(fireRule.isRequired)

        let boolRule = try XCTUnwrap(template.propertyRules.first { $0.propertyName == "LoadBearing" })
        XCTAssertEqual(boolRule.dataType, .boolean)
        XCTAssertEqual(boolRule.defaultValue, "True")

        let gcRule = try XCTUnwrap(template.propertyRules.first { $0.propertySetName == "Contracted_GC_Params" && $0.propertyName == "GC_AssetCode" })
        XCTAssertEqual(gcRule.defaultValue, "MH-WALL-2026")
    }

    func testIFCSchemaTemplateAppliesContainersWithoutClobberingAndPersists() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("IFCTplTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ScanBundleStore(rootDirectory: root)

        let template = IFCSchemaTemplate(
            name: "Owner Standard",
            contractedEntityName: "Acme Healthcare",
            schemaTarget: .ifc4,
            defaultProjectName: "Clinic B",
            defaultBuildingName: "Main Building",
            storeyLevels: ["Level 2"],
            classRules: [
                IFCTemplateClassRule(semanticClass: .wall, preferredIFCEntity: "IfcWall", defaultPredefinedType: "SOLIDWALL", availableObjectTypes: ["Basic Wall:8\" CMU"], defaultObjectType: "Basic Wall:8\" CMU"),
            ],
            propertyRules: [
                IFCTemplatePropertyRule(propertySetName: "Pset_WallCommon", propertyName: "FireRating", dataType: .text, defaultValue: "2 HR", allowedValues: ["1 HR", "2 HR"], isRequired: true, applicableClasses: [.wall]),
                IFCTemplatePropertyRule(propertySetName: "Owner_Params", propertyName: "CostCode", dataType: .text, defaultValue: "09-21-16", isRequired: true, applicableClasses: [.wall]),
            ]
        )

        try store.saveIFCTemplate(template)
        try store.saveActiveIFCTemplateID(template.id)
        let loaded = store.loadIFCTemplates()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(store.loadActiveIFCTemplateID(), template.id)

        // Apply non-destructively to a wall that already has FireRating = "1 HR"
        var profile = IFCBIMProfile.makeDefault(context: .init(groupID: UUID(), semanticClass: .wall, sequenceIndex: 1, planeSummary: nil, jobsite: JobsiteMetadata()))
        profile.wallCommon?.fireRating = "1 HR"
        let applied = template.apply(to: profile, semanticClass: .wall, overwriteExisting: false)
        XCTAssertEqual(applied.wallCommon?.fireRating, "1 HR", "Existing non-empty value must not be clobbered when overwriteExisting == false")
        XCTAssertEqual(applied.objectType, "Basic Wall:8\" CMU")
        XCTAssertEqual(applied.spatialContainerBuilding, "Main Building")
        XCTAssertEqual(applied.spatialContainerStorey, "Level 2")
        XCTAssertTrue(applied.customParameters.contains { $0.propertySetName == "Owner_Params" && $0.name == "CostCode" && $0.value == "09-21-16" })
        XCTAssertTrue(template.missingRequiredFieldNames(for: applied, semanticClass: .wall).isEmpty)

        // Apply with overwriteExisting == true normalizes FireRating -> "2 HR"
        let overwritten = template.apply(to: profile, semanticClass: .wall, overwriteExisting: true)
        XCTAssertEqual(overwritten.wallCommon?.fireRating, "2 HR")
    }

    func testLAS14RoundTripRecoversPointsRGBLabelsAndOGCWKT2CRS() throws {
        var crs = SpatialReferenceSystem()
        crs.applyPreset(.nad83CAZone3ftUS)
        let pts = [
            PointVertex(x: 1.0, y: 2.0, z: -1.5, r: 220, g: 120, b: 60, confidence: 2),
            PointVertex(x: -0.5, y: 0.0, z: 3.25, r: 40, g: 180, b: 240, confidence: 2),
        ]
        let labels: [UInt8] = [SemanticClass.wall.rawValue, SemanticClass.floor.rawValue]
        let lasData = LASExporter.encode(points: pts, labels: labels, spatialReference: crs)

        let imported = try LASImporter.importCloud(from: lasData)
        XCTAssertEqual(imported.points.count, 2)
        XCTAssertEqual(imported.points[0].x, 1.0, accuracy: 0.002)
        XCTAssertEqual(imported.points[0].y, 2.0, accuracy: 0.002)
        XCTAssertEqual(imported.points[0].z, -1.5, accuracy: 0.002)
        XCTAssertEqual(imported.points[0].r, 220)
        XCTAssertEqual(imported.points[0].g, 120)
        XCTAssertEqual(imported.points[0].b, 60)
        XCTAssertEqual(imported.labels, labels)
        XCTAssertNotNil(imported.spatialReference)
        XCTAssertTrue(imported.spatialReference?.wkt2.contains("PROJCRS") == true)
    }

    func testE57PagedBinaryRoundTripRecoversPointsAndRGB() throws {
        let pts = [
            PointVertex(x: 0.5, y: 1.2, z: -2.0, r: 255, g: 100, b: 50, confidence: 2),
            PointVertex(x: -1.75, y: 2.5, z: 0.25, r: 20, g: 200, b: 180, confidence: 2),
        ]
        let meta = ScanMetadata(name: "E57 RoundTrip", voxelSizeMeters: 0.02, rawPointCount: pts.count, bounds: BoundingBox3D.compute(from: pts))
        let e57Data = E57Exporter.encode(points: pts, metadata: meta)

        let imported = try E57Importer.importCloud(from: e57Data)
        XCTAssertEqual(imported.points.count, 2)
        XCTAssertEqual(imported.points[0].x, 0.5, accuracy: 0.001)
        XCTAssertEqual(imported.points[0].y, 1.2, accuracy: 0.001)
        XCTAssertEqual(imported.points[0].z, -2.0, accuracy: 0.001)
        XCTAssertEqual(imported.points[0].r, 255)
        XCTAssertEqual(imported.points[0].g, 100)
        XCTAssertEqual(imported.points[0].b, 50)
    }

    func testPTSImportParsesRGBAndIntensityOnlyScans() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("TestScan-\(UUID().uuidString).pts")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let content = """
        2
        1.5 2.5 -0.5 0 210 110 70
        0.0 0.0 1.0 1024
        """
        try content.write(to: tmp, atomically: true, encoding: .utf8)

        let result = try PointCloudImporter.importCloud(from: tmp)
        XCTAssertEqual(result.sourceFormatName, "PTS")
        XCTAssertEqual(result.points.count, 2)
        XCTAssertEqual(result.points[0].r, 210)
        XCTAssertEqual(result.points[0].g, 110)
        XCTAssertEqual(result.points[0].b, 70)
        XCTAssertEqual(result.points[1].r, result.points[1].g)
    }

    func testRCPManifestParserImportsCompanionOrReportsActionableRCSGuidance() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("RCPTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let rcpURL = dir.appendingPathComponent("SiteScan.rcp")
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <ReCapProject>
          <ProjectName>Hospital Mech Wing</ProjectName>
          <CoordinateSystem>EPSG:2227</CoordinateSystem>
          <Scan file="MechRoom_01.rcs" />
        </ReCapProject>
        """
        try xml.write(to: rcpURL, atomically: true, encoding: .utf8)

        // 1. Without open companion scan -> actionable proprietary .rcs error with parsed project/CRS/scan details
        XCTAssertThrowsError(try PointCloudImporter.importCloud(from: rcpURL)) { error in
            let msg = error.localizedDescription
            XCTAssertTrue(msg.contains("Hospital Mech Wing"))
            XCTAssertTrue(msg.contains("MechRoom_01.rcs"))
            XCTAssertTrue(msg.contains("EPSG:2227"))
            XCTAssertTrue(msg.contains(".e57"))
        }

        // 2. With sibling .pts companion scan -> imports automatically!
        let ptsURL = dir.appendingPathComponent("MechRoom_01.pts")
        try "1\n1.0 2.0 3.0 0 100 150 200\n".write(to: ptsURL, atomically: true, encoding: .utf8)
        let imported = try PointCloudImporter.importCloud(from: rcpURL)
        XCTAssertEqual(imported.points.count, 1)
        XCTAssertTrue(imported.sourceFormatName.contains("RCP"))
    }
}
