import Foundation
@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class WKT2SpatialReferenceTests: XCTestCase {
    func testWKT2GenerationAndValidation() {
        let local = SpatialReferenceSystem.localEngineeringDefault(scanName: "Room 101 Grid")
        XCTAssertEqual(local.preset, .localEngineeringMeters)
        XCTAssertEqual(local.loGeoRefLevel, .loGeoRef10)
        XCTAssertEqual(local.shortBadge, "ENGCRS")
        let localVal = WKT2Validator.validate(local.wkt2)
        XCTAssertTrue(localVal.isValid)
        XCTAssertEqual(localVal.rootKeyword, "ENGCRS")

        var ca = local
        ca.applyPreset(.nad83CAZone3ftUS)
        XCTAssertEqual(ca.epsgCode, "EPSG:2227")
        XCTAssertEqual(ca.linearUnit, .usSurveyFoot)
        XCTAssertTrue(ca.wkt2.contains("EPSG"))
        let caVal = WKT2Validator.validate(ca.wkt2)
        XCTAssertTrue(caVal.isValid)
        XCTAssertEqual(caVal.rootKeyword, "PROJCRS")

        XCTAssertFalse(WKT2Validator.validate("").isValid)
        XCTAssertFalse(WKT2Validator.validate("BOGUS[\"x\"]").isValid)
        XCTAssertFalse(WKT2Validator.validate("ENGCRS[\"unclosed\"").isValid)
    }

    func testARKitToZUpAnd4x4MatricesMatchExactly() {
        var crs = SpatialReferenceSystem()
        crs.applyPreset(.nad83CAZone3ftUS)
        crs.mapConversion.eastings = 6_012_345.5
        crs.mapConversion.northings = 2_145_678.25
        crs.mapConversion.orthogonalHeight = 142.0
        crs.mapConversion.trueNorthAzimuthDegrees = 23.5

        let pARKit = SIMD3<Float>(2.5, 1.2, -4.0)
        let zUp = SpatialReferenceSystem.arkitToLocalZUp(pARKit)
        XCTAssertEqual(zUp.x, 2.5, accuracy: 1e-6)
        XCTAssertEqual(zUp.y, 4.0, accuracy: 1e-6)
        XCTAssertEqual(zUp.z, 1.2, accuracy: 1e-6)

        let direct = crs.transformARKitToTarget(pARKit)
        let mZ = crs.zUpToTargetMatrix4x4()
        let viaMZ = SIMD3<Double>(
            mZ[0] * zUp.x + mZ[4] * zUp.y + mZ[8] * zUp.z + mZ[12],
            mZ[1] * zUp.x + mZ[5] * zUp.y + mZ[9] * zUp.z + mZ[13],
            mZ[2] * zUp.x + mZ[6] * zUp.y + mZ[10] * zUp.z + mZ[14]
        )
        let mA = crs.arkitToTargetMatrix4x4()
        let viaMA = SIMD3<Double>(
            mA[0] * Double(pARKit.x) + mA[4] * Double(pARKit.y) + mA[8] * Double(pARKit.z) + mA[12],
            mA[1] * Double(pARKit.x) + mA[5] * Double(pARKit.y) + mA[9] * Double(pARKit.z) + mA[13],
            mA[2] * Double(pARKit.x) + mA[6] * Double(pARKit.y) + mA[10] * Double(pARKit.z) + mA[14]
        )

        XCTAssertEqual(direct.x, viaMZ.x, accuracy: 1e-6)
        XCTAssertEqual(direct.y, viaMZ.y, accuracy: 1e-6)
        XCTAssertEqual(direct.z, viaMZ.z, accuracy: 1e-6)
        XCTAssertEqual(direct.x, viaMA.x, accuracy: 1e-6)
        XCTAssertEqual(direct.y, viaMA.y, accuracy: 1e-6)
        XCTAssertEqual(direct.z, viaMA.z, accuracy: 1e-6)
    }

    func testControlPointHelmertSolverRecoversRotatedStatePlaneTransform() throws {
        // True rigid transform in NAD83 CA Zone 3 (ftUS)
        let trueE0 = 6_005_100.0
        let trueN0 = 2_120_400.0
        let trueH0 = 88.5
        let trueAzimuth = 37.0
        var truth = SpatialReferenceSystem()
        truth.applyPreset(.nad83CAZone3ftUS)
        truth.mapConversion = IFCMapConversion(eastings: trueE0, northings: trueN0, orthogonalHeight: trueH0)
        truth.mapConversion.trueNorthAzimuthDegrees = trueAzimuth

        let localPts: [SIMD3<Float>] = [
            SIMD3<Float>(0, 0, 0),
            SIMD3<Float>(10, 0, 0),
            SIMD3<Float>(0, 2.5, -8),
        ]
        let cps = localPts.enumerated().map { idx, lp -> SurveyControlPoint in
            let target = truth.transformARKitToTarget(lp)
            return SurveyControlPoint(
                label: "CP-\(idx + 1)",
                localARKit: lp,
                targetEasting: target.x,
                targetNorthing: target.y,
                targetElevation: target.z
            )
        }

        // 1-point translation preserves fallback azimuth
        let onePt = try ControlPointRegistrationSolver.solve(
            controlPoints: [cps[0]],
            linearUnit: .usSurveyFoot,
            fallbackAzimuthDegrees: trueAzimuth
        )
        XCTAssertEqual(onePt.conversion.eastings, trueE0, accuracy: 1e-4)
        XCTAssertEqual(onePt.conversion.northings, trueN0, accuracy: 1e-4)
        XCTAssertEqual(onePt.conversion.orthogonalHeight, trueH0, accuracy: 1e-4)
        XCTAssertEqual(onePt.rms3DMeters, 0.0, accuracy: 1e-6)

        // 3-point rotated + translated rigid solve recovers exact azimuth & origin with sub-mm RMS
        let solved = try ControlPointRegistrationSolver.solve(controlPoints: cps, linearUnit: .usSurveyFoot)
        XCTAssertEqual(solved.conversion.eastings, trueE0, accuracy: 1e-4)
        XCTAssertEqual(solved.conversion.northings, trueN0, accuracy: 1e-4)
        XCTAssertEqual(solved.conversion.orthogonalHeight, trueH0, accuracy: 1e-4)
        XCTAssertEqual(solved.conversion.trueNorthAzimuthDegrees, trueAzimuth, accuracy: 0.001)
        XCTAssertLessThan(solved.rms3DMeters, 0.001)
    }

    func testLAS14EmbedsOGCWKT2VLRRecord2112() {
        var crs = SpatialReferenceSystem()
        crs.applyPreset(.wgs84UTM10N)
        let pts = [
            PointVertex(x: 0.5, y: 1.0, z: -2.0, r: 200, g: 150, b: 100, confidence: 2),
        ]
        let data = LASExporter.encode(points: pts, spatialReference: crs)
        let globalEncoding = data.withUnsafeBytes { raw in
            UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: 6, as: UInt16.self))
        }
        XCTAssertEqual(globalEncoding & 0x0010, 0x0010, "Global Encoding bit 4 must be set for OGC WKT CRS")

        let offsetToPoints = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 96, as: UInt32.self))
        }
        let numVLRs = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 100, as: UInt32.self))
        }
        XCTAssertEqual(numVLRs, 1)
        XCTAssertEqual(data.count, Int(offsetToPoints) + pts.count * 36)

        // VLR Header starts at byte 375
        let userIDBytes = data[377 ..< 392]
        XCTAssertEqual(String(bytes: userIDBytes, encoding: .utf8), "LASF_Projection")
        let recordID = data.withUnsafeBytes { raw in
            UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: 393, as: UInt16.self))
        }
        let recLen = data.withUnsafeBytes { raw in
            UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: 395, as: UInt16.self))
        }
        XCTAssertEqual(recordID, 2112)
        let payloadStart = 375 + 54
        let payloadEnd = payloadStart + Int(recLen) - 1 // strip null terminator
        XCTAssertEqual(data[payloadEnd], 0x00)
        XCTAssertEqual(String(bytes: data[payloadStart ..< payloadEnd], encoding: .utf8), crs.wkt2)
    }

    func testCRSBundlePersistenceLegacyDecodeAndManifestV16() throws {
        // Legacy metadata JSON without spatialReference decodes cleanly to ENGCRS
        let legacyJSON = """
        {
          "bounds": { "maxX": 1, "maxY": 2, "maxZ": 1, "minX": -1, "minY": 0, "minZ": -1 },
          "coordinateSystem": "ARKit-Y-Up-RightHanded-Meters",
          "createdAt": "2026-12-29T23:42:05Z",
          "deviceModel": "iPhone",
          "editedPointCount": 1,
          "id": "06021EC9-45AC-4666-9FBB-8C33E3694920",
          "isSimulated": true,
          "name": "Legacy Scan",
          "rawPointCount": 1,
          "updatedAt": "2026-12-29T23:42:05Z",
          "voxelSizeMeters": 0.04
        }
        """
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let legacyMeta = try dec.decode(ScanMetadata.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(legacyMeta.spatialReference.preset, .localEngineeringMeters)
        XCTAssertTrue(WKT2Validator.validate(legacyMeta.spatialReference.wkt2).isValid)

        // Round-trip crs.json + crs.wkt2 + manifest v1.6
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("WKT2BundleTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let store = ScanBundleStore(rootDirectory: tempRoot)
        let pts = [PointVertex(x: 0, y: 1, z: 0, r: 255, g: 255, b: 255, confidence: 2)]
        var meta = try store.saveNewScan(name: "Survey Scan", points: pts, voxelSizeMeters: 0.04, deviceModel: "iPhone", isSimulated: true)
        var crs = SpatialReferenceSystem()
        crs.applyPreset(.nad83WANorthftUS)
        crs.mapConversion.eastings = 1_234_567.0
        crs.loGeoRefLevel = .loGeoRef50
        try store.saveSpatialReference(crs, for: meta.id)
        meta.spatialReference = crs

        let reloaded = store.loadSpatialReference(for: meta.id, fallback: .localEngineeringDefault())
        XCTAssertEqual(reloaded.epsgCode, "EPSG:2285")
        let sidecarText = try String(contentsOf: store.wkt2URL(for: meta.id), encoding: .utf8)
        XCTAssertEqual(sidecarText, crs.wkt2)

        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: meta,
                points: pts,
                formats: [.las],
                stagingRoot: tempRoot.appendingPathComponent("staging")
            )
        )
        XCTAssertEqual(pkg.manifest.schemaVersion, "1.6")
        XCTAssertEqual(pkg.manifest.spatialReference.epsgCode, "EPSG:2285")
        XCTAssertEqual(pkg.manifest.lmvRefPointTransform.count, 16)
        XCTAssertEqual(pkg.manifest.arkitToTargetTransform.count, 16)
        XCTAssertTrue(pkg.manifest.artifacts.contains { $0.filename == "crs.wkt2" && $0.format == "wkt2" })
    }
}
