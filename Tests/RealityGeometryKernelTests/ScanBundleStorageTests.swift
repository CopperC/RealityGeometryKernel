import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import simd
import XCTest

final class ScanBundleStorageTests: XCTestCase {
    func testBinaryPointIOAndScanBundleStoreRoundTripHeadless() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("KernelStorageTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let stubPNG = Data([0x89, 0x50, 0x4E, 0x47])
        let store = ScanBundleStore(
            rootDirectory: tempRoot,
            thumbnailGenerator: { pts in pts.isEmpty ? nil : stubPNG }
        )

        let points = SyntheticRoomGenerator.generate(preset: .studioRoom, seed: 42)
        XCTAssertGreaterThan(points.count, 500)

        let meta = try store.saveNewScan(
            name: "Headless Kernel Bundle",
            points: points,
            voxelSizeMeters: 0.02,
            deviceModel: "macOS Headless Test",
            isSimulated: true
        )

        let listed = try store.listScans()
        XCTAssertEqual(listed.count, 1)
        XCTAssertEqual(listed.first?.id, meta.id)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.thumbnailURL(for: meta.id).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.wkt2URL(for: meta.id).path))

        let reloadedPoints = try store.loadEditedPoints(for: meta.id)
        XCTAssertEqual(reloadedPoints.count, points.count)

        let labels = Array(repeating: SemanticClass.wall.rawValue, count: points.count)
        let groupIDs = Array(repeating: UInt16(1), count: points.count)
        try store.saveLabels(labels, for: meta.id)
        try store.saveGroupIndices(groupIDs, for: meta.id)

        XCTAssertEqual(store.loadLabels(for: meta.id, expectedCount: points.count), labels)
        XCTAssertEqual(store.loadGroupIndices(for: meta.id, expectedCount: points.count), groupIDs)

        let template = IFCSchemaTemplate(
            name: "Contractor Standard v1",
            sourceFilename: "Contractor_Template.ifc",
            schemaTarget: .ifc4
        )
        try store.saveIFCTemplate(template)
        try store.saveActiveIFCTemplateID(template.id)
        XCTAssertEqual(store.loadIFCTemplates().first?.name, "Contractor Standard v1")
        XCTAssertEqual(store.loadActiveIFCTemplateID(), template.id)

        let tracked = PointCloudProcessor.processTrackingIndices(
            points,
            options: ProcessingOptions(minimumConfidence: .medium, enableOutlierRemoval: true)
        )
        XCTAssertNotNil(tracked.keptIndices)
        XCTAssertEqual(tracked.points.count, tracked.keptIndices?.count)
    }

    func testPlanarObjectSummaryTightenedToSurvivingPoints() {
        var wallPlane = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.5, -2.0),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 4.0,
            heightMeters: 3.0,
            depthThicknessMeters: 0.2032
        )
        wallPlane.setLocalFrame(
            axisU: SIMD3<Float>(1, 0, 0),
            axisV: SIMD3<Float>(0, 1, 0),
            uRange: -2.0 ... 2.0,
            vRange: -1.5 ... 1.5
        )

        let croppedSurvivors: [PointVertex] = [
            PointVertex(x: -0.5, y: 0.5, z: -2.0, r: 200, g: 200, b: 200),
            PointVertex(x: 1.0, y: 2.5, z: -2.0, r: 200, g: 200, b: 200),
        ]
        let tightened = wallPlane.tightened(toSurvivingPoints: croppedSurvivors)
        XCTAssertEqual(tightened.widthMeters, 1.5, accuracy: 0.001)
        XCTAssertEqual(tightened.heightMeters, 2.0, accuracy: 0.001)
        XCTAssertEqual(tightened.areaSquareMeters, 3.0, accuracy: 0.001)
        XCTAssertEqual(tightened.minU ?? 0, -0.5, accuracy: 0.001)
        XCTAssertEqual(tightened.maxU ?? 0, 1.0, accuracy: 0.001)
        XCTAssertEqual(tightened.minV ?? 0, -1.0, accuracy: 0.001)
        XCTAssertEqual(tightened.maxV ?? 0, 1.0, accuracy: 0.001)
    }
}
