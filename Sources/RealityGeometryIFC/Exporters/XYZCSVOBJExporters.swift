import Foundation
import RealityGeometryCore

public enum XYZCSVExporter {
    public static func encode(points: [PointVertex], labels: [UInt8]? = nil, asCSV: Bool) -> Data {
        var text = String()
        text.reserveCapacity(points.count * 46)
        if asCSV {
            text.append("x,y,z,r,g,b,confidence,classification\n")
            for (idx, p) in points.enumerated() {
                let rawClass = (labels != nil && idx < labels!.count) ? labels![idx] : 0
                let lasCode = (SemanticClass(rawValue: rawClass) ?? .unclassified).lasCode
                text.append(String(format: "%.5f,%.5f,%.5f,%u,%u,%u,%u,%u\n", p.x, p.y, p.z, p.r, p.g, p.b, p.confidence, lasCode))
            }
        } else {
            for p in points {
                text.append(String(format: "%.5f %.5f %.5f %u %u %u %u\n", p.x, p.y, p.z, p.r, p.g, p.b, p.confidence))
            }
        }
        return Data(text.utf8)
    }
}

public enum OBJExporter {
    public static func encode(points: [PointVertex], metadata: ScanMetadata) -> Data {
        var text = String()
        text.reserveCapacity(points.count * 52)
        text.append("# PointCloudScanner Wavefront OBJ\n")
        text.append("# Scan: \(metadata.name)\n")
        text.append("# Points: \(points.count)\n")
        text.append("# Coordinate System: \(metadata.coordinateSystem)\n")

        let inv255: Float = 1.0 / 255.0
        for p in points {
            let rf = Float(p.r) * inv255
            let gf = Float(p.g) * inv255
            let bf = Float(p.b) * inv255
            text.append(String(format: "v %.5f %.5f %.5f %.4f %.4f %.4f\n", p.x, p.y, p.z, rf, gf, bf))
        }
        return Data(text.utf8)
    }

    public static func encodeMesh(
        _ mesh: ReconstructedMesh,
        metadata: ScanMetadata,
        materialLibraryName: String? = nil
    ) -> Data {
        var text = String()
        text.reserveCapacity(mesh.vertices.count * 64 + mesh.triangleCount * 32)
        text.append("# PointCloudScanner Wavefront OBJ (Mesh)\n")
        text.append("# Scan: \(metadata.name)\n")
        text.append("# Vertices: \(mesh.vertices.count)  Triangles: \(mesh.triangleCount)\n")
        text.append("# Coordinate System: \(metadata.coordinateSystem)\n")
        if let mtl = materialLibraryName {
            text.append("mtllib \(mtl)\n")
            text.append("usemtl ScanMaterial\n")
        }

        let inv255: Float = 1.0 / 255.0
        for v in mesh.vertices {
            text.append(String(
                format: "v %.5f %.5f %.5f %.4f %.4f %.4f\n",
                v.positionX, v.positionY, v.positionZ,
                Float(v.r) * inv255, Float(v.g) * inv255, Float(v.b) * inv255
            ))
        }
        if mesh.hasUVTexture {
            for v in mesh.vertices {
                text.append(String(format: "vt %.5f %.5f\n", v.u, v.v))
            }
        }
        for v in mesh.vertices {
            text.append(String(format: "vn %.4f %.4f %.4f\n", v.normalX, v.normalY, v.normalZ))
        }
        for t in 0 ..< mesh.triangleCount {
            let b = t * 3
            let i0 = mesh.indices[b] + 1
            let i1 = mesh.indices[b + 1] + 1
            let i2 = mesh.indices[b + 2] + 1
            if mesh.hasUVTexture {
                text.append("f \(i0)/\(i0)/\(i0) \(i1)/\(i1)/\(i1) \(i2)/\(i2)/\(i2)\n")
            } else {
                text.append("f \(i0)//\(i0) \(i1)//\(i1) \(i2)//\(i2)\n")
            }
        }
        return Data(text.utf8)
    }

    public static func encodeMTL(textureFilename: String) -> Data {
        let mtl = """
        newmtl ScanMaterial
        Ka 1.000 1.000 1.000
        Kd 1.000 1.000 1.000
        Ks 0.050 0.050 0.050
        Ns 10.0
        illum 2
        map_Kd \(textureFilename)
        """
        return Data(mtl.utf8)
    }
}
