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

    func testScanUploadPackageDetectsHEICMetricKeyframes() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("HEICPackageTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

        let heicFilename = "keyframe_metric01.heic"
        let fakeHEICBytes = Data([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63])
        try fakeHEICBytes.write(to: root.appendingPathComponent(heicFilename))

        let kf = PosedKeyframe(
            filename: heicFilename,
            imageWidth: 64,
            imageHeight: 64,
            cameraPosition: .zero,
            cameraForward: SIMD3(0, 0, -1),
            cameraUp: SIMD3(0, 1, 0),
            transformColumns: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1],
            intrinsicsColumns: [50, 0, 0, 0, 50, 0, 32, 32, 1],
            isHighResHardwarePhoto: true
        )
        let pts = [PointVertex(x: 0, y: 0, z: 0, r: 220, g: 220, b: 220, confidence: 2)]
        let meta = ScanMetadata(name: "HEIC Keyframe Test", voxelSizeMeters: 0.02, rawPointCount: 1, bounds: BoundingBox3D.compute(from: pts))
        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: meta,
                points: pts,
                keyframes: [kf],
                keyframeDirectoryURL: root,
                formats: [.plyBinary],
                stagingRoot: root.appendingPathComponent("staging", isDirectory: true)
            )
        )
        let kfArtifact = try XCTUnwrap(pkg.manifest.artifacts.first { $0.filename == heicFilename })
        XCTAssertEqual(kfArtifact.format, "keyframe_heic")
        XCTAssertEqual(kfArtifact.mimeType, "image/heic")
        XCTAssertEqual(kfArtifact.sha256Hex.count, 64)
    }

    func testRoomPlanIFCAuthoringEngineBuildsSyncedIFCShellAndOpenings() throws {
        let wallTransform: [Float] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1.35, -2.0, 1]
        let floorTransform: [Float] = [1, 0, 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 1]
        let doorTransform: [Float] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -0.8, 1.05, -2.0, 1]
        let priors: [RoomPlanPriorObject] = [
            RoomPlanPriorObject(category: "wall", center: SIMD3(0, 1.35, -2.0), dimensions: SIMD3(4.0, 2.7, 0.15), transformColumns: wallTransform),
            RoomPlanPriorObject(category: "floor", center: SIMD3(0, 0, 0), dimensions: SIMD3(4.0, 4.0, 0.15), transformColumns: floorTransform),
            RoomPlanPriorObject(category: "door", isOpen: false, center: SIMD3(-0.8, 1.05, -2.0), dimensions: SIMD3(0.9, 2.1, 0.15), transformColumns: doorTransform),
            RoomPlanPriorObject(category: "storage", center: SIMD3(1.2, 0.45, -1.6), dimensions: SIMD3(1.2, 0.9, 0.6)),
        ]

        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: priors, spacingMeters: 0.20)
        XCTAssertFalse(shell.points.isEmpty)
        XCTAssertEqual(shell.points.count, shell.labels.count)
        XCTAssertEqual(shell.points.count, shell.groupIndices.count)
        XCTAssertEqual(shell.groups.count, 3) // wall + floor + storage
        XCTAssertEqual(shell.openings.count, 1)

        let wall = try XCTUnwrap(shell.groups.first { $0.semanticClass == .wall })
        XCTAssertEqual(shell.openings[0].parentWallGroupID, wall.id)
        XCTAssertLessThan(
            wall.bimProfile?.wallQuantities?.netSideAreaSqM ?? 999,
            wall.bimProfile?.wallQuantities?.grossSideAreaSqM ?? 0
        )
        let ifcData = IFC4Exporter.encode(
            context: BIMExportContext(
                metadata: ScanMetadata(name: "RoomPlan Shell", voxelSizeMeters: 0.05, rawPointCount: shell.points.count, bounds: BoundingBox3D.compute(from: shell.points)),
                groups: shell.groups,
                openings: shell.openings
            )
        )
        let ifc = try XCTUnwrap(String(data: ifcData, encoding: .utf8))
        XCTAssertTrue(ifc.contains("IFCWALL"))
        XCTAssertTrue(ifc.contains("IFCDOOR"))
        XCTAssertTrue(ifc.contains("IFCFURNITURE"))
    }
}
