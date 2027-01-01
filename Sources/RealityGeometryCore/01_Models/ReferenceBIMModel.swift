import Foundation
import simd

/// USIBD Level of Accuracy (LOA 10–50) tiers at 95% confidence.
public enum USIBDLOALevel: String, CaseIterable, Codable, Equatable, Hashable, Sendable {
    case loa50 = "LOA 50"
    case loa40 = "LOA 40"
    case loa30 = "LOA 30"
    case loa20 = "LOA 20"
    case loa10 = "LOA 10"
    case belowLOA10 = "Below LOA 10"

    /// Maximum allowed deviation in meters for 95% of matched points.
    public var upperToleranceMeters: Float {
        switch self {
        case .loa50: 0.001 // 1 mm
        case .loa40: 0.005 // 5 mm
        case .loa30: 0.015 // 15 mm
        case .loa20: 0.050 // 50 mm
        case .loa10: 0.100 // 100 mm
        case .belowLOA10: .infinity
        }
    }

    public var upperToleranceLabel: String {
        switch self {
        case .loa50: "≤ 1 mm"
        case .loa40: "≤ 5 mm"
        case .loa30: "≤ 15 mm"
        case .loa20: "≤ 50 mm"
        case .loa10: "≤ 100 mm"
        case .belowLOA10: "> 100 mm"
        }
    }

    public static func classify(inlierRatios ratios: [USIBDLOALevel: Float], requiredConfidence: Float = 0.95) -> USIBDLOALevel {
        if (ratios[.loa50] ?? 0) >= requiredConfidence { return .loa50 }
        if (ratios[.loa40] ?? 0) >= requiredConfidence { return .loa40 }
        if (ratios[.loa30] ?? 0) >= requiredConfidence { return .loa30 }
        if (ratios[.loa20] ?? 0) >= requiredConfidence { return .loa20 }
        if (ratios[.loa10] ?? 0) >= requiredConfidence { return .loa10 }
        return .belowLOA10
    }
}

public enum ElementCoverageStatus: String, Codable, Equatable, Hashable, Sendable {
    case verified = "Verified"
    case outOfTolerance = "Out of Tolerance"
    case occluded = "Occluded"
    case missing = "Missing"
}

/// Lightweight triangulated 3D reference BIM element parsed directly from an `.ifc` file.
/// Vertices are stored in ARKit right-handed Y-Up meters to align directly with scan point clouds.
public struct ReferenceBIMElement: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let globalId: String
    public let ifcEntity: String
    public let name: String
    public let objectType: String
    public let verticesFlat: [Float] // [x0,y0,z0, x1,y1,z1, ...]
    public let indices: [UInt32] // triangle index triplets
    public let bounds: BoundingBox3D

    public init(
        id: UUID = UUID(),
        globalId: String,
        ifcEntity: String,
        name: String,
        objectType: String = "",
        vertices: [SIMD3<Float>],
        indices: [UInt32]
    ) {
        self.id = id
        self.globalId = globalId
        self.ifcEntity = ifcEntity
        self.name = name
        self.objectType = objectType
        var flat: [Float] = []
        flat.reserveCapacity(vertices.count * 3)
        var minP = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maxP = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for v in vertices {
            flat.append(v.x)
            flat.append(v.y)
            flat.append(v.z)
            minP = simd_min(minP, v)
            maxP = simd_max(maxP, v)
        }
        verticesFlat = flat
        self.indices = indices
        if vertices.isEmpty {
            bounds = BoundingBox3D(min: .zero, max: .zero)
        } else {
            bounds = BoundingBox3D(min: minP, max: maxP)
        }
    }

    public var vertexCount: Int { verticesFlat.count / 3 }
    public var triangleCount: Int { indices.count / 3 }

    public func vertex(at index: Int) -> SIMD3<Float> {
        let base = index * 3
        guard base + 2 < verticesFlat.count else { return .zero }
        return SIMD3<Float>(verticesFlat[base], verticesFlat[base + 1], verticesFlat[base + 2])
    }

    public var allVertices: [SIMD3<Float>] {
        let n = vertexCount
        var out: [SIMD3<Float>] = []
        out.reserveCapacity(n)
        for i in 0 ..< n {
            out.append(vertex(at: i))
        }
        return out
    }

    public func worldTriangles() -> [(a: SIMD3<Float>, b: SIMD3<Float>, c: SIMD3<Float>, normal: SIMD3<Float>)] {
        var out: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] = []
        let triCount = triangleCount
        out.reserveCapacity(triCount)
        for t in 0 ..< triCount {
            let i0 = Int(indices[t * 3])
            let i1 = Int(indices[t * 3 + 1])
            let i2 = Int(indices[t * 3 + 2])
            let a = vertex(at: i0)
            let b = vertex(at: i1)
            let c = vertex(at: i2)
            let rawN = simd_cross(b - a, c - a)
            let len = simd_length(rawN)
            guard len > 1e-6 else { continue }
            out.append((a, b, c, rawN / len))
        }
        return out
    }

    /// Surface area in square meters computed from triangle cross products.
    public var surfaceAreaSqMeters: Float {
        var area: Float = 0
        for t in 0 ..< triangleCount {
            let a = vertex(at: Int(indices[t * 3]))
            let b = vertex(at: Int(indices[t * 3 + 1]))
            let c = vertex(at: Int(indices[t * 3 + 2]))
            area += simd_length(simd_cross(b - a, c - a)) * 0.5
        }
        return area
    }
}

public struct ReferenceBIMModel: Codable, Equatable, Sendable {
    public let sourceFilename: String
    public let schemaTarget: IFCSchemaTarget
    public let importedAt: Date
    public let elements: [ReferenceBIMElement]
    public let overallBounds: BoundingBox3D

    public init(
        sourceFilename: String,
        schemaTarget: IFCSchemaTarget = .ifc4,
        importedAt: Date = Date(),
        elements: [ReferenceBIMElement]
    ) {
        self.sourceFilename = sourceFilename
        self.schemaTarget = schemaTarget
        self.importedAt = importedAt
        self.elements = elements
        if elements.isEmpty {
            overallBounds = BoundingBox3D(min: .zero, max: .zero)
        } else {
            var minP = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
            var maxP = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
            for el in elements {
                minP = simd_min(minP, el.bounds.minPoint)
                maxP = simd_max(maxP, el.bounds.maxPoint)
            }
            overallBounds = BoundingBox3D(min: minP, max: maxP)
        }
    }

    public var totalTriangleCount: Int {
        elements.reduce(0) { $0 + $1.triangleCount }
    }

    public var isEmpty: Bool {
        elements.isEmpty || totalTriangleCount == 0
    }
}

public struct ElementAccuracyQA: Codable, Equatable, Identifiable, Sendable {
    public var id: String { globalId }
    public let globalId: String
    public let name: String
    public let ifcEntity: String
    public let matchedPointCount: Int
    public let meanSignedDeviationMeters: Float
    public let rmsDeviationMeters: Float
    public let p95AbsDeviationMeters: Float
    public let loa10Ratio: Float
    public let loa20Ratio: Float
    public let loa30Ratio: Float
    public let loa40Ratio: Float
    public let loa50Ratio: Float
    public let achievedLOA: USIBDLOALevel
    public let coveragePercentage: Float
    public let visibleRatio: Float
    public let status: ElementCoverageStatus
    public let customTolerancePassRate: Float?
}

public struct ScanToBIMQAReport: Codable, Equatable, Sendable {
    public let createdAt: Date
    public let referenceFilename: String
    public let totalScanPointsAnalyzed: Int
    public let totalMatchedPoints: Int
    public let globalRMSMeters: Float
    public let globalP95AbsMeters: Float
    public let overallLOA: USIBDLOALevel
    public let overallCoveragePercentage: Float
    public let verifiedCount: Int
    public let outOfToleranceCount: Int
    public let occludedCount: Int
    public let missingCount: Int
    public let customToleranceMeters: Float?
    public let elapsedSeconds: Double
    public let elementResults: [ElementAccuracyQA]

    public func toCSV() -> String {
        var lines = [
            "GlobalId,IFCEntity,Name,Status,AchievedLOA,MatchedPts,RMS_mm,P95_mm,MeanSigned_mm,Coverage_Pct,Visible_Pct,LOA10,LOA20,LOA30,LOA40,LOA50",
        ]
        for r in elementResults {
            let escapedName = "\"\(r.name.replacingOccurrences(of: "\"", with: "\"\""))\""
            lines.append([
                r.globalId,
                r.ifcEntity,
                escapedName,
                r.status.rawValue,
                r.achievedLOA.rawValue,
                "\(r.matchedPointCount)",
                String(format: "%.2f", r.rmsDeviationMeters * 1000.0),
                String(format: "%.2f", r.p95AbsDeviationMeters * 1000.0),
                String(format: "%.2f", r.meanSignedDeviationMeters * 1000.0),
                String(format: "%.1f", r.coveragePercentage * 100.0),
                String(format: "%.1f", r.visibleRatio * 100.0),
                String(format: "%.3f", r.loa10Ratio),
                String(format: "%.3f", r.loa20Ratio),
                String(format: "%.3f", r.loa30Ratio),
                String(format: "%.3f", r.loa40Ratio),
                String(format: "%.3f", r.loa50Ratio),
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public func toJSONData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }
}
