import Foundation
import RealityGeometryCore

/// Pure Swift LAS 1.4 binary writer (Point Data Record Format 7: 1mm scaled Int32 XYZ + 16-bit RGB)
/// with optional OGC WKT2 (`ISO 19162:2019`) VLR (Record ID 2112) embedded in the header.
public enum LASExporter {
    private static let headerSize: UInt16 = 375
    private static let vlrHeaderSize = 54
    private static let recordLength: UInt16 = 36
    private static let scale: Double = 0.001

    public static func encode(
        points: [PointVertex],
        labels: [UInt8]? = nil,
        spatialReference: SpatialReferenceSystem? = nil
    ) -> Data {
        let bounds = BoundingBox3D.compute(from: points)
        var data = Data(count: Int(headerSize))

        // Prepare optional OGC WKT2 VLR (Record ID 2112, null-terminated UTF-8 payload)
        var wktVLRData: Data?
        if let crs = spatialReference {
            var payload = Data(crs.wkt2.utf8)
            payload.append(0x00) // null terminator required by LAS 1.4 spec
            let recLen = UInt16(min(Int(UInt16.max), payload.count))
            var vlr = Data(count: vlrHeaderSize)
            // userID: "LASF_Projection" (16 bytes zero-padded)
            let userBytes = Array("LASF_Projection".utf8.prefix(16))
            for (i, b) in userBytes.enumerated() {
                vlr[2 + i] = b
            }
            var recordIDLE = UInt16(2112).littleEndian
            withUnsafeBytes(of: &recordIDLE) { vlr.replaceSubrange(18 ..< 20, with: $0) }
            var recLenLE = recLen.littleEndian
            withUnsafeBytes(of: &recLenLE) { vlr.replaceSubrange(20 ..< 22, with: $0) }
            let descBytes = Array("OGC WKT2 CRS (ISO 19162)".utf8.prefix(32))
            for (i, b) in descBytes.enumerated() {
                vlr[22 + i] = b
            }
            vlr.append(payload.prefix(Int(recLen)))
            wktVLRData = vlr
        }

        let vlrCount: UInt32 = wktVLRData == nil ? 0 : 1
        let offsetToPoints = UInt32(Int(headerSize) + (wktVLRData?.count ?? 0))

        func writeASCII(_ string: String, at offset: Int, maxLen: Int) {
            let bytes = Array(string.utf8.prefix(maxLen))
            for (i, byte) in bytes.enumerated() {
                data[offset + i] = byte
            }
        }

        func writeUInt16(_ value: UInt16, at offset: Int) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.replaceSubrange(offset ..< (offset + 2), with: $0) }
        }

        func writeUInt32(_ value: UInt32, at offset: Int) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.replaceSubrange(offset ..< (offset + 4), with: $0) }
        }

        func writeUInt64(_ value: UInt64, at offset: Int) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.replaceSubrange(offset ..< (offset + 8), with: $0) }
        }

        func writeDouble(_ value: Double, at offset: Int) {
            var le = value.bitPattern.littleEndian
            withUnsafeBytes(of: &le) { data.replaceSubrange(offset ..< (offset + 8), with: $0) }
        }

        // Public Header Block (LAS 1.4)
        writeASCII("LASF", at: 0, maxLen: 4)
        // Global Encoding: set bit 4 (0x0010) when OGC WKT CRS VLR is present
        let globalEncoding: UInt16 = wktVLRData == nil ? 0 : 0x0010
        writeUInt16(globalEncoding, at: 6)
        data[24] = 1 // Version Major
        data[25] = 4 // Version Minor
        writeASCII("PointCloudScanner iOS", at: 26, maxLen: 32)
        writeASCII("PointCloudScanner 1.0", at: 58, maxLen: 32)

        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        let dayOfYear = UInt16(cal.ordinality(of: .day, in: .year, for: now) ?? 1)
        let year = UInt16(cal.component(.year, from: now))
        writeUInt16(dayOfYear, at: 90)
        writeUInt16(year, at: 92)

        writeUInt16(headerSize, at: 94)
        writeUInt32(offsetToPoints, at: 96) // Offset to point data
        writeUInt32(vlrCount, at: 100) // Number of VLRs
        data[104] = 7 // Point Data Record Format 7 (XYZ + RGB)
        writeUInt16(recordLength, at: 105)

        let legacyCount = points.count <= Int(UInt32.max) ? UInt32(points.count) : 0
        writeUInt32(legacyCount, at: 107)
        writeUInt32(legacyCount, at: 111) // Legacy number of points by return[0]

        // Scale factors (1mm)
        writeDouble(scale, at: 131)
        writeDouble(scale, at: 139)
        writeDouble(scale, at: 147)

        // Offsets (0)
        writeDouble(0.0, at: 155)
        writeDouble(0.0, at: 163)
        writeDouble(0.0, at: 171)

        // Max/Min X, Y, Z
        writeDouble(Double(bounds.maxX), at: 179)
        writeDouble(Double(bounds.minX), at: 187)
        writeDouble(Double(bounds.maxY), at: 195)
        writeDouble(Double(bounds.minY), at: 203)
        writeDouble(Double(bounds.maxZ), at: 211)
        writeDouble(Double(bounds.minZ), at: 219)

        // Extended LAS 1.4 point count
        writeUInt64(UInt64(points.count), at: 247)
        writeUInt64(UInt64(points.count), at: 255) // Extended points by return[0]

        // Append optional WKT2 VLR immediately before point data
        if let wktVLRData {
            data.append(wktVLRData)
        }

        // Point Data Records (36 bytes each)
        data.reserveCapacity(Int(headerSize) + points.count * Int(recordLength))
        for (idx, p) in points.enumerated() {
            var ix = Int32((Double(p.x) / scale).rounded()).littleEndian
            var iy = Int32((Double(p.y) / scale).rounded()).littleEndian
            var iz = Int32((Double(p.z) / scale).rounded()).littleEndian
            var intensity = UInt16(Int(p.confidence) * 32000).littleEndian
            let returnByte: UInt8 = 0x11 // Return 1 of 1
            let flagsByte: UInt8 = 0x00
            let rawClass = (labels != nil && idx < labels!.count) ? labels![idx] : 0
            let classification: UInt8 = (SemanticClass(rawValue: rawClass) ?? .unclassified).lasCode
            let userData: UInt8 = p.confidence
            var scanAngle = Int16(0).littleEndian
            var pointSourceID = UInt16(0).littleEndian
            var gpsTime = Double(0.0).bitPattern.littleEndian
            var r16 = (UInt16(p.r) * 257).littleEndian
            var g16 = (UInt16(p.g) * 257).littleEndian
            var b16 = (UInt16(p.b) * 257).littleEndian

            withUnsafeBytes(of: &ix) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &iy) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &iz) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &intensity) { data.append(contentsOf: $0) }
            data.append(returnByte)
            data.append(flagsByte)
            data.append(classification)
            data.append(userData)
            withUnsafeBytes(of: &scanAngle) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &pointSourceID) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &gpsTime) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &r16) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &g16) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: &b16) { data.append(contentsOf: $0) }
        }

        return data
    }
}
