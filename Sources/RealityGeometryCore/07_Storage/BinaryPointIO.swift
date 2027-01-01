import Foundation

public enum ScanStorageError: Error, LocalizedError, Sendable {
    case invalidBinaryHeader
    case corruptedPointBuffer(expectedBytes: Int, actualBytes: Int)
    case scanNotFound(UUID)

    public var errorDescription: String? {
        switch self {
        case .invalidBinaryHeader:
            "The point cloud binary file has an invalid header."
        case let .corruptedPointBuffer(expected, actual):
            "Point buffer size mismatch (expected \(expected) bytes, found \(actual))."
        case let .scanNotFound(id):
            "Scan \(id.uuidString) could not be found."
        }
    }
}

public enum BinaryPointIO {
    private static let magic: UInt32 = 0x4353_4350 // "PCSC" little-endian
    private static let formatVersion: UInt32 = 1
    private static let headerSize = 16

    public static func write(_ points: [PointVertex], to url: URL) throws {
        var data = Data(capacity: headerSize + points.count * MemoryLayout<PointVertex>.stride)
        var magicLE = magic.littleEndian
        var versionLE = formatVersion.littleEndian
        var countLE = UInt64(points.count).littleEndian

        withUnsafeBytes(of: &magicLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &versionLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &countLE) { data.append(contentsOf: $0) }

        points.withUnsafeBytes { rawBuffer in
            data.append(contentsOf: rawBuffer)
        }

        try data.write(to: url, options: .atomic)
    }

    public static func read(from url: URL) throws -> [PointVertex] {
        let data = try Data(contentsOf: url)
        guard data.count >= headerSize else {
            throw ScanStorageError.invalidBinaryHeader
        }

        let headerMagic: UInt32 = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.load(fromByteOffset: 0, as: UInt32.self))
        }
        let version: UInt32 = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.load(fromByteOffset: 4, as: UInt32.self))
        }
        let count: UInt64 = data.withUnsafeBytes { raw in
            UInt64(littleEndian: raw.load(fromByteOffset: 8, as: UInt64.self))
        }

        guard headerMagic == magic, version == formatVersion else {
            throw ScanStorageError.invalidBinaryHeader
        }

        let expectedPayload = Int(count) * MemoryLayout<PointVertex>.stride
        let actualPayload = data.count - headerSize
        guard actualPayload == expectedPayload else {
            throw ScanStorageError.corruptedPointBuffer(expectedBytes: expectedPayload, actualBytes: actualPayload)
        }

        if count == 0 { return [] }

        return data.withUnsafeBytes { raw -> [PointVertex] in
            let base = raw.baseAddress!.advanced(by: headerSize)
            let typed = base.bindMemory(to: PointVertex.self, capacity: Int(count))
            return Array(UnsafeBufferPointer(start: typed, count: Int(count)))
        }
    }
}
