import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import RealityGeometryMedia
import simd
import XCTest

final class PhaseDAndFieldPhaseCTests: XCTestCase {
    private static let scanBundleURL = URL(
        fileURLWithPath: "/Users/copperchadwick/Documents/AppDev/PointCloudScanner/FieldScans/C2D90946-154B-467A-89D4-F7D12BFC7A14.pcscan"
    )
    private static let outputDirURL = URL(
        fileURLWithPath: "/Users/copperchadwick/.gemini/antigravity/brain/858e2ee7-74c7-4233-a11c-63eb510e9556/scratch/phase_cd_pressure_test"
    )

    func testMetricOrthophotoFloorPlanAndWallElevationOutputs() throws {
        let points = SyntheticRoomGenerator.generate(preset: .studioRoom)
        let crs = SpatialReferenceSystem.localEngineeringDefault()
        let fp = try XCTUnwrap(MetricOrthophotoEngine.generateFloorPlan(
            points: points,
            spatialReference: crs,
            config: MetricOrthophotoConfig(gsdMetersPerPixel: 0.01)
        ))
        XCTAssertGreaterThan(fp.widthPixels, 100)
        XCTAssertGreaterThan(fp.heightPixels, 100)
        // PNG magic bytes: 89 50 4E 47
        XCTAssertEqual(Array(fp.pngData.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        let wfLines = fp.worldFileText.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: .newlines)
        XCTAssertEqual(wfLines.count, 6)
        XCTAssertTrue(fp.wkt2Text.contains("ENGCRS"))

        // Synthetic wall group elevation
        var summary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.2, -2.0),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 4.0,
            heightMeters: 2.4,
            depthThicknessMeters: 0.15
        )
        summary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2 ... 2, vRange: -1.2 ... 1.2)
        let wallGroup = PointGroup(name: "IfcWall - W-01", semanticClass: .wall, pointCount: 100, planeSummary: summary)
        let elev = try XCTUnwrap(MetricOrthophotoEngine.generateWallElevation(
            points: points,
            wallGroup: wallGroup,
            spatialReference: crs,
            config: MetricOrthophotoConfig(gsdMetersPerPixel: 0.01)
        ))
        XCTAssertEqual(Array(elev.pngData.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }

    func testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos() throws {
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: Self.scanBundleURL.path),
            "Local Cu-Phone scan fixture not present"
        )
        let outDir = Self.outputDirURL
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let rawData = try Data(contentsOf: Self.scanBundleURL.appendingPathComponent("points_raw.bin"))
        let count = Int(rawData.withUnsafeBytes { UInt64(littleEndian: $0.load(fromByteOffset: 8, as: UInt64.self)) })
        let rawPoints: [PointVertex] = rawData.withUnsafeBytes { raw in
            guard let base = raw.baseAddress?.advanced(by: 16) else { return [] }
            let typed = base.bindMemory(to: PointVertex.self, capacity: count)
            return Array(UnsafeBufferPointer(start: typed, count: count))
        }
        let metadata = try decoder.decode(ScanMetadata.self, from: Data(contentsOf: Self.scanBundleURL.appendingPathComponent("metadata.json")))
        let keyframes = try decoder.decode([PosedKeyframe].self, from: Data(contentsOf: Self.scanBundleURL.appendingPathComponent("keyframes/keyframes.json")))

        // 1. Stitch rough scan & auto-classify to produce real multi-wall IFC4 reference model
        let stitched = SubmapLoopClosureStitcher.stitch(points: rawPoints)
        let topo = SceneTopologyGraph.build(points: stitched.points)
        let proposal = SpatialAutoClassifier.classify(points: stitched.points, jobsite: metadata.jobsite, topology: topo)
        let groups: [PointGroup] = proposal.candidates.compactMap { cand in
            if case let .planarGroup(grp, _) = cand.payload { return grp }
            return nil
        }
        let bimCtx = BIMExportContext(metadata: metadata, groups: groups)
        let ifcData = IFC4Exporter.encode(context: bimCtx)
        try ifcData.write(to: outDir.appendingPathComponent("cu_phone_ref.ifc"), options: .atomic)

        // 2. Phase C unified re-import of the real multi-wall IFC4 file
        let (template, refModel) = try ReferenceIFCGeometryParser.importUnified(from: ifcData, sourceFilename: "cu_phone_ref.ifc")
        XCTAssertGreaterThan(refModel.elements.count, 0)
        XCTAssertGreaterThan(refModel.totalTriangleCount, 0)

        // 3. Phase C Scan-to-BIM Alignment stress test (shift +0.12 X, -0.09 Z)
        let shifted = stitched.points.map { p in
            PointVertex(x: p.x + 0.12, y: p.y, z: p.z - 0.09, r: p.r, g: p.g, b: p.b, confidence: p.confidence)
        }
        let alignRes = ScanToBIMAlignmentEngine.align(scanPoints: shifted, to: refModel)

        // 4. Phase C Deviation + Occlusion-Aware PoC QA with real posed keyframes
        let qaReport = DeviationLOAEngine.evaluate(
            scanPoints: stitched.points,
            reference: refModel,
            keyframes: keyframes
        )
        try Data(qaReport.toCSV().utf8).write(to: outDir.appendingPathComponent("cu_phone_loa_report.csv"), options: .atomic)
        try qaReport.toJSONData().write(to: outDir.appendingPathComponent("cu_phone_loa_report.json"), options: .atomic)

        // 5. Phase D True-Scale Floor Plan Cut Slice + Wall Elevation Orthophotos
        let fpOrtho = try XCTUnwrap(MetricOrthophotoEngine.generateFloorPlan(
            points: stitched.points,
            groups: groups,
            spatialReference: metadata.spatialReference,
            floorElevationY: proposal.finishedFloorY,
            config: MetricOrthophotoConfig(gsdMetersPerPixel: 0.01, includeIFCLinework: true)
        ))
        try fpOrtho.pngData.write(to: outDir.appendingPathComponent("cu_phone_floorplan_ortho.png"), options: .atomic)
        try Data(fpOrtho.worldFileText.utf8).write(to: outDir.appendingPathComponent("cu_phone_floorplan_ortho.pgw"), options: .atomic)
        try Data(fpOrtho.wkt2Text.utf8).write(to: outDir.appendingPathComponent("cu_phone_floorplan_ortho.wkt2"), options: .atomic)

        let bestWall = groups.filter { $0.semanticClass == .wall }.max { $0.pointCount < $1.pointCount }
        var wallOrthoDims = "none"
        if let bw = bestWall,
           let wOrtho = MetricOrthophotoEngine.generateWallElevation(
               points: stitched.points,
               wallGroup: bw,
               spatialReference: metadata.spatialReference,
               config: MetricOrthophotoConfig(gsdMetersPerPixel: 0.01, includeIFCLinework: true)
           ) {
            try wOrtho.pngData.write(to: outDir.appendingPathComponent("cu_phone_wall_ortho.png"), options: .atomic)
            try Data(wOrtho.worldFileText.utf8).write(to: outDir.appendingPathComponent("cu_phone_wall_ortho.pgw"), options: .atomic)
            wallOrthoDims = "\(wOrtho.widthPixels)x\(wOrtho.heightPixels)px (\(wOrtho.renderedPointCount) pts)"
        }

        print("""
        === CU-PHONE PHASE C + D PRESSURE TEST ===
        Stitched: \(stitched.report.beforeWallRMSmm) -> \(stitched.report.afterWallRMSmm) mm (improved=\(stitched.report.didImprove))
        Unified IFC Round-Trip: template rules=\(template.classRules.count), 3D elems=\(refModel.elements.count), tris=\(refModel.totalTriangleCount)
        ICP Align (shifted +0.12/-0.09m): improved=\(alignRes.didImprove), RMS \(String(format: "%.1f", alignRes.beforeRMSmm)) -> \(String(format: "%.1f", alignRes.afterRMSmm)) mm, shift=\(String(format: "%.2f", alignRes.translationDeltaMeters)) m, inliers=\(String(format: "%.0f", alignRes.inlierRatio * 100))% in \(String(format: "%.2f", alignRes.elapsedSeconds))s
        LOA/PoC QA (4 real keyframes): \(qaReport.overallLOA.rawValue), RMS=\(String(format: "%.1f", qaReport.globalRMSMeters * 1000)) mm, P95=\(String(format: "%.1f", qaReport.globalP95AbsMeters * 1000)) mm, PoC=\(String(format: "%.0f", qaReport.overallCoveragePercentage * 100))% (V=\(qaReport.verifiedCount) O=\(qaReport.outOfToleranceCount) Occ=\(qaReport.occludedCount) M=\(qaReport.missingCount)) in \(String(format: "%.2f", qaReport.elapsedSeconds))s
        FloorPlan Ortho: \(fpOrtho.widthPixels)x\(fpOrtho.heightPixels)px @ \(Int(fpOrtho.effectiveGSDMeters * 1000))mm/px (\(fpOrtho.renderedPointCount) pts, \(fpOrtho.pngData.count) B)
        Wall Elev Ortho: \(wallOrthoDims)
        """)
    }
}
