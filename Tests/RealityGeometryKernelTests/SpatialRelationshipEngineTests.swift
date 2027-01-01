@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class SpatialRelationshipEngineTests: XCTestCase {
    private func makeTwoCoplanarWallsCloud() -> [PointVertex] {
        var pts: [PointVertex] = []
        // Wall A: x in [-1...1], y in [0...2], z near 0 + mounted art at z = +0.05m + furniture in front at z = +0.6m
        var x: Float = -1.0
        while x <= 1.0 {
            var y: Float = 0.0
            while y <= 2.0 {
                pts.append(PointVertex(x: x, y: y, z: 0.0, r: 220, g: 220, b: 220))
                if abs(x) <= 0.3, y >= 0.8, y <= 1.4 {
                    pts.append(PointVertex(x: x, y: y, z: 0.05, r: 200, g: 80, b: 80))
                }
                y += 0.1
            }
            x += 0.1
        }
        // Object standing inside Wall A's X/Y footprint at z = +0.6m (captured by Outer polarity!)
        for i in 0 ..< 15 {
            pts.append(PointVertex(x: -0.2 + Float(i) * 0.03, y: 0.5, z: 0.6, r: 60, g: 160, b: 220))
        }
        // Detached coplanar Wall B far away: x in [4.0...5.0], y in [0...2], z = 0
        var bx: Float = 4.0
        while bx <= 5.0 {
            var by: Float = 0.0
            while by <= 2.0 {
                pts.append(PointVertex(x: bx, y: by, z: 0.0, r: 180, g: 180, b: 220))
                by += 0.1
            }
            bx += 0.1
        }
        return pts
    }

    func testThreePointPlaneZeroDepthAndCollinearityGuard() throws {
        let cloud = makeTwoCoplanarWallsCloud()
        XCTAssertThrowsError(
            try SpatialRelationshipEngine.fitPlane(
                pickedPoints: [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(2, 0, 0)],
                mode: .threePoint,
                in: cloud
            )
        )

        var model = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: [SIMD3(-0.5, 0.5, 0), SIMD3(0.5, 0.5, 0), SIMD3(0.0, 1.5, 0)],
            mode: .threePoint,
            in: cloud
        )
        XCTAssertEqual(model.coreThicknessMeters, 0.0, accuracy: 1e-6)
        XCTAssertEqual(abs(model.normal.z), 1.0, accuracy: 1e-4)

        model.ap1Offset = -0.02
        model.ap2Offset = 0.02
        SpatialRelationshipEngine.computeAutomaticPlanarLimits(for: &model, in: cloud)
        SpatialRelationshipEngine.evaluateMembership(for: &model, in: cloud)
        XCTAssertGreaterThan(model.coreIndices.count, 350)
    }

    func testFivePointOrderInvarianceAndSeededIsolation() throws {
        let cloud = makeTwoCoplanarWallsCloud()
        let picksA: [SIMD3<Float>] = [
            SIMD3(-0.8, 0.4, -0.02),
            SIMD3(0.0, 1.0, 0.0),
            SIMD3(0.8, 0.4, 0.0),
            SIMD3(-0.2, 1.6, 0.0),
            SIMD3(0.5, 1.5, 0.02),
        ]
        let picksShuffled = [picksA[4], picksA[2], picksA[0], picksA[3], picksA[1]]

        let modelA = try SpatialRelationshipEngine.fitPlane(pickedPoints: picksA, mode: .fivePoint, in: cloud, useSeededBounds: true)
        let modelB = try SpatialRelationshipEngine.fitPlane(pickedPoints: picksShuffled, mode: .fivePoint, in: cloud, useSeededBounds: true)

        XCTAssertEqual(modelA.coreIndices.count, modelB.coreIndices.count)
        XCTAssertLessThan(modelA.widthMeters, 2.3)

        let unseeded = try SpatialRelationshipEngine.fitPlane(pickedPoints: picksA, mode: .fivePoint, in: cloud, useSeededBounds: false)
        XCTAssertGreaterThan(unseeded.widthMeters, 5.5)
    }

    func testInnerOuterAndInvertSelectionWithScope() throws {
        let cloud = makeTwoCoplanarWallsCloud()
        let picks: [SIMD3<Float>] = [
            SIMD3(-0.8, 0.4, -0.02),
            SIMD3(0.0, 1.0, 0.0),
            SIMD3(0.8, 0.4, 0.0),
            SIMD3(-0.2, 1.6, 0.0),
            SIMD3(0.5, 1.5, 0.02),
        ]

        var model = try SpatialRelationshipEngine.fitPlane(pickedPoints: picks, mode: .fivePoint, in: cloud, useSeededBounds: true)
        let innerCount = model.activeIndices.count
        XCTAssertGreaterThan(innerCount, 350)

        // Outer captures points inside Wall A's footprint that protrude beyond AP1/AP2 (art + front object)
        model.polarity = .outer
        XCTAssertGreaterThanOrEqual(model.activeIndices.count, 35)

        // Invert (Whole Scan) is exact mathematical complement of Inner
        model.polarity = .invert
        model.invertScope = .wholeScan
        SpatialRelationshipEngine.evaluateMembership(for: &model, in: cloud)
        XCTAssertEqual(innerCount + model.activeIndices.count, cloud.count)

        // Invert (Within Parent Bounds) restricts complement strictly to parent bounding box
        model.invertScope = .withinParentBounds
        model.parentScopeBounds = BoundingBox3D(min: SIMD3(-1.5, -0.5, -0.5), max: SIMD3(1.5, 2.5, 1.0))
        SpatialRelationshipEngine.evaluateMembership(for: &model, in: cloud)
        XCTAssertGreaterThan(model.activeIndices.count, 0)
        XCTAssertLessThan(model.activeIndices.count, cloud.count - innerCount)
    }

    func testFivePointNoisyFloorStripLocksFlatToFloor() throws {
        let room = SyntheticRoomGenerator.generate(preset: .studioRoom, voxelSize: 0.04, includeOutliers: true, seed: 42)
        let floorStripPicks: [SIMD3<Float>] = [
            SIMD3(-1.5, 0.004, 1.55),
            SIMD3(-0.7, -0.004, 1.35),
            SIMD3(0.0, 0.003, 1.60),
            SIMD3(0.8, -0.003, 1.30),
            SIMD3(1.5, 0.005, 1.52),
        ]

        let model = try SpatialRelationshipEngine.fitPlane(pickedPoints: floorStripPicks, mode: .fivePoint, in: room, useSeededBounds: true)
        XCTAssertGreaterThan(abs(model.normal.y), 0.99)
        XCTAssertLessThan(model.coreThicknessMeters, 0.03)
        XCTAssertEqual(model.suggestedClass, .floor)
    }

    func testSevenPointCoreFringePeelShellAndNormalFlip() throws {
        let cloud = makeTwoCoplanarWallsCloud()
        let sevenPicks: [SIMD3<Float>] = [
            SIMD3(-0.8, 0.4, 0.0),
            SIMD3(0.0, 1.0, 0.0),
            SIMD3(0.8, 0.4, 0.0),
            SIMD3(-0.3, 1.4, -0.02),
            SIMD3(0.3, 1.4, 0.02),
            SIMD3(-0.1, 1.1, -0.06),
            SIMD3(0.1, 1.1, 0.06),
        ]

        var model = try SpatialRelationshipEngine.fitPlane(pickedPoints: sevenPicks, mode: .sevenPoint, in: cloud, useSeededBounds: true)
        model.zoneMode = .coreOnly
        let coreCount = model.activeIndices.count
        model.zoneMode = .peelShell
        let peelCount = model.activeIndices.count
        model.zoneMode = .fullEnvelope
        XCTAssertEqual(model.activeIndices.count, coreCount + peelCount)

        let oldNormal = model.normal
        model.flipNormal()
        SpatialRelationshipEngine.evaluateMembership(for: &model, in: cloud)
        XCTAssertEqual(simd_dot(oldNormal, model.normal), -1.0, accuracy: 1e-4)
        XCTAssertEqual(model.coreIndices.count, coreCount)
    }

    func testFreestandingCubeFaceStopsAtOuterEdgesWithoutFloorOrWallBleed() throws {
        var cloud: [PointVertex] = []
        let step: Float = 0.04

        // Room envelope: x in [-3, 3], z in [-3, 3], floor y = 0, ceiling y = 2.8
        func addGrid(uRange: ClosedRange<Float>, vRange: ClosedRange<Float>, color: (UInt8, UInt8, UInt8), makePoint: (Float, Float) -> SIMD3<Float>) {
            var u = uRange.lowerBound
            while u <= uRange.upperBound + 1e-4 {
                var v = vRange.lowerBound
                while v <= vRange.upperBound + 1e-4 {
                    let p = makePoint(u, v)
                    cloud.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                    v += step
                }
                u += step
            }
        }

        addGrid(uRange: -3.0 ... 3.0, vRange: -3.0 ... 3.0, color: (120, 100, 80)) { SIMD3($0, 0.0, $1) } // Floor
        addGrid(uRange: -3.0 ... 3.0, vRange: -3.0 ... 3.0, color: (220, 220, 220)) { SIMD3($0, 2.8, $1) } // Ceiling
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3($0, $1, -3.0) } // North wall
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3($0, $1, 3.0) } // South wall
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3(-3.0, $1, $0) } // West wall
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3(3.0, $1, $0) } // East wall

        // Freestanding cube resting on floor: x in [-0.6, 0.6], y in [0.0, 1.2], z in [-1.2, 0.0]
        addGrid(uRange: -0.6 ... 0.6, vRange: 0.0 ... 1.2, color: (70, 150, 210)) { SIMD3($0, $1, 0.0) } // Front
        addGrid(uRange: -0.6 ... 0.6, vRange: 0.0 ... 1.2, color: (70, 150, 210)) { SIMD3($0, $1, -1.2) } // Back
        addGrid(uRange: -1.2 ... 0.0, vRange: 0.0 ... 1.2, color: (60, 140, 200)) { SIMD3(-0.6, $1, $0) } // Left
        addGrid(uRange: -1.2 ... 0.0, vRange: 0.0 ... 1.2, color: (60, 140, 200)) { SIMD3(0.6, $1, $0) } // Right
        addGrid(uRange: -0.6 ... 0.6, vRange: -1.2 ... 0.0, color: (90, 170, 220)) { SIMD3($0, 1.2, $1) } // Top

        // Crossing horizontal conduit right off the cube's right edge at z = 0.0, y = 0.6
        var cx: Float = 0.64
        while cx <= 3.0 {
            cloud.append(PointVertex(x: cx, y: 0.6, z: 0.0, r: 240, g: 200, b: 40, confidence: 2))
            cx += step
        }

        // Low-confidence floating clutter attempting to bridge open air off the cube's right edge
        var nx: Float = 0.65
        while nx <= 1.1 {
            cloud.append(PointVertex(x: nx, y: 0.45, z: 0.0, r: 255, g: 0, b: 0, confidence: 0))
            cloud.append(PointVertex(x: nx, y: 0.75, z: 0.0, r: 255, g: 0, b: 0, confidence: 0))
            nx += 0.05
        }

        // 1. Cube front face (z = 0.0)
        let frontPicks: [SIMD3<Float>] = [
            SIMD3(-0.35, 0.25, -0.01),
            SIMD3(0.0, 0.6, 0.0),
            SIMD3(0.35, 0.25, 0.0),
            SIMD3(-0.2, 0.95, 0.0),
            SIMD3(0.25, 0.9, 0.01),
        ]
        let frontModel = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: frontPicks,
            mode: .fivePoint,
            in: cloud,
            useSeededBounds: true
        )
        XCTAssertGreaterThan(abs(frontModel.normal.z), 0.99)
        XCTAssertGreaterThanOrEqual(frontModel.widthMeters, 1.05)
        XCTAssertLessThanOrEqual(frontModel.widthMeters, 1.40)
        XCTAssertGreaterThanOrEqual(frontModel.heightMeters, 1.05)
        XCTAssertLessThanOrEqual(frontModel.heightMeters, 1.40)

        // 2. Cube open top face (y = 1.2)
        let topPicks: [SIMD3<Float>] = [
            SIMD3(-0.35, 1.19, -0.25),
            SIMD3(0.0, 1.2, -0.6),
            SIMD3(0.35, 1.2, -0.25),
            SIMD3(-0.2, 1.2, -0.95),
            SIMD3(0.25, 1.21, -0.85),
        ]
        let topModel = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: topPicks,
            mode: .fivePoint,
            in: cloud,
            useSeededBounds: true
        )
        XCTAssertGreaterThan(abs(topModel.normal.y), 0.99)
        XCTAssertGreaterThanOrEqual(topModel.widthMeters, 1.05)
        XCTAssertLessThanOrEqual(topModel.widthMeters, 1.40)
        XCTAssertGreaterThanOrEqual(topModel.heightMeters, 1.05)
        XCTAssertLessThanOrEqual(topModel.heightMeters, 1.40)
    }

    func testPairwiseRelationshipInference() {
        let floor = PointGroup(
            name: "Main Floor",
            semanticClass: .floor,
            pointCount: 500,
            planeSummary: PlanarObjectSummary(origin: SIMD3(0, 0, 0), normal: SIMD3(0, 1, 0), widthMeters: 4, heightMeters: 4, depthThicknessMeters: 0.02)
        )
        let ceiling = PointGroup(
            name: "Ceiling",
            semanticClass: .ceiling,
            pointCount: 500,
            planeSummary: PlanarObjectSummary(origin: SIMD3(0, 2.7, 0), normal: SIMD3(0, -1, 0), widthMeters: 4, heightMeters: 4, depthThicknessMeters: 0.02)
        )
        let northWall = PointGroup(
            name: "North Wall",
            semanticClass: .wall,
            pointCount: 400,
            planeSummary: PlanarObjectSummary(origin: SIMD3(0, 1.3, -2), normal: SIMD3(0, 0, 1), widthMeters: 4, heightMeters: 2.7, depthThicknessMeters: 0.03)
        )

        let rels = SpatialRelationshipEngine.inferRelationships(between: [floor, ceiling, northWall])
        XCTAssertTrue(rels.contains {
            if case let .parallel(offset) = $0.kind { return abs(offset - 2.7) < 0.05 }
            return false
        })
        XCTAssertTrue(rels.contains {
            if case .orthogonal = $0.kind { return true }
            return false
        })
    }

    func testIntegrityAutoCleanerPreservesThinConduitAndRawCoordinates() {
        var points: [PointVertex] = []
        var labels: [UInt8] = []

        // 1. Thin straight 1-inch conduit along X (sparse in 3D, strongly 1D linear!)
        for i in 0 ..< 16 {
            points.append(PointVertex(x: Float(i) * 0.08, y: 2.1, z: 0.0, r: 240, g: 200, b: 40, confidence: 2))
            labels.append(SemanticClass.unclassified.rawValue)
        }
        // 2. One classified point standing alone (must be protected!)
        points.append(PointVertex(x: -3.0, y: 1.0, z: -3.0, r: 72, g: 164, b: 245, confidence: 2))
        labels.append(SemanticClass.pipe.rawValue)
        // 3. Floating low-confidence LiDAR ghosts
        points.append(PointVertex(x: 4.5, y: 1.5, z: 4.5, r: 255, g: 0, b: 0, confidence: 0))
        labels.append(SemanticClass.unclassified.rawValue)
        points.append(PointVertex(x: -4.2, y: 2.8, z: 3.1, r: 255, g: 0, b: 0, confidence: 0))
        labels.append(SemanticClass.unclassified.rawValue)

        let report = IntegrityAutoCleaner.analyze(points: points, labels: labels)
        XCTAssertEqual(report.coordinatesModifiedCount, 0)
        XCTAssertEqual(report.removedGhostCount, 2)
        XCTAssertEqual(report.preservedClassifiedCount, 1)
        XCTAssertGreaterThanOrEqual(report.preservedLinearCount, 14)

        let cleaned = IntegrityAutoCleaner.apply(points: points, labels: labels, report: report)
        // Verify bit-for-bit survey fidelity: every surviving point matches its exact original PointVertex
        for (outIdx, origIdx) in report.keptIndices.enumerated() {
            XCTAssertEqual(cleaned.points[outIdx], points[origIdx])
        }
    }

    func testSemanticClassExportIncludesMEPAndRelationships() throws {
        let points = [
            PointVertex(x: 0, y: 0, z: 0, r: 100, g: 100, b: 100),
            PointVertex(x: 1, y: 1, z: 0, r: 200, g: 200, b: 200),
        ]
        let labels: [UInt8] = [SemanticClass.pipe.rawValue, SemanticClass.conduit.rawValue]
        let meta = ScanMetadata(name: "MEP Scan", voxelSizeMeters: 0.02, rawPointCount: 2, bounds: BoundingBox3D.compute(from: points))

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("MEPExport-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let lasRes = try PointCloudExportService.export(points: points, labels: labels, metadata: meta, format: .las, directory: tempDir)
        let lasData = try Data(contentsOf: lasRes.fileURL)
        let offsetToPoints = lasData.withUnsafeBytes { raw in
            Int(UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 96, as: UInt32.self)))
        }
        XCTAssertEqual(lasData[offsetToPoints + 16], SemanticClass.pipe.lasCode) // Pipe -> LAS 70
        XCTAssertEqual(lasData[offsetToPoints + 36 + 16], SemanticClass.conduit.lasCode) // Conduit -> LAS 71
    }
}
