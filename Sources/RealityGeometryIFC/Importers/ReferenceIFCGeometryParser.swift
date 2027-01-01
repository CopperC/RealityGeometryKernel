import Foundation
import RealityGeometryCore
import simd

/// Clean-room pure-Swift ISO 10303-21 3D Reference IFC geometry parser.
/// Resolves `IfcLocalPlacement` transform trees plus `IfcExtrudedAreaSolid`,
/// `IfcFacetedBrep`, and `IfcTriangulatedFaceSet` directly into ARKit Y-Up triangle meshes.
public enum ReferenceIFCGeometryParser {
    private struct EntityRecord {
        let id: Int
        let type: String
        let args: [String]
    }

    private struct MeshBuilder {
        var vertices: [SIMD3<Float>] = []
        var indices: [UInt32] = []
    }

    private static let supportedProductEntities: Set<String> = [
        "IFCWALL", "IFCWALLSTANDARDCASE", "IFCSLAB", "IFCCOVERING",
        "IFCDOOR", "IFCWINDOW", "IFCCOLUMN", "IFCBEAM", "IFCMEMBER",
        "IFCSTAIR", "IFCSTAIRFLIGHT", "IFCFURNISHINGELEMENT", "IFCFURNITURE",
        "IFCPIPESEGMENT", "IFCDUCTSEGMENT", "IFCCABLECARRIERSEGMENT",
        "IFCBUILDINGELEMENTPROXY", "IFCPLATE", "IFCROOF", "IFCRAILING",
    ]

    /// Unified single-pass `.ifc` import returning both the contracted schema template
    /// and any parsed 3D reference geometry for `Datum` alignment & `Verify` LOA QA.
    public static func importUnified(
        from data: Data,
        sourceFilename: String = "Reference.ifc"
    ) throws -> (template: IFCSchemaTemplate, referenceModel: ReferenceBIMModel) {
        let template = try IFCSchemaTemplateImporter.importTemplate(from: data, sourceFilename: sourceFilename)
        let model = parse(data: data, sourceFilename: sourceFilename, schemaTarget: template.schemaTarget)
        return (template, model)
    }

    public static func parse(
        data: Data,
        sourceFilename: String = "Reference.ifc",
        schemaTarget: IFCSchemaTarget = .ifc4
    ) -> ReferenceBIMModel {
        let text = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .isoLatin1) ?? ""
        return parse(ifcText: text, sourceFilename: sourceFilename, schemaTarget: schemaTarget)
    }

    public static func parse(
        ifcText: String,
        sourceFilename: String = "Reference.ifc",
        schemaTarget: IFCSchemaTarget = .ifc4
    ) -> ReferenceBIMModel {
        let records = indexEntities(ifcText: ifcText)
        let unitScale = detectLengthScaleToMeters(records: records)
        var elements: [ReferenceBIMElement] = []

        for record in records.values where supportedProductEntities.contains(record.type) {
            guard record.args.count >= 7 else { continue }
            let globalId = unquote(record.args[0])
            let name = unquote(record.args[2])
            let objectType = record.args.count > 4 ? unquote(record.args[4]) : ""
            let placementID = parseRef(record.args[5])
            let repID = parseRef(record.args[6])
            guard let repID else { continue }

            let worldTransform = placementID.map { resolvePlacementMatrix(id: $0, records: records, unitScale: unitScale, depth: 0) }
                ?? matrix_identity_float4x4

            var builder = MeshBuilder()
            extractProductShape(
                repID: repID,
                records: records,
                parentTransform: worldTransform,
                unitScale: unitScale,
                builder: &builder
            )
            guard !builder.vertices.isEmpty, builder.indices.count >= 3 else { continue }

            // Convert IFC right-handed Z-Up -> ARKit right-handed Y-Up: (x, y, z)_IFC -> (x, z, -y)_ARKit
            let arVerts = builder.vertices.map { SIMD3<Float>($0.x, $0.z, -$0.y) }
            elements.append(ReferenceBIMElement(
                globalId: globalId.isEmpty ? UUID().uuidString : globalId,
                ifcEntity: canonicalEntityName(record.type),
                name: name.isEmpty ? canonicalEntityName(record.type) : name,
                objectType: objectType,
                vertices: arVerts,
                indices: builder.indices
            ))
        }

        return ReferenceBIMModel(
            sourceFilename: sourceFilename,
            schemaTarget: schemaTarget,
            elements: elements
        )
    }

    // MARK: - Entity Indexing & STEP Argument Splitting

    private static func indexEntities(ifcText: String) -> [Int: EntityRecord] {
        var map: [Int: EntityRecord] = [:]
        var inData = false
        for rawLine in ifcText.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line == "DATA;" { inData = true; continue }
            if line == "ENDSEC;" { inData = false; continue }
            guard inData, line.hasPrefix("#"),
                  let eqIdx = line.firstIndex(of: "="),
                  let openParen = line.firstIndex(of: "("),
                  let closeParen = line.lastIndex(of: ")"),
                  openParen > eqIdx, closeParen > openParen else {
                continue
            }
            let idStr = line[line.index(after: line.startIndex) ..< eqIdx].trimmingCharacters(in: .whitespaces)
            guard let id = Int(idStr) else { continue }
            let typeName = line[line.index(after: eqIdx) ..< openParen].trimmingCharacters(in: .whitespaces).uppercased()
            let inner = String(line[line.index(after: openParen) ..< closeParen])
            map[id] = EntityRecord(id: id, type: typeName, args: splitTopLevelArgs(inner))
        }
        return map
    }

    private static func splitTopLevelArgs(_ raw: String) -> [String] {
        var result: [String] = []
        var current = ""
        var depth = 0
        var inString = false
        for ch in raw {
            if ch == "'" {
                inString.toggle()
                current.append(ch)
            } else if !inString {
                if ch == "(" {
                    depth += 1
                    current.append(ch)
                } else if ch == ")" {
                    depth = max(0, depth - 1)
                    current.append(ch)
                } else if ch == ",", depth == 0 {
                    result.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                } else {
                    current.append(ch)
                }
            } else {
                current.append(ch)
            }
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { result.append(tail) }
        return result
    }

    private static func detectLengthScaleToMeters(records: [Int: EntityRecord]) -> Float {
        for r in records.values where r.type == "IFCSIUNIT" && r.args.count >= 4 {
            if r.args[1].contains(".LENGTHUNIT.") {
                let prefix = r.args[2]
                if prefix.contains(".MILLI.") { return 0.001 }
                if prefix.contains(".CENTI.") { return 0.01 }
                return 1.0
            }
        }
        return 1.0
    }

    // MARK: - Placement & Transform Chain Resolution

    private static func resolvePlacementMatrix(
        id: Int,
        records: [Int: EntityRecord],
        unitScale: Float,
        depth: Int
    ) -> simd_float4x4 {
        guard depth < 16, let rec = records[id] else { return matrix_identity_float4x4 }
        if rec.type == "IFCLOCALPLACEMENT", rec.args.count >= 2 {
            let parentMat = parseRef(rec.args[0]).map {
                resolvePlacementMatrix(id: $0, records: records, unitScale: unitScale, depth: depth + 1)
            } ?? matrix_identity_float4x4
            let relMat = parseRef(rec.args[1]).map {
                resolveAxis2Placement3D(id: $0, records: records, unitScale: unitScale)
            } ?? matrix_identity_float4x4
            return parentMat * relMat
        }
        return resolveAxis2Placement3D(id: id, records: records, unitScale: unitScale)
    }

    private static func resolveAxis2Placement3D(
        id: Int,
        records: [Int: EntityRecord],
        unitScale: Float
    ) -> simd_float4x4 {
        guard let rec = records[id], rec.type == "IFCAXIS2PLACEMENT3D", !rec.args.isEmpty else {
            return matrix_identity_float4x4
        }
        let origin = parseRef(rec.args[0]).flatMap { resolvePoint3D(id: $0, records: records, unitScale: unitScale) } ?? .zero
        var zDir = (rec.args.count > 1 ? parseRef(rec.args[1]) : nil).flatMap { resolveDirection3D(id: $0, records: records) } ?? SIMD3(0, 0, 1)
        if simd_length(zDir) < 1e-6 { zDir = SIMD3(0, 0, 1) } else { zDir = simd_normalize(zDir) }

        var xDir = (rec.args.count > 2 ? parseRef(rec.args[2]) : nil).flatMap { resolveDirection3D(id: $0, records: records) } ?? SIMD3(1, 0, 0)
        xDir -= zDir * simd_dot(xDir, zDir)
        if simd_length(xDir) < 1e-6 {
            let fallback = abs(zDir.z) < 0.85 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(1, 0, 0)
            xDir = simd_cross(fallback, zDir)
        }
        xDir = simd_normalize(xDir)
        let yDir = simd_normalize(simd_cross(zDir, xDir))

        return simd_float4x4(
            SIMD4(xDir.x, xDir.y, xDir.z, 0),
            SIMD4(yDir.x, yDir.y, yDir.z, 0),
            SIMD4(zDir.x, zDir.y, zDir.z, 0),
            SIMD4(origin.x, origin.y, origin.z, 1)
        )
    }

    private static func resolvePoint3D(id: Int, records: [Int: EntityRecord], unitScale: Float) -> SIMD3<Float>? {
        guard let rec = records[id], rec.type == "IFCCARTESIANPOINT", let first = rec.args.first else { return nil }
        let nums = parseFloatTuple(first)
        guard nums.count >= 2 else { return nil }
        return SIMD3<Float>(nums[0] * unitScale, nums[1] * unitScale, (nums.count >= 3 ? nums[2] : 0) * unitScale)
    }

    private static func resolveDirection3D(id: Int, records: [Int: EntityRecord]) -> SIMD3<Float>? {
        guard let rec = records[id], rec.type == "IFCDIRECTION", let first = rec.args.first else { return nil }
        let nums = parseFloatTuple(first)
        guard nums.count >= 2 else { return nil }
        return SIMD3<Float>(nums[0], nums[1], nums.count >= 3 ? nums[2] : 0)
    }

    // MARK: - Representation Extraction

    private static func extractProductShape(
        repID: Int,
        records: [Int: EntityRecord],
        parentTransform: simd_float4x4,
        unitScale: Float,
        builder: inout MeshBuilder
    ) {
        guard let rep = records[repID] else { return }
        if rep.type == "IFCPRODUCTDEFINITIONSHAPE", rep.args.count >= 3 {
            for rID in parseRefList(rep.args[2]) {
                extractShapeRep(
                    id: rID,
                    records: records,
                    parentTransform: parentTransform,
                    unitScale: unitScale,
                    builder: &builder
                )
            }
        } else if rep.type == "IFCSHAPEREPRESENTATION" {
            extractShapeRep(
                id: repID,
                records: records,
                parentTransform: parentTransform,
                unitScale: unitScale,
                builder: &builder
            )
        }
    }

    private static func extractShapeRep(
        id: Int,
        records: [Int: EntityRecord],
        parentTransform: simd_float4x4,
        unitScale: Float,
        builder: inout MeshBuilder
    ) {
        guard let rep = records[id], rep.args.count >= 4 else { return }
        for itemID in parseRefList(rep.args[3]) {
            guard let item = records[itemID] else { continue }
            switch item.type {
            case "IFCEXTRUDEDAREASOLID":
                triangulateExtrudedSolid(item, records: records, parentTransform: parentTransform, unitScale: unitScale, builder: &builder)
            case "IFCFACETEDBREP":
                triangulateFacetedBrep(item, records: records, parentTransform: parentTransform, unitScale: unitScale, builder: &builder)
            case "IFCTRIANGULATEDFACESET":
                triangulateFaceSet(item, records: records, parentTransform: parentTransform, unitScale: unitScale, builder: &builder)
            default:
                break
            }
        }
    }

    private static func triangulateExtrudedSolid(
        _ item: EntityRecord,
        records: [Int: EntityRecord],
        parentTransform: simd_float4x4,
        unitScale: Float,
        builder: inout MeshBuilder
    ) {
        guard item.args.count >= 4,
              let profileID = parseRef(item.args[0]),
              let dirID = parseRef(item.args[2]),
              let depthRaw = Float(item.args[3].trimmingCharacters(in: .whitespaces)) else {
            return
        }
        let depth = depthRaw * unitScale
        let solidLocal = parseRef(item.args[1]).map {
            resolveAxis2Placement3D(id: $0, records: records, unitScale: unitScale)
        } ?? matrix_identity_float4x4
        let mat = parentTransform * solidLocal

        let dirRaw = resolveDirection3D(id: dirID, records: records) ?? SIMD3<Float>(0, 0, 1)
        let extVec = (simd_length(dirRaw) > 1e-6 ? simd_normalize(dirRaw) : SIMD3(0, 0, 1)) * depth

        let profile2D = extractProfileLoop2D(id: profileID, records: records, unitScale: unitScale)
        guard profile2D.count >= 3 else { return }

        let base = UInt32(builder.vertices.count)
        let n = profile2D.count
        for p in profile2D {
            let v4 = mat * SIMD4<Float>(p.x, p.y, 0, 1)
            builder.vertices.append(SIMD3(v4.x, v4.y, v4.z))
        }
        for p in profile2D {
            let v4 = mat * SIMD4<Float>(p.x + extVec.x, p.y + extVec.y, extVec.z, 1)
            builder.vertices.append(SIMD3(v4.x, v4.y, v4.z))
        }

        // Bottom & top caps (fan triangulation)
        for i in 1 ..< (n - 1) {
            builder.indices.append(contentsOf: [base, base + UInt32(i + 1), base + UInt32(i)])
            builder.indices.append(contentsOf: [base + UInt32(n), base + UInt32(n + i), base + UInt32(n + i + 1)])
        }
        // Side quads
        for i in 0 ..< n {
            let next = (i + 1) % n
            let b0 = base + UInt32(i)
            let b1 = base + UInt32(next)
            let t0 = base + UInt32(n + i)
            let t1 = base + UInt32(n + next)
            builder.indices.append(contentsOf: [b0, b1, t1, b0, t1, t0])
        }
    }

    private static func extractProfileLoop2D(id: Int, records: [Int: EntityRecord], unitScale: Float) -> [SIMD2<Float>] {
        guard let prof = records[id] else { return [] }
        switch prof.type {
        case "IFCRECTANGLEPROFILEDEF":
            guard prof.args.count >= 5,
                  let xDim = Float(prof.args[3].trimmingCharacters(in: .whitespaces)),
                  let yDim = Float(prof.args[4].trimmingCharacters(in: .whitespaces)) else {
                return []
            }
            let hx = xDim * unitScale * 0.5
            let hy = yDim * unitScale * 0.5
            return [SIMD2(-hx, -hy), SIMD2(hx, -hy), SIMD2(hx, hy), SIMD2(-hx, hy)]
        case "IFCCIRCLEPROFILEDEF":
            guard prof.args.count >= 4,
                  let rRaw = Float(prof.args[3].trimmingCharacters(in: .whitespaces)) else {
                return []
            }
            let r = rRaw * unitScale
            let segs = 12
            return (0 ..< segs).map { i in
                let ang = Float(i) * (2.0 * .pi / Float(segs))
                return SIMD2(cos(ang) * r, sin(ang) * r)
            }
        case "IFCARBITRARYCLOSEDPROFILEDEF":
            guard prof.args.count >= 3,
                  let curveID = parseRef(prof.args[2]),
                  let curve = records[curveID],
                  curve.type == "IFCPOLYLINE",
                  let first = curve.args.first else {
                return []
            }
            var pts = parseRefList(first).compactMap { pID -> SIMD2<Float>? in
                guard let p = resolvePoint3D(id: pID, records: records, unitScale: unitScale) else { return nil }
                return SIMD2(p.x, p.y)
            }
            if pts.count >= 2, simd_distance(pts[0], pts[pts.count - 1]) < 1e-4 {
                pts.removeLast()
            }
            return pts
        default:
            return []
        }
    }

    private static func triangulateFacetedBrep(
        _ item: EntityRecord,
        records: [Int: EntityRecord],
        parentTransform: simd_float4x4,
        unitScale: Float,
        builder: inout MeshBuilder
    ) {
        guard let shellID = item.args.first.flatMap(parseRef),
              let shell = records[shellID],
              let faceList = shell.args.first else {
            return
        }
        for faceID in parseRefList(faceList) {
            guard let face = records[faceID], let boundsRaw = face.args.first else { continue }
            for boundID in parseRefList(boundsRaw) {
                guard let bound = records[boundID],
                      let loopID = bound.args.first.flatMap(parseRef),
                      let loop = records[loopID],
                      let ptList = loop.args.first else {
                    continue
                }
                let loopPts = parseRefList(ptList).compactMap { resolvePoint3D(id: $0, records: records, unitScale: unitScale) }
                guard loopPts.count >= 3 else { continue }
                let base = UInt32(builder.vertices.count)
                for p in loopPts {
                    let wp = parentTransform * SIMD4<Float>(p.x, p.y, p.z, 1)
                    builder.vertices.append(SIMD3(wp.x, wp.y, wp.z))
                }
                for i in 1 ..< (loopPts.count - 1) {
                    builder.indices.append(contentsOf: [base, base + UInt32(i), base + UInt32(i + 1)])
                }
            }
        }
    }

    private static func triangulateFaceSet(
        _ item: EntityRecord,
        records: [Int: EntityRecord],
        parentTransform: simd_float4x4,
        unitScale: Float,
        builder: inout MeshBuilder
    ) {
        guard item.args.count >= 4,
              let coordID = parseRef(item.args[0]),
              let coordRec = records[coordID],
              let ptsRaw = coordRec.args.first else {
            return
        }
        let base = UInt32(builder.vertices.count)
        let parsedVerts = parseNestedFloatTuples(ptsRaw)
        for t in parsedVerts where t.count >= 3 {
            let wp = parentTransform * SIMD4<Float>(t[0] * unitScale, t[1] * unitScale, t[2] * unitScale, 1)
            builder.vertices.append(SIMD3(wp.x, wp.y, wp.z))
        }
        let faceTuples = parseNestedIntTuples(item.args[3])
        for f in faceTuples where f.count >= 3 {
            builder.indices.append(base + UInt32(f[0] - 1))
            builder.indices.append(base + UInt32(f[1] - 1))
            builder.indices.append(base + UInt32(f[2] - 1))
        }
    }

    // MARK: - STEP Token Helpers

    private static func parseRef(_ token: String) -> Int? {
        let t = token.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("#") else { return nil }
        return Int(t.dropFirst())
    }

    private static func parseRefList(_ token: String) -> [Int] {
        let trimmed = token.trimmingCharacters(in: CharacterSet(charactersIn: "() "))
        return trimmed.components(separatedBy: ",").compactMap(parseRef)
    }

    private static func parseFloatTuple(_ token: String) -> [Float] {
        let trimmed = token.trimmingCharacters(in: CharacterSet(charactersIn: "() "))
        return trimmed.components(separatedBy: ",").compactMap { Float($0.trimmingCharacters(in: .whitespaces)) }
    }

    private static func parseNestedFloatTuples(_ token: String) -> [[Float]] {
        extractInnerTuples(token).map(parseFloatTuple)
    }

    private static func parseNestedIntTuples(_ token: String) -> [[Int]] {
        extractInnerTuples(token).map { raw in
            raw.components(separatedBy: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        }
    }

    private static func extractInnerTuples(_ raw: String) -> [String] {
        var tuples: [String] = []
        var buf = ""
        var depth = 0
        for ch in raw {
            if ch == "(" {
                depth += 1
                if depth == 2 { buf = "" }
            } else if ch == ")" {
                if depth == 2 { tuples.append(buf) }
                depth = max(0, depth - 1)
            } else if depth == 2 {
                buf.append(ch)
            }
        }
        return tuples
    }

    private static func unquote(_ token: String) -> String {
        let t = token.trimmingCharacters(in: .whitespaces)
        guard t != "$", t.count >= 2, t.hasPrefix("'"), t.hasSuffix("'") else { return "" }
        return String(t.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
    }

    private static func canonicalEntityName(_ upper: String) -> String {
        switch upper {
        case "IFCWALL", "IFCWALLSTANDARDCASE": "IfcWall"
        case "IFCSLAB": "IfcSlab"
        case "IFCCOVERING": "IfcCovering"
        case "IFCDOOR": "IfcDoor"
        case "IFCWINDOW": "IfcWindow"
        case "IFCCOLUMN": "IfcColumn"
        case "IFCBEAM": "IfcBeam"
        case "IFCMEMBER": "IfcMember"
        case "IFCSTAIR": "IfcStair"
        case "IFCSTAIRFLIGHT": "IfcStairFlight"
        case "IFCFURNISHINGELEMENT": "IfcFurnishingElement"
        case "IFCFURNITURE": "IfcFurniture"
        case "IFCPIPESEGMENT": "IfcPipeSegment"
        case "IFCDUCTSEGMENT": "IfcDuctSegment"
        case "IFCCABLECARRIERSEGMENT": "IfcCableCarrierSegment"
        case "IFCPLATE": "IfcPlate"
        case "IFCROOF": "IfcRoof"
        case "IFCRAILING": "IfcRailing"
        default: "IfcBuildingElementProxy"
        }
    }
}
