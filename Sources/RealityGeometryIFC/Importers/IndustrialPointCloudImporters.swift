import Foundation
import RealityGeometryCore

public struct PointCloudImportResult: Sendable {
    public let points: [PointVertex]
    public let labels: [UInt8]?
    public let spatialReference: SpatialReferenceSystem?
    public let sourceFormatName: String
    public let importNotes: String?

    public init(
        points: [PointVertex],
        labels: [UInt8]? = nil,
        spatialReference: SpatialReferenceSystem? = nil,
        sourceFormatName: String,
        importNotes: String? = nil
    ) {
        self.points = points
        self.labels = labels
        self.spatialReference = spatialReference
        self.sourceFormatName = sourceFormatName
        self.importNotes = importNotes
    }
}

private let maxImportedPointsCap = 500_000

// MARK: - ASPRS LAS 1.2–1.4 Importer (with OGC WKT2 VLR 2112 & classification mapping)

public enum LASImporter {
    public static func importCloud(from url: URL) throws -> PointCloudImportResult {
        let data = try Data(contentsOf: url)
        return try importCloud(from: data)
    }

    public static func importCloud(from data: Data) throws -> PointCloudImportResult {
        guard data.count >= 227,
              String(bytes: data[0 ..< 4], encoding: .ascii) == "LASF" else {
            throw PointCloudImportError.malformedHeader("Missing LASF signature")
        }

        let versionMajor = Int(data[24])
        let versionMinor = Int(data[25])
        let headerSize = Int(readUInt16LE(data, at: 94))
        let offsetToPoints = Int(readUInt32LE(data, at: 96))
        let vlrCount = Int(readUInt32LE(data, at: 100))
        let pdrf = Int(data[104])
        let recordLength = Int(readUInt16LE(data, at: 105))
        let legacyCount = UInt64(readUInt32LE(data, at: 107))
        let extendedCount = (versionMinor >= 4 && data.count >= 255) ? readUInt64LE(data, at: 247) : 0
        let totalCount = Int(extendedCount > 0 ? extendedCount : legacyCount)

        guard totalCount > 0, recordLength >= 20, offsetToPoints <= data.count else {
            throw PointCloudImportError.malformedHeader("Invalid LAS record layout (count=\(totalCount), len=\(recordLength))")
        }

        let scaleX = readDoubleLE(data, at: 131)
        let scaleY = readDoubleLE(data, at: 139)
        let scaleZ = readDoubleLE(data, at: 147)
        let offX = readDoubleLE(data, at: 155)
        let offY = readDoubleLE(data, at: 163)
        let offZ = readDoubleLE(data, at: 171)

        // Scan VLRs for OGC WKT2 CRS (Record ID 2112)
        var parsedCRS: SpatialReferenceSystem?
        var vlrCursor = headerSize
        for _ in 0 ..< vlrCount {
            guard vlrCursor + 54 <= offsetToPoints, vlrCursor + 54 <= data.count else { break }
            let recID = readUInt16LE(data, at: vlrCursor + 18)
            let recLen = Int(readUInt16LE(data, at: vlrCursor + 20))
            let payloadStart = vlrCursor + 54
            let payloadEnd = payloadStart + recLen
            if recID == 2112, payloadEnd <= data.count {
                let rawBytes = data[payloadStart ..< payloadEnd].prefix { $0 != 0 }
                if let wkt = String(bytes: rawBytes, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !wkt.isEmpty {
                    var crs = SpatialReferenceSystem()
                    crs.preset = .customWKT2
                    crs.wkt2 = wkt
                    crs.loGeoRefLevel = .loGeoRef30
                    if let nameRange = wkt.range(of: #""([^"]+)""#, options: .regularExpression) {
                        crs.name = String(wkt[nameRange]).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                    }
                    parsedCRS = crs
                }
            }
            vlrCursor = payloadEnd
        }

        let strideStep = max(1, (totalCount + maxImportedPointsCap - 1) / maxImportedPointsCap)
        let availableRecords = (data.count - offsetToPoints) / recordLength
        let safeCount = min(totalCount, availableRecords)
        guard safeCount > 0 else { throw PointCloudImportError.emptyFile }

        // Detect large georeferenced offsets (e.g. State Plane) and recenter locally for Metal Float32 precision
        let firstBase = offsetToPoints
        let firstX = Double(readInt32LE(data, at: firstBase)) * scaleX + offX
        let firstY = Double(readInt32LE(data, at: firstBase + 4)) * scaleY + offY
        let firstZ = Double(readInt32LE(data, at: firstBase + 8)) * scaleZ + offZ
        let needsRecenter = abs(firstX) > 1000 || abs(firstY) > 1000 || abs(firstZ) > 1000
        let anchorX = needsRecenter ? firstX : 0.0
        let anchorY = needsRecenter ? firstY : 0.0
        let anchorZ = needsRecenter ? firstZ : 0.0

        if needsRecenter {
            var crs = parsedCRS ?? SpatialReferenceSystem()
            crs.mapConversion.eastings = anchorX
            crs.mapConversion.northings = anchorY
            crs.mapConversion.orthogonalHeight = anchorZ
            parsedCRS = crs
        }

        let rgbOffset: Int? = switch pdrf {
        case 2: 20
        case 3: 28
        case 7, 8: 30
        default: nil
        }
        let classOffset = (pdrf >= 6) ? 16 : 15
        let isFormat6Plus = pdrf >= 6

        var points: [PointVertex] = []
        var labels: [UInt8] = []
        points.reserveCapacity(safeCount / strideStep + 1)
        labels.reserveCapacity(safeCount / strideStep + 1)
        var hasNonUnclassified = false

        for i in Swift.stride(from: 0, to: safeCount, by: strideStep) {
            let base = offsetToPoints + i * recordLength
            guard base + recordLength <= data.count else { break }

            let x = Float((Double(readInt32LE(data, at: base)) * scaleX + offX) - anchorX)
            let y = Float((Double(readInt32LE(data, at: base + 4)) * scaleY + offY) - anchorY)
            let z = Float((Double(readInt32LE(data, at: base + 8)) * scaleZ + offZ) - anchorZ)

            var r: UInt8 = 200
            var g: UInt8 = 200
            var b: UInt8 = 200
            if let ro = rgbOffset, base + ro + 6 <= data.count {
                let r16 = readUInt16LE(data, at: base + ro)
                let g16 = readUInt16LE(data, at: base + ro + 2)
                let b16 = readUInt16LE(data, at: base + ro + 4)
                let shift = (r16 > 255 || g16 > 255 || b16 > 255) ? 8 : 0
                r = UInt8(clamping: r16 >> shift)
                g = UInt8(clamping: g16 >> shift)
                b = UInt8(clamping: b16 >> shift)
            } else {
                let intensity = readUInt16LE(data, at: base + 12)
                let gray = UInt8(clamping: intensity > 255 ? (intensity >> 8) : intensity)
                r = gray; g = gray; b = gray
            }

            let rawClass = isFormat6Plus ? data[base + classOffset] : (data[base + classOffset] & 0x1F)
            let semClass = mapLASCodeToSemanticClass(rawClass)
            if semClass != .unclassified { hasNonUnclassified = true }

            points.append(PointVertex(x: x, y: y, z: z, r: r, g: g, b: b, confidence: 2))
            labels.append(semClass.rawValue)
        }

        guard !points.isEmpty else { throw PointCloudImportError.emptyFile }
        var noteParts = ["LAS \(versionMajor).\(versionMinor) (PDRF \(pdrf))"]
        if parsedCRS != nil { noteParts.append("CRS attached") }
        if needsRecenter { noteParts.append("recentered to local origin") }
        if hasNonUnclassified { noteParts.append("classes mapped to IFC") }
        if strideStep > 1 { noteParts.append("subsampled 1:\(strideStep)") }

        return PointCloudImportResult(
            points: points,
            labels: hasNonUnclassified ? labels : nil,
            spatialReference: parsedCRS,
            sourceFormatName: "LAS \(versionMajor).\(versionMinor)",
            importNotes: noteParts.joined(separator: " • ")
        )
    }

    private static func mapLASCodeToSemanticClass(_ code: UInt8) -> SemanticClass {
        switch code {
        case 2: .floor
        case 6: .wall
        case 64: .ceiling
        case 65: .door
        case 66: .window
        case 67: .surface
        case 68: .object
        case 69: .trim
        case 70: .pipe
        case 71: .conduit
        case 72: .duct
        case 73: .penetration
        default: .unclassified
        }
    }
}

// MARK: - ASTM E2807 (.e57) Importer (1024-byte paged streams, uncompressed DataPackets)

public enum E57Importer {
    public static func importCloud(from url: URL) throws -> PointCloudImportResult {
        let data = try Data(contentsOf: url)
        return try importCloud(from: data)
    }

    public static func importCloud(from data: Data) throws -> PointCloudImportResult {
        guard data.count >= 48,
              String(bytes: data[0 ..< 8], encoding: .ascii) == "ASTM-E57" else {
            throw PointCloudImportError.malformedHeader("Missing ASTM-E57 signature")
        }

        let xmlPhysicalOffset = Int(readUInt64LE(data, at: 24))
        let xmlLength = Int(readUInt64LE(data, at: 32))
        let pageSize = Int(readUInt64LE(data, at: 40))
        guard pageSize >= 64, xmlLength > 0, xmlPhysicalOffset < data.count else {
            throw PointCloudImportError.malformedHeader("Invalid E57 header offsets")
        }

        let payloadPerPage = pageSize - 4
        var logical = Data()
        logical.reserveCapacity(data.count)
        var pageStart = 0
        while pageStart + pageSize <= data.count {
            logical.append(data[pageStart ..< (pageStart + payloadPerPage)])
            pageStart += pageSize
        }
        if pageStart < data.count {
            let tailEnd = max(pageStart, data.count - 4)
            if tailEnd > pageStart {
                logical.append(data[pageStart ..< tailEnd])
            }
        }

        func physicalToLogical(_ phys: Int) -> Int {
            let pageIdx = phys / pageSize
            let inPage = phys % pageSize
            return pageIdx * payloadPerPage + min(inPage, payloadPerPage)
        }

        let xmlLogicalStart = physicalToLogical(xmlPhysicalOffset)
        guard xmlLogicalStart + xmlLength <= logical.count,
              let xml = String(bytes: logical[xmlLogicalStart ..< (xmlLogicalStart + xmlLength)], encoding: .utf8) else {
            throw PointCloudImportError.malformedHeader("Unable to read E57 XML metadata section")
        }

        guard let fileOffsetMatch = firstCapture(in: xml, pattern: #"fileOffset="(\d+)""#),
              let sectionPhys = Int(fileOffsetMatch),
              let recordCountMatch = firstCapture(in: xml, pattern: #"recordCount="(\d+)""#),
              let recordCount = Int(recordCountMatch),
              recordCount > 0 else {
            throw PointCloudImportError.malformedHeader("No <points> CompressedVector found in E57 XML")
        }

        let sectionLogical = physicalToLogical(sectionPhys)
        guard sectionLogical + 32 <= logical.count else {
            throw PointCloudImportError.malformedHeader("E57 CompressedVector section offset out of bounds")
        }

        let dataPhys = Int(readUInt64LE(logical, at: sectionLogical + 16))
        let sectionLen = Int(readUInt64LE(logical, at: sectionLogical + 8))
        let sectionEnd = min(logical.count, sectionLogical + sectionLen)
        var cursor = physicalToLogical(dataPhys)

        let hasColor = xml.contains("colorRed") && xml.contains("colorGreen") && xml.contains("colorBlue")
        let useDoubleXYZ = xml.contains("cartesianX type=\"Float\" precision=\"double\"")

        var points: [PointVertex] = []
        points.reserveCapacity(min(recordCount, maxImportedPointsCap))
        let keepEvery = max(1, (recordCount + maxImportedPointsCap - 1) / maxImportedPointsCap)
        var seen = 0

        while cursor + 6 <= sectionEnd, seen < recordCount {
            let packetType = logical[cursor]
            if packetType != 1 {
                throw PointCloudImportError.unsupportedEncoding("Only uncompressed E57 DataPackets (type 1) are supported in pure Swift")
            }
            let packetLen = Int(readUInt16LE(logical, at: cursor + 2)) + 1
            let streamCount = Int(readUInt16LE(logical, at: cursor + 4))
            guard packetLen >= 6 + streamCount * 2, cursor + packetLen <= logical.count, streamCount >= 3 else {
                break
            }

            var lengths: [Int] = []
            var hdrOff = cursor + 6
            for _ in 0 ..< streamCount {
                lengths.append(Int(readUInt16LE(logical, at: hdrOff)))
                hdrOff += 2
            }

            var streams: [Data] = []
            var bodyOff = hdrOff
            for len in lengths {
                let end = bodyOff + len
                guard end <= cursor + packetLen else { break }
                streams.append(logical[bodyOff ..< end])
                bodyOff = end
            }
            guard streams.count >= 3 else { break }

            let elemSize = useDoubleXYZ ? 8 : 4
            let nInPacket = streams[0].count / elemSize
            for idx in 0 ..< nInPacket where seen < recordCount {
                if seen % keepEvery == 0 {
                    let x = useDoubleXYZ ? Float(readDoubleLE(streams[0], at: idx * 8)) : readFloatLE(streams[0], at: idx * 4)
                    let y = useDoubleXYZ ? Float(readDoubleLE(streams[1], at: idx * 8)) : readFloatLE(streams[1], at: idx * 4)
                    let z = useDoubleXYZ ? Float(readDoubleLE(streams[2], at: idx * 8)) : readFloatLE(streams[2], at: idx * 4)
                    var r: UInt8 = 200
                    var g: UInt8 = 200
                    var b: UInt8 = 200
                    if hasColor, streams.count >= 6 {
                        if streams[3].count >= nInPacket * 2 {
                            r = UInt8(clamping: readUInt16LE(streams[3], at: idx * 2) >> 8)
                            g = UInt8(clamping: readUInt16LE(streams[4], at: idx * 2) >> 8)
                            b = UInt8(clamping: readUInt16LE(streams[5], at: idx * 2) >> 8)
                        } else if idx < streams[3].count {
                            r = streams[3][streams[3].startIndex + idx]
                            g = streams[4][streams[4].startIndex + idx]
                            b = streams[5][streams[5].startIndex + idx]
                        }
                    }
                    points.append(PointVertex(x: x, y: y, z: z, r: r, g: g, b: b, confidence: 2))
                }
                seen += 1
            }

            cursor += packetLen
        }

        guard !points.isEmpty else { throw PointCloudImportError.emptyFile }
        let note = keepEvery > 1 ? "ASTM E2807 • subsampled 1:\(keepEvery)" : "ASTM E2807 E57"
        return PointCloudImportResult(points: points, sourceFormatName: "E57", importNotes: note)
    }
}

// MARK: - Leica Cyclone / ReCap PTS Importer

public enum PTSImporter {
    public static func importCloud(from url: URL) throws -> PointCloudImportResult {
        let data = try Data(contentsOf: url)
        guard let text = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .isoLatin1) else {
            throw PointCloudImportError.malformedHeader("PTS file is not readable text")
        }
        let lines = text.components(separatedBy: .newlines)
        var startLine = 0
        var declaredCount: Int?
        for (idx, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            if let count = Int(trimmed) {
                declaredCount = count
                startLine = idx + 1
            } else {
                startLine = idx
            }
            break
        }

        let keepEvery = max(1, ((declaredCount ?? 0) + maxImportedPointsCap - 1) / maxImportedPointsCap)
        var points: [PointVertex] = []
        var rowIndex = 0
        for raw in lines[startLine...] {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            defer { rowIndex += 1 }
            if rowIndex % keepEvery != 0 { continue }

            let cols = trimmed.split(whereSeparator: { $0.isWhitespace })
            guard cols.count >= 3,
                  let x = Float(cols[0]),
                  let y = Float(cols[1]),
                  let z = Float(cols[2]) else {
                continue
            }
            var r: UInt8 = 200
            var g: UInt8 = 200
            var b: UInt8 = 200
            if cols.count >= 7,
               let rv = Int(cols[4]),
               let gv = Int(cols[5]),
               let bv = Int(cols[6]) {
                r = UInt8(clamping: rv)
                g = UInt8(clamping: gv)
                b = UInt8(clamping: bv)
            } else if cols.count >= 4, let inten = Float(cols[3]) {
                // Leica intensity spans roughly -2048...+2047
                let norm = (inten + 2048.0) / 4096.0
                let gray = UInt8(clamping: Int((max(0, min(1, norm)) * 255.0).rounded()))
                r = gray; g = gray; b = gray
            }
            points.append(PointVertex(x: x, y: y, z: z, r: r, g: g, b: b, confidence: 2))
        }

        guard !points.isEmpty else { throw PointCloudImportError.emptyFile }
        return PointCloudImportResult(
            points: points,
            sourceFormatName: "PTS",
            importNotes: keepEvery > 1 ? "Leica/ReCap PTS • subsampled 1:\(keepEvery)" : "Leica/ReCap PTS"
        )
    }
}

// MARK: - Native Autodesk ReCap (.rcp) XML Project Manifest Parser

public enum RCPManifestParser {
    public struct RCPProjectSummary: Sendable {
        public let projectName: String
        public let linkedScans: [String]
        public let crsSummary: String?
    }

    public static func parseManifest(from url: URL) throws -> RCPProjectSummary {
        let data = try Data(contentsOf: url)
        guard let text = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .isoLatin1) else {
            throw PointCloudImportError.malformedHeader("Unable to read .rcp XML manifest")
        }
        let name = firstCapture(in: text, pattern: #"<ProjectName[^>]*>([^<]+)</ProjectName>"#)
            ?? firstCapture(in: text, pattern: #"name="([^"]+\.rcp)""#)
            ?? url.deletingPathExtension().lastPathComponent
        let crs = firstCapture(in: text, pattern: #"<CoordinateSystem[^>]*>([^<]+)</CoordinateSystem>"#)
            ?? firstCapture(in: text, pattern: #"<WKT[^>]*>([^<]+)</WKT>"#)
        let scans = allCaptures(in: text, pattern: #"([^"<>/\\]+\.(?:rcs|e57|las|pts|ply))"#)
        return RCPProjectSummary(projectName: name, linkedScans: Array(Set(scans)).sorted(), crsSummary: crs)
    }

    public static func importProject(from url: URL) throws -> PointCloudImportResult {
        let summary = try parseManifest(from: url)
        let dir = url.deletingLastPathComponent()
        let supportDir = dir.appendingPathComponent("\(url.deletingPathExtension().lastPathComponent) Support", isDirectory: true)
        let candidateDirs = [dir, supportDir]

        // Look for any open-standard companion scan (.e57 / .las / .pts / .ply) referenced or sitting beside the .rcp
        for folder in candidateDirs {
            guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
                continue
            }
            if let openCompanion = files.first(where: { ["e57", "las", "pts", "ply"].contains($0.pathExtension.lowercased()) }) {
                let imported = try PointCloudImporter.importCloud(from: openCompanion)
                let note = "RCP '\(summary.projectName)' → imported companion \(openCompanion.lastPathComponent)"
                return PointCloudImportResult(
                    points: imported.points,
                    labels: imported.labels,
                    spatialReference: imported.spatialReference,
                    sourceFormatName: "RCP (\(imported.sourceFormatName))",
                    importNotes: note
                )
            }
        }

        throw PointCloudImportError.proprietaryAutodeskRCS(
            projectName: summary.projectName,
            linkedScans: summary.linkedScans,
            crsSummary: summary.crsSummary
        )
    }
}

// MARK: - Unaligned Little-Endian Helpers

private func readUInt16LE(_ data: Data, at offset: Int) -> UInt16 {
    data.withUnsafeBytes { raw in
        UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
    }
}

private func readUInt32LE(_ data: Data, at offset: Int) -> UInt32 {
    data.withUnsafeBytes { raw in
        UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
    }
}

private func readUInt64LE(_ data: Data, at offset: Int) -> UInt64 {
    data.withUnsafeBytes { raw in
        UInt64(littleEndian: raw.loadUnaligned(fromByteOffset: offset, as: UInt64.self))
    }
}

private func readInt32LE(_ data: Data, at offset: Int) -> Int32 {
    data.withUnsafeBytes { raw in
        Int32(littleEndian: raw.loadUnaligned(fromByteOffset: offset, as: Int32.self))
    }
}

private func readFloatLE(_ data: Data, at offset: Int) -> Float {
    Float(bitPattern: readUInt32LE(data, at: offset))
}

private func readDoubleLE(_ data: Data, at offset: Int) -> Double {
    Double(bitPattern: readUInt64LE(data, at: offset))
}

private func firstCapture(in text: String, pattern: String) -> String? {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
          let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
          match.numberOfRanges >= 2,
          let range = Range(match.range(at: 1), in: text) else {
        return nil
    }
    return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
}

private func allCaptures(in text: String, pattern: String) -> [String] {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
        return []
    }
    let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
    return matches.compactMap { m in
        guard m.numberOfRanges >= 2, let range = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
