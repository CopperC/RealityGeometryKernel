import Foundation

/// Thread-safe registry allowing UI targets (iOS/iPadOS) to supply a PNG thumbnail renderer
/// while keeping `RealityGeometryCore` 100% free of UIKit dependencies.
public final class ScanThumbnailProviderRegistry: @unchecked Sendable {
    public typealias Generator = @Sendable ([PointVertex]) -> Data?

    public static let shared = ScanThumbnailProviderRegistry()

    private let lock = NSLock()
    private var generator: Generator?

    private init() {}

    public func register(_ generator: @escaping Generator) {
        lock.withLock {
            self.generator = generator
        }
    }

    public func renderPNG(for points: [PointVertex]) -> Data? {
        let fn = lock.withLock { generator }
        return fn?(points)
    }
}

/// Cross-platform `.pcscan` bundle persistence coordinator shared across iOS/iPadOS, macOS CLI, and headless QA tests.
public struct ScanBundleStore: Sendable {
    public let layout: ScanBundleLayout
    public let templateLibrary: IFCTemplateLibraryStore
    private let customThumbnailGenerator: ScanThumbnailProviderRegistry.Generator?

    public var rootDirectory: URL { layout.rootDirectory }

    public init(
        rootDirectory: URL? = nil,
        thumbnailGenerator: ScanThumbnailProviderRegistry.Generator? = nil
    ) {
        let resolvedRoot: URL
        if let rootDirectory {
            resolvedRoot = rootDirectory
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            resolvedRoot = docs.appendingPathComponent("Scans", isDirectory: true)
        }
        layout = ScanBundleLayout(rootDirectory: resolvedRoot)
        templateLibrary = IFCTemplateLibraryStore(rootDirectory: resolvedRoot)
        customThumbnailGenerator = thumbnailGenerator
    }

    // MARK: - Path Forwarding (API Compatibility)

    public func bundleURL(for id: UUID) -> URL { layout.bundleURL(for: id) }
    public func metadataURL(for id: UUID) -> URL { layout.metadataURL(for: id) }
    public func rawPointsURL(for id: UUID) -> URL { layout.rawPointsURL(for: id) }
    public func editedPointsURL(for id: UUID) -> URL { layout.editedPointsURL(for: id) }
    public func measurementsURL(for id: UUID) -> URL { layout.measurementsURL(for: id) }
    public func labelsURL(for id: UUID) -> URL { layout.labelsURL(for: id) }
    public func groupIndicesURL(for id: UUID) -> URL { layout.groupIndicesURL(for: id) }
    public func groupsURL(for id: UUID) -> URL { layout.groupsURL(for: id) }
    public func openingsURL(for id: UUID) -> URL { layout.openingsURL(for: id) }
    public func mepRunsURL(for id: UUID) -> URL { layout.mepRunsURL(for: id) }
    public func penetrationProfilesURL(for id: UUID) -> URL { layout.penetrationProfilesURL(for: id) }
    public func suppressedPenetrationsURL(for id: UUID) -> URL { layout.suppressedPenetrationsURL(for: id) }
    public func keyframesDirectoryURL(for id: UUID) -> URL { layout.keyframesDirectoryURL(for: id) }
    public func keyframesMetadataURL(for id: UUID) -> URL { layout.keyframesMetadataURL(for: id) }
    public func keyframeImageURL(for id: UUID, filename: String) -> URL { layout.keyframeImageURL(for: id, filename: filename) }
    public func thumbnailURL(for id: UUID) -> URL { layout.thumbnailURL(for: id) }
    public func crsURL(for id: UUID) -> URL { layout.crsURL(for: id) }
    public func wkt2URL(for id: UUID) -> URL { layout.wkt2URL(for: id) }
    public func topologyURL(for id: UUID) -> URL { layout.topologyURL(for: id) }
    public func meshURL(for id: UUID) -> URL { layout.meshURL(for: id) }
    public func meshTextureURL(for id: UUID) -> URL { layout.meshTextureURL(for: id) }
    public func roomPlanPriorsURL(for id: UUID) -> URL { layout.roomPlanPriorsURL(for: id) }
    public func worldMapURL(for id: UUID) -> URL { layout.worldMapURL(for: id) }
    public func referenceBIMURL(for id: UUID) -> URL { layout.referenceBIMURL(for: id) }
    public func qaReportURL(for id: UUID) -> URL { layout.qaReportURL(for: id) }

    private func ensureRootExists() throws {
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func renderThumbnailPNG(for points: [PointVertex]) -> Data? {
        if let customThumbnailGenerator {
            return customThumbnailGenerator(points)
        }
        return ScanThumbnailProviderRegistry.shared.renderPNG(for: points)
    }

    // MARK: - Scan Lifecycle & Point Cloud Buffers

    public func listScans() throws -> [ScanMetadata] {
        try ensureRootExists()
        let contents = try FileManager.default.contentsOfDirectory(
            at: rootDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        let decoder = makeDecoder()
        var results: [ScanMetadata] = []
        for url in contents where url.pathExtension == "pcscan" {
            let metaURL = url.appendingPathComponent("metadata.json")
            guard let data = try? Data(contentsOf: metaURL),
                  let metadata = try? decoder.decode(ScanMetadata.self, from: data) else {
                continue
            }
            results.append(metadata)
        }
        return results.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public func saveNewScan(
        name: String,
        points: [PointVertex],
        voxelSizeMeters: Float,
        deviceModel: String,
        isSimulated: Bool,
        measurements: [Measurement3D] = [],
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) throws -> ScanMetadata {
        try ensureRootExists()
        let id = UUID()
        let bundle = bundleURL(for: id)
        try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)

        let bounds = BoundingBox3D.compute(from: points)
        let metadata = ScanMetadata(
            id: id,
            name: name,
            deviceModel: deviceModel,
            isSimulated: isSimulated,
            voxelSizeMeters: voxelSizeMeters,
            rawPointCount: points.count,
            editedPointCount: points.count,
            bounds: bounds,
            jobsite: jobsite
        )

        try BinaryPointIO.write(points, to: rawPointsURL(for: id))
        try BinaryPointIO.write(points, to: editedPointsURL(for: id))
        try saveMetadata(metadata)
        try saveSpatialReference(metadata.spatialReference, for: id)
        try saveMeasurements(measurements, for: id)
        if let thumbData = renderThumbnailPNG(for: points) {
            try? saveThumbnail(thumbData, for: id)
        }
        return metadata
    }

    public func saveMetadata(_ metadata: ScanMetadata) throws {
        let data = try makeEncoder().encode(metadata)
        try data.write(to: metadataURL(for: metadata.id), options: .atomic)
    }

    public func loadMetadata(for id: UUID) throws -> ScanMetadata {
        let url = metadataURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode(ScanMetadata.self, from: data)
    }

    public func loadEditedPoints(for id: UUID) throws -> [PointVertex] {
        try BinaryPointIO.read(from: editedPointsURL(for: id))
    }

    public func loadRawPoints(for id: UUID) throws -> [PointVertex] {
        try BinaryPointIO.read(from: rawPointsURL(for: id))
    }

    @discardableResult
    public func saveEditedPoints(_ points: [PointVertex], for id: UUID) throws -> ScanMetadata {
        var metadata = try loadMetadata(for: id)
        try BinaryPointIO.write(points, to: editedPointsURL(for: id))
        metadata.editedPointCount = points.count
        metadata.bounds = BoundingBox3D.compute(from: points)
        metadata.updatedAt = Date()
        try saveMetadata(metadata)
        if let thumbData = renderThumbnailPNG(for: points) {
            try? saveThumbnail(thumbData, for: id)
        }
        return metadata
    }

    @discardableResult
    public func resetToRaw(for id: UUID) throws -> (metadata: ScanMetadata, points: [PointVertex]) {
        let raw = try loadRawPoints(for: id)
        let metadata = try saveEditedPoints(raw, for: id)
        try saveLabels(Array(repeating: SemanticClass.unclassified.rawValue, count: raw.count), for: id)
        try saveGroupIndices(Array(repeating: 0, count: raw.count), for: id)
        try saveGroups([], for: id)
        try saveOpenings([], for: id)
        try saveMEPRuns([], for: id)
        try savePenetrationProfiles([:], for: id)
        try saveSuppressedPenetrations([], for: id)
        return (metadata, raw)
    }

    public func deleteScan(id: UUID) throws {
        let url = bundleURL(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    // MARK: - Classification & BIM Persistence

    public func loadLabels(for id: UUID, expectedCount: Int) -> [UInt8] {
        let url = labelsURL(for: id)
        guard let data = try? Data(contentsOf: url), data.count == expectedCount else {
            return Array(repeating: SemanticClass.unclassified.rawValue, count: expectedCount)
        }
        return Array(data)
    }

    public func saveLabels(_ labels: [UInt8], for id: UUID) throws {
        try Data(labels).write(to: labelsURL(for: id), options: .atomic)
    }

    public func loadGroupIndices(for id: UUID, expectedCount: Int) -> [UInt16] {
        let url = groupIndicesURL(for: id)
        let expectedBytes = expectedCount * MemoryLayout<UInt16>.size
        guard let data = try? Data(contentsOf: url), data.count == expectedBytes else {
            return Array(repeating: 0, count: expectedCount)
        }
        return data.withUnsafeBytes { raw in
            var result: [UInt16] = []
            result.reserveCapacity(expectedCount)
            for idx in 0 ..< expectedCount {
                let rawVal = raw.loadUnaligned(fromByteOffset: idx * 2, as: UInt16.self)
                result.append(UInt16(littleEndian: rawVal))
            }
            return result
        }
    }

    public func saveGroupIndices(_ indices: [UInt16], for id: UUID) throws {
        var data = Data(capacity: indices.count * 2)
        for value in indices {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        try data.write(to: groupIndicesURL(for: id), options: .atomic)
    }

    public func loadGroups(for id: UUID) throws -> [PointGroup] {
        let url = groupsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([PointGroup].self, from: data)
    }

    public func saveGroups(_ groups: [PointGroup], for id: UUID) throws {
        let data = try makeEncoder().encode(groups)
        try data.write(to: groupsURL(for: id), options: .atomic)
    }

    public func loadOpenings(for id: UUID) throws -> [WallOpening3D] {
        let url = openingsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([WallOpening3D].self, from: data)
    }

    public func saveOpenings(_ openings: [WallOpening3D], for id: UUID) throws {
        let data = try makeEncoder().encode(openings)
        try data.write(to: openingsURL(for: id), options: .atomic)
    }

    public func loadMEPRuns(for id: UUID) throws -> [MEPRunPrimitive3D] {
        let url = mepRunsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([MEPRunPrimitive3D].self, from: data)
    }

    public func saveMEPRuns(_ runs: [MEPRunPrimitive3D], for id: UUID) throws {
        let data = try makeEncoder().encode(runs)
        try data.write(to: mepRunsURL(for: id), options: .atomic)
    }

    public func loadPenetrationProfiles(for id: UUID) -> [String: IFCBIMProfile] {
        let url = penetrationProfilesURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode([String: IFCBIMProfile].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public func savePenetrationProfiles(_ profiles: [String: IFCBIMProfile], for id: UUID) throws {
        let data = try makeEncoder().encode(profiles)
        try data.write(to: penetrationProfilesURL(for: id), options: .atomic)
    }

    public func loadSuppressedPenetrations(for id: UUID) -> Set<String> {
        let url = suppressedPenetrationsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode([String].self, from: data) else {
            return []
        }
        return Set(decoded)
    }

    public func saveSuppressedPenetrations(_ keys: Set<String>, for id: UUID) throws {
        let data = try makeEncoder().encode(Array(keys).sorted())
        try data.write(to: suppressedPenetrationsURL(for: id), options: .atomic)
    }

    // MARK: - Keyframes, Measurements, Datum, Topology & Mesh

    public func loadKeyframes(for id: UUID) throws -> [PosedKeyframe] {
        let url = keyframesMetadataURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([PosedKeyframe].self, from: data)
    }

    public func saveKeyframes(_ keyframes: [PosedKeyframe], images: [String: Data], for id: UUID) throws {
        let dir = keyframesDirectoryURL(for: id)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (filename, jpegData) in images {
            let fileURL = dir.appendingPathComponent(filename)
            try jpegData.write(to: fileURL, options: .atomic)
        }
        let data = try makeEncoder().encode(keyframes)
        try data.write(to: keyframesMetadataURL(for: id), options: .atomic)
    }

    public func loadMeasurements(for id: UUID) throws -> [Measurement3D] {
        let url = measurementsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([Measurement3D].self, from: data)
    }

    public func saveMeasurements(_ measurements: [Measurement3D], for id: UUID) throws {
        let data = try makeEncoder().encode(measurements)
        try data.write(to: measurementsURL(for: id), options: .atomic)
    }

    public func saveThumbnail(_ pngData: Data, for id: UUID) throws {
        try pngData.write(to: thumbnailURL(for: id), options: .atomic)
    }

    public func saveSpatialReference(_ crs: SpatialReferenceSystem, for id: UUID) throws {
        let data = try makeEncoder().encode(crs)
        try data.write(to: crsURL(for: id), options: .atomic)
        try Data(crs.wkt2.utf8).write(to: wkt2URL(for: id), options: .atomic)
    }

    public func loadSpatialReference(for id: UUID, fallback: SpatialReferenceSystem) -> SpatialReferenceSystem {
        let url = crsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode(SpatialReferenceSystem.self, from: data) else {
            return fallback
        }
        return decoded
    }

    public func saveTopology(_ graph: SceneTopologyGraph, for id: UUID) throws {
        guard FileManager.default.fileExists(atPath: bundleURL(for: id).path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        let data = try makeEncoder().encode(graph)
        try data.write(to: topologyURL(for: id), options: .atomic)
    }

    public func loadTopology(for id: UUID) -> SceneTopologyGraph? {
        let url = topologyURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode(SceneTopologyGraph.self, from: data) else {
            return nil
        }
        return decoded
    }

    public func deleteTopology(for id: UUID) {
        let url = topologyURL(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    public func saveMesh(_ mesh: ReconstructedMesh, for id: UUID) throws {
        guard FileManager.default.fileExists(atPath: bundleURL(for: id).path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        try BinaryMeshIO.write(mesh, to: meshURL(for: id))
    }

    public func loadMesh(for id: UUID) -> ReconstructedMesh? {
        BinaryMeshIO.read(from: meshURL(for: id))
    }

    public func saveMeshTexture(_ jpegData: Data, for id: UUID) throws {
        guard FileManager.default.fileExists(atPath: bundleURL(for: id).path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        try jpegData.write(to: meshTextureURL(for: id), options: .atomic)
    }

    public func loadMeshTexture(for id: UUID) -> Data? {
        try? Data(contentsOf: meshTextureURL(for: id))
    }

    public func saveRoomPlanPriors(_ priors: [RoomPlanPriorObject], for id: UUID) throws {
        guard FileManager.default.fileExists(atPath: bundleURL(for: id).path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        let data = try makeEncoder().encode(priors)
        try data.write(to: roomPlanPriorsURL(for: id), options: .atomic)
    }

    public func loadRoomPlanPriors(for id: UUID) -> [RoomPlanPriorObject] {
        let url = roomPlanPriorsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode([RoomPlanPriorObject].self, from: data) else {
            return []
        }
        return decoded
    }

    public func saveWorldMapData(_ data: Data, for id: UUID) throws {
        guard FileManager.default.fileExists(atPath: bundleURL(for: id).path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        try data.write(to: worldMapURL(for: id), options: .atomic)
    }

    public func loadWorldMapData(for id: UUID) -> Data? {
        try? Data(contentsOf: worldMapURL(for: id))
    }

    public func hasWorldMap(for id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: worldMapURL(for: id).path)
    }

    // MARK: - Reusable IFC Schema Template Library Forwarding

    public func ifcTemplatesDirectoryURL() -> URL { templateLibrary.templatesDirectoryURL() }
    public func loadIFCTemplates() -> [IFCSchemaTemplate] { templateLibrary.loadTemplates() }
    public func saveIFCTemplate(_ template: IFCSchemaTemplate) throws { try templateLibrary.saveTemplate(template) }
    public func deleteIFCTemplate(id: UUID) throws { try templateLibrary.deleteTemplate(id: id) }
    public func loadActiveIFCTemplateID() -> UUID? { templateLibrary.loadActiveTemplateID() }
    public func saveActiveIFCTemplateID(_ id: UUID?) throws { try templateLibrary.saveActiveTemplateID(id) }

    // MARK: - Reference 3D BIM & Scan-vs-BIM QA Persistence

    public func saveReferenceBIM(_ model: ReferenceBIMModel, for id: UUID) throws {
        let data = try makeEncoder().encode(model)
        try data.write(to: referenceBIMURL(for: id), options: .atomic)
    }

    public func loadReferenceBIM(for id: UUID) -> ReferenceBIMModel? {
        let url = referenceBIMURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? makeDecoder().decode(ReferenceBIMModel.self, from: data)
    }

    public func saveQAReport(_ report: ScanToBIMQAReport, for id: UUID) throws {
        let data = try makeEncoder().encode(report)
        try data.write(to: qaReportURL(for: id), options: .atomic)
    }

    public func loadQAReport(for id: UUID) -> ScanToBIMQAReport? {
        let url = qaReportURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? makeDecoder().decode(ScanToBIMQAReport.self, from: data)
    }
}
