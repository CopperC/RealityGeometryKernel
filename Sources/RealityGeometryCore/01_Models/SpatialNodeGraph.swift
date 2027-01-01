import Foundation
import simd

public enum SpatialNodeKind: String, Codable, Sendable {
    case pointCloud = "PointCloudNode"
    case mesh = "MeshNode"
    case referenceBIM = "BIMNode"
    case orthophoto = "OrthoNode"
    case keyframe = "ImageNode"
    case ifcElement = "IFCElementNode"
}

public struct SpatialNodeRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let kind: SpatialNodeKind
    public let name: String
    public let relativePath: String?
    public let crsEPSG: String?
    public let wkt2Summary: String
    public let bounds: BoundingBox3D?

    public init(
        id: String,
        kind: SpatialNodeKind,
        name: String,
        relativePath: String? = nil,
        crsEPSG: String? = nil,
        wkt2Summary: String,
        bounds: BoundingBox3D? = nil
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.relativePath = relativePath
        self.crsEPSG = crsEPSG
        self.wkt2Summary = wkt2Summary
        self.bounds = bounds
    }
}

public enum SpatialNodeRelation: String, Codable, Sendable {
    case derivedFrom
    case alignedTo
    case validatedAgainst
    case projectedFrom
    case observedBy
}

public struct SpatialNodeEdge: Codable, Equatable, Sendable {
    public let sourceID: String
    public let targetID: String
    public let relation: SpatialNodeRelation

    public init(sourceID: String, targetID: String, relation: SpatialNodeRelation) {
        self.sourceID = sourceID
        self.targetID = targetID
        self.relation = relation
    }
}

/// Lightweight clean-room JSON replacement for `geomapi`'s RDF/TTL node graph.
/// Links scan artifacts, meshes, reference IFCs, orthophotos, keyframes, and IFC elements
/// by `GlobalId`, WKT2 CRS reference, and bundle-relative artifact path.
public struct SpatialNodeGraph: Codable, Equatable, Sendable {
    public let schemaVersion: String
    public let scanID: UUID
    public let createdAt: Date
    public let nodes: [SpatialNodeRecord]
    public let edges: [SpatialNodeEdge]

    public init(
        schemaVersion: String = "1.0",
        scanID: UUID,
        createdAt: Date = Date(),
        nodes: [SpatialNodeRecord],
        edges: [SpatialNodeEdge]
    ) {
        self.schemaVersion = schemaVersion
        self.scanID = scanID
        self.createdAt = createdAt
        self.nodes = nodes
        self.edges = edges
    }

    public static func build(
        metadata: ScanMetadata,
        groups: [PointGroup] = [],
        referenceBIM: ReferenceBIMModel? = nil,
        qaReport: ScanToBIMQAReport? = nil,
        orthophotoRelativePaths: [String] = [],
        keyframeCount: Int = 0
    ) -> SpatialNodeGraph {
        let crs = metadata.spatialReference
        let wktSummary = String(crs.wkt2.prefix(120))
        let epsg = crs.epsgCode
        let cloudNodeID = "cloud:\(metadata.id.uuidString)"

        var nodes: [SpatialNodeRecord] = [
            SpatialNodeRecord(
                id: cloudNodeID,
                kind: .pointCloud,
                name: metadata.name,
                relativePath: "edited_points.bin",
                crsEPSG: epsg,
                wkt2Summary: wktSummary,
                bounds: metadata.bounds
            ),
        ]
        var edges: [SpatialNodeEdge] = []

        var refNodeID: String?
        if let ref = referenceBIM, !ref.isEmpty {
            let rid = "refbim:\(ref.sourceFilename)"
            refNodeID = rid
            nodes.append(SpatialNodeRecord(
                id: rid,
                kind: .referenceBIM,
                name: ref.sourceFilename,
                relativePath: "reference_bim.json",
                crsEPSG: epsg,
                wkt2Summary: wktSummary
            ))
            edges.append(SpatialNodeEdge(sourceID: cloudNodeID, targetID: rid, relation: .alignedTo))
            if qaReport != nil {
                edges.append(SpatialNodeEdge(sourceID: cloudNodeID, targetID: rid, relation: .validatedAgainst))
            }
        }

        for grp in groups {
            let gid = grp.bimProfile?.globalId ?? grp.id.uuidString
            nodes.append(SpatialNodeRecord(
                id: gid,
                kind: .ifcElement,
                name: grp.name,
                relativePath: "groups.json",
                crsEPSG: epsg,
                wkt2Summary: wktSummary,
                bounds: grp.bounds
            ))
            edges.append(SpatialNodeEdge(sourceID: gid, targetID: cloudNodeID, relation: .derivedFrom))
            if let refNodeID {
                edges.append(SpatialNodeEdge(sourceID: gid, targetID: refNodeID, relation: .validatedAgainst))
            }
        }

        for path in orthophotoRelativePaths {
            let oid = "ortho:\(path)"
            nodes.append(SpatialNodeRecord(
                id: oid,
                kind: .orthophoto,
                name: path,
                relativePath: path,
                crsEPSG: epsg,
                wkt2Summary: wktSummary
            ))
            edges.append(SpatialNodeEdge(sourceID: oid, targetID: cloudNodeID, relation: .projectedFrom))
        }

        if keyframeCount > 0 {
            let kfID = "keyframes:\(metadata.id.uuidString)"
            nodes.append(SpatialNodeRecord(
                id: kfID,
                kind: .keyframe,
                name: "\(keyframeCount) Posed Keyframes",
                relativePath: "keyframes/keyframes.json",
                crsEPSG: epsg,
                wkt2Summary: wktSummary
            ))
            edges.append(SpatialNodeEdge(sourceID: cloudNodeID, targetID: kfID, relation: .observedBy))
        }

        return SpatialNodeGraph(
            scanID: metadata.id,
            nodes: nodes,
            edges: edges
        )
    }

    public func toPrettyJSONData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }
}
