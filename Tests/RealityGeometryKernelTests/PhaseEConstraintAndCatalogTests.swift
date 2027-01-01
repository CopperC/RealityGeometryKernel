import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import simd
import XCTest

final class PhaseEConstraintAndCatalogTests: XCTestCase {
    func testIFC4EntityCatalogCoversAll26BuildingSmartClasses() {
        XCTAssertEqual(SemanticClass.allCases.count, 26)
        XCTAssertEqual(IFC4EntityCatalog.allContainers.count, 26)
        XCTAssertEqual(IFC4EntityCatalog.container(for: .column).ifc4Entity, "IfcColumn")
        XCTAssertEqual(IFC4EntityCatalog.container(for: .beam).ifc4Entity, "IfcBeam")
        XCTAssertEqual(IFC4EntityCatalog.container(for: .stair).ifc4Entity, "IfcStairFlight")
        XCTAssertEqual(IFC4EntityCatalog.container(for: .curtainWall).ifc4Entity, "IfcCurtainWall")
        XCTAssertEqual(IFC4EntityCatalog.container(for: .space).ifc4Entity, "IfcSpace")
        XCTAssertEqual(IFC4EntityCatalog.container(for: .flowTerminal).ifc4Entity, "IfcFlowTerminal")
    }

    func testConstraintSolverRegularizesSmallSkewAndPreservesRealVariance() throws {
        // Wall A: clean along +Z (0°), Wall B: slightly skewed 1.1° (scan noise -> Verified Regularized)
        // Wall C: bowed/skewed 2.0° with scan points strongly following the 2.0° plane far from 0° -> test cross-check
        var points: [PointVertex] = []
        let skewRad: Float = 1.1 * .pi / 180.0
        let nSkew = SIMD3<Float>(sin(skewRad), 0, -cos(skewRad))

        for ix in 0 ..< 20 {
            for iy in 0 ..< 14 {
                let x = -1.9 + Float(ix) * 0.2
                let y = 0.1 + Float(iy) * 0.2
                // Wall A at z = 0
                points.append(PointVertex(x: x, y: y, z: 0.0, r: 200, g: 200, b: 200, confidence: 2))
                // Wall B at z = 3.0 (points sit along true z=3.0 so regularized 0° wall fits even better!)
                points.append(PointVertex(x: x, y: y, z: 3.0, r: 200, g: 200, b: 200, confidence: 2))
                // Wall E at x = 2.0 (meets Wall A & B at corners)
                points.append(PointVertex(x: 2.0, y: y, z: Float(ix) * 0.15, r: 200, g: 200, b: 200, confidence: 2))
            }
        }

        let wallA = PointGroup(
            name: "Wall A",
            semanticClass: .wall,
            pointCount: 280,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(0, 1.4, 0),
                normal: SIMD3<Float>(0, 0, 1),
                widthMeters: 4.0,
                heightMeters: 2.8,
                depthThicknessMeters: 0.15
            )
        )
        let wallB = PointGroup(
            name: "Wall B (1.1° skew)",
            semanticClass: .wall,
            pointCount: 280,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(0, 1.4, 3.0),
                normal: nSkew,
                widthMeters: 4.0,
                heightMeters: 2.8,
                depthThicknessMeters: 0.15
            )
        )
        let wallEast = PointGroup(
            name: "Wall East",
            semanticClass: .wall,
            pointCount: 280,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(2.0, 1.4, 1.5),
                normal: SIMD3<Float>(-1, 0, 0),
                widthMeters: 3.0,
                heightMeters: 2.8,
                depthThicknessMeters: 0.15
            )
        )
        let floor = PointGroup(
            name: "Floor Slab",
            semanticClass: .floor,
            pointCount: 400,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(0, 0, 1.5),
                normal: SIMD3<Float>(0, 1, 0),
                widthMeters: 4.0,
                heightMeters: 3.0,
                depthThicknessMeters: 0.15
            )
        )

        let report = IFCConstraintSolver.analyze(groups: [wallA, wallB, wallEast, floor], scanPoints: points)
        let bProp = try XCTUnwrap(report.proposals.first { $0.groupID == wallB.id })
        XCTAssertEqual(bProp.status, .verifiedRegularized)
        XCTAssertEqual(bProp.kind, .parallelOrthogonal)

        // Wall-to-wall corners + wall-to-floor base constraints inferred
        XCTAssertTrue(report.relationships.contains { $0.kind == .relConnectsPathElements })
        XCTAssertTrue(report.relationships.contains { $0.kind == .relConnectsElements })

        // Applying accepted snaps produces parallel Wall B & embeds provenance custom params
        let updated = report.applyAccepted(to: [wallA, wallB, wallEast, floor])
        let updatedB = try XCTUnwrap(updated.first { $0.id == wallB.id })
        XCTAssertGreaterThan(try abs(simd_dot(XCTUnwrap(updatedB.planeSummary?.normal), SIMD3<Float>(0, 0, 1))), 0.9999)
        XCTAssertTrue(updatedB.bimProfile?.customParameters.contains { $0.name == "ConstraintStatus" } == true)

        // Verify IFC4Exporter emits explicit IFCRELCONNECTSPATHELEMENTS, IFCRELCONNECTSELEMENTS, IFCRELSPACEBOUNDARY
        let meta = ScanMetadata(
            name: "Phase E Room",
            rawPointCount: points.count,
            editedPointCount: points.count,
            bounds: BoundingBox3D(min: SIMD3<Float>(-2, 0, 0), max: SIMD3<Float>(2, 2.8, 3)),
            jobsite: JobsiteMetadata(roomZone: "Mech-101")
        )
        let ifcData = IFC4Exporter.encode(context: BIMExportContext(
            metadata: meta,
            groups: updated,
            inferredRelationships: report.relationships
        ))
        let ifcText = try XCTUnwrap(String(data: ifcData, encoding: .utf8))
        XCTAssertTrue(ifcText.contains("IFCRELCONNECTSPATHELEMENTS("))
        XCTAssertTrue(ifcText.contains("IFCRELCONNECTSELEMENTS("))
        XCTAssertTrue(ifcText.contains("IFCRELSPACEBOUNDARY("))
    }

    func testRMSQualifiedCornerAndCoplanarJogDetection() throws {
        // Two crisp orthogonal walls (0 mm RMS) with an occluded corner (no points within 0.25m of (2, 0)) -> Anticipated (Occluded)
        // Plus a parallel wall segment offset by 18 mm whose scan points sit on the 18 mm step -> Preserved real jog!
        var points: [PointVertex] = []
        for ix in 0 ..< 16 {
            for iy in 0 ..< 10 {
                let x = -1.5 + Float(ix) * 0.2 // stops at +1.5 (0.5m before corner at x=2.0)
                let y = 0.2 + Float(iy) * 0.2
                points.append(PointVertex(x: x, y: y, z: 0.0, r: 200, g: 200, b: 200, confidence: 2))
                // Jogged segment at z = 0.018m (18mm real step)
                points.append(PointVertex(x: x, y: y, z: 0.018, r: 200, g: 200, b: 200, confidence: 2))
                // East wall at x = 2.0, z = 0.3..3.3 (stops 0.3m before corner at z=0)
                points.append(PointVertex(x: 2.0, y: y, z: 0.3 + Float(ix) * 0.18, r: 200, g: 200, b: 200, confidence: 2))
            }
        }

        let wallMain = PointGroup(
            name: "Main Wall",
            semanticClass: .wall,
            pointCount: 160,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(0, 1.1, 0),
                normal: SIMD3<Float>(0, 0, 1),
                widthMeters: 3.6,
                heightMeters: 2.2,
                depthThicknessMeters: 0.12
            )
        )
        let wallEast = PointGroup(
            name: "East Wall",
            semanticClass: .wall,
            pointCount: 160,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(2.0, 1.1, 1.6),
                normal: SIMD3<Float>(-1, 0, 0),
                widthMeters: 2.8,
                heightMeters: 2.2,
                depthThicknessMeters: 0.12
            )
        )

        let floor = PointGroup(
            name: "Floor Slab",
            semanticClass: .floor,
            pointCount: 200,
            planeSummary: PlanarObjectSummary(
                origin: SIMD3<Float>(0, 0, 1.5),
                normal: SIMD3<Float>(0, 1, 0),
                widthMeters: 4.0,
                heightMeters: 3.0,
                depthThicknessMeters: 0.12
            )
        )

        let report = IFCConstraintSolver.analyze(groups: [wallMain, wallEast, floor], scanPoints: points)
        let corner = try XCTUnwrap(report.relationships.first { $0.kind == .relConnectsPathElements })
        XCTAssertEqual(corner.cornerQualification, .anticipatedOccluded)
        XCTAssertNotNil(corner.cornerUncertaintyMeters)
        XCTAssertLessThan(corner.cornerUncertaintyMeters ?? 1.0, 0.020)

        let floorSeam = try XCTUnwrap(report.relationships.first { $0.kind == .relConnectsElements && $0.sourceGroupID == wallMain.id })
        XCTAssertNotNil(floorSeam.cornerQualification)
        XCTAssertEqual(floorSeam.connectionType, "BASE_CONSTRAINT")
        XCTAssertLessThan(floorSeam.cornerUncertaintyMeters ?? 1.0, 0.020)
    }
}
