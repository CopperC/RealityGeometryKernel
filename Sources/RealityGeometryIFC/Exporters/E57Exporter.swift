import Foundation
import RealityGeometryCore

/// Pure Swift ASTM E2807 (.e57) writer with 1024-byte physical pages and Castagnoli CRC32C checksums.
public enum E57Exporter {
    public static let pageSize = 1024
    public static let pagePayloadSize = 1020

    public static func encode(points: [PointVertex], metadata: ScanMetadata) -> Data {
        let bounds = BoundingBox3D.compute(from: points)

        // Build logical stream: 48-byte file header + CompressedVector section + XML root
        var logical = Data()

        // Reserve 48-byte E57 file header (patched once offsets are known)
        logical.append(Data(count: 48))

        // Binary CompressedVector Section starts at logical offset 48 (physical offset 48)
        let sectionLogicalOffset = logical.count
        let sectionPhysicalOffset = logicalToPhysicalOffset(sectionLogicalOffset)

        // Build uncompressed DataPacket(s) containing 6 interleaved bytestreams: X, Y, Z, R, G, B
        let packets = buildDataPackets(points: points)
        let sectionLength = UInt64(32 + packets.count)

        // CompressedVectorSectionHeader (32 bytes)
        var sectionHeader = Data()
        sectionHeader.append(1) // sectionId = 1 (CompressedVector)
        sectionHeader.append(Data(count: 7)) // reserved
        appendUInt64LE(sectionLength, to: &sectionHeader)
        let dataPhysicalOffset = logicalToPhysicalOffset(sectionLogicalOffset + 32)
        appendUInt64LE(dataPhysicalOffset, to: &sectionHeader)
        appendUInt64LE(0, to: &sectionHeader) // indexPhysicalOffset (0 = no index)
        logical.append(sectionHeader)
        logical.append(packets)

        // XML Section starts right after binary section
        let xmlLogicalOffset = logical.count
        let xmlPhysicalOffset = logicalToPhysicalOffset(xmlLogicalOffset)
        let xml = buildE57XML(
            metadata: metadata,
            bounds: bounds,
            pointCount: points.count,
            fileOffset: sectionPhysicalOffset
        )
        let xmlData = Data(xml.utf8)
        logical.append(xmlData)

        let totalPages = (logical.count + pagePayloadSize - 1) / pagePayloadSize
        let filePhysicalLength = UInt64(totalPages * pageSize)

        // Patch 48-byte E57 File Header
        var header = Data()
        header.append(Data("ASTM-E57".utf8))
        appendUInt32LE(1, to: &header) // majorVersion
        appendUInt32LE(0, to: &header) // minorVersion
        appendUInt64LE(filePhysicalLength, to: &header)
        appendUInt64LE(xmlPhysicalOffset, to: &header)
        appendUInt64LE(UInt64(xmlData.count), to: &header)
        appendUInt64LE(UInt64(pageSize), to: &header)
        logical.replaceSubrange(0 ..< 48, with: header)

        // Frame logical stream into 1024-byte physical pages with trailing big-endian CRC32C
        return frameIntoPhysicalPages(logical)
    }

    /// Converts a logical byte offset to its physical byte offset in a 1024-byte paged E57 file.
    public static func logicalToPhysicalOffset(_ logicalOffset: Int) -> UInt64 {
        let pageIndex = logicalOffset / pagePayloadSize
        let inPage = logicalOffset % pagePayloadSize
        return UInt64(pageIndex * pageSize + inPage)
    }

    /// CRC32C (Castagnoli, polynomial 0x82F63B78) as mandated by ASTM E2807.
    public static func crc32C(_ bytes: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes {
            crc ^= UInt32(byte)
            for _ in 0 ..< 8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0x82F6_3B78
                } else {
                    crc >>= 1
                }
            }
        }
        return ~crc
    }

    private static func frameIntoPhysicalPages(_ logical: Data) -> Data {
        let totalPages = max(1, (logical.count + pagePayloadSize - 1) / pagePayloadSize)
        var physical = Data(capacity: totalPages * pageSize)

        for pageIndex in 0 ..< totalPages {
            let start = pageIndex * pagePayloadSize
            let end = min(start + pagePayloadSize, logical.count)
            var pagePayload = Data(logical[start ..< end])
            if pagePayload.count < pagePayloadSize {
                pagePayload.append(Data(count: pagePayloadSize - pagePayload.count))
            }
            let checksum = crc32C(pagePayload)
            physical.append(pagePayload)
            var beChecksum = checksum.bigEndian
            withUnsafeBytes(of: &beChecksum) { physical.append(contentsOf: $0) }
        }
        return physical
    }

    private static func buildDataPackets(points: [PointVertex]) -> Data {
        // Chunk into packets of up to 2048 points so each packet stays well under the 65536-byte E57 packet limit
        let chunkSize = 2048
        var allPackets = Data()

        var offset = 0
        while offset < points.count {
            let end = min(offset + chunkSize, points.count)
            let slice = points[offset ..< end]
            let count = slice.count

            var bx = Data(capacity: count * 4)
            var by = Data(capacity: count * 4)
            var bz = Data(capacity: count * 4)
            var br = Data(capacity: count)
            var bg = Data(capacity: count)
            var bb = Data(capacity: count)

            for p in slice {
                var x = p.x.bitPattern.littleEndian
                var y = p.y.bitPattern.littleEndian
                var z = p.z.bitPattern.littleEndian
                withUnsafeBytes(of: &x) { bx.append(contentsOf: $0) }
                withUnsafeBytes(of: &y) { by.append(contentsOf: $0) }
                withUnsafeBytes(of: &z) { bz.append(contentsOf: $0) }
                br.append(p.r)
                bg.append(p.g)
                bb.append(p.b)
            }

            let streams = [bx, by, bz, br, bg, bb]
            // Packet header: 1B packetType(1=Data) + 1B flags(0) + 2B packetLengthMinus1 + 2B bytestreamCount(6) + 6*2B lengths = 18B
            let headerLen = 6 + streams.count * 2
            let bodyLen = streams.reduce(0) { $0 + $1.count }
            let rawPacketLen = headerLen + bodyLen
            let pad = (4 - (rawPacketLen % 4)) % 4
            let packetLen = rawPacketLen + pad

            allPackets.append(1) // E57_DATA_PACKET
            allPackets.append(0) // packetFlags
            appendUInt16LE(UInt16(packetLen - 1), to: &allPackets)
            appendUInt16LE(UInt16(streams.count), to: &allPackets)
            for stream in streams {
                appendUInt16LE(UInt16(stream.count), to: &allPackets)
            }
            for stream in streams {
                allPackets.append(stream)
            }
            if pad > 0 {
                allPackets.append(Data(count: pad))
            }

            offset = end
        }

        return allPackets
    }

    private static func buildE57XML(
        metadata: ScanMetadata,
        bounds: BoundingBox3D,
        pointCount: Int,
        fileOffset: UInt64
    ) -> String {
        let escapedName = metadata.name
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <e57Root type="Structure" xmlns="http://www.astm.org/COMMIT/E57/2010-e57-v1.0">
          <formatName type="String"><![CDATA[ASTM E57 3D Imaging Data File]]></formatName>
          <guid type="String"><![CDATA[{\(metadata.id.uuidString)}]]></guid>
          <versionMajor type="Integer">1</versionMajor>
          <versionMinor type="Integer">0</versionMinor>
          <coordinateMetadata type="String"><![CDATA[\(metadata.coordinateSystem)]]></coordinateMetadata>
          <data3D type="Vector" allowHeterogeneousChildren="1">
            <vectorChild type="Structure">
              <guid type="String"><![CDATA[{\(UUID().uuidString)}]]></guid>
              <name type="String"><![CDATA[\(escapedName)]]></name>
              <cartesianBounds type="Structure">
                <xMinimum type="Float">\(bounds.minX)</xMinimum>
                <xMaximum type="Float">\(bounds.maxX)</xMaximum>
                <yMinimum type="Float">\(bounds.minY)</yMinimum>
                <yMaximum type="Float">\(bounds.maxY)</yMaximum>
                <zMinimum type="Float">\(bounds.minZ)</zMinimum>
                <zMaximum type="Float">\(bounds.maxZ)</zMaximum>
              </cartesianBounds>
              <points type="CompressedVector" fileOffset="\(fileOffset)" recordCount="\(pointCount)">
                <prototype type="Structure">
                  <cartesianX type="Float" precision="single"/>
                  <cartesianY type="Float" precision="single"/>
                  <cartesianZ type="Float" precision="single"/>
                  <colorRed type="Integer" minimum="0" maximum="255"/>
                  <colorGreen type="Integer" minimum="0" maximum="255"/>
                  <colorBlue type="Integer" minimum="0" maximum="255"/>
                </prototype>
                <codecs type="Vector" allowHeterogeneousChildren="1"/>
              </points>
            </vectorChild>
          </data3D>
        </e57Root>
        """
    }

    private static func appendUInt16LE(_ v: UInt16, to data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendUInt32LE(_ v: UInt32, to data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendUInt64LE(_ v: UInt64, to data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}
