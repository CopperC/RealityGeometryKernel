import Foundation
import simd

/// Neural Engine surface label produced by ARKit `.meshWithClassification` (`ARMeshClassification`).
public enum AppleMeshClass: UInt8, Codable, Equatable, Hashable, CaseIterable, Sendable {
    case none = 0
    case wall = 1
    case floor = 2
    case ceiling = 3
    case table = 4
    case seat = 5
    case window = 6
    case door = 7

    public var displayTitle: String {
        switch self {
        case .none: "Unclassified"
        case .wall: "Wall"
        case .floor: "Floor"
        case .ceiling: "Ceiling"
        case .table: "Table / Counter"
        case .seat: "Seating"
        case .window: "Window"
        case .door: "Door"
        }
    }

    public var suggestedSemanticClass: SemanticClass {
        switch self {
        case .none: .unclassified
        case .wall: .wall
        case .floor: .floor
        case .ceiling: .ceiling
        case .table: .surface
        case .seat: .object
        case .window: .window
        case .door: .door
        }
    }
}

public struct MeshVertex: Equatable, Sendable {
    public var positionX: Float
    public var positionY: Float
    public var positionZ: Float
    public var normalX: Float
    public var normalY: Float
    public var normalZ: Float
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var a: UInt8
    public var u: Float
    public var v: Float

    public init(
        position: SIMD3<Float>,
        normal: SIMD3<Float> = SIMD3<Float>(0, 1, 0),
        color: (r: UInt8, g: UInt8, b: UInt8, a: UInt8) = (200, 204, 212, 255),
        uv: SIMD2<Float> = .zero
    ) {
        positionX = position.x
        positionY = position.y
        positionZ = position.z
        normalX = normal.x
        normalY = normal.y
        normalZ = normal.z
        r = color.r
        g = color.g
        b = color.b
        a = color.a
        u = uv.x
        v = uv.y
    }

    public var position: SIMD3<Float> { SIMD3<Float>(positionX, positionY, positionZ) }
    public var normal: SIMD3<Float> { SIMD3<Float>(normalX, normalY, normalZ) }
    public var uv: SIMD2<Float> { SIMD2<Float>(u, v) }
}

/// Reconstructed triangle mesh with optional per-triangle `AppleMeshClass` labels and UV texture coordinates.
public struct ReconstructedMesh: Equatable, Sendable {
    public var vertices: [MeshVertex]
    public var indices: [UInt32]
    /// One `AppleMeshClass.rawValue` per triangle (`indices.count / 3`).
    public var faceClassifications: [UInt8]
    public var hasUVTexture: Bool
    public var bounds: BoundingBox3D

    public init(
        vertices: [MeshVertex],
        indices: [UInt32],
        faceClassifications: [UInt8] = [],
        hasUVTexture: Bool = false,
        bounds: BoundingBox3D? = nil
    ) {
        self.vertices = vertices
        self.indices = indices
        self.faceClassifications = faceClassifications
        self.hasUVTexture = hasUVTexture
        if let bounds {
            self.bounds = bounds
        } else {
            self.bounds = Self.computeBounds(vertices: vertices)
        }
    }

    public var triangleCount: Int { indices.count / 3 }
    public var isEmpty: Bool { vertices.isEmpty || indices.count < 3 }

    public var classifiedTriangleCount: Int {
        faceClassifications.count { $0 != AppleMeshClass.none.rawValue }
    }

    public func triangleCenter(at triIndex: Int) -> SIMD3<Float>? {
        let base = triIndex * 3
        guard base + 2 < indices.count else { return nil }
        let i0 = Int(indices[base])
        let i1 = Int(indices[base + 1])
        let i2 = Int(indices[base + 2])
        guard i0 < vertices.count, i1 < vertices.count, i2 < vertices.count else { return nil }
        return (vertices[i0].position + vertices[i1].position + vertices[i2].position) / 3.0
    }

    public func triangleNormal(at triIndex: Int) -> SIMD3<Float>? {
        let base = triIndex * 3
        guard base + 2 < indices.count else { return nil }
        let i0 = Int(indices[base])
        let i1 = Int(indices[base + 1])
        let i2 = Int(indices[base + 2])
        guard i0 < vertices.count, i1 < vertices.count, i2 < vertices.count else { return nil }
        let p0 = vertices[i0].position
        let cross = simd_cross(vertices[i1].position - p0, vertices[i2].position - p0)
        let len = simd_length(cross)
        return len > 1e-6 ? cross / len : SIMD3<Float>(0, 1, 0)
    }

    public mutating func recomputeVertexNormals() {
        var acc = Array(repeating: SIMD3<Float>.zero, count: vertices.count)
        let triCount = indices.count / 3
        for t in 0 ..< triCount {
            let base = t * 3
            let i0 = Int(indices[base])
            let i1 = Int(indices[base + 1])
            let i2 = Int(indices[base + 2])
            guard i0 < vertices.count, i1 < vertices.count, i2 < vertices.count else { continue }
            let p0 = vertices[i0].position
            let n = simd_cross(vertices[i1].position - p0, vertices[i2].position - p0)
            acc[i0] += n
            acc[i1] += n
            acc[i2] += n
        }
        for i in vertices.indices {
            let len = simd_length(acc[i])
            if len > 1e-6 {
                let n = acc[i] / len
                vertices[i].normalX = n.x
                vertices[i].normalY = n.y
                vertices[i].normalZ = n.z
            }
        }
    }

    private static func computeBounds(vertices: [MeshVertex]) -> BoundingBox3D {
        guard !vertices.isEmpty else { return .empty }
        var minP = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maxP = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for v in vertices {
            minP = simd_min(minP, v.position)
            maxP = simd_max(maxP, v.position)
        }
        return BoundingBox3D(min: minP, max: maxP)
    }

    /// Synthesizes a clean vertex-colored triangulated mesh from `SceneTopologyGraph` patches
    /// (enables Shaded Mesh / Wireframe views & OBJ/USDZ mesh export on Simulator and imported clouds).
    public static func synthesizeFromTopology(
        _ graph: SceneTopologyGraph,
        points: [PointVertex]
    ) -> ReconstructedMesh {
        var verts: [MeshVertex] = []
        var inds: [UInt32] = []
        var faceClasses: [UInt8] = []

        var grid = SpatialVoxelGrid(voxelSize: max(0.08, graph.voxelSizeMeters * 1.4), minimumCapacity: min(points.count / 4, 25000))
        let step = max(1, points.count / 40000)
        for i in Swift.stride(from: 0, to: points.count, by: step) {
            grid.insert(points[i])
        }

        for patch in graph.patches {
            let corners = patch.worldQuadCorners()
            guard corners.count == 4 else { continue }
            let n = simd_length(patch.normal) > 1e-5 ? simd_normalize(patch.normal) : SIMD3<Float>(0, 1, 0)
            let baseIndex = UInt32(verts.count)
            let defaultRGB: (r: UInt8, g: UInt8, b: UInt8) = switch patch.role {
            case .floor: (146, 120, 96)
            case .ceiling: (218, 222, 228)
            case .perimeterWall, .interiorPartition: (188, 198, 212)
            case .elevatedHorizontalSurface: (168, 134, 92)
            case .freestandingFace: (106, 168, 212)
            case .slopedOrOther: (172, 178, 188)
            }
            let centerRGB = grid.colorForNearestPoint(to: patch.origin) ?? defaultRGB
            let uvs: [SIMD2<Float>] = [SIMD2(0, 0), SIMD2(1, 0), SIMD2(1, 1), SIMD2(0, 1)]
            for idx in 0 ..< 4 {
                let rgb = grid.colorForNearestPoint(to: corners[idx]) ?? centerRGB
                verts.append(MeshVertex(position: corners[idx], normal: n, color: (rgb.r, rgb.g, rgb.b, 255), uv: uvs[idx]))
            }
            inds.append(contentsOf: [baseIndex, baseIndex + 1, baseIndex + 2, baseIndex, baseIndex + 2, baseIndex + 3])

            let meshClass: AppleMeshClass = patch.appleMeshClass ?? {
                switch patch.role {
                case .floor: .floor
                case .ceiling: .ceiling
                case .perimeterWall, .interiorPartition: .wall
                case .elevatedHorizontalSurface: .table
                case .freestandingFace, .slopedOrOther: .none
                }
            }()
            faceClasses.append(meshClass.rawValue)
            faceClasses.append(meshClass.rawValue)
        }

        return ReconstructedMesh(vertices: verts, indices: inds, faceClassifications: faceClasses, hasUVTexture: false)
    }
}

/// Binary persistence for `mesh.bin` inside `.pcscan` bundles.
/// Header (20 bytes): magic `"PCSM"` (`0x4D534350`), version (`1`), flags (`bit0 = hasUV`), vertexCount, indexCount, faceClassCount.
public enum BinaryMeshIO {
    private static let magic: UInt32 = 0x4D53_4350 // "PCSM"
    private static let formatVersion: UInt32 = 1
    private static let headerSize = 24

    public static func write(_ mesh: ReconstructedMesh, to url: URL) throws {
        var data = Data()
        let vertStride = MemoryLayout<MeshVertex>.stride
        let idxBytes = mesh.indices.count * MemoryLayout<UInt32>.stride
        let clsBytes = mesh.faceClassifications.count
        data.reserveCapacity(headerSize + mesh.vertices.count * vertStride + idxBytes + clsBytes)

        var magicLE = magic.littleEndian
        var verLE = formatVersion.littleEndian
        var flagsLE = (mesh.hasUVTexture ? UInt32(1) : UInt32(0)).littleEndian
        var vCountLE = UInt32(mesh.vertices.count).littleEndian
        var iCountLE = UInt32(mesh.indices.count).littleEndian
        var fCountLE = UInt32(mesh.faceClassifications.count).littleEndian

        withUnsafeBytes(of: &magicLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &verLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &flagsLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &vCountLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &iCountLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &fCountLE) { data.append(contentsOf: $0) }

        mesh.vertices.withUnsafeBytes { data.append(contentsOf: $0) }
        mesh.indices.withUnsafeBytes { data.append(contentsOf: $0) }
        data.append(contentsOf: mesh.faceClassifications)

        try data.write(to: url, options: .atomic)
    }

    public static func read(from url: URL) -> ReconstructedMesh? {
        guard let data = try? Data(contentsOf: url), data.count >= headerSize else { return nil }
        let fileMagic = data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 0, as: UInt32.self)) }
        let version = data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self)) }
        let flags = data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 8, as: UInt32.self)) }
        let vCount = Int(data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 12, as: UInt32.self)) })
        let iCount = Int(data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 16, as: UInt32.self)) })
        let fCount = Int(data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 20, as: UInt32.self)) })

        guard fileMagic == magic, version == formatVersion else { return nil }
        let vertBytes = vCount * MemoryLayout<MeshVertex>.stride
        let idxBytes = iCount * MemoryLayout<UInt32>.stride
        guard data.count >= headerSize + vertBytes + idxBytes + fCount else { return nil }

        let vertices: [MeshVertex] = data.withUnsafeBytes { raw in
            guard vCount > 0, let base = raw.baseAddress else { return [] }
            let ptr = base.advanced(by: headerSize).assumingMemoryBound(to: MeshVertex.self)
            return Array(UnsafeBufferPointer(start: ptr, count: vCount))
        }
        let indices: [UInt32] = data.withUnsafeBytes { raw in
            guard iCount > 0, let base = raw.baseAddress else { return [] }
            let ptr = base.advanced(by: headerSize + vertBytes).assumingMemoryBound(to: UInt32.self)
            return Array(UnsafeBufferPointer(start: ptr, count: iCount))
        }
        let clsStart = headerSize + vertBytes + idxBytes
        let faceClasses = fCount > 0 ? Array(data[clsStart ..< (clsStart + fCount)]) : []

        return ReconstructedMesh(
            vertices: vertices,
            indices: indices,
            faceClassifications: faceClasses,
            hasUVTexture: (flags & 1) != 0
        )
    }
}
