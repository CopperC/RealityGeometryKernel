import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import RealityGeometryMedia
import simd
import XCTest

final class FieldScanPressureTests: XCTestCase {
    private static let scanBundleURL = URL(
        fileURLWithPath: "/Users/copperchadwick/Documents/AppDev/PointCloudScanner/FieldScans/C2D90946-154B-467A-89D4-F7D12BFC7A14.pcscan"
    )
    private static let outputDirURL = URL(
        fileURLWithPath: "/Users/copperchadwick/.gemini/antigravity/brain/858e2ee7-74c7-4233-a11c-63eb510e9556/scratch/cu_phone_pressure_test"
    )

    private struct CandidateMetric: Codable {
        let displayName: String
        let semanticClass: String
        let ifcEntity: String
        let confidencePercent: Int
        let pointCount: Int
        let widthMeters: Float?
        let heightMeters: Float?
        let depthThicknessMeters: Float?
        let flatnessRMSmm: Float?
        let badges: [String]
    }

    private struct OldGroupMetric: Codable {
        let name: String
        let semanticClass: String
        let pointCount: Int
        let widthMeters: Float?
        let heightMeters: Float?
        let depthThicknessMeters: Float?
    }

    private struct EdgeSegmentDTO: Codable {
        let kind: String
        let startX: Float
        let startY: Float
        let startZ: Float
        let endX: Float
        let endY: Float
        let endZ: Float
    }

    private struct WallOverlayDTO: Codable {
        let name: String
        let semanticClass: String
        let originX: Float
        let originY: Float
        let originZ: Float
        let normalX: Float
        let normalY: Float
        let normalZ: Float
        let axisUX: Float
        let axisUZ: Float
        let widthMeters: Float
        let heightMeters: Float
        let flatnessRMSmm: Float?
    }

    private struct PressureTestReport: Codable {
        let buildMode: String
        let rawPointCount: Int
        let editedPointCount: Int
        let rawConfidenceCounts: [String: Int]
        let editedConfidenceCounts: [String: Int]
        let hygieneElapsedSec: Double
        let hygieneKeptCount: Int
        let hygieneRemovedGhosts: Int
        let hygieneRemovedIsolated: Int
        let hygienePreservedLinear: Int
        let hygieneCoordsModified: Int
        let coarsenElapsedSec: Double
        let coarsenOutputCount: Int
        let coarsenReductionPercent: Double
        let wkt2Valid: Bool
        let topologyRawElapsedSec: Double
        let topologyRawPatchCount: Int
        let topologyCleanElapsedSec: Double
        let topologyCleanPatchCount: Int
        let topologyCleanRoleCounts: [String: Int]
        let topologyCleanEdges: [String: Int]
        let visionElapsedSec: Double
        let visionEnrichedPatchCount: Int
        let visionClusterCount: Int
        let visionLabelsFound: [String]
        let visionOCRTagsFound: [String]
        let autoClassifyRawElapsedSec: Double
        let autoClassifyCleanElapsedSec: Double
        let submapStitchBeforeRMSmm: Float
        let submapStitchAfterRMSmm: Float
        let submapStitchDidImprove: Bool
        let submapStitchElapsedSec: Double
        let autoClassifyCleanCoveragePercent: Double
        let autoClassifyCleanAzimuthDeg: Double
        let autoClassifyFloorY: Float?
        let autoClassifyCeilingY: Float?
        let tinyTrimStripCount: Int
        let oldPhoneGroups: [OldGroupMetric]
        let newCandidatesClean: [CandidateMetric]
        let meshTriangleCount: Int
        let meshBakeElapsedSec: Double
        let meshTexturedTriangleCount: Int
        let meshTextureJPEGBytes: Int
        let exportSizesBytes: [String: Int]
        let topologyEdgesForPlot: [EdgeSegmentDTO]
        let wallOverlaysForPlot: [WallOverlayDTO]
    }

    private static func readPointCloudBinary(from url: URL) throws -> [PointVertex] {
        let headerSize = 16
        let data = try Data(contentsOf: url)
        guard data.count >= headerSize else {
            throw NSError(domain: "FieldScanPressureTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Binary too short"])
        }
        let count = data.withUnsafeBytes { raw in
            UInt64(littleEndian: raw.load(fromByteOffset: 8, as: UInt64.self))
        }
        let expectedBytes = Int(count) * MemoryLayout<PointVertex>.stride
        guard data.count - headerSize == expectedBytes else {
            throw NSError(domain: "FieldScanPressureTests", code: 2, userInfo: [NSLocalizedDescriptionKey: "Size mismatch"])
        }
        if count == 0 { return [] }
        return data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress?.advanced(by: headerSize) else { return [] }
            let typed = base.bindMemory(to: PointVertex.self, capacity: Int(count))
            return Array(UnsafeBufferPointer(start: typed, count: Int(count)))
        }
    }

    private static func confidenceHistogram(_ points: [PointVertex]) -> [String: Int] {
        var c0 = 0, c1 = 0, c2 = 0
        for p in points {
            switch p.confidence {
            case 0: c0 += 1
            case 1: c1 += 1
            default: c2 += 1
            }
        }
        return ["low_0": c0, "medium_1": c1, "high_2": c2]
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func edgeKindLabel(_ kind: TopologicalEdgeKind) -> String {
        switch kind {
        case .concaveInterior: "concaveInterior"
        case .convexExterior: "convexExterior"
        case .freeSilhouette: "freeSilhouette"
        }
    }

    private static func roleLabel(_ role: TopologicalSurfaceRole) -> String {
        role.displayTitle
    }

    func testRealCuPhoneScanEndToEndPressureSuite() throws {
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: Self.scanBundleURL.path),
            "Local Cu-Phone scan fixture not present"
        )
        let outDir = Self.outputDirURL
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let decoder = Self.makeDecoder()
        let rawPoints = try Self.readPointCloudBinary(from: Self.scanBundleURL.appendingPathComponent("points_raw.bin"))
        let editedPoints = try Self.readPointCloudBinary(from: Self.scanBundleURL.appendingPathComponent("points_edited.bin"))
        let metadata = try decoder.decode(
            ScanMetadata.self,
            from: Data(contentsOf: Self.scanBundleURL.appendingPathComponent("metadata.json"))
        )
        let oldGroups = try decoder.decode(
            [PointGroup].self,
            from: Data(contentsOf: Self.scanBundleURL.appendingPathComponent("groups.json"))
        )
        let kfDir = Self.scanBundleURL.appendingPathComponent("keyframes")
        let keyframes = try decoder.decode(
            [PosedKeyframe].self,
            from: Data(contentsOf: kfDir.appendingPathComponent("keyframes.json"))
        )
        let kfPairs: [(keyframe: PosedKeyframe, jpegData: Data)] = keyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: kfDir.appendingPathComponent(kf.filename)) else { return nil }
            return (kf, data)
        }

        XCTAssertEqual(rawPoints.count, 488_249)
        XCTAssertGreaterThan(kfPairs.count, 0)

        // Stage 1: Hygiene
        let tHyg = CFAbsoluteTimeGetCurrent()
        let hygReport = IntegrityAutoCleaner.analyze(points: rawPoints)
        let cleaned = IntegrityAutoCleaner.apply(points: rawPoints, labels: [], report: hygReport)
        let hygElapsed = CFAbsoluteTimeGetCurrent() - tHyg
        XCTAssertEqual(hygReport.coordinatesModifiedCount, 0)

        let tCoarsen = CFAbsoluteTimeGetCurrent()
        let coarsenRes = AdaptiveSurfaceCoarsener.coarsen(points: cleaned.points)
        let coarsenElapsed = CFAbsoluteTimeGetCurrent() - tCoarsen

        // Stage 2: Datum
        let wktValid = WKT2Validator.validate(metadata.spatialReference.wkt2).isValid
        XCTAssertTrue(wktValid)

        // Submap Loop-Closure ICP Stitch on real drifted Cu-Phone raw cloud
        let stitchResult = SubmapLoopClosureStitcher.stitch(points: rawPoints)
        let stitchReport = stitchResult.report

        // Stage 3: Model — Topology (Raw vs Clean)
        let tTopoRaw = CFAbsoluteTimeGetCurrent()
        let topoRaw = SceneTopologyGraph.build(points: rawPoints)
        let topoRawElapsed = CFAbsoluteTimeGetCurrent() - tTopoRaw

        let tTopoClean = CFAbsoluteTimeGetCurrent()
        let topoClean = SceneTopologyGraph.build(points: cleaned.points)
        let topoCleanElapsed = CFAbsoluteTimeGetCurrent() - tTopoClean

        var roleCounts: [String: Int] = [:]
        for p in topoClean.patches {
            roleCounts[Self.roleLabel(p.role), default: 0] += 1
        }
        var edgeCounts: [String: Int] = [:]
        var plotEdges: [EdgeSegmentDTO] = []
        for e in topoClean.edges {
            let label = Self.edgeKindLabel(e.kind)
            edgeCounts[label, default: 0] += 1
            plotEdges.append(EdgeSegmentDTO(
                kind: label,
                startX: e.startX,
                startY: e.startY,
                startZ: e.startZ,
                endX: e.endX,
                endY: e.endY,
                endZ: e.endZ
            ))
        }

        // Vision Neural Engine priors on real 2016x1512 kitchen photos
        let tVision = CFAbsoluteTimeGetCurrent()
        let signatures = VisionPriorAnalyzer.enrichPatches(topoClean.patches, keyframes: kfPairs)
        let visionElapsed = CFAbsoluteTimeGetCurrent() - tVision
        let clusterIDs = Set(signatures.values.compactMap(\.visualClusterID))
        let allLabels = Array(Set(signatures.values.flatMap(\.visualLabels))).sorted()
        let allOCRs = Array(Set(signatures.values.flatMap(\.ocrTextTags))).sorted()

        // SpatialAutoClassifier (Raw & Clean)
        let tACRaw = CFAbsoluteTimeGetCurrent()
        let propRaw = SpatialAutoClassifier.classify(
            points: rawPoints,
            jobsite: metadata.jobsite,
            config: AutoClassifyConfig(),
            topology: topoRaw
        )
        let acRawElapsed = CFAbsoluteTimeGetCurrent() - tACRaw

        let tACClean = CFAbsoluteTimeGetCurrent()
        let propClean = SpatialAutoClassifier.classify(
            points: cleaned.points,
            jobsite: metadata.jobsite,
            config: AutoClassifyConfig(),
            topology: topoClean
        )
        let acCleanElapsed = CFAbsoluteTimeGetCurrent() - tACClean

        var newGroups: [PointGroup] = []
        var newOpenings: [WallOpening3D] = []
        var newMEPs: [MEPRunPrimitive3D] = []
        var newPens: [Penetration3D] = []
        var candidateMetrics: [CandidateMetric] = []
        var wallOverlays: [WallOverlayDTO] = []
        var tinyTrimCount = 0

        for cand in propClean.candidates {
            var w: Float?
            var h: Float?
            var d: Float?
            var rmsMM: Float?
            var entity = cand.semanticClass.ifcEntity
            switch cand.payload {
            case let .planarGroup(grp, _):
                newGroups.append(grp)
                entity = grp.bimProfile?.ifcEntity ?? entity
                if let s = grp.planeSummary {
                    w = s.widthMeters
                    h = s.heightMeters
                    d = s.depthThicknessMeters
                    rmsMM = grp.bimProfile?.scanFlatnessRMSMeters.map { $0 * 1000.0 }
                    if cand.semanticClass == .trim, min(s.widthMeters, s.heightMeters) < 0.08 {
                        tinyTrimCount += 1
                    }
                    if cand.semanticClass == .wall {
                        wallOverlays.append(WallOverlayDTO(
                            name: cand.displayName,
                            semanticClass: cand.semanticClass.title,
                            originX: s.originX,
                            originY: s.originY,
                            originZ: s.originZ,
                            normalX: s.normalX,
                            normalY: s.normalY,
                            normalZ: s.normalZ,
                            axisUX: s.axisUX ?? 1,
                            axisUZ: s.axisUZ ?? 0,
                            widthMeters: s.widthMeters,
                            heightMeters: s.heightMeters,
                            flatnessRMSmm: rmsMM
                        ))
                    }
                }
            case let .opening(op):
                newOpenings.append(op)
                w = op.widthMeters
                h = op.heightMeters
            case let .mepRun(run, _):
                newMEPs.append(run)
                w = run.lengthMeters
                d = run.radiusMeters > 0 ? run.radiusMeters * 2.0 : run.widthMeters
            case let .penetration(pen):
                newPens.append(pen)
            }
            candidateMetrics.append(CandidateMetric(
                displayName: cand.displayName,
                semanticClass: cand.semanticClass.title,
                ifcEntity: entity,
                confidencePercent: cand.confidencePercent,
                pointCount: cand.pointCount,
                widthMeters: w,
                heightMeters: h,
                depthThicknessMeters: d,
                flatnessRMSmm: rmsMM,
                badges: cand.constraintBadges
            ))
        }

        let oldMetrics = oldGroups.map { g in
            OldGroupMetric(
                name: g.name,
                semanticClass: g.semanticClass.title,
                pointCount: g.pointCount,
                widthMeters: g.planeSummary?.widthMeters,
                heightMeters: g.planeSummary?.heightMeters,
                depthThicknessMeters: g.planeSummary?.depthThicknessMeters
            )
        }

        // Stage 4: Mesh synthesis, UV Texture Bake, and Deliver Exports
        let synthesizedMesh = ReconstructedMesh.synthesizeFromTopology(topoClean, points: cleaned.points)
        let tBake = CFAbsoluteTimeGetCurrent()
        let bakeRes = MeshTextureBaker.bakeTextureAtlas(mesh: synthesizedMesh, keyframes: kfPairs, atlasSize: 1024)
        let bakeElapsed = CFAbsoluteTimeGetCurrent() - tBake
        if let baked = bakeRes {
            try baked.atlasJPEGData.write(to: outDir.appendingPathComponent("baked_mesh_texture.jpg"), options: .atomic)
        }

        var updatedMeta = metadata
        updatedMeta.editedPointCount = cleaned.points.count
        let bimCtx = BIMExportContext(
            metadata: updatedMeta,
            groups: newGroups,
            openings: newOpenings,
            mepRuns: newMEPs,
            penetrations: newPens
        )

        let ifcData = IFC4Exporter.encode(context: bimCtx)
        let stepData = STEPAP242Exporter.encode(context: bimCtx)
        let ifcText = String(bytes: ifcData, encoding: .utf8) ?? ""
        let stepText = String(bytes: stepData, encoding: .utf8) ?? ""
        XCTAssertTrue(ifcText.contains("ISO-10303-21;"))
        XCTAssertTrue(ifcText.contains("IFC4"))
        XCTAssertTrue(stepText.contains("ISO-10303-21;"))
        XCTAssertTrue(stepText.contains("AP242"))

        let lasRes = try PointCloudExportService.export(
            points: cleaned.points,
            labels: Array(repeating: SemanticClass.unclassified.rawValue, count: cleaned.points.count),
            metadata: updatedMeta,
            format: .las,
            directory: outDir
        )
        let lasHeader = try Data(contentsOf: lasRes.fileURL).prefix(4)
        XCTAssertEqual(String(bytes: lasHeader, encoding: .ascii), "LASF")

        let meshPayload = bakeRes.map { MeshExportPayload(mesh: $0.mesh, textureJPEGData: $0.atlasJPEGData) }
            ?? MeshExportPayload(mesh: synthesizedMesh, textureJPEGData: nil)
        let usdzRes = try PointCloudExportService.exportWithMesh(
            points: cleaned.points,
            metadata: updatedMeta,
            format: .usdz,
            directory: outDir,
            meshPayload: meshPayload
        )
        let usdzHeader = try Data(contentsOf: usdzRes.fileURL).prefix(2)
        XCTAssertEqual(String(bytes: usdzHeader, encoding: .ascii), "PK")

        let objRes = try PointCloudExportService.exportWithMesh(
            points: cleaned.points,
            metadata: updatedMeta,
            format: .obj,
            directory: outDir,
            meshPayload: meshPayload
        )
        try ifcData.write(to: outDir.appendingPathComponent("cu_phone_pressure.ifc"), options: .atomic)
        try stepData.write(to: outDir.appendingPathComponent("cu_phone_pressure.stp"), options: .atomic)

        let exportSizes: [String: Int] = [
            "ifc": ifcData.count,
            "step": stepData.count,
            "las": Int(lasRes.byteCount),
            "usdz": Int(usdzRes.byteCount),
            "obj": Int(objRes.byteCount),
        ]

        #if DEBUG
            let buildMode = "Debug"
        #else
            let buildMode = "Release"
        #endif

        let report = PressureTestReport(
            buildMode: buildMode,
            rawPointCount: rawPoints.count,
            editedPointCount: editedPoints.count,
            rawConfidenceCounts: Self.confidenceHistogram(rawPoints),
            editedConfidenceCounts: Self.confidenceHistogram(editedPoints),
            hygieneElapsedSec: hygElapsed,
            hygieneKeptCount: hygReport.keptPointCount,
            hygieneRemovedGhosts: hygReport.removedGhostCount,
            hygieneRemovedIsolated: hygReport.removedIsolatedCount,
            hygienePreservedLinear: hygReport.preservedLinearCount,
            hygieneCoordsModified: hygReport.coordinatesModifiedCount,
            coarsenElapsedSec: coarsenElapsed,
            coarsenOutputCount: coarsenRes.points.count,
            coarsenReductionPercent: (1.0 - Double(coarsenRes.points.count) / Double(max(1, cleaned.points.count))) * 100.0,
            wkt2Valid: wktValid,
            topologyRawElapsedSec: topoRawElapsed,
            topologyRawPatchCount: topoRaw.patches.count,
            topologyCleanElapsedSec: topoCleanElapsed,
            topologyCleanPatchCount: topoClean.patches.count,
            topologyCleanRoleCounts: roleCounts,
            topologyCleanEdges: edgeCounts,
            visionElapsedSec: visionElapsed,
            visionEnrichedPatchCount: signatures.count,
            visionClusterCount: clusterIDs.count,
            visionLabelsFound: allLabels,
            visionOCRTagsFound: allOCRs,
            autoClassifyRawElapsedSec: acRawElapsed,
            autoClassifyCleanElapsedSec: acCleanElapsed,
            submapStitchBeforeRMSmm: stitchReport.beforeWallRMSmm,
            submapStitchAfterRMSmm: stitchReport.afterWallRMSmm,
            submapStitchDidImprove: stitchReport.didImprove,
            submapStitchElapsedSec: stitchReport.elapsedSeconds,
            autoClassifyCleanCoveragePercent: Double(propClean.classifiedPointCoverageRatio) * 100.0,
            autoClassifyCleanAzimuthDeg: propClean.dominantAzimuthDegrees,
            autoClassifyFloorY: propClean.finishedFloorY,
            autoClassifyCeilingY: propClean.primaryCeilingY,
            tinyTrimStripCount: tinyTrimCount,
            oldPhoneGroups: oldMetrics,
            newCandidatesClean: candidateMetrics,
            meshTriangleCount: synthesizedMesh.triangleCount,
            meshBakeElapsedSec: bakeElapsed,
            meshTexturedTriangleCount: bakeRes?.texturedTriangleCount ?? 0,
            meshTextureJPEGBytes: bakeRes?.atlasJPEGData.count ?? 0,
            exportSizesBytes: exportSizes,
            topologyEdgesForPlot: plotEdges,
            wallOverlaysForPlot: wallOverlays
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let reportURL = outDir.appendingPathComponent("pressure_test_report_\(buildMode.lowercased()).json")
        try encoder.encode(report).write(to: reportURL, options: .atomic)

        print("""
        === CU-PHONE PRESSURE TEST (\(buildMode)) ===
        Raw: \(rawPoints.count) | Hygiene kept: \(hygReport.keptPointCount) (ghosts: -\(hygReport.removedGhostCount), iso: -\(hygReport.removedIsolatedCount), linear kept: \(hygReport.preservedLinearCount)) in \(String(format: "%.2f", hygElapsed))s
        Submap Stitch: \(stitchReport.submapCount) submaps, aligned=\(stitchReport.alignedPairCount), improved=\(stitchReport.didImprove), wall RMS \(String(format: "%.1f", stitchReport.beforeWallRMSmm)) -> \(String(format: "%.1f", stitchReport.afterWallRMSmm)) mm in \(String(format: "%.2f", stitchReport.elapsedSeconds))s
        Coarsen: \(coarsenRes.points.count) pts (\(String(format: "%.1f", report.coarsenReductionPercent))% reduction) in \(String(format: "%.2f", coarsenElapsed))s
        Topology Raw: \(topoRaw.patches.count) patches in \(String(format: "%.2f", topoRawElapsed))s | Clean: \(topoClean.patches.count) patches in \(String(format: "%.2f", topoCleanElapsed))s
        Vision: \(signatures.count) patches enriched, \(clusterIDs.count) clusters, labels=\(allLabels.prefix(8)), ocr=\(allOCRs.prefix(8)) in \(String(format: "%.2f", visionElapsed))s
        AutoClassify Raw: \(propRaw.candidates.count) cands in \(String(format: "%.2f", acRawElapsed))s | Clean: \(propClean.candidates.count) cands (\(String(format: "%.1f", report.autoClassifyCleanCoveragePercent))% cov) in \(String(format: "%.2f", acCleanElapsed))s
        Tiny trim strips (<8cm): \(tinyTrimCount) | Old phone groups: \(oldGroups.count)
        Mesh: \(synthesizedMesh.triangleCount) tris | Baked textured tris: \(bakeRes?.texturedTriangleCount ?? 0) (\(bakeRes?.atlasJPEGData.count ?? 0) B) in \(String(format: "%.2f", bakeElapsed))s
        Exports (B): \(exportSizes)
        """)

        let cleanWallCount = candidateMetrics.count { $0.semanticClass == SemanticClass.wall.title }
        let cleanDuctCount = candidateMetrics.count { $0.semanticClass == SemanticClass.duct.title }
        XCTAssertLessThanOrEqual(cleanWallCount, 9, "Expected cross-corridor over-split walls eliminated on Cu-Phone kitchen (got \(cleanWallCount))")
        XCTAssertEqual(cleanDuctCount, 0, "Expected zero hallucinated kitchen ducts (got \(cleanDuctCount))")
        XCTAssertEqual(tinyTrimCount, 0, "Expected zero tiny trim strips (<8cm)")
        XCTAssertFalse(allOCRs.contains { $0.contains("'") }, "Expected wood-grain OCR junk eliminated: \(allOCRs)")
    }
}
