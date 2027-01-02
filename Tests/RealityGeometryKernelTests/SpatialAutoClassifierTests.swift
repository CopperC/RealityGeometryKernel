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

    func testRotatedRoomFloorAndObjectsAlignToDominantWallYaw() {
        let yawDeg: Float = 27.0
        let yawRad = yawDeg * .pi / 180.0
        let c = cos(yawRad)
        let s = sin(yawRad)
        func rotY(_ v: SIMD3<Float>) -> SIMD3<Float> {
            SIMD3<Float>(c * v.x + s * v.z, v.y, -s * v.x + c * v.z)
        }

        let roomW: Float = 4.0
        let roomD: Float = 3.4
        let roomH: Float = 2.6
        let step: Float = 0.08
        var points: [PointVertex] = []

        func addPt(_ local: SIMD3<Float>, _ rgb: (UInt8, UInt8, UInt8) = (200, 200, 200)) {
            let p = rotY(local)
            points.append(PointVertex(x: p.x, y: p.y, z: p.z, r: rgb.0, g: rgb.1, b: rgb.2, confidence: 2))
        }

        // Floor
        var fx: Float = -roomW * 0.5
        while fx <= roomW * 0.5 {
            var fz: Float = -roomD * 0.5
            while fz <= roomD * 0.5 {
                addPt(SIMD3(fx, 0, fz), (160, 160, 160))
                fz += step
            }
            fx += step
        }

        // 4 vertical walls
        for z in [-roomD * 0.5, roomD * 0.5] {
            var x: Float = -roomW * 0.5
            while x <= roomW * 0.5 {
                var y: Float = 0.08
                while y <= roomH {
                    addPt(SIMD3(x, y, z))
                    y += step
                }
                x += step
            }
        }
        for x in [-roomW * 0.5, roomW * 0.5] {
            var z: Float = -roomD * 0.5
            while z <= roomD * 0.5 {
                var y: Float = 0.08
                while y <= roomH {
                    addPt(SIMD3(x, y, z))
                    y += step
                }
                z += step
            }
        }

        // Floor-supported cabinet volume (1.0 x 1.3 x 0.5 m) inside room rotated with room
        let boxCenter = SIMD3<Float>(0.5, 0.65, -0.5)
        let hx: Float = 0.5, hy: Float = 0.65, hz: Float = 0.25
        var bx: Float = -hx
        while bx <= hx {
            var by: Float = -hy
            while by <= hy {
                addPt(boxCenter + SIMD3(bx, by, -hz), (120, 120, 140))
                addPt(boxCenter + SIMD3(bx, by, hz), (120, 120, 140))
                by += step
            }
            bx += step
        }
        var bz: Float = -hz
        while bz <= hz {
            var by: Float = -hy
            while by <= hy {
                addPt(boxCenter + SIMD3(-hx, by, bz), (120, 120, 140))
                addPt(boxCenter + SIMD3(hx, by, bz), (120, 120, 140))
                by += step
            }
            bz += step
        }

        let proposal = SpatialAutoClassifier.classify(points: points, config: AutoClassifyConfig())
        let floorCand = proposal.candidates.first { $0.semanticClass == .floor }
        XCTAssertNotNil(floorCand, "Expected floor candidate on 27°-rotated room")
        if let floorCand, case let .planarGroup(grp, _) = floorCand.payload, let summary = grp.planeSummary {
            let dims = [summary.widthMeters, summary.heightMeters].sorted()
            XCTAssertEqual(dims[0], roomD, accuracy: 0.30, "Floor short side should stay tight near 3.4m, not inflated world AABB")
            XCTAssertEqual(dims[1], roomW, accuracy: 0.30, "Floor long side should stay tight near 4.0m, not inflated world AABB")

            let frame = summary.resolvedLocalFrame(fallbackBounds: grp.bounds)
            let expectedU = rotY(SIMD3<Float>(1, 0, 0))
            let expectedV = rotY(SIMD3<Float>(0, 0, 1))
            let alignDot = max(abs(simd_dot(frame.axisU, expectedU)), abs(simd_dot(frame.axisU, expectedV)))
            let angleErrDeg = acos(min(1.0, alignDot)) * 180.0 / .pi
            XCTAssertLessThan(angleErrDeg, 3.0, "Floor local axes must align within 3° of 27° room walls")
        }

        // Any detected floor-supported .object must carry an orientedBox aligned to the 27° room yaw
        let expectedU = rotY(SIMD3<Float>(1, 0, 0))
        let expectedV = rotY(SIMD3<Float>(0, 0, 1))
        for cand in proposal.candidates where cand.semanticClass == .object {
            if case let .planarGroup(grp, _) = cand.payload {
                XCTAssertNotNil(grp.orientedBox, "Detected 3D object must carry an OrientedBoundingBox3D")
                if let obb = grp.orientedBox {
                    let alignDot = max(abs(simd_dot(obb.axisU, expectedU)), abs(simd_dot(obb.axisU, expectedV)))
                    let angleErrDeg = acos(min(1.0, alignDot)) * 180.0 / .pi
                    XCTAssertLessThan(angleErrDeg, 5.0, "Object OBB must align within 5° of 27° room yaw")
                }
            }
        }
    }

    func testAutoClassifierSkipsAlreadyAuthoredRoomPlanElementsByDefault() {
        let yawRad: Float = 27.0 * .pi / 180.0
        let c = cos(yawRad)
        let s = sin(yawRad)
        func rotY(_ v: SIMD3<Float>) -> SIMD3<Float> {
            SIMD3<Float>(c * v.x + s * v.z, v.y, -s * v.x + c * v.z)
        }
        func cols(_ u: SIMD3<Float>, _ v: SIMD3<Float>, _ n: SIMD3<Float>, _ t: SIMD3<Float>) -> [Float] {
            [u.x, u.y, u.z, 0, v.x, v.y, v.z, 0, n.x, n.y, n.z, 0, t.x, t.y, t.z, 1]
        }
        func wall(localCenter: SIMD3<Float>, localNormal: SIMD3<Float>, w: Float) -> RoomPlanPriorObject {
            let n = simd_normalize(rotY(localNormal))
            let v = SIMD3<Float>(0, 1, 0)
            let u = simd_normalize(simd_cross(v, n))
            let center = rotY(localCenter)
            return RoomPlanPriorObject(category: "wall", center: center, dimensions: SIMD3(w, 2.6, 0.12), transformColumns: cols(u, v, n, center))
        }

        let floorPoly: [SIMD3<Float>] = [
            SIMD3(-2.0, -1.7, 0), SIMD3(2.0, -1.7, 0),
            SIMD3(2.0, 1.7, 0), SIMD3(-2.0, 1.7, 0),
        ]
        let fU = rotY(SIMD3<Float>(1, 0, 0))
        let fV = rotY(SIMD3<Float>(0, 0, -1))
        let fN = SIMD3<Float>(0, 1, 0)
        let tvCenter = rotY(SIMD3<Float>(0, 1.4, -1.6))
        let tvPrior = RoomPlanPriorObject(
            category: "television",
            center: tvCenter,
            dimensions: SIMD3(1.2, 0.7, 0.08),
            transformColumns: cols(rotY(SIMD3(1, 0, 0)), SIMD3(0, 1, 0), rotY(SIMD3(0, 0, 1)), tvCenter)
        )
        let priors = [
            RoomPlanPriorObject(category: "floor", center: .zero, dimensions: .zero, transformColumns: cols(fU, fV, fN, .zero), polygonCorners: floorPoly),
            wall(localCenter: SIMD3(0, 1.3, -1.7), localNormal: SIMD3(0, 0, 1), w: 4.0),
            wall(localCenter: SIMD3(0, 1.3, 1.7), localNormal: SIMD3(0, 0, -1), w: 4.0),
            wall(localCenter: SIMD3(-2.0, 1.3, 0), localNormal: SIMD3(1, 0, 0), w: 3.4),
            wall(localCenter: SIMD3(2.0, 1.3, 0), localNormal: SIMD3(-1, 0, 0), w: 3.4),
            tvPrior,
        ]

        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: priors, spacingMeters: 0.12)
        let proposal = SpatialAutoClassifier.classify(
            points: shell.points,
            config: AutoClassifyConfig(),
            priors: AutoClassifyPriors(
                roomPlanPriors: priors,
                existingGroupIndices: shell.groupIndices,
                existingGroups: shell.groups
            )
        )
        XCTAssertTrue(proposal.candidates.isEmpty, "Default Auto-Classify must skip already-authored RoomPlan walls, floor, and TV; got \(proposal.candidates.map(\.displayName))")
    }
}
