import Foundation
import RealityGeometryCore

public enum PointCloudImportError: Error, LocalizedError, Sendable {
    case unsupportedFormat(String)
    case malformedHeader(String)
    case emptyFile
    case unsupportedEncoding(String)
    case proprietaryAutodeskRCS(projectName: String?, linkedScans: [String], crsSummary: String?)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedFormat(ext):
            return "Unsupported point cloud import format: .\(ext)"
        case let .malformedHeader(reason):
            return "Could not parse file header: \(reason)"
        case .emptyFile:
            return "The file contains no valid 3D points."
        case let .unsupportedEncoding(detail):
            return "Unsupported point cloud encoding: \(detail)"
        case let .proprietaryAutodeskRCS(projectName, linkedScans, crsSummary):
            var lines = [
                "Autodesk .rcs uses a closed, proprietary binary octree format (no iOS SDK).",
            ]
            if let projectName, !projectName.isEmpty {
                lines.append("RCP Project: \(projectName)")
            }
            if !linkedScans.isEmpty {
                lines.append("Linked scans: \(linkedScans.prefix(6).joined(separator: ", "))")
            }
            if let crsSummary, !crsSummary.isEmpty {
                lines.append("Coordinate System: \(crsSummary)")
            }
            lines.append("Export lossless .e57, .las, or .pts from Autodesk ReCap (or convert in APS) to import directly on iPad/iPhone.")
            return lines.joined(separator: "\n")
        }
    }
}

/// Imports external industrial & open point clouds: `.las`, `.e57`, `.pts`, `.rcp` (manifest + companion scans),
/// `.ply` (ASCII or binary little-endian), and `.xyz`/`.csv`/`.txt`.
public enum PointCloudImporter {
    public static func importCloud(from url: URL) throws -> PointCloudImportResult {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "las":
            return try LASImporter.importCloud(from: url)
        case "e57":
            return try E57Importer.importCloud(from: url)
        case "pts":
            return try PTSImporter.importCloud(from: url)
        case "rcp":
            return try RCPManifestParser.importProject(from: url)
        case "rcs":
            throw PointCloudImportError.proprietaryAutodeskRCS(
                projectName: nil,
                linkedScans: [url.lastPathComponent],
                crsSummary: nil
            )
        case "ply":
            let pts = try importPLY(from: url)
            return PointCloudImportResult(points: pts, labels: nil, spatialReference: nil, sourceFormatName: "PLY", importNotes: nil)
        case "xyz", "csv", "txt":
            let pts = try importDelimitedText(from: url)
            return PointCloudImportResult(points: pts, labels: nil, spatialReference: nil, sourceFormatName: ext.uppercased(), importNotes: nil)
        default:
            throw PointCloudImportError.unsupportedFormat(ext)
        }
    }

    public static func importPoints(from url: URL) throws -> [PointVertex] {
        try importCloud(from: url).points
    }

    public static func importDelimitedText(from url: URL) throws -> [PointVertex] {
        let content = try String(contentsOf: url, encoding: .utf8)
        var points: [PointVertex] = []
        let separators = CharacterSet(charactersIn: ", \t;")

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//") { continue }
            let tokens = line.components(separatedBy: separators).filter { !$0.isEmpty }
            guard tokens.count >= 3,
                  let x = Float(tokens[0]),
                  let y = Float(tokens[1]),
                  let z = Float(tokens[2]) else {
                continue
            }

            var r: UInt8 = 200
            var g: UInt8 = 200
            var b: UInt8 = 200
            var confidence: UInt8 = 2

            if tokens.count >= 6,
               let rf = Float(tokens[3]),
               let gf = Float(tokens[4]),
               let bf = Float(tokens[5]) {
                let isNormalized = rf <= 1.0 && gf <= 1.0 && bf <= 1.0 && (rf > 0 || gf > 0 || bf > 0)
                let scale: Float = isNormalized ? 255.0 : 1.0
                r = UInt8(clamping: Int((rf * scale).rounded()))
                g = UInt8(clamping: Int((gf * scale).rounded()))
                b = UInt8(clamping: Int((bf * scale).rounded()))
            }
            if tokens.count >= 7, let conf = Int(tokens[6]) {
                confidence = UInt8(clamping: conf)
            }

            points.append(PointVertex(x: x, y: y, z: z, r: r, g: g, b: b, confidence: confidence))
        }

        guard !points.isEmpty else { throw PointCloudImportError.emptyFile }
        return points
    }

    public static func importPLY(from url: URL) throws -> [PointVertex] {
        let data = try Data(contentsOf: url)
        let endMarker = Data("end_header\n".utf8)
        guard let headerRange = data.range(of: endMarker) else {
            throw PointCloudImportError.malformedHeader("Missing end_header")
        }

        guard let headerString = String(data: data[..<headerRange.lowerBound], encoding: .utf8) else {
            throw PointCloudImportError.malformedHeader("Header is not UTF-8")
        }

        var isBinaryLE = false
        var vertexCount = 0
        var inVertexElement = false
        var properties: [(type: String, name: String)] = []

        for rawLine in headerString.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            let parts = line.split(separator: " ").map(String.init)
            guard !parts.isEmpty else { continue }
            switch parts[0] {
            case "format":
                if parts.count >= 2 {
                    isBinaryLE = parts[1] == "binary_little_endian"
                }
            case "element":
                if parts.count >= 3 {
                    inVertexElement = (parts[1] == "vertex")
                    if inVertexElement {
                        vertexCount = Int(parts[2]) ?? 0
                    }
                }
            case "property":
                if inVertexElement, parts.count >= 3, parts[1] != "list" {
                    properties.append((type: parts[1], name: parts[2]))
                }
            default:
                break
            }
        }

        guard vertexCount > 0 else { throw PointCloudImportError.emptyFile }
        let payload = data[headerRange.upperBound...]

        if !isBinaryLE {
            guard let text = String(data: payload, encoding: .utf8) else {
                throw PointCloudImportError.malformedHeader("Invalid ASCII PLY payload")
            }
            let xIdx = properties.firstIndex { $0.name == "x" } ?? 0
            let yIdx = properties.firstIndex { $0.name == "y" } ?? 1
            let zIdx = properties.firstIndex { $0.name == "z" } ?? 2
            let rIdx = properties.firstIndex { $0.name == "red" || $0.name == "r" }
            let gIdx = properties.firstIndex { $0.name == "green" || $0.name == "g" }
            let bIdx = properties.firstIndex { $0.name == "blue" || $0.name == "b" }
            let cIdx = properties.firstIndex { $0.name == "confidence" }

            var points: [PointVertex] = []
            points.reserveCapacity(vertexCount)
            for rawLine in text.components(separatedBy: .newlines) {
                if points.count >= vertexCount { break }
                let cols = rawLine.split(whereSeparator: { $0.isWhitespace })
                guard cols.count > max(xIdx, yIdx, zIdx),
                      let x = Float(cols[xIdx]),
                      let y = Float(cols[yIdx]),
                      let z = Float(cols[zIdx]) else {
                    continue
                }
                let r = rIdx.flatMap { cols.indices.contains($0) ? UInt8(cols[$0]) : nil } ?? 200
                let g = gIdx.flatMap { cols.indices.contains($0) ? UInt8(cols[$0]) : nil } ?? 200
                let b = bIdx.flatMap { cols.indices.contains($0) ? UInt8(cols[$0]) : nil } ?? 200
                let conf = cIdx.flatMap { cols.indices.contains($0) ? UInt8(cols[$0]) : nil } ?? 2
                points.append(PointVertex(x: x, y: y, z: z, r: r, g: g, b: b, confidence: conf))
            }
            guard !points.isEmpty else { throw PointCloudImportError.emptyFile }
            return points
        }

        // Binary little-endian parsing
        func byteWidth(_ type: String) -> Int {
            switch type {
            case "char", "uchar", "int8", "uint8": 1
            case "short", "ushort", "int16", "uint16": 2
            case "int", "uint", "int32", "uint32", "float", "float32": 4
            case "double", "float64": 8
            default: 4
            }
        }

        var offsets: [String: (offset: Int, type: String)] = [:]
        var stride = 0
        for prop in properties {
            offsets[prop.name] = (stride, prop.type)
            stride += byteWidth(prop.type)
        }

        guard let xInfo = offsets["x"],
              let yInfo = offsets["y"],
              let zInfo = offsets["z"],
              payload.count >= vertexCount * stride else {
            throw PointCloudImportError.malformedHeader("Invalid binary PLY layout")
        }

        let rInfo = offsets["red"] ?? offsets["r"]
        let gInfo = offsets["green"] ?? offsets["g"]
        let bInfo = offsets["blue"] ?? offsets["b"]
        let cInfo = offsets["confidence"]

        return payload.withUnsafeBytes { raw -> [PointVertex] in
            var points: [PointVertex] = []
            points.reserveCapacity(vertexCount)

            func readFloat(at base: Int, info: (offset: Int, type: String)) -> Float {
                let pos = base + info.offset
                if info.type == "double" || info.type == "float64" {
                    let bits = raw.loadUnaligned(fromByteOffset: pos, as: UInt64.self)
                    return Float(Double(bitPattern: UInt64(littleEndian: bits)))
                }
                let bits = raw.loadUnaligned(fromByteOffset: pos, as: UInt32.self)
                return Float(bitPattern: UInt32(littleEndian: bits))
            }

            func readUInt8(at base: Int, info: (offset: Int, type: String)?) -> UInt8? {
                guard let info else { return nil }
                return raw.loadUnaligned(fromByteOffset: base + info.offset, as: UInt8.self)
            }

            for i in 0 ..< vertexCount {
                let base = i * stride
                let x = readFloat(at: base, info: xInfo)
                let y = readFloat(at: base, info: yInfo)
                let z = readFloat(at: base, info: zInfo)
                let r = readUInt8(at: base, info: rInfo) ?? 200
                let g = readUInt8(at: base, info: gInfo) ?? 200
                let b = readUInt8(at: base, info: bInfo) ?? 200
                let conf = readUInt8(at: base, info: cInfo) ?? 2
                points.append(PointVertex(x: x, y: y, z: z, r: r, g: g, b: b, confidence: conf))
            }
            return points
        }
    }
}
