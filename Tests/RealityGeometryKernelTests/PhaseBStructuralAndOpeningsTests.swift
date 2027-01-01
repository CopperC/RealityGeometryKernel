@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class PhaseBStructuralAndOpeningsTests: XCTestCase {
    func testStructuralEdgesAnd3PlaneCornerIntersection() {
        let floor = PointGroup(
            name: "Main Floor",
            semanticClass: .floor,
            pointCount: 500,
            bounds: BoundingBox3D(min: SIMD3(-2.2, -0.05, -1.8), max: SIMD3(2.2, 0.05, 1.8)),
            planeSummary: PlanarObjectSummary(origin: SIMD3(0, 0, 0), normal: SIMD3(0, 1, 0), widthMeters: 4.4, heightMeters: 3.6, depthThicknessMeters: 0.02)
        )
        let backWall = PointGroup(
            name: "North Wall",
            semanticClass: .wall,
            pointCount: 400,
            bounds: BoundingBox3D(min: SIMD3(-2.2, 0, -1.85), max: SIMD3(2.2, 2.65, -1.75)),
            planeSummary: PlanarObjectSummary(origin: SIMD3(0, 1.3, -1.8), normal: SIMD3(0, 0, 1), widthMeters: 4.4, heightMeters: 2.65, depthThicknessMeters: 0.03)
        )
        let leftWall = PointGroup(
            name: "West Wall",
            semanticClass: .wall,
            pointCount: 400,
            bounds: BoundingBox3D(min: SIMD3(-2.25, 0, -1.8), max: SIMD3(-2.15, 2.65, 1.8)),
            planeSummary: PlanarObjectSummary(origin: SIMD3(-2.2, 1.3, 0), normal: SIMD3(1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
        )

        let groups = [floor, backWall, leftWall]
        let edges = StructuralIntersectionEngine.computeEdges(from: groups)
        XCTAssertEqual(edges.count, 3)

        let verticalEdge = edges.first { $0.kind == .verticalWallCorner }
        XCTAssertNotNil(verticalEdge)
        XCTAssertEqual(verticalEdge?.lengthMeters ?? 0, 2.65, accuracy: 0.1)
        XCTAssertEqual(verticalEdge?.dihedralAngleDegrees ?? 0, 90.0, accuracy: 0.5)

        let corners = StructuralIntersectionEngine.computeCorners(from: groups)
        XCTAssertEqual(corners.count, 1)
        let corner = corners[0]
        XCTAssertEqual(corner.positionX, -2.2, accuracy: 0.01)
        XCTAssertEqual(corner.positionY, 0.0, accuracy: 0.01)
        XCTAssertEqual(corner.positionZ, -1.8, accuracy: 0.01)
        XCTAssertEqual(corner.elevationAFFMeters ?? -1, 0.0, accuracy: 0.01)
    }

    func testWallOpeningDetectorFindsDoorAndWindowInDemoStudioRoom() throws {
        let room = SyntheticRoomGenerator.generate(preset: .studioRoom, voxelSize: 0.04, includeOutliers: true, seed: 42)

        // 1. Left Wall (x = -2.2) has a real doorway cutout (z in 0.2..1.1, y in 0..2.05)
        let leftWallPicks: [SIMD3<Float>] = [
            SIMD3(-2.2, 0.5, -1.2),
            SIMD3(-2.2, 1.6, -0.5),
            SIMD3(-2.2, 2.3, 0.6),
            SIMD3(-2.22, 1.2, -0.9),
            SIMD3(-2.18, 1.2, 1.4),
        ]
        let leftWallPlane = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: leftWallPicks,
            mode: .fivePoint,
            in: room,
            useSeededBounds: true
        )
        let doorOpenings = WallOpeningDetector.detectOpenings(
            on: leftWallPlane,
            in: room,
            wallName: "West Wall",
            floorElevationY: 0.0
        )
        XCTAssertEqual(doorOpenings.count, 1)
        let door = doorOpenings[0]
        XCTAssertEqual(door.openingClass, .door)
        XCTAssertEqual(door.widthMeters, 0.90, accuracy: 0.25)
        XCTAssertEqual(door.heightMeters, 2.05, accuracy: 0.25)
        XCTAssertLessThanOrEqual(door.sillHeightAFFMeters, 0.20)

        // 2. Right Wall (x = +2.2) has a glazed window (z in -0.75..0.75, y in 0.95..2.1, confidence == 0)
        let rightWallPicks: [SIMD3<Float>] = [
            SIMD3(2.2, 0.4, -1.2),
            SIMD3(2.2, 0.4, 1.2),
            SIMD3(2.2, 2.4, 0.0),
            SIMD3(2.18, 1.5, -1.4),
            SIMD3(2.22, 1.5, 1.4),
        ]
        let rightWallPlane = try SpatialRelationshipEngine.fitPlane(
            pickedPoints: rightWallPicks,
            mode: .fivePoint,
            in: room,
            useSeededBounds: true
        )
        let windowOpenings = WallOpeningDetector.detectOpenings(
            on: rightWallPlane,
            in: room,
            wallName: "East Wall",
            floorElevationY: 0.0
        )
        XCTAssertEqual(windowOpenings.count, 1)
        let window = windowOpenings[0]
        XCTAssertEqual(window.openingClass, .window)
        XCTAssertEqual(window.widthMeters, 1.50, accuracy: 0.25)
        XCTAssertEqual(window.sillHeightAFFMeters, 0.95, accuracy: 0.20)
        XCTAssertEqual(window.headerHeightAFFMeters, 2.10, accuracy: 0.20)
        XCTAssertGreaterThan(window.nearestCornerOffsetMeters, 0.5)
    }
}
