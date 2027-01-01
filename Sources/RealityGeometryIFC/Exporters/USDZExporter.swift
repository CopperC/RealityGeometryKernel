import Foundation
import RealityGeometryCore

/// Pure Swift USDZ (64-byte aligned uncompressed ZIP archive containing `UsdGeomPoints` or textured `UsdGeomMesh`).
public enum USDZExporter {
    public static func encode(points: [PointVertex], metadata: ScanMetadata) -> Data {
        let usdaData = buildUSDA(points: points, metadata: metadata)
        return buildAlignedUSDZArchive(entries: [("scene.usda", usdaData)])
    }

    public static func encodeMesh(
        _ mesh: ReconstructedMesh,
        metadata: ScanMetadata,
        textureJPEGData: Data? = nil
    ) -> Data {
        let useTexture = (textureJPEGData != nil && mesh.hasUVTexture)
        let usdaData = buildMeshUSDA(mesh: mesh, metadata: metadata, textured: useTexture)
        var entries: [(String, Data)] = [("scene.usda", usdaData)]
        if useTexture, let tex = textureJPEGData {
            entries.append(("mesh_texture.jpg", tex))
        }
        return buildAlignedUSDZArchive(entries: entries)
    }

    private static func buildMeshUSDA(mesh: ReconstructedMesh, metadata: ScanMetadata, textured: Bool) -> Data {
        let b = mesh.bounds
        let inv255: Float = 1.0 / 255.0

        var pts = String()
        var norms = String()
        var cols = String()
        var sts = String()
        pts.reserveCapacity(mesh.vertices.count * 24)
        norms.reserveCapacity(mesh.vertices.count * 22)
        cols.reserveCapacity(mesh.vertices.count * 20)
        if textured { sts.reserveCapacity(mesh.vertices.count * 16) }

        for (i, v) in mesh.vertices.enumerated() {
            if i > 0 {
                pts.append(", "); norms.append(", "); cols.append(", ")
                if textured { sts.append(", ") }
            }
            pts.append(String(format: "(%.4f, %.4f, %.4f)", v.positionX, v.positionY, v.positionZ))
            norms.append(String(format: "(%.3f, %.3f, %.3f)", v.normalX, v.normalY, v.normalZ))
            cols.append(String(format: "(%.3f, %.3f, %.3f)", Float(v.r) * inv255, Float(v.g) * inv255, Float(v.b) * inv255))
            if textured {
                sts.append(String(format: "(%.4f, %.4f)", v.u, v.v))
            }
        }

        let faceCounts = Array(repeating: "3", count: mesh.triangleCount).joined(separator: ", ")
        let faceIndices = mesh.indices.map(String.init).joined(separator: ", ")

        let matBlock = textured ? """

            rel material:binding = </ScanRoot/ScanMaterial>

            def Material "ScanMaterial"
            {
                token outputs:surface.connect = </ScanRoot/ScanMaterial/PreviewSurface.outputs:surface>
                def Shader "PreviewSurface"
                {
                    uniform token info:id = "UsdPreviewSurface"
                    color3f inputs:diffuseColor.connect = </ScanRoot/ScanMaterial/DiffuseTexture.outputs:rgb>
                    float inputs:roughness = 0.85
                    token outputs:surface
                }
                def Shader "DiffuseTexture"
                {
                    uniform token info:id = "UsdUVTexture"
                    asset inputs:file = @mesh_texture.jpg@
                    float2 inputs:st.connect = </ScanRoot/ScanMaterial/TexCoordReader.outputs:result>
                    float3 outputs:rgb
                }
                def Shader "TexCoordReader"
                {
                    uniform token info:id = "UsdPrimvarReader_float2"
                    token inputs:varname = "st"
                    float2 outputs:result
                }
            }
        """ : ""

        let stAttr = textured ? "\n        texCoord2f[] primvars:st = [\(sts)] (interpolation = \"vertex\")" : ""

        let usda = """
        #usda 1.0
        (
            defaultPrim = "ScanRoot"
            metersPerUnit = 1
            upAxis = "Y"
        )

        def Xform "ScanRoot"
        {
            def Mesh "ScanMesh"
            {
                float3[] extent = [(\(b.minX), \(b.minY), \(b.minZ)), (\(b.maxX), \(b.maxY), \(b.maxZ))]
                int[] faceVertexCounts = [\(faceCounts)]
                int[] faceVertexIndices = [\(faceIndices)]
                point3f[] points = [\(pts)]
                normal3f[] normals = [\(norms)] (interpolation = "vertex")
                color3f[] primvars:displayColor = [\(cols)] (interpolation = "vertex")\(stAttr)\(matBlock)
            }
        }
        """
        return Data(usda.utf8)
    }

    private static func buildUSDA(points: [PointVertex], metadata: ScanMetadata) -> Data {
        let bounds = BoundingBox3D.compute(from: points)
        let inv255: Float = 1.0 / 255.0

        var positions = String()
        var colors = String()
        positions.reserveCapacity(points.count * 26)
        colors.reserveCapacity(points.count * 24)

        for (idx, p) in points.enumerated() {
            if idx > 0 {
                positions.append(", ")
                colors.append(", ")
            }
            positions.append(String(format: "(%.4f, %.4f, %.4f)", p.x, p.y, p.z))
            colors.append(String(format: "(%.3f, %.3f, %.3f)", Float(p.r) * inv255, Float(p.g) * inv255, Float(p.b) * inv255))
        }

        let widthVal = max(0.015, metadata.voxelSizeMeters * 0.9)
        let usda = """
        #usda 1.0
        (
            defaultPrim = "PointCloudRoot"
            metersPerUnit = 1
            upAxis = "Y"
        )

        def Xform "PointCloudRoot"
        {
            def Points "ScanPoints"
            {
                float3[] extent = [(\(bounds.minX), \(bounds.minY), \(bounds.minZ)), (\(bounds.maxX), \(bounds.maxY), \(bounds.maxZ))]
                point3f[] points = [\(positions)]
                color3f[] primvars:displayColor = [\(colors)] (
                    interpolation = "vertex"
                )
                float[] widths = [\(widthVal)] (
                    interpolation = "constant"
                )
            }
        }
        """
        return Data(usda.utf8)
    }

    /// Creates a spec-compliant uncompressed ZIP archive with 64-byte aligned payload offsets for USDZ.
    private static func buildAlignedUSDZArchive(entries: [(name: String, payload: Data)]) -> Data {
        var archive = Data()
        archive.reserveCapacity(entries.reduce(256) { $0 + $1.payload.count + 128 })

        func appendUInt16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { archive.append(contentsOf: $0) }
        }
        func appendUInt32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { archive.append(contentsOf: $0) }
        }

        struct CentralRecord {
            let nameBytes: Data
            let crc: UInt32
            let size: UInt32
            let localOffset: UInt32
        }
        var records: [CentralRecord] = []

        for entry in entries {
            let nameBytes = Data(entry.name.utf8)
            let crc = crc32IEEE(entry.payload)
            let size = UInt32(entry.payload.count)
            let localOffset = UInt32(archive.count)

            let baseEnd = archive.count + 30 + nameBytes.count
            let remainder = baseEnd % 64
            let extraLen = remainder == 0 ? 0 : (64 - remainder)
            let extraField = Data(count: extraLen)

            // Local File Header
            appendUInt32(0x0403_4B50)
            appendUInt16(20) // version needed
            appendUInt16(0) // flags
            appendUInt16(0) // compression: STORE (0)
            appendUInt16(0) // mod time
            appendUInt16(0) // mod date
            appendUInt32(crc)
            appendUInt32(size)
            appendUInt32(size)
            appendUInt16(UInt16(nameBytes.count))
            appendUInt16(UInt16(extraLen))
            archive.append(nameBytes)
            archive.append(extraField)
            archive.append(entry.payload)

            records.append(CentralRecord(nameBytes: nameBytes, crc: crc, size: size, localOffset: localOffset))
        }

        let centralDirOffset = UInt32(archive.count)
        for rec in records {
            appendUInt32(0x0201_4B50)
            appendUInt16(20)
            appendUInt16(20)
            appendUInt16(0)
            appendUInt16(0)
            appendUInt16(0)
            appendUInt16(0)
            appendUInt32(rec.crc)
            appendUInt32(rec.size)
            appendUInt32(rec.size)
            appendUInt16(UInt16(rec.nameBytes.count))
            appendUInt16(0)
            appendUInt16(0)
            appendUInt16(0)
            appendUInt16(0)
            appendUInt32(0)
            appendUInt32(rec.localOffset)
            archive.append(rec.nameBytes)
        }

        let centralDirSize = UInt32(archive.count) - centralDirOffset
        let count16 = UInt16(records.count)

        appendUInt32(0x0605_4B50)
        appendUInt16(0)
        appendUInt16(0)
        appendUInt16(count16)
        appendUInt16(count16)
        appendUInt32(centralDirSize)
        appendUInt32(centralDirOffset)
        appendUInt16(0)

        return archive
    }

    private static func crc32IEEE(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0 ..< 8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0xEDB8_8320
                } else {
                    crc >>= 1
                }
            }
        }
        return ~crc
    }
}
