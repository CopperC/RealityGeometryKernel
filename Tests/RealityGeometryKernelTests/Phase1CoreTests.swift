@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import XCTest

final class Phase1CoreTests: XCTestCase {
    func testPointVertexIs16BytesAligned() {
        XCTAssertEqual(MemoryLayout<PointVertex>.size, 16)
        XCTAssertEqual(MemoryLayout<PointVertex>.stride, 16)
    }

    func testSpatialVoxelGridDeduplicatesAndAverages() {
        var grid = SpatialVoxelGrid(voxelSize: 0.1)
        grid.insert(PointVertex(x: 0.02, y: 0.02, z: 0.02, r: 100, g: 50, b: 0, confidence: 1))
        grid.insert(PointVertex(x: 0.06, y: 0.04, z: 0.02, r: 200, g: 150, b: 100, confidence: 2))
        grid.insert(PointVertex(x: 0.55, y: 0.55, z: 0.55, r: 10, g: 20, b: 30, confidence: 2))

        XCTAssertEqual(grid.count, 2)
        let extracted = grid.extractPoints()
        XCTAssertEqual(extracted.count, 2)

        let averaged = extracted.first { $0.x < 0.2 }
        XCTAssertNotNil(averaged)
        XCTAssertEqual(averaged?.x ?? 0, 0.04, accuracy: 0.001)
        XCTAssertEqual(averaged?.r, 150)
        XCTAssertEqual(averaged?.confidence, 2)
    }

    func testScanBundleStoreRoundTripAndReset() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ScanStoreTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ScanBundleStore(rootDirectory: tempDir)
        let points = SyntheticRoomGenerator.generate(voxelSize: 0.1, includeOutliers: true, seed: 7)
        XCTAssertGreaterThan(points.count, 500)

        let meta = try store.saveNewScan(
            name: "Test Room",
            points: points,
            voxelSizeMeters: 0.1,
            deviceModel: "Simulator",
            isSimulated: true
        )

        let listed = try store.listScans()
        XCTAssertEqual(listed.count, 1)
        XCTAssertEqual(listed.first?.id, meta.id)

        let loaded = try store.loadEditedPoints(for: meta.id)
        XCTAssertEqual(loaded, points)

        let trimmed = Array(points.prefix(100))
        let updatedMeta = try store.saveEditedPoints(trimmed, for: meta.id)
        XCTAssertEqual(updatedMeta.editedPointCount, 100)
        XCTAssertEqual(updatedMeta.rawPointCount, points.count)

        let restored = try store.resetToRaw(for: meta.id)
        XCTAssertEqual(restored.points.count, points.count)
        XCTAssertEqual(restored.metadata.editedPointCount, points.count)
    }

    func testMeasurementFormatting() {
        let m = Measurement3D(start: SIMD3<Float>(0, 0, 0), end: SIMD3<Float>(1, 0, 0))
        XCTAssertEqual(m.distanceMeters, 1.0, accuracy: 0.0001)
        XCTAssertEqual(m.formattedDistance(unitSystem: .metric), "1.00 m")
        XCTAssertEqual(m.formattedDistance(unitSystem: .imperial), "3' 3.4\"")
    }
}
