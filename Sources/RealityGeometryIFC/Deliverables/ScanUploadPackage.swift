import CryptoKit
import Foundation
import RealityGeometryCore

public struct UploadArtifactManifest: Codable, Equatable, Sendable {
    public let format: String
    public let filename: String
    public let mimeType: String
    public let byteCount: Int
    public let sha256Hex: String

    public init(format: ExportFormat, filename: String, mimeType: String, byteCount: Int, sha256Hex: String) {
        self.format = format.rawValue
        self.filename = filename
        self.mimeType = mimeType
        self.byteCount = byteCount
        self.sha256Hex = sha256Hex
    }

    public init(rawFormat: String, filename: String, mimeType: String, byteCount: Int, sha256Hex: String) {
        format = rawFormat
        self.filename = filename
        self.mimeType = mimeType
        self.byteCount = byteCount
        self.sha256Hex = sha256Hex
    }
}

public struct ScanUploadManifest: Codable, Equatable, Sendable {
    public let schemaVersion: String
    public let scanID: UUID
    public let scanName: String
    public let createdAt: Date
    public let deviceModel: String
    public let isSimulated: Bool
    public let coordinateSystem: String
    public let spatialReference: SpatialReferenceSystem
    public let lmvRefPointTransform: [Double]
    public let arkitToTargetTransform: [Double]
    public let voxelSizeMeters: Float
    public let pointCount: Int
    public let bounds: BoundingBox3D
    public let jobsite: JobsiteMetadata
    public let captureQuality: CaptureQualitySummary?
    public let measurements: [Measurement3D]
    public let groups: [PointGroup]
    public let relationships: [SpatialRelationship]
    public let structuralEdges: [StructuralEdge3D]
    public let structuralCorners: [StructuralCorner3D]
    public let wallOpenings: [WallOpening3D]
    public let mepRuns: [MEPRunPrimitive3D]
    public let mepBanks: [MEPBank3D]
    public let penetrations: [Penetration3D]
    public let keyframes: [PosedKeyframe]
    public let topologySummary: SceneTopologySummary?
    public let artifacts: [UploadArtifactManifest]
}

public struct ScanUploadPackage: Sendable {
    public let packageDirectory: URL
    public let manifestURL: URL
    public let manifest: ScanUploadManifest
    public let artifactURLs: [URL]

    public var totalByteCount: Int {
        manifest.artifacts.reduce(0) { $0 + $1.byteCount }
    }

    public struct PackageInput: Sendable {
        public let scanMetadata: ScanMetadata
        public let points: [PointVertex]
        public let labels: [UInt8]?
        public let measurements: [Measurement3D]
        public let groups: [PointGroup]
        public let wallOpenings: [WallOpening3D]
        public let mepRuns: [MEPRunPrimitive3D]
        public let keyframes: [PosedKeyframe]
        public let keyframeDirectoryURL: URL?
        public let topologyGraph: SceneTopologyGraph?
        public let mesh: ReconstructedMesh?
        public let meshTextureJPEG: Data?
        public let roomPlanPriors: [RoomPlanPriorObject]
        public let formats: [ExportFormat]
        public let stagingRoot: URL?

        public init(
            scanMetadata: ScanMetadata,
            points: [PointVertex],
            labels: [UInt8]? = nil,
            measurements: [Measurement3D] = [],
            groups: [PointGroup] = [],
            wallOpenings: [WallOpening3D] = [],
            mepRuns: [MEPRunPrimitive3D] = [],
            keyframes: [PosedKeyframe] = [],
            keyframeDirectoryURL: URL? = nil,
            topologyGraph: SceneTopologyGraph? = nil,
            mesh: ReconstructedMesh? = nil,
            meshTextureJPEG: Data? = nil,
            roomPlanPriors: [RoomPlanPriorObject] = [],
            formats: [ExportFormat],
            stagingRoot: URL? = nil
        ) {
            self.scanMetadata = scanMetadata
            self.points = points
            self.labels = labels
            self.measurements = measurements
            self.groups = groups
            self.wallOpenings = wallOpenings
            self.mepRuns = mepRuns
            self.keyframes = keyframes
            self.keyframeDirectoryURL = keyframeDirectoryURL
            self.topologyGraph = topologyGraph
            self.mesh = mesh
            self.meshTextureJPEG = meshTextureJPEG
            self.roomPlanPriors = roomPlanPriors
            self.formats = formats
            self.stagingRoot = stagingRoot
        }

        public func withKeyframeDirectoryURL(_ url: URL?) -> PackageInput {
            PackageInput(
                scanMetadata: scanMetadata,
                points: points,
                labels: labels,
                measurements: measurements,
                groups: groups,
                wallOpenings: wallOpenings,
                mepRuns: mepRuns,
                keyframes: keyframes,
                keyframeDirectoryURL: url,
                topologyGraph: topologyGraph,
                mesh: mesh,
                meshTextureJPEG: meshTextureJPEG,
                roomPlanPriors: roomPlanPriors,
                formats: formats,
                stagingRoot: stagingRoot
            )
        }
    }

    public static func build(input: PackageInput) throws -> ScanUploadPackage {
        let scanMetadata = input.scanMetadata
        let root: URL = if let stagingRoot = input.stagingRoot {
            stagingRoot
        } else {
            FileManager.default.temporaryDirectory
                .appendingPathComponent("ScanUploadStaging", isDirectory: true)
        }
        let packageDir = root.appendingPathComponent("\(scanMetadata.id.uuidString)-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: packageDir, withIntermediateDirectories: true)

        let bounds = BoundingBox3D.compute(from: input.points)
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: input.groups, fallbackMinY: bounds.minY)
        let edges = StructuralIntersectionEngine.computeEdges(from: input.groups)
        let corners = StructuralIntersectionEngine.computeCorners(from: input.groups, floorElevationY: floorY)
        let banks = MEPPrimitiveEngine.detectParallelBanks(from: input.mepRuns)
        let penetrations = MEPPrimitiveEngine.detectPenetrations(
            runs: input.mepRuns,
            hostGroups: input.groups,
            floorElevationY: floorY
        )

        let bimContext = BIMExportContext(
            metadata: scanMetadata,
            groups: input.groups,
            openings: input.wallOpenings,
            mepRuns: input.mepRuns,
            penetrations: penetrations
        )

        let chosenFormats = input.formats.isEmpty ? [.plyBinary] : input.formats
        var artifactManifests: [UploadArtifactManifest] = []
        var artifactURLs: [URL] = []

        for format in chosenFormats {
            let exported: ExportResult = if format == .ifc || format == .step {
                try PointCloudExportService.exportBIM(
                    context: bimContext,
                    format: format,
                    directory: packageDir
                )
            } else if format == .obj || format == .usdz, let mesh = input.mesh, !mesh.isEmpty {
                try PointCloudExportService.exportWithMesh(
                    points: input.points,
                    metadata: scanMetadata,
                    format: format,
                    directory: packageDir,
                    meshPayload: MeshExportPayload(mesh: mesh, textureJPEGData: input.meshTextureJPEG)
                )
            } else {
                try PointCloudExportService.export(
                    points: input.points,
                    labels: input.labels,
                    metadata: scanMetadata,
                    format: format,
                    directory: packageDir
                )
            }
            artifactURLs.append(exported.fileURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    format: format,
                    filename: exported.fileURL.lastPathComponent,
                    mimeType: format.mimeType,
                    byteCount: exported.byteCount,
                    sha256Hex: exported.sha256Hex
                )
            )
        }

        // Copy posed keyframe JPEGs into staging package with SHA-256 verification
        if let kfDir = input.keyframeDirectoryURL {
            for kf in input.keyframes {
                let srcURL = kfDir.appendingPathComponent(kf.filename)
                guard FileManager.default.fileExists(atPath: srcURL.path) else { continue }
                let dstURL = packageDir.appendingPathComponent(kf.filename)
                if FileManager.default.fileExists(atPath: dstURL.path) {
                    try FileManager.default.removeItem(at: dstURL)
                }
                try FileManager.default.copyItem(at: srcURL, to: dstURL)
                let data = try Data(contentsOf: dstURL)
                let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                let ext = (kf.filename as NSString).pathExtension.lowercased()
                let isHEIC = ext == "heic" || ext == "heif"
                artifactURLs.append(dstURL)
                artifactManifests.append(
                    UploadArtifactManifest(
                        rawFormat: isHEIC ? "keyframe_heic" : "keyframe_jpeg",
                        filename: kf.filename,
                        mimeType: isHEIC ? "image/heic" : "image/jpeg",
                        byteCount: data.count,
                        sha256Hex: sha
                    )
                )
            }
        }

        // Emit standalone `crs.wkt2` sidecar artifact with verified SHA-256 for Forma Data Management / APS
        let wktData = Data(scanMetadata.spatialReference.wkt2.utf8)
        let wktURL = packageDir.appendingPathComponent("crs.wkt2")
        try wktData.write(to: wktURL, options: .atomic)
        let wktSHA = SHA256.hash(data: wktData).map { String(format: "%02x", $0) }.joined()
        artifactURLs.append(wktURL)
        artifactManifests.append(
            UploadArtifactManifest(
                rawFormat: "wkt2",
                filename: "crs.wkt2",
                mimeType: "text/plain",
                byteCount: wktData.count,
                sha256Hex: wktSHA
            )
        )

        // Emit compact holistic `topology.json` sidecar artifact when available
        let manifestEncoder = JSONEncoder()
        manifestEncoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        manifestEncoder.dateEncodingStrategy = .iso8601
        if let topo = input.topologyGraph {
            let topoData = try manifestEncoder.encode(topo)
            let topoURL = packageDir.appendingPathComponent("topology.json")
            try topoData.write(to: topoURL, options: .atomic)
            let topoSHA = SHA256.hash(data: topoData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(topoURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "scene_topology_json",
                    filename: "topology.json",
                    mimeType: "application/json",
                    byteCount: topoData.count,
                    sha256Hex: topoSHA
                )
            )
        }

        // Emit optional reconstructed mesh (`mesh.bin`), texture atlas, and RoomPlan priors
        if let mesh = input.mesh, !mesh.isEmpty {
            let meshURL = packageDir.appendingPathComponent("mesh.bin")
            try BinaryMeshIO.write(mesh, to: meshURL)
            let meshData = try Data(contentsOf: meshURL)
            let meshSHA = SHA256.hash(data: meshData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(meshURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "scene_mesh_bin",
                    filename: "mesh.bin",
                    mimeType: "application/octet-stream",
                    byteCount: meshData.count,
                    sha256Hex: meshSHA
                )
            )
        }
        if let texData = input.meshTextureJPEG {
            let texURL = packageDir.appendingPathComponent("mesh_texture.jpg")
            try texData.write(to: texURL, options: .atomic)
            let texSHA = SHA256.hash(data: texData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(texURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "mesh_texture_jpeg",
                    filename: "mesh_texture.jpg",
                    mimeType: "image/jpeg",
                    byteCount: texData.count,
                    sha256Hex: texSHA
                )
            )
        }
        if !input.roomPlanPriors.isEmpty {
            let rpData = try manifestEncoder.encode(input.roomPlanPriors)
            let rpURL = packageDir.appendingPathComponent("roomplan_priors.json")
            try rpData.write(to: rpURL, options: .atomic)
            let rpSHA = SHA256.hash(data: rpData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(rpURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "roomplan_priors_json",
                    filename: "roomplan_priors.json",
                    mimeType: "application/json",
                    byteCount: rpData.count,
                    sha256Hex: rpSHA
                )
            )
        }

        let inferredRelationships = SpatialRelationshipEngine.inferRelationships(
            between: input.groups,
            mepRuns: input.mepRuns,
            banks: banks,
            penetrations: penetrations
        )

        let manifest = ScanUploadManifest(
            schemaVersion: "1.6",
            scanID: scanMetadata.id,
            scanName: scanMetadata.name,
            createdAt: scanMetadata.createdAt,
            deviceModel: scanMetadata.deviceModel,
            isSimulated: scanMetadata.isSimulated,
            coordinateSystem: scanMetadata.coordinateSystem,
            spatialReference: scanMetadata.spatialReference,
            lmvRefPointTransform: scanMetadata.spatialReference.zUpToTargetMatrix4x4(),
            arkitToTargetTransform: scanMetadata.spatialReference.arkitToTargetMatrix4x4(),
            voxelSizeMeters: scanMetadata.voxelSizeMeters,
            pointCount: input.points.count,
            bounds: bounds,
            jobsite: scanMetadata.jobsite,
            captureQuality: scanMetadata.captureQuality,
            measurements: input.measurements,
            groups: input.groups,
            relationships: inferredRelationships,
            structuralEdges: edges,
            structuralCorners: corners,
            wallOpenings: input.wallOpenings,
            mepRuns: input.mepRuns,
            mepBanks: banks,
            penetrations: penetrations,
            keyframes: input.keyframes,
            topologySummary: input.topologyGraph?.summary,
            artifacts: artifactManifests
        )

        let manifestData = try manifestEncoder.encode(manifest)
        let manifestURL = packageDir.appendingPathComponent("manifest.json")
        try manifestData.write(to: manifestURL, options: .atomic)

        return ScanUploadPackage(
            packageDirectory: packageDir,
            manifestURL: manifestURL,
            manifest: manifest,
            artifactURLs: artifactURLs
        )
    }

    /// Convenience wrapper preserving concise call sites.
    public static func build(
        scanMetadata: ScanMetadata,
        points: [PointVertex],
        labels: [UInt8]? = nil,
        measurements: [Measurement3D],
        groups: [PointGroup] = [],
        wallOpenings: [WallOpening3D] = [],
        formats: [ExportFormat],
        stagingRoot: URL? = nil
    ) throws -> ScanUploadPackage {
        try build(
            input: PackageInput(
                scanMetadata: scanMetadata,
                points: points,
                labels: labels,
                measurements: measurements,
                groups: groups,
                wallOpenings: wallOpenings,
                formats: formats,
                stagingRoot: stagingRoot
            )
        )
    }
}
