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
}
