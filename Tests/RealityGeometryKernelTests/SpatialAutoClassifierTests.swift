import Foundation
@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class SpatialAutoClassifierTests: XCTestCase {
    func testRandomizedInterstitialCloudHasContinuousDepthWithoutGridOrHollowGap() {
        let cloud = SyntheticRoomGenerator.generate(preset: .commercialStressSuite, includeOutliers: true, seed: 101)
        XCTAssertGreaterThanOrEqual(cloud.count, 200_000)
        XCTAssertLessThanOrEqual(cloud.count, 260_000)

        // Check North wall (z ≈ -4.5) depth distribution: continuous fill across 1.5–4.5 cm (NO hollow gap!)
        let northPts = cloud.filter { $0.x >= -5.0 && $0.x <= -1.0 && $0.y >= 0.4 && $0.y <= 2.8 && abs($0.z + 4.5) <= 0.10 }
        XCTAssertGreaterThan(northPts.count, 3000)

        let coreBand = northPts.count { abs($0.z + 4.5) <= 0.015 }
        let midBand = northPts.count { let d = abs($0.z + 4.5); return d > 0.015 && d <= 0.045 }
        let outerBand = northPts.count { abs($0.z + 4.5) > 0.045 }
        XCTAssertGreaterThan(coreBand, 800, "Expected crisp Gaussian core")
        XCTAssertGreaterThan(midBand, 800, "Expected continuous interstitial RMS fill with ZERO hollow gap")
        XCTAssertGreaterThan(outerBand, 250, "Expected broad RMS tail past 4.5 cm")

        // Verify non-grid interstitial (x, y) coordinates (not quantized to 0.056m lattice multiples)
        let offGridCount = northPts.count { pt in
            let rx = abs(pt.x / 0.056 - (pt.x / 0.056).rounded())
            let ry = abs(pt.y / 0.056 - (pt.y / 0.056).rounded())
            return rx > 0.08 || ry > 0.08
        }
        XCTAssertGreaterThan(Double(offGridCount) / Double(northPts.count), 0.85, "Points should be randomly interstitially spaced off-lattice")
    }

    func testAutoClassifierRecoversArchAndMEPOnMechanicalRoom() {
        let room = SyntheticRoomGenerator.generate(preset: .mechanicalRoom, voxelSize: 0.035, includeOutliers: true, seed: 42)
        let proposal = SpatialAutoClassifier.classify(points: room, jobsite: JobsiteMetadata(projectName: "Mech QA", buildingLevel: "L1"), config: AutoClassifyConfig())

        XCTAssertFalse(proposal.candidates.isEmpty)
        XCTAssertNotNil(proposal.finishedFloorY)
        XCTAssertEqual(proposal.finishedFloorY ?? 99, 0.0, accuracy: 0.08)

        let walls = proposal.candidates.filter { $0.semanticClass == .wall }
        XCTAssertGreaterThanOrEqual(walls.count, 3, "Expected at least 3 walls in Mechanical Room")

        let floors = proposal.candidates.filter { $0.semanticClass == .floor }
        XCTAssertGreaterThanOrEqual(floors.count, 1)

        // All proposed groups must carry draftNeedsInfill APS readiness
        for cand in proposal.candidates {
            XCTAssertGreaterThanOrEqual(cand.confidencePercent, 45)
            if case let .planarGroup(grp, _) = cand.payload {
                XCTAssertEqual(grp.bimProfile?.apsReadiness.infillStatus, .needsOfficeInfill)
            }
        }
    }

    func testAutoClassifierPerformanceAndConstraintsOnNoisy220kFloorplate() {
        let cloud = SyntheticRoomGenerator.generate(preset: .commercialStressSuite, includeOutliers: true, seed: 101)
        let proposal = SpatialAutoClassifier.classify(points: cloud, jobsite: JobsiteMetadata(projectName: "Commercial QA", buildingLevel: "L1"), config: AutoClassifyConfig())

        XCTAssertLessThan(proposal.elapsedSeconds, 8.0, "Auto-Classify on ~220k noisy points should finish under 8s")
        XCTAssertNotNil(proposal.finishedFloorY)
        XCTAssertEqual(proposal.finishedFloorY ?? 99, 0.0, accuracy: 0.10)
        XCTAssertNotNil(proposal.primaryCeilingY)
        XCTAssertEqual(proposal.primaryCeilingY ?? 0, 2.95, accuracy: 0.15)

        // Dominant orthogonal grid should align near 0° / 90°
        let az = proposal.dominantAzimuthDegrees
        XCTAssertTrue(az <= 10.0 || az >= 80.0, "Expected orthogonal grid azimuth near 0°/90°, got \(az)°")

        let walls = proposal.candidates.filter { $0.semanticClass == .wall }
        XCTAssertGreaterThanOrEqual(walls.count, 4, "Expected at least 4 constrained walls")
        for wallCand in walls {
            if case let .planarGroup(grp, _) = wallCand.payload, let s = grp.planeSummary {
                XCTAssertLessThan(abs(s.normal.y), 0.15, "Walls must be near-vertical")
            }
        }

        let ceilings = proposal.candidates.filter { $0.semanticClass == .ceiling }
        XCTAssertGreaterThanOrEqual(ceilings.count, 1)
        XCTAssertGreaterThan(proposal.classifiedPointCoverageRatio, 0.45)
    }

    func testAutoClassifyCommitPersistsAndExportsIFC4AndSTEP() throws {
        let room = SyntheticRoomGenerator.generate(preset: .mechanicalRoom, voxelSize: 0.04, includeOutliers: true, seed: 42)
        let proposal = SpatialAutoClassifier.classify(points: room, config: AutoClassifyConfig())

        var groups: [PointGroup] = []
        var openings: [WallOpening3D] = []
        var mepRuns: [MEPRunPrimitive3D] = []
        var pens: [Penetration3D] = []

        for cand in proposal.candidates where cand.isSelected {
            switch cand.payload {
            case let .planarGroup(grp, _): groups.append(grp)
            case let .opening(op): openings.append(op)
            case let .mepRun(run, _): mepRuns.append(run)
            case let .penetration(pen): pens.append(pen)
            }
        }
        XCTAssertFalse(groups.isEmpty)

        let meta = ScanMetadata(
            name: "Auto-Classified Mech Room",
            voxelSizeMeters: 0.04,
            rawPointCount: room.count,
            bounds: BoundingBox3D.compute(from: room),
            jobsite: JobsiteMetadata(projectName: "Auto QA", buildingLevel: "L1")
        )
        let ctx = BIMExportContext(metadata: meta, groups: groups, openings: openings, mepRuns: mepRuns, penetrations: pens)

        let ifcText = try XCTUnwrap(String(bytes: IFC4Exporter.encode(context: ctx), encoding: .utf8))
        XCTAssertTrue(ifcText.contains("FILE_SCHEMA(('IFC4'));"))
        XCTAssertTrue(ifcText.contains("IFCWALL("))
        XCTAssertTrue(ifcText.contains("IFCSLAB("))

        let stepText = try XCTUnwrap(String(bytes: STEPAP242Exporter.encode(context: ctx), encoding: .utf8))
        XCTAssertTrue(stepText.contains("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING"))
        XCTAssertTrue(stepText.contains("MANIFOLD_SOLID_BREP("))
    }
}
