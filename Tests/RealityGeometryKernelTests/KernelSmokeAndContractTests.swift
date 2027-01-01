import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import RealityGeometryMedia
import simd
import XCTest

final class KernelSmokeAndContractTests: XCTestCase {
    func testVoxelHygieneAndAutoCleanerPreserveRawCoordinates() {
        var grid = SpatialVoxelGrid(voxelSize: 0.04)
        for ix in 0 ..< 10 {
            for iy in 0 ..< 10 {
                let pt = PointVertex(
                    x: Float(ix) * 0.04,
                    y: Float(iy) * 0.04,
                    z: 0,
                    r: 180,
                    g: 180,
                    b: 180,
                    confidence: 2
                )
                grid.insert(pt, sensorDepthMeters: 1.5)
                grid.insert(pt, sensorDepthMeters: 1.6)
            }
        }
        grid.insert(PointVertex(x: 5.0, y: 5.0, z: 5.0, r: 255, g: 0, b: 0, confidence: 0), sensorDepthMeters: 4.0)

        let points = grid.extractPoints(pruneTentative: false)
        let report = IntegrityAutoCleaner.analyze(points: points)
        XCTAssertEqual(report.coordinatesModifiedCount, 0)
        XCTAssertEqual(report.removedGhostCount, 1)
        XCTAssertGreaterThanOrEqual(report.keptPointCount, 75)
    }

    func testAdaptiveSurfaceCoarsenerReturnsValidReducedSet() {
        var points: [PointVertex] = []
        for ix in 0 ..< 40 {
            for iy in 0 ..< 40 {
                points.append(PointVertex(
                    x: Float(ix) * 0.025,
                    y: Float(iy) * 0.025,
                    z: 0,
                    r: 200,
                    g: 200,
                    b: 200,
                    confidence: 2
                ))
            }
        }
        let result = AdaptiveSurfaceCoarsener.coarsen(points: points)
        XCTAssertLessThan(result.points.count, points.count)
        XCTAssertEqual(result.report.outputCount, result.points.count)
    }

    func testSceneTopologyAndAutoClassifierRunOnSyntheticRoom() {
        let points = SyntheticRoomGenerator.generate(preset: .studioRoom)
        let topology = SceneTopologyGraph.build(points: points)
        XCTAssertGreaterThanOrEqual(topology.patches.count, 3)

        let proposal = SpatialAutoClassifier.classify(
            points: points,
            config: AutoClassifyConfig(),
            priors: AutoClassifyPriors(topology: topology)
        )
        XCTAssertGreaterThanOrEqual(proposal.candidates.count, 2)
    }

    func testSpatialReferenceSystemAndHelmertRegistration() throws {
        let crs = SpatialReferenceSystem.localEngineeringDefault()
        XCTAssertTrue(WKT2Validator.validate(crs.wkt2).isValid)

        let pairs: [SurveyControlPoint] = [
            SurveyControlPoint(
                label: "CP-1",
                localARKit: SIMD3<Float>(0, 0, 0),
                targetEasting: 100,
                targetNorthing: 200,
                targetElevation: 10
            ),
            SurveyControlPoint(
                label: "CP-2",
                localARKit: SIMD3<Float>(5, 0, 0),
                targetEasting: 105,
                targetNorthing: 200,
                targetElevation: 10
            ),
        ]
        let solved = try ControlPointRegistrationSolver.solve(controlPoints: pairs, linearUnit: .metre)
        XCTAssertLessThan(solved.rms3DMeters, 0.001)
    }

    func testIFC4AndSTEPAP242ExportersEmitISO10303Headers() {
        let points = SyntheticRoomGenerator.generate(preset: .studioRoom)
        let metadata = ScanMetadata(
            name: "Kernel Smoke Room",
            deviceModel: "macOS SwiftPM",
            isSimulated: true,
            rawPointCount: points.count,
            bounds: BoundingBox3D.compute(from: points)
        )
        let context = BIMExportContext(metadata: metadata)
        let ifcData = IFC4Exporter.encode(context: context)
        let stepData = STEPAP242Exporter.encode(context: context)
        let ifcText = String(bytes: ifcData, encoding: .utf8) ?? ""
        let stepText = String(bytes: stepData, encoding: .utf8) ?? ""
        XCTAssertTrue(ifcText.contains("ISO-10303-21;"))
        XCTAssertTrue(ifcText.contains("IFC4"))
        XCTAssertTrue(stepText.contains("ISO-10303-21;"))
        XCTAssertTrue(stepText.contains("AP242"))
    }

    func testIFCSchemaTemplateImportsIFC4Text() throws {
        let ifcSample = """
        ISO-10303-21;
        HEADER;
        FILE_SCHEMA(('IFC4'));
        ENDSEC;
        DATA;
        #1=IFCPROJECT('0123456789012345678901',$,'Demo Project',$,$,$,$,$,$);
        #2=IFCWALL('0123456789012345678902',$,'Basic Wall:8" CMU:123',$,'8" CMU',$,$,$,.STANDARD.);
        ENDSEC;
        END-ISO-10303-21;
        """
        let template = try IFCSchemaTemplateImporter.importTemplate(
            from: Data(ifcSample.utf8),
            sourceFilename: "Smoke.ifc"
        )
        XCTAssertEqual(template.schemaTarget, .ifc4)
        XCTAssertGreaterThanOrEqual(template.classRules.count, 1)
    }

    func testMeshTextureBakerHandlesEmptyKeyframesSafely() {
        let mesh = ReconstructedMesh(
            vertices: [
                MeshVertex(position: .zero, normal: SIMD3(0, 1, 0), color: (200, 200, 200, 255)),
                MeshVertex(position: SIMD3(1, 0, 0), normal: SIMD3(0, 1, 0), color: (200, 200, 200, 255)),
                MeshVertex(position: SIMD3(0, 0, 1), normal: SIMD3(0, 1, 0), color: (200, 200, 200, 255)),
            ],
            indices: [0, 1, 2],
            faceClassifications: [0],
            hasUVTexture: false
        )
        XCTAssertNil(MeshTextureBaker.bakeTextureAtlas(mesh: mesh, keyframes: []))
    }
}
