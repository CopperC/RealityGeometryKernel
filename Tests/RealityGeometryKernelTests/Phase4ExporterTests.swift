@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import XCTest

final class Phase4ExporterTests: XCTestCase {
    private func makeSampleScan() -> (points: [PointVertex], metadata: ScanMetadata) {
        let points = [
            PointVertex(x: 0.1, y: 0.2, z: 0.3, r: 255, g: 120, b: 10, confidence: 2),
            PointVertex(x: -1.5, y: 2.0, z: 0.75, r: 40, g: 180, b: 220, confidence: 1),
            PointVertex(x: 2.25, y: 0.0, z: -1.1, r: 15, g: 240, b: 80, confidence: 2),
        ]
        let meta = ScanMetadata(
            name: "Unit Test Room",
            voxelSizeMeters: 0.02,
            rawPointCount: points.count,
            bounds: BoundingBox3D.compute(from: points)
        )
        return (points, meta)
    }

    func testPLYBinaryAndASCIIRoundTrip() throws {
        let (points, meta) = makeSampleScan()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ExportTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let binRes = try PointCloudExportService.export(points: points, metadata: meta, format: .plyBinary, directory: tempDir)
        let parsedBin = try PointCloudImporter.importPLY(from: binRes.fileURL)
        XCTAssertEqual(parsedBin, points)

        let asciiRes = try PointCloudExportService.export(points: points, metadata: meta, format: .plyASCII, directory: tempDir)
        let parsedASCII = try PointCloudImporter.importPLY(from: asciiRes.fileURL)
        XCTAssertEqual(parsedASCII.count, points.count)
        XCTAssertEqual(parsedASCII[0].x, points[0].x, accuracy: 0.001)
        XCTAssertEqual(parsedASCII[0].r, points[0].r)
    }

    func testXYZAndCSVRoundTrip() throws {
        let (points, meta) = makeSampleScan()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ExportTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let xyzRes = try PointCloudExportService.export(points: points, metadata: meta, format: .xyz, directory: tempDir)
        let parsedXYZ = try PointCloudImporter.importDelimitedText(from: xyzRes.fileURL)
        XCTAssertEqual(parsedXYZ.count, points.count)

        let csvRes = try PointCloudExportService.export(points: points, metadata: meta, format: .csv, directory: tempDir)
        let parsedCSV = try PointCloudImporter.importDelimitedText(from: csvRes.fileURL)
        XCTAssertEqual(parsedCSV.count, points.count)
        XCTAssertEqual(parsedCSV[1].g, 180)
    }

    func testLAS14HeaderAndRecordStructure() throws {
        let (points, meta) = makeSampleScan()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ExportTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let res = try PointCloudExportService.export(points: points, metadata: meta, format: .las, directory: tempDir)
        let data = try Data(contentsOf: res.fileURL)
        XCTAssertEqual(String(data: data[0 ..< 4], encoding: .ascii), "LASF")
        let globalEncoding = data.withUnsafeBytes { raw in
            UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: 6, as: UInt16.self))
        }
        XCTAssertEqual(globalEncoding & 0x0010, 0x0010)
        XCTAssertEqual(data[24], 1)
        XCTAssertEqual(data[25], 4)
        XCTAssertEqual(data[104], 7)
        let offsetToPoints = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 96, as: UInt32.self))
        }
        let numVLRs = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 100, as: UInt32.self))
        }
        XCTAssertEqual(numVLRs, 1)
        XCTAssertEqual(data.count, Int(offsetToPoints) + points.count * 36)
    }

    func testE57HeaderAndPageCRC32CChecksums() throws {
        let (points, meta) = makeSampleScan()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ExportTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let res = try PointCloudExportService.export(points: points, metadata: meta, format: .e57, directory: tempDir)
        let data = try Data(contentsOf: res.fileURL)

        XCTAssertEqual(String(data: data[0 ..< 8], encoding: .ascii), "ASTM-E57")
        XCTAssertEqual(data.count % E57Exporter.pageSize, 0)

        let pageCount = data.count / E57Exporter.pageSize
        for i in 0 ..< pageCount {
            let start = i * E57Exporter.pageSize
            let payload = Data(data[start ..< (start + E57Exporter.pagePayloadSize)])
            let storedCRC = data.withUnsafeBytes { raw in
                UInt32(bigEndian: raw.loadUnaligned(fromByteOffset: start + E57Exporter.pagePayloadSize, as: UInt32.self))
            }
            XCTAssertEqual(E57Exporter.crc32C(payload), storedCRC)
        }
    }

    func testUSDZ64ByteAlignmentAndOBJ() throws {
        let (points, meta) = makeSampleScan()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ExportTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let usdzRes = try PointCloudExportService.export(points: points, metadata: meta, format: .usdz, directory: tempDir)
        let usdzData = try Data(contentsOf: usdzRes.fileURL)
        // ZIP Local File Header signature PK\x03\x04
        XCTAssertEqual(usdzData[0], 0x50)
        XCTAssertEqual(usdzData[1], 0x4B)

        let nameLen = Int(usdzData[26]) | (Int(usdzData[27]) << 8)
        let extraLen = Int(usdzData[28]) | (Int(usdzData[29]) << 8)
        let payloadStart = 30 + nameLen + extraLen
        XCTAssertEqual(payloadStart % 64, 0, "USDZ payload must begin on a 64-byte boundary")

        let objRes = try PointCloudExportService.export(points: points, metadata: meta, format: .obj, directory: tempDir)
        let objText = try String(contentsOf: objRes.fileURL, encoding: .utf8)
        XCTAssertTrue(objText.contains("v 0.10000 0.20000 0.30000"))
    }
}
