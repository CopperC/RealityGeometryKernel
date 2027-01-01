import CryptoKit
import Foundation
import RealityGeometryCore
import UniformTypeIdentifiers

public enum ExportFormat: String, CaseIterable, Identifiable, Codable, Sendable {
    case plyBinary
    case plyASCII
    case las
    case e57
    case usdz
    case obj
    case xyz
    case csv
    case ifc
    case step

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .plyBinary: "PLY (Binary)"
        case .plyASCII: "PLY (ASCII)"
        case .las: "LAS 1.4 (GIS / Surveying)"
        case .e57: "E57 (ASTM BIM / CAD)"
        case .usdz: "USDZ (Apple Quick Look)"
        case .obj: "OBJ (Vertex Colored)"
        case .xyz: "XYZ (Space Delimited)"
        case .csv: "CSV (Tabular)"
        case .ifc: "IFC4 BIM (Revit / Forma / Civil 3D)"
        case .step: "STEP AP242 CAD (Fusion / Inventor)"
        }
    }

    public var fileExtension: String {
        switch self {
        case .plyBinary, .plyASCII: "ply"
        case .las: "las"
        case .e57: "e57"
        case .usdz: "usdz"
        case .obj: "obj"
        case .xyz: "xyz"
        case .csv: "csv"
        case .ifc: "ifc"
        case .step: "stp"
        }
    }

    public var mimeType: String {
        switch self {
        case .plyBinary, .plyASCII: "application/octet-stream"
        case .las: "application/vnd.las"
        case .e57: "model/e57"
        case .usdz: "model/vnd.usdz+zip"
        case .obj: "model/obj"
        case .xyz: "text/plain"
        case .csv: "text/csv"
        case .ifc: "application/x-step"
        case .step: "application/step"
        }
    }

    public var utType: UTType {
        switch self {
        case .usdz: .usdz
        case .csv: .commaSeparatedText
        case .xyz: .plainText
        default: UTType(filenameExtension: fileExtension) ?? .data
        }
    }

    public var shortDescription: String {
        switch self {
        case .plyBinary: "Compact standard for CloudCompare, MeshLab, Blender & Open3D"
        case .plyASCII: "Human-readable PLY text format with RGB & confidence"
        case .las: "LAS 1.4 PDRF 7 with millimeter precision & 16-bit RGB"
        case .e57: "ASTM E2807 XML + CRC32C binary pages for Revit / ReCap"
        case .usdz: "64-byte aligned USD archive with UsdGeomPoints for iOS"
        case .obj: "Wavefront OBJ vertices with normalized RGB colors"
        case .xyz: "Raw x y z r g b confidence text for scripts & pipelines"
        case .csv: "Comma-separated spreadsheet & data science format"
        case .ifc: "ISO 10303-21 IFC4 model with WKT2, Forma context, voids & Psets"
        case .step: "ISO 10303-21 STEP AP242 B-Rep assembly for Fusion / Inventor"
        }
    }
}

public struct ExportResult: Identifiable, Sendable {
    public let id = UUID()
    public let format: ExportFormat
    public let fileURL: URL
    public let byteCount: Int
    public let pointCount: Int
    public let sha256Hex: String

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
    }
}

public enum PointCloudExportError: Error, LocalizedError, Sendable {
    case emptyPointCloud

    public var errorDescription: String? {
        switch self {
        case .emptyPointCloud:
            "Cannot export an empty point cloud."
        }
    }
}

public struct MeshExportPayload: Sendable {
    public let mesh: ReconstructedMesh
    public let textureJPEGData: Data?

    public init(mesh: ReconstructedMesh, textureJPEGData: Data? = nil) {
        self.mesh = mesh
        self.textureJPEGData = textureJPEGData
    }
}

public enum PointCloudExportService {
    public static func export(
        points: [PointVertex],
        labels: [UInt8]? = nil,
        metadata: ScanMetadata,
        format: ExportFormat,
        directory: URL? = nil
    ) throws -> ExportResult {
        try export(
            points: points,
            labels: labels,
            metadata: metadata,
            format: format,
            target: (directory: directory, meshPayload: nil)
        )
    }

    public static func exportWithMesh(
        points: [PointVertex],
        metadata: ScanMetadata,
        format: ExportFormat,
        directory: URL? = nil,
        meshPayload: MeshExportPayload?
    ) throws -> ExportResult {
        try export(
            points: points,
            labels: nil,
            metadata: metadata,
            format: format,
            target: (directory: directory, meshPayload: meshPayload)
        )
    }

    private static func export(
        points: [PointVertex],
        labels: [UInt8]?,
        metadata: ScanMetadata,
        format: ExportFormat,
        target: (directory: URL?, meshPayload: MeshExportPayload?)
    ) throws -> ExportResult {
        let directory = target.directory
        let meshPayload = target.meshPayload
        guard !points.isEmpty || (meshPayload != nil && !(meshPayload?.mesh.isEmpty ?? true)) else {
            throw PointCloudExportError.emptyPointCloud
        }

        let targetDir: URL = if let directory {
            directory
        } else {
            FileManager.default.temporaryDirectory
                .appendingPathComponent("PointCloudExports", isDirectory: true)
        }
        try FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)

        let sanitizedName = metadata.name
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        let baseName = sanitizedName.isEmpty ? "scan" : sanitizedName
        let suffix = format == .plyASCII ? "_ascii" : ""
        let fileURL = targetDir.appendingPathComponent("\(baseName)\(suffix).\(format.fileExtension)")

        let data: Data
        switch format {
        case .plyBinary:
            data = PLYExporter.encode(points: points, labels: labels, binary: true)
        case .plyASCII:
            data = PLYExporter.encode(points: points, labels: labels, binary: false)
        case .las:
            data = LASExporter.encode(points: points, labels: labels, spatialReference: metadata.spatialReference)
        case .e57:
            data = E57Exporter.encode(points: points, metadata: metadata)
        case .usdz:
            if let mp = meshPayload, !mp.mesh.isEmpty {
                data = USDZExporter.encodeMesh(mp.mesh, metadata: metadata, textureJPEGData: mp.textureJPEGData)
            } else {
                data = USDZExporter.encode(points: points, metadata: metadata)
            }
        case .obj:
            if let mp = meshPayload, !mp.mesh.isEmpty {
                if let tex = mp.textureJPEGData, mp.mesh.hasUVTexture {
                    let texName = "\(baseName)_texture.jpg"
                    let mtlName = "\(baseName).mtl"
                    try tex.write(to: targetDir.appendingPathComponent(texName), options: .atomic)
                    try OBJExporter.encodeMTL(textureFilename: texName).write(to: targetDir.appendingPathComponent(mtlName), options: .atomic)
                    data = OBJExporter.encodeMesh(mp.mesh, metadata: metadata, materialLibraryName: mtlName)
                } else {
                    data = OBJExporter.encodeMesh(mp.mesh, metadata: metadata)
                }
            } else {
                data = OBJExporter.encode(points: points, metadata: metadata)
            }
        case .xyz:
            data = XYZCSVExporter.encode(points: points, labels: labels, asCSV: false)
        case .csv:
            data = XYZCSVExporter.encode(points: points, labels: labels, asCSV: true)
        case .ifc:
            data = IFC4Exporter.encode(context: BIMExportContext(metadata: metadata))
        case .step:
            data = STEPAP242Exporter.encode(context: BIMExportContext(metadata: metadata))
        }

        try data.write(to: fileURL, options: .atomic)
        let digest = SHA256.hash(data: data)
        let sha256Hex = digest.map { String(format: "%02x", $0) }.joined()

        return ExportResult(
            format: format,
            fileURL: fileURL,
            byteCount: data.count,
            pointCount: points.count,
            sha256Hex: sha256Hex
        )
    }

    /// Exports unified ISO 10303-21 IFC4 (`.ifc`) or STEP AP242 (`.stp`) parametric BIM/CAD assembly files.
    public static func exportBIM(
        context: BIMExportContext,
        format: ExportFormat,
        directory: URL? = nil
    ) throws -> ExportResult {
        let targetDir: URL = if let directory {
            directory
        } else {
            FileManager.default.temporaryDirectory
                .appendingPathComponent("PointCloudExports", isDirectory: true)
        }
        try FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)

        let sanitizedName = context.metadata.name
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        let baseName = sanitizedName.isEmpty ? "scan" : sanitizedName
        let fileURL = targetDir.appendingPathComponent("\(baseName).\(format.fileExtension)")

        let data: Data = switch format {
        case .step:
            STEPAP242Exporter.encode(context: context)
        default:
            IFC4Exporter.encode(context: context)
        }

        try data.write(to: fileURL, options: .atomic)
        let sha256Hex = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return ExportResult(
            format: format,
            fileURL: fileURL,
            byteCount: data.count,
            pointCount: context.metadata.editedPointCount,
            sha256Hex: sha256Hex
        )
    }
}
