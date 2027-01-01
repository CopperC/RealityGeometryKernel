import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import simd
import XCTest

final class PhaseCReferenceAndLOATests: XCTestCase {
    private static let sampleIFC = """
    ISO-10303-21;
    HEADER;
    FILE_SCHEMA(('IFC4'));
    ENDSEC;
    DATA;
    #1=IFCSIUNIT(*,.LENGTHUNIT.,$,.METRE.);
    #2=IFCPROJECT('0123456789012345678901',$,'Test Building',$,$,$,$,$,$);
    #10=IFCCARTESIANPOINT((0.,0.,0.));
    #11=IFCDIRECTION((0.,0.,1.));
    #12=IFCDIRECTION((1.,0.,0.));
    #13=IFCAXIS2PLACEMENT3D(#10,#11,#12);
    #14=IFCLOCALPLACEMENT($,#13);
    #15=IFCRECTANGLEPROFILEDEF(.AREA.,$,#13,4.0,0.2);
    #16=IFCEXTRUDEDAREASOLID(#15,#13,#11,2.8);
    #17=IFCSHAPEREPRESENTATION($,'Body','SweptSolid',(#16));
    #18=IFCPRODUCTDEFINITIONSHAPE($,$,(#17));
    #20=IFCWALL('WALL_GID_0000000000001',$,'North Wall 8in CMU',$,'8" CMU',#14,#18,'W-01',.STANDARD.);
    #30=IFCCARTESIANPOINT((0.,-3.0,0.));
    #31=IFCAXIS2PLACEMENT3D(#30,#11,#12);
    #32=IFCLOCALPLACEMENT(#14,#31);
    #33=IFCRECTANGLEPROFILEDEF(.AREA.,$,#13,4.0,0.2);
    #34=IFCEXTRUDEDAREASOLID(#33,#13,#11,2.8);
    #35=IFCSHAPEREPRESENTATION($,'Body','SweptSolid',(#34));
    #36=IFCPRODUCTDEFINITIONSHAPE($,$,(#35));
    #40=IFCWALL('WALL_GID_0000000000002',$,'South Wall 8in CMU',$,'8" CMU',#32,#36,'W-02',.STANDARD.);
    ENDSEC;
    END-ISO-10303-21;
    """

    func testUnifiedIFCImportExtractsTemplateAnd3DGeometry() throws {
        let (template, model) = try ReferenceIFCGeometryParser.importUnified(
            from: Data(Self.sampleIFC.utf8),
            sourceFilename: "UnitTestRef.ifc"
        )
        XCTAssertEqual(template.schemaTarget, .ifc4)
        XCTAssertGreaterThanOrEqual(template.classRules.count, 1)
        XCTAssertEqual(model.elements.count, 2)
        XCTAssertEqual(model.totalTriangleCount, 24) // 2 extruded boxes × 12 tris each

        let north = try XCTUnwrap(model.elements.first { $0.globalId == "WALL_GID_0000000000001" })
        // In ARKit Y-Up, IFC extrusion Z=0..2.8 becomes Y=0..2.8
        XCTAssertEqual(north.bounds.minY, 0.0, accuracy: 0.01)
        XCTAssertEqual(north.bounds.maxY, 2.8, accuracy: 0.01)
    }

    func testScanToBIMAlignmentEngineSnapsShiftedScanToReference() {
        let model = ReferenceIFCGeometryParser.parse(ifcText: Self.sampleIFC, sourceFilename: "Ref.ifc")
        // Build clean scan points shifted cleanly outside the front faces (+0.14m in Z)
        var scanPoints: [PointVertex] = []
        for ix in 0 ..< 25 {
            for iy in 0 ..< 16 {
                let x = -1.9 + Float(ix) * 0.16
                let y = 0.1 + Float(iy) * 0.16
                scanPoints.append(PointVertex(x: x + 0.08, y: y, z: 0.1 + 0.14, r: 200, g: 200, b: 200, confidence: 2))
                scanPoints.append(PointVertex(x: x + 0.08, y: y, z: 3.1 + 0.14, r: 200, g: 200, b: 200, confidence: 2))
            }
        }

        let res = ScanToBIMAlignmentEngine.align(scanPoints: scanPoints, to: model)
        XCTAssertTrue(res.didImprove, "Expected alignment to improve RMS (before=\(res.beforeRMSmm)mm after=\(res.afterRMSmm)mm)")
        XCTAssertLessThan(res.afterRMSmm, 30.0)
    }

    func testDeviationLOAEngineScoresAccuracyCoverageAndExportsIFC4Pset() throws {
        let model = ReferenceIFCGeometryParser.parse(ifcText: Self.sampleIFC, sourceFilename: "Ref.ifc")
        // Sample points directly on North Wall (z ≈ 0.1) with tiny 3mm jitter -> LOA 40/30 Verified
        // Leave South Wall completely empty (no scan points) -> Missing!
        var scanPoints: [PointVertex] = []
        for ix in 0 ..< 40 {
            for iy in 0 ..< 28 {
                let x = -1.95 + Float(ix) * 0.10
                let y = 0.05 + Float(iy) * 0.10
                let jitter: Float = ((ix + iy) % 2 == 0) ? 0.003 : -0.003
                scanPoints.append(PointVertex(x: x, y: y, z: 0.1 + jitter, r: 210, g: 210, b: 210, confidence: 2))
            }
        }

        let report = DeviationLOAEngine.evaluate(
            scanPoints: scanPoints,
            reference: model,
            config: DeviationLOAConfig(customToleranceMeters: 0.015)
        )
        XCTAssertEqual(report.elementResults.count, 2)
        let northQA = try XCTUnwrap(report.elementResults.first { $0.globalId == "WALL_GID_0000000000001" })
        let southQA = try XCTUnwrap(report.elementResults.first { $0.globalId == "WALL_GID_0000000000002" })

        XCTAssertEqual(northQA.status, .verified)
        XCTAssertLessThan(northQA.rmsDeviationMeters, 0.010)
        XCTAssertEqual(southQA.status, .missing)

        let csv = report.toCSV()
        XCTAssertTrue(csv.contains("WALL_GID_0000000000001"))

        let devBytes = DeviationLOAEngine.computePointDeviationBytes(
            scanPoints: scanPoints,
            reference: model,
            maxDistanceMeters: 0.15
        )
        XCTAssertEqual(devBytes.count, scanPoints.count)
        // Exact analytical point-to-triangle distance: 3mm off face => byte ~6 (zero sample-gap noise)
        XCTAssertTrue(devBytes.allSatisfy { $0 > 0 && $0 <= 10 })

        let graphMeta = ScanMetadata(
            name: "QA Test Scan",
            rawPointCount: scanPoints.count,
            editedPointCount: scanPoints.count,
            bounds: BoundingBox3D(min: SIMD3<Float>(-2, 0, 0), max: SIMD3<Float>(2, 2.8, 0.2))
        )
        let graph = SpatialNodeGraph.build(
            metadata: graphMeta,
            referenceBIM: model,
            qaReport: report,
            orthophotoRelativePaths: ["floorplan_ortho.png"],
            keyframeCount: 4
        )
        XCTAssertGreaterThanOrEqual(graph.nodes.count, 4)
        XCTAssertTrue(graph.edges.contains { $0.relation == .validatedAgainst })
        XCTAssertTrue(graph.edges.contains { $0.relation == .projectedFrom })
        XCTAssertTrue(graph.edges.contains { $0.relation == .observedBy })
        XCTAssertGreaterThan(try (graph.toPrettyJSONData()).count, 100)
        XCTAssertTrue(csv.contains("Verified"))
        XCTAssertTrue(csv.contains("Missing"))

        // Verify IFC4 exporter embeds Pset_ScanToBIMAccuracy
        let meta = ScanMetadata(
            name: "QA Export Room",
            deviceModel: "macOS SwiftPM",
            isSimulated: true,
            rawPointCount: scanPoints.count,
            bounds: BoundingBox3D.compute(from: scanPoints)
        )
        let ifcData = IFC4Exporter.encode(context: BIMExportContext(metadata: meta, qaReport: report))
        let ifcText = String(bytes: ifcData, encoding: .utf8) ?? ""
        XCTAssertTrue(ifcText.contains("Pset_ScanToBIMAccuracy"))
        XCTAssertTrue(ifcText.contains("OverallLOA"))
        XCTAssertTrue(ifcText.contains("GlobalRMSMeters"))
    }
}
