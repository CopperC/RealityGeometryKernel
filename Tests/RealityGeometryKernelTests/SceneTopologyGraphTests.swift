@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class SceneTopologyGraphTests: XCTestCase {
    private func makeRoomWithCubeAndTabletop() -> [PointVertex] {
        var cloud: [PointVertex] = []
        let step: Float = 0.05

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

        // Room shell: x in [-3, 3], z in [-3, 3], y in [0, 2.8]
        addGrid(uRange: -3.0 ... 3.0, vRange: -3.0 ... 3.0, color: (120, 100, 80)) { SIMD3($0, 0.0, $1) }
        addGrid(uRange: -3.0 ... 3.0, vRange: -3.0 ... 3.0, color: (220, 220, 220)) { SIMD3($0, 2.8, $1) }
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3($0, $1, -3.0) }
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3($0, $1, 3.0) }
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3(-3.0, $1, $0) }
        addGrid(uRange: -3.0 ... 3.0, vRange: 0.0 ... 2.8, color: (200, 200, 200)) { SIMD3(3.0, $1, $0) }

        // Freestanding cube resting on floor: x in [-1.8, -0.6], y in [0.0, 1.2], z in [-1.2, 0.0]
        addGrid(uRange: -1.8 ... -0.6, vRange: 0.0 ... 1.2, color: (70, 150, 210)) { SIMD3($0, $1, 0.0) }
        addGrid(uRange: -1.8 ... -0.6, vRange: 0.0 ... 1.2, color: (70, 150, 210)) { SIMD3($0, $1, -1.2) }
        addGrid(uRange: -1.2 ... 0.0, vRange: 0.0 ... 1.2, color: (60, 140, 200)) { SIMD3(-1.8, $1, $0) }
        addGrid(uRange: -1.2 ... 0.0, vRange: 0.0 ... 1.2, color: (60, 140, 200)) { SIMD3(-0.6, $1, $0) }
        addGrid(uRange: -1.8 ... -0.6, vRange: -1.2 ... 0.0, color: (90, 170, 220)) { SIMD3($0, 1.2, $1) }

        // Elevated open tabletop: x in [0.8, 2.0], z in [0.4, 1.2], y = 0.78
        addGrid(uRange: 0.8 ... 2.0, vRange: 0.4 ... 1.2, color: (170, 130, 85)) { SIMD3($0, 0.78, $1) }

        return cloud
    }

    func testRoomWithFreestandingCubeAndTabletopClassifiesRolesAndDihedralEdges() {
        let cloud = makeRoomWithCubeAndTabletop()
        let graph = SceneTopologyGraph.build(points: cloud, voxelSize: 0.06)

        XCTAssertTrue(graph.patches.contains { $0.role == .floor })
        XCTAssertTrue(graph.patches.contains { $0.role == .ceiling })
        XCTAssertGreaterThanOrEqual(graph.patches.count { $0.role == .perimeterWall }, 4)
        XCTAssertTrue(graph.patches.contains { $0.role == .elevatedHorizontalSurface && $0.freeEdgeCount >= 2 })
        XCTAssertTrue(graph.patches.contains { $0.role == .freestandingFace && $0.convexEdgeCount >= 1 })

        XCTAssertTrue(graph.edges.contains { $0.kind == .concaveInterior })
        XCTAssertTrue(graph.edges.contains { $0.kind == .convexExterior })
        XCTAssertTrue(graph.edges.contains { $0.kind == .freeSilhouette })
    }

    func testManualPlanarSelectionAppliesHolisticTopologyContext() throws {
        let cloud = makeRoomWithCubeAndTabletop()
        let graph = SceneTopologyGraph.build(points: cloud, voxelSize: 0.06)

        // Cube front face (z = 0.0, x in [-1.8, -0.6], y in [0.0, 1.2])
        let cubePicks: [SIMD3<Float>] = [
            SIMD3(-1.55, 0.30, -0.01),
            SIMD3(-1.20, 0.60, 0.0),
            SIMD3(-0.85, 0.30, 0.0),
            SIMD3(-1.40, 0.90, 0.0),
            SIMD3(-0.95, 0.95, 0.01),
        ]
        var cubeModel = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: cubePicks,
            mode: .fivePoint,
            in: cloud,
            useSeededBounds: true
        )
        SpatialRelationshipEngine.applyTopologyContext(for: &cubeModel, topology: graph, in: cloud, snapBounds: true)
        XCTAssertEqual(cubeModel.matchedTopologyRole, .freestandingFace)
        XCTAssertEqual(cubeModel.suggestedClass, .object)
        XCTAssertTrue(cubeModel.topologyEdgeSummary?.contains("Exterior") ?? false)
        XCTAssertGreaterThanOrEqual(cubeModel.widthMeters, 1.05)
        XCTAssertLessThanOrEqual(cubeModel.widthMeters, 1.40)
        XCTAssertGreaterThanOrEqual(cubeModel.heightMeters, 1.05)
        XCTAssertLessThanOrEqual(cubeModel.heightMeters, 1.40)

        // Elevated tabletop (y = 0.78, x in [0.8, 2.0], z in [0.4, 1.2])
        let tablePicks: [SIMD3<Float>] = [
            SIMD3(1.00, 0.77, 0.55),
            SIMD3(1.40, 0.78, 0.80),
            SIMD3(1.80, 0.78, 0.55),
            SIMD3(1.10, 0.78, 1.05),
            SIMD3(1.70, 0.79, 1.05),
        ]
        var tableModel = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: tablePicks,
            mode: .fivePoint,
            in: cloud,
            useSeededBounds: true
        )
        SpatialRelationshipEngine.applyTopologyContext(for: &tableModel, topology: graph, in: cloud, snapBounds: true)
        XCTAssertEqual(tableModel.matchedTopologyRole, .elevatedHorizontalSurface)
        XCTAssertEqual(tableModel.suggestedClass, .surface)
    }

    func testTopologyPersistenceAndUploadPackageArtifact() throws {
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("TopologyTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let cloud = makeRoomWithCubeAndTabletop()
        let graph = SceneTopologyGraph.build(points: cloud, voxelSize: 0.06)

        let store = ScanBundleStore(rootDirectory: tempRoot)
        let savedMeta = try store.saveNewScan(
            name: "Topology Room",
            points: cloud,
            voxelSizeMeters: 0.05,
            deviceModel: "iPad Pro (Sim)",
            isSimulated: true
        )
        try store.saveTopology(graph, for: savedMeta.id)

        let reloaded = store.loadTopology(for: savedMeta.id)
        XCTAssertEqual(reloaded?.patches.count, graph.patches.count)
        XCTAssertEqual(reloaded?.edges.count, graph.edges.count)
        XCTAssertEqual(reloaded?.summary, graph.summary)

        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: savedMeta,
                points: cloud,
                topologyGraph: graph,
                formats: [.plyBinary],
                stagingRoot: tempRoot.appendingPathComponent("Staging")
            )
        )
        XCTAssertEqual(pkg.manifest.schemaVersion, "1.6")
        XCTAssertEqual(pkg.manifest.topologySummary?.patchCount, graph.patches.count)
        XCTAssertTrue(pkg.manifest.artifacts.contains { $0.filename == "topology.json" && $0.sha256Hex.count == 64 })
    }

    func testNoisyCommercialFloorplateTopologyBuildsQuickly() {
        let cloud = CommercialStressSuiteGenerator.generate(seed: 77)
        let graph = SceneTopologyGraph.build(points: cloud, voxelSize: 0.065)

        XCTAssertLessThan(graph.elapsedSeconds, 5.0)
        XCTAssertTrue(graph.patches.contains { $0.role == .floor })
        XCTAssertTrue(graph.patches.contains { $0.role == .ceiling })
        XCTAssertGreaterThanOrEqual(graph.patches.count { $0.role == .perimeterWall || $0.role == .interiorPartition }, 3)
        XCTAssertTrue(graph.edges.contains { $0.kind == .concaveInterior })
        XCTAssertTrue(graph.edges.contains { $0.kind == .convexExterior || $0.kind == .freeSilhouette })
    }
}
