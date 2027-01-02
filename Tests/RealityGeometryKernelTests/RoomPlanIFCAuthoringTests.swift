@testable import RealityGeometryCore
@testable import RealityGeometryIFC
import simd
import XCTest

final class RoomPlanIFCAuthoringTests: XCTestCase {
    func testFloorPolygonCornersAndDownwardNormal() {
        // iOS 17+ RoomPlan floor with zero bounding dimensions and an L-shaped polygonCorners outline
        let floorTransform = simd_float4x4(columns: (
            SIMD4<Float>(1, 0, 0, 0),
            SIMD4<Float>(0, 0, -1, 0),
            SIMD4<Float>(0, 1, 0, 0), // +Z points UP in raw transform; engine must flip downward
            SIMD4<Float>(0, 0, 0, 1)
        ))
        let cols = [
            floorTransform.columns.0.x, floorTransform.columns.0.y, floorTransform.columns.0.z, floorTransform.columns.0.w,
            floorTransform.columns.1.x, floorTransform.columns.1.y, floorTransform.columns.1.z, floorTransform.columns.1.w,
            floorTransform.columns.2.x, floorTransform.columns.2.y, floorTransform.columns.2.z, floorTransform.columns.2.w,
            floorTransform.columns.3.x, floorTransform.columns.3.y, floorTransform.columns.3.z, floorTransform.columns.3.w,
        ]
        let lPoly: [SIMD3<Float>] = [
            SIMD3(-2.0, -2.0, 0),
            SIMD3(2.0, -2.0, 0),
            SIMD3(2.0, 0.0, 0),
            SIMD3(0.0, 0.0, 0),
            SIMD3(0.0, 2.0, 0),
            SIMD3(-2.0, 2.0, 0),
        ]
        let floorPrior = RoomPlanPriorObject(
            category: "floor",
            center: .zero,
            dimensions: SIMD3(0.0, 0.0, 0.0),
            transformColumns: cols,
            polygonCorners: lPoly
        )
        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: [floorPrior], spacingMeters: 0.25)
        XCTAssertEqual(shell.groups.count, 1)
        let floor = shell.groups[0]
        let summary = try? XCTUnwrap(floor.planeSummary)
        XCTAssertNotNil(summary)
        if let summary {
            // Full 4m x 4m footprint, NOT collapsed 15cm stub
            XCTAssertEqual(summary.widthMeters, 4.0, accuracy: 0.05)
            XCTAssertEqual(summary.heightMeters, 4.0, accuracy: 0.05)
            // Normal points downward so floor slab extrudes below FFL
            XCTAssertLessThan(summary.normalY, -0.95)
        }
        // Verify neutral architectural shell RGB in raw points (R ~= G ~= B)
        if let first = shell.points.first {
            XCTAssertLessThan(abs(Int(first.r) - Int(first.b)), 12)
        }
    }

    func testWallNormalPointsOutwardAwayFromRoomCentroid() {
        /// Two facing walls at X=-2 and X=+2 whose raw RoomPlan +Z normals point INWARD toward (0,1,0)
        func makeWall(x: Float, normalX: Float) -> RoomPlanPriorObject {
            let t = simd_float4x4(columns: (
                SIMD4<Float>(0, 0, normalX > 0 ? -1 : 1, 0),
                SIMD4<Float>(0, 1, 0, 0),
                SIMD4<Float>(normalX, 0, 0, 0),
                SIMD4<Float>(x, 1.35, 0, 1)
            ))
            let cols = [
                t.columns.0.x, t.columns.0.y, t.columns.0.z, t.columns.0.w,
                t.columns.1.x, t.columns.1.y, t.columns.1.z, t.columns.1.w,
                t.columns.2.x, t.columns.2.y, t.columns.2.z, t.columns.2.w,
                t.columns.3.x, t.columns.3.y, t.columns.3.z, t.columns.3.w,
            ]
            return RoomPlanPriorObject(category: "wall", center: SIMD3(x, 1.35, 0), dimensions: SIMD3(4.0, 2.7, 0.15), transformColumns: cols)
        }

        let wLeft = makeWall(x: -2.0, normalX: 1.0)
        let wRight = makeWall(x: 2.0, normalX: -1.0)
        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: [wLeft, wRight], spacingMeters: 0.25)
        XCTAssertEqual(shell.groups.count, 2)
        let gLeft = shell.groups.first { ($0.planeSummary?.originX ?? 0) < 0 }
        let gRight = shell.groups.first { ($0.planeSummary?.originX ?? 0) > 0 }
        // Outward normal on left wall points -X; on right wall points +X
        XCTAssertLessThan(gLeft?.planeSummary?.normalX ?? 1, -0.95)
        XCTAssertGreaterThan(gRight?.planeSummary?.normalX ?? -1, 0.95)
    }

    func testTableHorizontalTopPlaneAndSolid6FaceObject() {
        let table = RoomPlanPriorObject(
            category: "table",
            center: SIMD3(0, 0.4, 0),
            dimensions: SIMD3(1.6, 0.8, 0.9)
        )
        let cabinet = RoomPlanPriorObject(
            category: "storage",
            center: SIMD3(1.5, 0.45, -1.0),
            dimensions: SIMD3(1.0, 0.9, 0.6)
        )
        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: [table, cabinet], spacingMeters: 0.20)
        XCTAssertEqual(shell.groups.count, 2)
        let tableGrp = shell.groups.first { $0.semanticClass == .surface }
        let cabGrp = shell.groups.first { $0.semanticClass == .object }
        XCTAssertNotNil(tableGrp?.planeSummary)
        // Tabletop normal is vertical (+Y) at top surface Y = 0.8
        XCTAssertGreaterThan(abs(tableGrp?.planeSummary?.normalY ?? 0), 0.95)
        XCTAssertEqual(tableGrp?.planeSummary?.originY ?? 0, 0.8, accuracy: 0.02)
        XCTAssertNil(cabGrp?.planeSummary)
        XCTAssertNotNil(cabGrp?.orientedBox)

        // RaycastPicker hits non-planar 3D RoomPlan cabinet via oriented bounding-box intersection
        if let cabGrp {
            let hit = RaycastPicker.hitTestGroup(
                hit: nil,
                rayOrigin: SIMD3(1.5, 0.45, 2.0),
                rayDirection: SIMD3(0, 0, -1),
                groups: [cabGrp],
                groupIndices: []
            )
            XCTAssertEqual(hit?.id, cabGrp.id)
        }
    }

    func testRoomPlanOpeningCategoryMapsToIfcOpeningElement() {
        let wallPrior = RoomPlanPriorObject(
            category: "wall",
            center: SIMD3(0, 1.35, -1.5),
            dimensions: SIMD3(4.0, 2.7, 0.12)
        )
        let openingPrior = RoomPlanPriorObject(
            category: "opening",
            center: SIMD3(0, 1.1, -1.5),
            dimensions: SIMD3(1.0, 2.1, 0.15)
        )
        XCTAssertEqual(openingPrior.ifcEntityHint, "IfcOpeningElement")
        XCTAssertEqual(openingPrior.ifcPredefinedType, "OPENING")
        XCTAssertEqual(openingPrior.ifcMarkPrefix, "OP")
        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: [wallPrior, openingPrior], spacingMeters: 0.25)
        XCTAssertEqual(shell.openings.count, 1)
        let op = shell.openings[0]
        XCTAssertEqual(op.bimProfile?.ifcEntity, "IfcOpeningElement")
        XCTAssertEqual(op.bimProfile?.predefinedType, "OPENING")
        XCTAssertEqual(op.bimProfile?.tag, "OP-01")
    }

    func testAlignAndRebindSnapsShiftedRoomPlanOntoLiDAR() {
        /// Build a 4m x 3m room envelope at origin
        func wall(center: SIMD3<Float>, normal: SIMD3<Float>, w: Float) -> RoomPlanPriorObject {
            let u = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), normal))
            let t = simd_float4x4(columns: (
                SIMD4(u.x, u.y, u.z, 0),
                SIMD4(0, 1, 0, 0),
                SIMD4(normal.x, normal.y, normal.z, 0),
                SIMD4(center.x, center.y, center.z, 1)
            ))
            let cols = [
                t.columns.0.x, t.columns.0.y, t.columns.0.z, t.columns.0.w,
                t.columns.1.x, t.columns.1.y, t.columns.1.z, t.columns.1.w,
                t.columns.2.x, t.columns.2.y, t.columns.2.z, t.columns.2.w,
                t.columns.3.x, t.columns.3.y, t.columns.3.z, t.columns.3.w,
            ]
            return RoomPlanPriorObject(category: "wall", center: center, dimensions: SIMD3(w, 2.6, 0.12), transformColumns: cols)
        }

        let floorPoly: [SIMD3<Float>] = [
            SIMD3(-2.0, -1.5, 0), SIMD3(2.0, -1.5, 0),
            SIMD3(2.0, 1.5, 0), SIMD3(-2.0, 1.5, 0),
        ]
        let fT = simd_float4x4(columns: (
            SIMD4(1, 0, 0, 0), SIMD4(0, 0, -1, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 0, 1)
        ))
        let fCols = [
            fT.columns.0.x, fT.columns.0.y, fT.columns.0.z, fT.columns.0.w,
            fT.columns.1.x, fT.columns.1.y, fT.columns.1.z, fT.columns.1.w,
            fT.columns.2.x, fT.columns.2.y, fT.columns.2.z, fT.columns.2.w,
            fT.columns.3.x, fT.columns.3.y, fT.columns.3.z, fT.columns.3.w,
        ]
        let priors = [
            RoomPlanPriorObject(category: "floor", center: .zero, dimensions: .zero, transformColumns: fCols, polygonCorners: floorPoly),
            wall(center: SIMD3(0, 1.3, -1.5), normal: SIMD3(0, 0, 1), w: 4.0),
            wall(center: SIMD3(0, 1.3, 1.5), normal: SIMD3(0, 0, -1), w: 4.0),
            wall(center: SIMD3(-2.0, 1.3, 0), normal: SIMD3(1, 0, 0), w: 3.0),
            wall(center: SIMD3(2.0, 1.3, 0), normal: SIMD3(-1, 0, 0), w: 3.0),
        ]

        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: priors, spacingMeters: 0.25)

        // Generate synthetic LiDAR points rotated by +35° yaw and translated (+0.45, -0.12, +0.30) m
        let yaw: Float = 35.0 * .pi / 180.0
        let shift = SIMD3<Float>(0.45, -0.12, 0.30)
        let c = cos(yaw)
        let s = sin(yaw)
        let lidarPoints: [PointVertex] = shell.points.map { pt in
            let p = pt.position
            let rx = c * p.x + s * p.z + shift.x
            let ry = p.y + shift.y
            let rz = -s * p.x + c * p.z + shift.z
            return PointVertex(x: rx, y: ry, z: rz, r: 210, g: 205, b: 198, confidence: 2)
        }

        let rebound = RoomPlanIFCAuthoringEngine.alignAndRebindToLiDAR(
            RoomPlanLiDARRebindInput(
                groups: shell.groups,
                openings: shell.openings,
                existingPoints: shell.points,
                existingLabels: shell.labels,
                existingGroupIndices: shell.groupIndices,
                lidarPoints: lidarPoints
            )
        )

        XCTAssertTrue(rebound.didRealign)
        XCTAssertEqual(rebound.appliedYawDegrees, 35.0, accuracy: 3.0)
        XCTAssertEqual(rebound.appliedTranslationMeters.y, -0.12, accuracy: 0.08)
        XCTAssertGreaterThan(Double(rebound.boundLiDARPointCount) / Double(lidarPoints.count), 0.70)
    }

    func testHostedOpeningProjectsFlushOntoHostWallAndFollowsPhaseESnap() {
        let tiltRad: Float = 2.0 * .pi / 180.0
        let rawNormal = simd_normalize(SIMD3<Float>(0, sin(tiltRad), cos(tiltRad)))
        var rawSummary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.35, -1.5),
            normal: rawNormal,
            widthMeters: 4.0,
            heightMeters: 2.7,
            depthThicknessMeters: 0.12
        )
        let rawAxisU = SIMD3<Float>(1, 0, 0)
        let rawAxisV = simd_normalize(simd_cross(rawNormal, rawAxisU))
        rawSummary.setLocalFrame(axisU: rawAxisU, axisV: rawAxisV, uRange: -2.0 ... 2.0, vRange: -1.35 ... 1.35)
        let wall = PointGroup(
            name: "IfcWall [STANDARD] - W-01",
            semanticClass: .wall,
            pointCount: 200,
            bounds: BoundingBox3D(min: SIMD3(-2.0, 0, -1.6), max: SIMD3(2.0, 2.7, -1.4)),
            planeSummary: rawSummary
        )

        // Opening shifted 7 cm off the host wall plane
        let offCorners: [SIMD3<Float>] = [
            SIMD3(-0.45, 0.0, -1.43),
            SIMD3(0.45, 0.0, -1.43),
            SIMD3(0.45, 2.1, -1.43),
            SIMD3(-0.45, 2.1, -1.43),
        ]
        let offOpening = WallOpening3D(
            name: "IfcDoor [DOOR] - DR-01",
            parentWallName: wall.name,
            parentWallGroupID: wall.id,
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 1.55,
            distanceFromRightCornerMeters: 1.55,
            corners: offCorners
        )

        let projected = offOpening.projected(onto: wall, floorElevationY: 0.0)
        for corner in projected.corners {
            let perp = abs(simd_dot(corner - rawSummary.origin, rawNormal))
            XCTAssertLessThan(perp, 0.001, "Projected opening corner must sit flush (< 1mm) on host wall")
        }

        // Phase E snap plumbs the wall to pure vertical and carries the opening flush with it
        var snappedSummary = rawSummary
        snappedSummary.normalX = 0
        snappedSummary.normalY = 0
        snappedSummary.normalZ = 1
        snappedSummary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2.0 ... 2.0, vRange: -1.35 ... 1.35)
        let proposal = IFCConstraintProposal(
            groupID: wall.id,
            groupName: wall.name,
            kind: .plumb,
            summary: "Plumbed wall",
            measuredDeltaDegrees: 2.0,
            asIsRMSMeters: 0.01,
            regularizedRMSMeters: 0.01,
            status: .verifiedRegularized,
            proposedSummary: snappedSummary
        )
        let report = IFCRegularizationReport(
            dominantAzimuthDegrees: 0,
            floorDatumY: 0,
            ceilingDatumY: 2.7,
            proposals: [proposal],
            relationships: [],
            elapsedSeconds: 0.01
        )
        let updatedGroups = report.applyAccepted(to: [wall])
        let updatedOpenings = report.reprojectHostedOpenings([projected], against: updatedGroups, floorElevationY: 0.0)
        guard let snappedWall = updatedGroups.first,
              let snappedPlane = snappedWall.planeSummary,
              let snappedOp = updatedOpenings.first else {
            return XCTFail("Expected snapped wall and opening")
        }
        for corner in snappedOp.corners {
            let perp = abs(simd_dot(corner - snappedPlane.origin, snappedPlane.normal))
            XCTAssertLessThan(perp, 0.001, "Opening must stay flush (< 1mm) after Phase E wall snap")
        }
    }

    func testBareIfcOpeningElementExportsSingleVoidWithoutNestedFiller() throws {
        let wallPrior = RoomPlanPriorObject(
            category: "wall",
            center: SIMD3(0, 1.35, -1.5),
            dimensions: SIMD3(4.0, 2.7, 0.12)
        )
        let openingPrior = RoomPlanPriorObject(
            category: "opening",
            center: SIMD3(0, 1.1, -1.5),
            dimensions: SIMD3(1.0, 2.1, 0.15)
        )
        let shell = RoomPlanIFCAuthoringEngine.buildIFCShell(from: [wallPrior, openingPrior], spacingMeters: 0.25)
        let meta = ScanMetadata(
            name: "Bare Opening Test",
            voxelSizeMeters: 0.05,
            rawPointCount: shell.points.count,
            bounds: BoundingBox3D.compute(from: shell.points),
            jobsite: JobsiteMetadata(projectName: "QA", buildingLevel: "L1")
        )
        let ctx = BIMExportContext(metadata: meta, groups: shell.groups, openings: shell.openings)
        let ifcText = try XCTUnwrap(String(bytes: IFC4Exporter.encode(context: ctx), encoding: .utf8))
        XCTAssertTrue(ifcText.contains("IFCRELVOIDSELEMENT("))
        XCTAssertTrue(ifcText.contains("IFCOPENINGELEMENT("))
        XCTAssertFalse(ifcText.contains("IFCRELFILLSELEMENT("), "Bare IfcOpeningElement must not double-wrap with IfcRelFillsElement")
    }
}
