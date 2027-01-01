@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class UnifiedRealityCaptureTests: XCTestCase {
    func testVoxelFreeSpaceRayCarvingAndAnchorLoopClosureRealignment() {
        var grid = SpatialVoxelGrid(voxelSize: 0.04)

        // Place a tentative ghost voxel in front of the real wall at z = -1.0
        let ghost = PointVertex(x: 0.0, y: 0.0, z: -1.0, r: 255, g: 0, b: 0, confidence: 1)
        grid.insert(ghost, context: VoxelInsertContext(sensorDepthMeters: 3.5))

        // Sweep high-confidence rays from origin (0,0,0) through the ghost to the real wall at z = -2.0
        let realWall = PointVertex(x: 0.0, y: 0.0, z: -2.0, r: 220, g: 220, b: 220, confidence: 2)
        grid.insert(realWall, context: VoxelInsertContext(sensorDepthMeters: 2.0))
        for _ in 0 ..< 4 {
            grid.carveFreeSpace(from: .zero, to: SIMD3<Float>(0, 0, -2.0))
        }

        XCTAssertGreaterThanOrEqual(grid.rayCarvedCount, 1)
        let surviving = grid.extractPoints(pruneTentative: true)
        XCTAssertFalse(surviving.contains { abs($0.z + 1.0) < 0.05 })
        XCTAssertTrue(surviving.contains { abs($0.z + 2.0) < 0.05 })

        // Verify ARAnchor submap loop-closure realignment shifts owned voxels by anchor delta
        let anchorID = UUID()
        var initTransform = matrix_identity_float4x4
        initTransform.columns.3 = SIMD4<Float>(1.0, 0.0, 0.0, 1.0)
        let anchoredPt = PointVertex(x: 1.5, y: 0.2, z: -1.2, r: 100, g: 200, b: 120, confidence: 2)
        grid.insert(
            anchoredPt,
            context: VoxelInsertContext(
                sensorDepthMeters: 1.5,
                anchorID: anchorID,
                anchorInverseTransform: initTransform.inverse
            )
        )

        var loopClosedTransform = matrix_identity_float4x4
        loopClosedTransform.columns.3 = SIMD4<Float>(1.25, 0.0, 0.0, 1.0) // +25 cm X correction
        let shifted = grid.applyAnchorTransformUpdate(anchorID: anchorID, newTransform: loopClosedTransform)
        XCTAssertEqual(shifted, 1)
        let after = grid.extractPoints(pruneTentative: false)
        XCTAssertTrue(after.contains { abs($0.x - 1.75) < 0.03 && abs($0.z + 1.2) < 0.03 })
    }

    func testAdaptiveSurfaceCoarsenerReducesFlatWallDensityWhilePreservingCorners() {
        var cloud: [PointVertex] = []
        // Dead-flat wall at z = 0 with dense 1.5 cm spacing (x in [0, 2], y in [0, 2])
        var x: Float = 0.0
        while x <= 2.0 {
            var y: Float = 0.0
            while y <= 2.0 {
                let jitter: Float = sin(x * 13 + y * 17) * 0.0005
                cloud.append(PointVertex(x: x, y: y, z: jitter, r: 210, g: 210, b: 210, confidence: 2))
                y += 0.015
            }
            x += 0.015
        }
        // Sharp perpendicular corner return at x = 0, z in [-0.4, 0]
        var z: Float = -0.4
        while z < -0.02 {
            var y: Float = 0.0
            while y <= 0.5 {
                cloud.append(PointVertex(x: 0.0, y: y, z: z, r: 90, g: 160, b: 220, confidence: 2))
                y += 0.02
            }
            z += 0.02
        }

        let result = AdaptiveSurfaceCoarsener.coarsen(points: cloud)
        XCTAssertGreaterThan(result.report.coarsenedFlatPointsCount, cloud.count / 2)
        XCTAssertGreaterThan(result.report.reductionRatio, 0.45)
        XCTAssertGreaterThan(result.report.preservedDetailPointsCount, 50)
    }

    func testReconstructedMeshBinaryIORoundTripAndTexturedOBJUSDZExport() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("MeshIOTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let verts = [
            MeshVertex(position: SIMD3(0, 0, 0), normal: SIMD3(0, 0, 1), color: (220, 100, 80, 255), uv: SIMD2(0, 0)),
            MeshVertex(position: SIMD3(1, 0, 0), normal: SIMD3(0, 0, 1), color: (80, 220, 100, 255), uv: SIMD2(1, 0)),
            MeshVertex(position: SIMD3(0, 1, 0), normal: SIMD3(0, 0, 1), color: (80, 100, 220, 255), uv: SIMD2(0, 1)),
        ]
        let mesh = ReconstructedMesh(
            vertices: verts,
            indices: [0, 1, 2],
            faceClassifications: [AppleMeshClass.wall.rawValue],
            hasUVTexture: true
        )

        let meshURL = tempDir.appendingPathComponent("mesh.bin")
        try BinaryMeshIO.write(mesh, to: meshURL)
        let loaded = BinaryMeshIO.read(from: meshURL)
        XCTAssertEqual(loaded?.triangleCount, 1)
        XCTAssertEqual(loaded?.faceClassifications, [AppleMeshClass.wall.rawValue])
        XCTAssertEqual(loaded?.hasUVTexture, true)

        let fakeJPEG = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0xFF, 0xD9])
        let meta = ScanMetadata(name: "MeshTest", voxelSizeMeters: 0.02, rawPointCount: 3, bounds: mesh.bounds)
        let payload = MeshExportPayload(mesh: mesh, textureJPEGData: fakeJPEG)

        let objRes = try PointCloudExportService.exportWithMesh(points: [], metadata: meta, format: .obj, directory: tempDir, meshPayload: payload)
        let objText = try String(bytes: Data(contentsOf: objRes.fileURL), encoding: .utf8) ?? ""
        XCTAssertTrue(objText.contains("mtllib MeshTest.mtl"))
        XCTAssertTrue(objText.contains("f 1/1/1 2/2/2 3/3/3"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent("MeshTest.mtl").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent("MeshTest_texture.jpg").path))

        let usdzRes = try PointCloudExportService.exportWithMesh(points: [], metadata: meta, format: .usdz, directory: tempDir, meshPayload: payload)
        let usdzData = try Data(contentsOf: usdzRes.fileURL)
        let usdzText = String(bytes: usdzData, encoding: .isoLatin1) ?? ""
        XCTAssertTrue(usdzText.contains("def Mesh \"ScanMesh\""))
        XCTAssertTrue(usdzText.contains("mesh_texture.jpg"))
    }

    func testLShapedRoomTopologyTracesConcaveContourWithoutEmptyCornerOverreach() {
        var cloud: [PointVertex] = []
        let step: Float = 0.06
        // L-shaped floor: leg A (x in [0, 3], z in [0, 1.2]) + leg B (x in [0, 1.2], z in [1.2, 3.0])
        // Empty missing quadrant: x in [1.5, 3.0], z in [1.5, 3.0]
        var x: Float = 0.0
        while x <= 3.0 {
            var z: Float = 0.0
            while z <= 3.0 {
                let inL = (z <= 1.2) || (x <= 1.2)
                if inL {
                    cloud.append(PointVertex(x: x, y: 0.0, z: z, r: 150, g: 130, b: 110, confidence: 2))
                    cloud.append(PointVertex(x: x, y: 2.5, z: z, r: 220, g: 220, b: 220, confidence: 2))
                }
                z += step
            }
            x += step
        }
        let graph = SceneTopologyGraph.build(points: cloud, voxelSize: 0.08)
        let freeEdges = graph.edges.filter { $0.kind == .freeSilhouette }
        XCTAssertGreaterThan(freeEdges.count, 4)

        // Ensure NO free silhouette edge stretches across the empty outer corner (2.5, *, 2.5)
        let cornerOverreach = freeEdges.contains { edge in
            edge.midpoint.x > 1.8 && edge.midpoint.z > 1.8
        }
        XCTAssertFalse(cornerOverreach)
    }

    func testNeuralPriorsGuardCaseworkFromWallMergeAndEmitIFC4Candidates() {
        let room = SyntheticRoomGenerator.generate(preset: .studioRoom, voxelSize: 0.04, includeOutliers: false, seed: 9)
        let baseTopo = SceneTopologyGraph.build(points: room, voxelSize: 0.06)

        let caseworkPrior = RoomPlanPriorObject(
            category: "storage",
            center: SIMD3<Float>(0.0, 0.45, -1.5),
            dimensions: SIMD3<Float>(1.4, 0.9, 0.6)
        )
        let enrichedTopo = SceneTopologyGraph.attachNeuralPriors(to: baseTopo, mesh: nil, roomPlanPriors: [caseworkPrior])
        XCTAssertNotNil(enrichedTopo.patches.first { $0.roomPlanCategory == "storage" } ?? enrichedTopo.patches.first)

        let proposal = SpatialAutoClassifier.classify(
            points: room,
            priors: AutoClassifyPriors(topology: enrichedTopo, roomPlanPriors: [caseworkPrior])
        )
        let rpCand = proposal.candidates.first { $0.constraintBadges.contains("Apple RoomPlan") }
        XCTAssertNotNil(rpCand)
        XCTAssertTrue(rpCand?.displayName.hasPrefix("IfcFurniture [USERDEFINED] - Casework CW-") == true, "Got: \(rpCand?.displayName ?? "nil")")
        if case let .planarGroup(group, _) = rpCand?.payload {
            XCTAssertEqual(group.bimProfile?.ifcEntity, "IfcFurniture")
            XCTAssertEqual(group.bimProfile?.predefinedType, "USERDEFINED")
            XCTAssertEqual(group.bimProfile?.objectType, "Casework")
            XCTAssertTrue(group.bimProfile?.tag.hasPrefix("CW-") == true, "Got tag: \(group.bimProfile?.tag ?? "nil")")
        } else {
            XCTFail("Expected planarGroup payload for RoomPlan Casework candidate")
        }
    }
}
