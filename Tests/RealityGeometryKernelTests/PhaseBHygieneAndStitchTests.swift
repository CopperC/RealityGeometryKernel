import Foundation
import RealityGeometryCore
import simd
import XCTest

final class PhaseBHygieneAndStitchTests: XCTestCase {
    func testProfileTieredPhysicsDefaultsMatchSpec() {
        let mep = CaptureProfile.detailMEP.makeConfiguration()
        XCTAssertTrue(mep.enableGrazingAngleGate)
        XCTAssertEqual(mep.maxGrazingAngleDegrees, 72.0, accuracy: 0.01)
        XCTAssertEqual(mep.sensorRimBorderFraction, 0.06, accuracy: 0.001)
        XCTAssertEqual(mep.rawSmoothMaxDeltaMeters, 0.03, accuracy: 0.001)
        XCTAssertEqual(mep.autoShutterDistanceMeters, 1.2, accuracy: 0.01)

        let room = CaptureProfile.standardRoom.makeConfiguration()
        XCTAssertEqual(room.maxGrazingAngleDegrees, 75.0, accuracy: 0.01)
        XCTAssertEqual(room.sensorRimBorderFraction, 0.06, accuracy: 0.001)
        XCTAssertEqual(room.rawSmoothMaxDeltaMeters, 0.04, accuracy: 0.001)
        XCTAssertEqual(room.autoShutterDistanceMeters, 1.5, accuracy: 0.01)

        let large = CaptureProfile.largeSpace.makeConfiguration()
        XCTAssertEqual(large.maxGrazingAngleDegrees, 77.0, accuracy: 0.01)
        XCTAssertEqual(large.sensorRimBorderFraction, 0.04, accuracy: 0.001)
        XCTAssertEqual(large.rawSmoothMaxDeltaMeters, 0.06, accuracy: 0.001)
        XCTAssertEqual(large.autoShutterDistanceMeters, 2.2, accuracy: 0.01)
    }

    func testHuberSurfelVoxelRejectsBackfaceBleedAndDampsOutlierDrift() {
        var grid = SpatialVoxelGrid(voxelSize: 0.05)
        let frontNormal = SIMD3<Float>(0, 0, 1)
        let backNormal = SIMD3<Float>(0, 0, -1)

        for _ in 0 ..< 6 {
            grid.insert(
                PointVertex(x: 0.01, y: 0.01, z: 0.0, r: 200, g: 200, b: 200, confidence: 2),
                context: VoxelInsertContext(
                    sensorDepthMeters: 1.4,
                    surfaceNormal: frontNormal,
                    cosIncidence: 0.95,
                    enableHuberSurfel: true
                )
            )
        }

        // Inject opposite-facing backface point -> must be rejected!
        grid.insert(
            PointVertex(x: 0.01, y: 0.01, z: 0.04, r: 0, g: 0, b: 0, confidence: 2),
            context: VoxelInsertContext(
                sensorDepthMeters: 1.4,
                surfaceNormal: backNormal,
                cosIncidence: 0.95,
                enableHuberSurfel: true
            )
        )
        XCTAssertEqual(grid.backfaceRejectedCount, 1)

        // Inject far drifted outlier inside same cell -> Huber damping keeps centroid tight (< 5 mm)
        grid.insert(
            PointVertex(x: 0.01, y: 0.01, z: 0.045, r: 255, g: 0, b: 0, confidence: 1),
            context: VoxelInsertContext(
                sensorDepthMeters: 1.5,
                surfaceNormal: frontNormal,
                cosIncidence: 0.4,
                enableHuberSurfel: true
            )
        )
        let pts = grid.extractPoints()
        XCTAssertEqual(pts.count, 1)
        XCTAssertLessThan(abs(pts[0].z), 0.005)
    }

    func testSubmapLoopClosureStitchCollapsesSyntheticDoubleWall() {
        func makeRoomCorner(offsetX: Float, offsetZ: Float) -> [PointVertex] {
            var out: [PointVertex] = []
            // Wall A (z = 0, x in 0..4, y in 0..2.5)
            for ix in 0 ..< 45 {
                for iy in 0 ..< 28 {
                    out.append(PointVertex(x: Float(ix) * 0.09 + offsetX, y: Float(iy) * 0.09, z: offsetZ, r: 200, g: 200, b: 200, confidence: 2))
                }
            }
            // Wall B (x = 0, z in 0..4, y in 0..2.5)
            for iz in 0 ..< 45 {
                for iy in 0 ..< 28 {
                    out.append(PointVertex(x: offsetX, y: Float(iy) * 0.09, z: Float(iz) * 0.09 + offsetZ, r: 190, g: 190, b: 190, confidence: 2))
                }
            }
            // Floor (y = 0)
            for ix in 0 ..< 30 {
                for iz in 0 ..< 30 {
                    out.append(PointVertex(x: Float(ix) * 0.13 + offsetX, y: 0, z: Float(iz) * 0.13 + offsetZ, r: 150, g: 130, b: 110, confidence: 2))
                }
            }
            return out
        }

        // Submap 1 clean, Submap 2 drifted by +7cm X, +6cm Z
        let combined = makeRoomCorner(offsetX: 0, offsetZ: 0) + makeRoomCorner(offsetX: 0.07, offsetZ: 0.06)
        let config = SubmapStitchConfig(
            chunkPointCount: 3420,
            voxelSizeMeters: 0.08,
            maxCorrespondenceMeters: 0.22,
            icpIterations: 10
        )
        let result = SubmapLoopClosureStitcher.stitch(points: combined, config: config)
        XCTAssertEqual(result.report.submapCount, 2)
        XCTAssertTrue(result.report.didImprove, "Expected ICP stitch to collapse drifted double wall (before=\(result.report.beforeWallRMSmm)mm after=\(result.report.afterWallRMSmm)mm)")
        XCTAssertLessThan(result.report.afterWallRMSMeters, result.report.beforeWallRMSMeters * 0.5)
        XCTAssertLessThan(result.report.afterWallRMSMeters, 0.015)
    }

    func testWeightedAverageQuaternionMatchesExpectedRotation() {
        let q1 = simd_quatf(angle: 10.0 * .pi / 180.0, axis: SIMD3<Float>(0, 1, 0))
        let q2 = simd_quatf(angle: 20.0 * .pi / 180.0, axis: SIMD3<Float>(0, 1, 0))
        let avg = SubmapLoopClosureStitcher.weightedAverageQuaternion(quaternions: [q1, q2], weights: [1, 1])
        let expected = simd_quatf(angle: 15.0 * .pi / 180.0, axis: SIMD3<Float>(0, 1, 0))
        let dot = abs(simd_dot(avg.vector, expected.vector))
        XCTAssertGreaterThan(dot, 0.9999)
    }
}
