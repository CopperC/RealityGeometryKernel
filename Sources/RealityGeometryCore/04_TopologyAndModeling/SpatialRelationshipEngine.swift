import Foundation
import simd

public enum PlanarPickMode: Int, CaseIterable, Identifiable, Codable, Sendable {
    case threePoint = 3
    case fivePoint = 5
    case sevenPoint = 7

    public var id: Int { rawValue }

    public var shortTitle: String {
        switch self {
        case .threePoint: "3-Pt"
        case .fivePoint: "5-Pt"
        case .sevenPoint: "7-Pt"
        }
    }

    public var description: String {
        switch self {
        case .threePoint: "Zero-depth reference plane with manual depth sweep"
        case .fivePoint: "Central Plane (CP) + parallel AP1/AP2 depth slab"
        case .sevenPoint: "CP + Core (AP1/AP2) + Fringe/Confidence (AP3/AP4)"
        }
    }
}

public enum SevenPointZoneMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case coreOnly = "Core (AP1–AP2)"
    case fullEnvelope = "Full (AP3–AP4)"
    case peelShell = "Peel Shell Only"

    public var id: String { rawValue }
}

/// Controls whether selection captures points inside the primitive, outside along its footprint, or inverted across scope.
public enum SelectionPolarity: String, CaseIterable, Identifiable, Codable, Sendable {
    case inner = "Inner"
    case outer = "Outer"
    case invert = "Invert"

    public var id: String { rawValue }
}

public enum InvertScope: String, CaseIterable, Identifiable, Codable, Sendable {
    case wholeScan = "Whole Scan"
    case withinParentBounds = "Parent Group / Bounds"

    public var id: String { rawValue }
}

public enum PlanarConfidenceRating: Equatable, Sendable {
    case notApplicable
    case high(maxGapMeters: Float)
    case medium(maxGapMeters: Float)
    case warning(maxGapMeters: Float, message: String)

    public var badgeText: String {
        switch self {
        case .notApplicable:
            "Reference Plane"
        case let .high(gap):
            String(format: "High Confidence (±%.1f cm outer band)", gap * 100)
        case let .medium(gap):
            String(format: "Medium Confidence (±%.1f cm outer band)", gap * 100)
        case let .warning(_, msg):
            msg
        }
    }

    public var isWarning: Bool {
        if case .warning = self { return true }
        return false
    }
}

public enum SpatialRelationshipError: Error, LocalizedError, Sendable {
    case insufficientPoints(expected: Int, actual: Int)
    case collinearPoints

    public var errorDescription: String? {
        switch self {
        case let .insufficientPoints(expected, actual):
            "Need \(expected) points for this primitive mode (only \(actual) picked)."
        case .collinearPoints:
            "Selected points are nearly collinear. Pick points spread across the surface."
        }
    }
}

public struct PlaneLayerVisibility: Equatable, Sendable {
    public var showCP = true
    public var showPrimaryAP = true
    public var showSecondaryAP = true
    public var showNormal = true
    public var showExtrusionPreview = true

    public init(
        showCP: Bool = true,
        showPrimaryAP: Bool = true,
        showSecondaryAP: Bool = true,
        showNormal: Bool = true,
        showExtrusionPreview: Bool = true
    ) {
        self.showCP = showCP
        self.showPrimaryAP = showPrimaryAP
        self.showSecondaryAP = showSecondaryAP
        self.showNormal = showNormal
        self.showExtrusionPreview = showExtrusionPreview
    }
}

public struct PlanarSelectionModel: Equatable, Sendable {
    public let mode: PlanarPickMode
    public let pickedPoints: [SIMD3<Float>]
    public let innerPickedPoints: [SIMD3<Float>]
    public let primaryAuxPickedPoints: [SIMD3<Float>]
    public let secondaryAuxPickedPoints: [SIMD3<Float>]

    /// Point on Central Plane (CP) — centroid of the inner 3 points.
    public var origin: SIMD3<Float>
    /// Unit normal of CP (flippable).
    public var normal: SIMD3<Float>
    /// Local Left/Right unit tangent axis.
    public var axisU: SIMD3<Float>
    /// Local Bottom/Top unit tangent axis (gravity-aligned for walls).
    public var axisV: SIMD3<Float>

    /// Primary auxiliary plane offsets along `normal` (AP1 <= 0 <= AP2).
    public var ap1Offset: Float
    public var ap2Offset: Float

    /// Secondary auxiliary plane offsets for 7-point mode (AP3 <= AP1, AP4 >= AP2).
    public var ap3Offset: Float?
    public var ap4Offset: Float?

    /// Outer planar limits in local (u, v) coordinates relative to `origin`.
    public var minU: Float
    public var maxU: Float
    public var minV: Float
    public var maxV: Float

    public var useSeededConnectedBounds: Bool
    public var zoneMode: SevenPointZoneMode
    public var polarity: SelectionPolarity
    public var invertScope: InvertScope
    public var parentScopeBounds: BoundingBox3D?
    public var confidenceRating: PlanarConfidenceRating
    public var matchedTopologyPatchID: UUID?
    public var matchedTopologyRole: TopologicalSurfaceRole?
    public var topologyEdgeSummary: String?

    /// Indices inside `[AP1, AP2]` and `[minU...maxU, minV...maxV]`.
    public var coreIndices: [Int]
    /// Indices in `[AP3, AP1)` or `(AP2, AP4]` within `[minU...maxU, minV...maxV]`.
    public var fringeIndices: [Int]
    /// Indices inside the `T/B/L/R` footprint but OUTSIDE the active slab depth (protrusions / objects in front or behind).
    public var outerFootprintIndices: [Int]
    /// Exact inverted complement indices across `invertScope` (`wholeScan` or `withinParentBounds`).
    public var invertedIndices: [Int]

    /// Base inner indices according to 3/5/7-pt zone mode (before applying Outer/Invert polarity).
    public var innerZoneIndices: [Int] {
        guard mode == .sevenPoint, ap3Offset != nil, ap4Offset != nil else {
            return coreIndices
        }
        switch zoneMode {
        case .coreOnly:
            return coreIndices
        case .fullEnvelope:
            return coreIndices + fringeIndices
        case .peelShell:
            return fringeIndices
        }
    }

    /// Final active indices respecting `polarity` (`Inner`, `Outer`, or `Invert`).
    public var activeIndices: [Int] {
        switch polarity {
        case .inner:
            innerZoneIndices
        case .outer:
            outerFootprintIndices
        case .invert:
            invertedIndices
        }
    }

    public var widthMeters: Float { max(0, maxU - minU) }
    public var heightMeters: Float { max(0, maxV - minV) }
    public var areaSquareMeters: Float { widthMeters * heightMeters }
    public var coreThicknessMeters: Float { max(0, ap2Offset - ap1Offset) }

    public var fullThicknessMeters: Float {
        let low = ap3Offset ?? ap1Offset
        let high = ap4Offset ?? ap2Offset
        return max(0, high - low)
    }

    /// Suggested semantic class from holistic scene topology role (when matched), falling back to plane orientation and elevation.
    public var suggestedClass: SemanticClass {
        if let role = matchedTopologyRole {
            let roleClass = role.suggestedSemanticClass
            if roleClass != .unclassified {
                return roleClass
            }
        }
        let verticalAlignment = abs(normal.y)
        if verticalAlignment < 0.45 {
            return .wall
        }
        if origin.y < 0.35 {
            return .floor
        }
        if origin.y > 2.0 {
            return .ceiling
        }
        return .surface
    }

    public var summary: PlanarObjectSummary {
        var result = PlanarObjectSummary(
            origin: origin,
            normal: normal,
            widthMeters: widthMeters,
            heightMeters: heightMeters,
            depthThicknessMeters: mode == .sevenPoint && zoneMode == .fullEnvelope ? fullThicknessMeters : coreThicknessMeters
        )
        result.setLocalFrame(axisU: axisU, axisV: axisV, uRange: minU ... maxU, vRange: minV ... maxV)
        return result
    }

    /// Returns the 4 world-space corners (BL, BR, TR, TL) of a plane parallel to CP at signed offset `d`.
    public func quadCorners(atOffset d: Float) -> [SIMD3<Float>] {
        let shift = origin + normal * d
        let bl = shift + axisU * minU + axisV * minV
        let br = shift + axisU * maxU + axisV * minV
        let tr = shift + axisU * maxU + axisV * maxV
        let tl = shift + axisU * minU + axisV * maxV
        return [bl, br, tr, tl]
    }

    public mutating func flipNormal() {
        normal = -normal
        axisU = -axisU
        let oldMinU = minU
        let oldMaxU = maxU
        minU = -oldMaxU
        maxU = -oldMinU

        let oldAP1 = ap1Offset
        let oldAP2 = ap2Offset
        ap1Offset = -oldAP2
        ap2Offset = -oldAP1

        if let oldAP3 = ap3Offset, let oldAP4 = ap4Offset {
            ap3Offset = -oldAP4
            ap4Offset = -oldAP3
        }
    }
}

/// Unified Spatial Relationship Engine for fitting discrete geometric primitives (planes, corners,
/// edges, openings, cylinders, ducts, banks, penetrations), evaluating Inner/Outer/Invert selections,
/// and inferring pairwise spatial/MEP relationships across classified point groups.
public enum SpatialRelationshipEngine {
    public static func fitPlane(
        pickedPoints: [SIMD3<Float>],
        mode: PlanarPickMode,
        in cloud: [PointVertex],
        useSeededBounds: Bool = true,
        gapBridgeMeters: Float = 0.14
    ) throws -> PlanarSelectionModel {
        guard pickedPoints.count == mode.rawValue else {
            throw SpatialRelationshipError.insufficientPoints(expected: mode.rawValue, actual: pickedPoints.count)
        }

        let origin: SIMD3<Float>
        let normal: SIMD3<Float>
        let ap1: Float
        let ap2: Float
        let ap3: Float?
        let ap4: Float?
        let rating: PlanarConfidenceRating
        let innerPicks: [SIMD3<Float>]
        let primaryAuxPicks: [SIMD3<Float>]
        let secondaryAuxPicks: [SIMD3<Float>]

        let centroid = cloudInteriorCentroid(of: cloud)

        switch mode {
        case .threePoint:
            let p0 = pickedPoints[0]
            let p1 = pickedPoints[1]
            let p2 = pickedPoints[2]
            let cross = simd_cross(p1 - p0, p2 - p0)
            let len = simd_length(cross)
            guard len > 1e-5 else {
                throw SpatialRelationshipError.collinearPoints
            }
            origin = (p0 + p1 + p2) / 3.0
            normal = orientNormalAwayFromInterior(
                normal: cross / len,
                origin: origin,
                interiorCentroid: centroid
            )
            ap1 = 0
            ap2 = 0
            ap3 = nil
            ap4 = nil
            rating = .notApplicable
            innerPicks = pickedPoints
            primaryAuxPicks = []
            secondaryAuxPicks = []

        case .fivePoint:
            let pca = computePCANormal(of: pickedPoints)
            guard pca.isValid else {
                throw SpatialRelationshipError.collinearPoints
            }
            let best = selectBestCentralPlane(from: pickedPoints, in: cloud, pcaCentroid: pca.centroid, pcaNormal: pca.normal)
            origin = best.origin
            normal = orientNormalAwayFromInterior(
                normal: best.normal,
                origin: origin,
                interiorCentroid: centroid
            )
            innerPicks = best.innerPoints
            primaryAuxPicks = best.outerPoints
            secondaryAuxPicks = []
            let outerDistances = best.outerPoints.map { simd_dot($0 - origin, normal) }
            ap1 = min(0, outerDistances.min() ?? 0)
            ap2 = max(0, outerDistances.max() ?? 0)
            ap3 = nil
            ap4 = nil
            rating = .notApplicable

        case .sevenPoint:
            let pca = computePCANormal(of: pickedPoints)
            guard pca.isValid else {
                throw SpatialRelationshipError.collinearPoints
            }
            let best = selectBestCentralPlane(from: pickedPoints, in: cloud, pcaCentroid: pca.centroid, pcaNormal: pca.normal)
            origin = best.origin
            normal = orientNormalAwayFromInterior(
                normal: best.normal,
                origin: origin,
                interiorCentroid: centroid
            )
            innerPicks = best.innerPoints
            let rankedOuter = best.outerPoints
                .map { (point: $0, dist: simd_dot($0 - origin, normal)) }
                .sorted { $0.dist < $1.dist }
            primaryAuxPicks = [rankedOuter[1].point, rankedOuter[2].point]
            secondaryAuxPicks = [rankedOuter[0].point, rankedOuter[3].point]
            ap1 = min(0, rankedOuter[1].dist)
            ap2 = max(0, rankedOuter[2].dist)
            let d3 = min(ap1, rankedOuter[0].dist)
            let d4 = max(ap2, rankedOuter[3].dist)
            ap3 = d3
            ap4 = d4

            let gapNeg = abs(ap1 - d3)
            let gapPos = abs(d4 - ap2)
            let maxGap = max(gapNeg, gapPos)
            if maxGap <= 0.025 {
                rating = .high(maxGapMeters: maxGap)
            } else if maxGap <= 0.06 {
                rating = .medium(maxGapMeters: maxGap)
            } else {
                rating = .warning(
                    maxGapMeters: maxGap,
                    message: String(format: "Outer picks extend %.1f cm past core — check for trim or outlier", maxGap * 100)
                )
            }
        }

        let (axisU, axisV) = buildLocalFrame(normal: normal)

        var model = PlanarSelectionModel(
            mode: mode,
            pickedPoints: pickedPoints,
            innerPickedPoints: innerPicks,
            primaryAuxPickedPoints: primaryAuxPicks,
            secondaryAuxPickedPoints: secondaryAuxPicks,
            origin: origin,
            normal: normal,
            axisU: axisU,
            axisV: axisV,
            ap1Offset: ap1,
            ap2Offset: ap2,
            ap3Offset: ap3,
            ap4Offset: ap4,
            minU: -0.5,
            maxU: 0.5,
            minV: -0.5,
            maxV: 0.5,
            useSeededConnectedBounds: useSeededBounds,
            zoneMode: mode == .sevenPoint ? .coreOnly : .fullEnvelope,
            polarity: .inner,
            invertScope: .wholeScan,
            parentScopeBounds: nil,
            confidenceRating: rating,
            coreIndices: [],
            fringeIndices: [],
            outerFootprintIndices: [],
            invertedIndices: []
        )

        let normalOriented = resolveOrientedNormal(
            normal: model.normal,
            origin: model.origin,
            in: cloud,
            viewerPosition: nil
        )
        if simd_dot(normalOriented, model.normal) < 0 {
            model.flipNormal()
        }

        computeAutomaticPlanarLimits(for: &model, in: cloud, gapBridgeMeters: gapBridgeMeters)
        evaluateMembership(for: &model, in: cloud)
        return model
    }

    private struct PlanarCell2D: Hashable {
        let cu: Int32
        let cv: Int32
    }

    private struct CellSlabBounds {
        var minU: Float
        var maxU: Float
        var minV: Float
        var maxV: Float
        var count: Int
    }

    private struct CellMoments3D {
        var count = 0
        var sum = SIMD3<Double>.zero
        var xx = 0.0
        var xy = 0.0
        var xz = 0.0
        var yy = 0.0
        var yz = 0.0
        var zz = 0.0

        mutating func add(_ p: SIMD3<Float>) {
            let x = Double(p.x)
            let y = Double(p.y)
            let z = Double(p.z)
            count += 1
            sum += SIMD3<Double>(x, y, z)
            xx += x * x
            xy += x * y
            xz += x * z
            yy += y * y
            yz += y * z
            zz += z * z
        }

        static func combine(_ lhs: CellMoments3D, _ rhs: CellMoments3D) -> CellMoments3D {
            var out = lhs
            out.count += rhs.count
            out.sum += rhs.sum
            out.xx += rhs.xx
            out.xy += rhs.xy
            out.xz += rhs.xz
            out.yy += rhs.yy
            out.yz += rhs.yz
            out.zz += rhs.zz
            return out
        }

        func eigenDecomposition() -> (eigenvalues: [Double], eigenvectors: [SIMD3<Float>]) {
            guard count > 0 else {
                return ([0, 0, 0], [SIMD3(0, 1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, 1)])
            }
            let invN = 1.0 / Double(count)
            let mx = sum.x * invN
            let my = sum.y * invN
            let mz = sum.z * invN

            var a = [
                [xx - sum.x * mx, xy - sum.x * my, xz - sum.x * mz],
                [xy - sum.x * my, yy - sum.y * my, yz - sum.y * mz],
                [xz - sum.x * mz, yz - sum.y * mz, zz - sum.z * mz],
            ]
            var v = [
                [1.0, 0.0, 0.0],
                [0.0, 1.0, 0.0],
                [0.0, 0.0, 1.0],
            ]

            for _ in 0 ..< 12 {
                for (p, q) in [(0, 1), (0, 2), (1, 2)] {
                    let apq = a[p][q]
                    if abs(apq) < 1e-12 { continue }
                    let tau = (a[q][q] - a[p][p]) / (2.0 * apq)
                    let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                    let c = 1.0 / sqrt(1.0 + t * t)
                    let s = t * c

                    let app = a[p][p]
                    let aqq = a[q][q]
                    a[p][p] = app - t * apq
                    a[q][q] = aqq + t * apq
                    a[p][q] = 0.0
                    a[q][p] = 0.0

                    for r in 0 ..< 3 where r != p && r != q {
                        let arp = a[r][p]
                        let arq = a[r][q]
                        a[r][p] = c * arp - s * arq
                        a[p][r] = a[r][p]
                        a[r][q] = s * arp + c * arq
                        a[q][r] = a[r][q]
                    }

                    for r in 0 ..< 3 {
                        let vrp = v[r][p]
                        let vrq = v[r][q]
                        v[r][p] = c * vrp - s * vrq
                        v[r][q] = s * vrp + c * vrq
                    }
                }
            }

            let rawVals = [a[0][0], a[1][1], a[2][2]]
            let order = [0, 1, 2].sorted { rawVals[$0] < rawVals[$1] }
            let sortedVals = order.map { rawVals[$0] }
            let sortedVecs = order.map { idx -> SIMD3<Float> in
                let vec = SIMD3<Float>(Float(v[0][idx]), Float(v[1][idx]), Float(v[2][idx]))
                let len = simd_length(vec)
                return len > 1e-6 ? vec / len : SIMD3<Float>(0, 1, 0)
            }
            return (sortedVals, sortedVecs)
        }
    }

    private struct PlanarGridData {
        let cellSize: Float
        var slabCells: [PlanarCell2D: CellSlabBounds]
        var normalMoments: [PlanarCell2D: CellMoments3D]
        let seedRange: (minU: Float, maxU: Float, minV: Float, maxV: Float)
    }

    private struct PlanarCellClassification {
        let normalAligned: Set<PlanarCell2D>
        let rimEligible: Set<PlanarCell2D>
        let manifoldCore: Set<PlanarCell2D>
    }

    /// Computes automatic Top/Bottom/Left/Right limits using local 3D normal consistency,
    /// 2D-manifold anti-filament gating, 4-connected rim recovery, and U/V occupancy-cliff trimming
    /// (or full slab extents when `useSeededConnectedBounds == false`).
    public static func computeAutomaticPlanarLimits(
        for model: inout PlanarSelectionModel,
        in cloud: [PointVertex],
        gapBridgeMeters: Float = 0.14
    ) {
        var seedMinU = Float.greatestFiniteMagnitude
        var seedMaxU = -Float.greatestFiniteMagnitude
        var seedMinV = Float.greatestFiniteMagnitude
        var seedMaxV = -Float.greatestFiniteMagnitude
        for pt in model.pickedPoints {
            let rel = pt - model.origin
            let u = simd_dot(rel, model.axisU)
            let v = simd_dot(rel, model.axisV)
            seedMinU = min(seedMinU, u)
            seedMaxU = max(seedMaxU, u)
            seedMinV = min(seedMinV, v)
            seedMaxV = max(seedMaxV, v)
        }

        let lowDepth = model.ap3Offset ?? model.ap1Offset
        let highDepth = model.ap4Offset ?? model.ap2Offset
        let hasDepth = (highDepth - lowDepth) > 1e-4

        if !hasDepth {
            let pad: Float = 0.12
            model.minU = seedMinU - pad
            model.maxU = seedMaxU + pad
            model.minV = seedMinV - pad
            model.maxV = seedMaxV + pad
            return
        }

        if !model.useSeededConnectedBounds {
            var allMinU = seedMinU
            var allMaxU = seedMaxU
            var allMinV = seedMinV
            var allMaxV = seedMaxV
            for pt in cloud {
                let rel = pt.position - model.origin
                let d = simd_dot(rel, model.normal)
                guard d >= lowDepth, d <= highDepth else { continue }
                let u = simd_dot(rel, model.axisU)
                let v = simd_dot(rel, model.axisV)
                allMinU = min(allMinU, u)
                allMaxU = max(allMaxU, u)
                allMinV = min(allMinV, v)
                allMaxV = max(allMaxV, v)
            }
            model.minU = allMinU - 0.02
            model.maxU = allMaxU + 0.02
            model.minV = allMinV - 0.02
            model.maxV = allMaxV + 0.02
            return
        }

        let seedRange = (minU: seedMinU, maxU: seedMaxU, minV: seedMinV, maxV: seedMaxV)
        let filterLowConfidence = cloud.contains { $0.confidence >= 1 }
        let cellSize = estimateAdaptivePlanarCellSize(
            model: model,
            cloud: cloud,
            depthRange: (lowDepth, highDepth),
            filterLowConfidence: filterLowConfidence,
            gapBridgeMeters: gapBridgeMeters
        )
        let grid = buildPlanarGridData(
            model: model,
            cloud: cloud,
            cellSize: cellSize,
            seedRange: seedRange,
            filterLowConfidence: filterLowConfidence
        )
        let classes = classifyPlanarCells(grid: grid, planeNormal: model.normal)
        let finalCells = growPlanarComponent(model: model, grid: grid, classes: classes)
        let surviving = trimPlanarOccupancyCliff(
            cells: finalCells,
            pickedPoints: model.pickedPoints,
            model: model,
            cellSize: grid.cellSize
        )

        var compMinU = seedMinU
        var compMaxU = seedMaxU
        var compMinV = seedMinV
        var compMaxV = seedMaxV
        for cell in surviving {
            guard let b = grid.slabCells[cell] else { continue }
            compMinU = min(compMinU, b.minU)
            compMaxU = max(compMaxU, b.maxU)
            compMinV = min(compMinV, b.minV)
            compMaxV = max(compMaxV, b.maxV)
        }

        model.minU = compMinU - 0.02
        model.maxU = compMaxU + 0.02
        model.minV = compMinV - 0.02
        model.maxV = compMaxV + 0.02
    }

    private static func estimateAdaptivePlanarCellSize(
        model: PlanarSelectionModel,
        cloud: [PointVertex],
        depthRange: (low: Float, high: Float),
        filterLowConfidence: Bool,
        gapBridgeMeters: Float
    ) -> Float {
        let fallback = min(gapBridgeMeters, 0.08)
        let anchorRadiusSq: Float = 0.45 * 0.45
        var nearOrigin: [SIMD3<Float>] = []
        nearOrigin.reserveCapacity(160)

        for pt in cloud {
            if filterLowConfidence, pt.confidence == 0 { continue }
            let rel = pt.position - model.origin
            let d = simd_dot(rel, model.normal)
            guard d >= depthRange.low, d <= depthRange.high else { continue }
            if simd_length_squared(rel) <= anchorRadiusSq {
                nearOrigin.append(pt.position)
                if nearOrigin.count >= 160 { break }
            }
        }

        var samples = nearOrigin
        if samples.count < 16, let firstPick = model.pickedPoints.first {
            samples.removeAll(keepingCapacity: true)
            for pt in cloud {
                if filterLowConfidence, pt.confidence == 0 { continue }
                let rel = pt.position - model.origin
                let d = simd_dot(rel, model.normal)
                guard d >= depthRange.low, d <= depthRange.high else { continue }
                if simd_length_squared(pt.position - firstPick) <= anchorRadiusSq {
                    samples.append(pt.position)
                    if samples.count >= 160 { break }
                }
            }
        }

        guard samples.count >= 8 else { return max(0.055, fallback) }
        let queryCount = min(40, samples.count)
        let minDistSq: Float = 0.002 * 0.002
        var nnDistances: [Float] = []
        nnDistances.reserveCapacity(queryCount)

        for i in 0 ..< queryCount {
            let a = samples[i]
            var bestSq = Float.greatestFiniteMagnitude
            for j in 0 ..< samples.count where j != i {
                let dSq = simd_length_squared(samples[j] - a)
                if dSq > minDistSq, dSq < bestSq {
                    bestSq = dSq
                }
            }
            if bestSq < Float.greatestFiniteMagnitude {
                nnDistances.append(sqrt(bestSq))
            }
        }

        guard nnDistances.count >= 8 else { return max(0.055, fallback) }
        nnDistances.sort()
        let mid = nnDistances.count / 2
        let sMed = nnDistances.count.isMultiple(of: 2)
            ? 0.5 * (nnDistances[mid - 1] + nnDistances[mid])
            : nnDistances[mid]
        return max(0.055, min(gapBridgeMeters, sMed * 1.65))
    }

    private static func buildPlanarGridData(
        model: PlanarSelectionModel,
        cloud: [PointVertex],
        cellSize: Float,
        seedRange: (minU: Float, maxU: Float, minV: Float, maxV: Float),
        filterLowConfidence: Bool
    ) -> PlanarGridData {
        let lowDepth = model.ap3Offset ?? model.ap1Offset
        let highDepth = model.ap4Offset ?? model.ap2Offset
        let normalContextMargin: Float = 0.075
        let lowContext = lowDepth - normalContextMargin
        let highContext = highDepth + normalContextMargin
        let invCell = 1.0 / cellSize

        var slabCells: [PlanarCell2D: CellSlabBounds] = [:]
        var normalMoments: [PlanarCell2D: CellMoments3D] = [:]

        for pt in cloud {
            if filterLowConfidence, pt.confidence == 0 { continue }
            let rel = pt.position - model.origin
            let d = simd_dot(rel, model.normal)
            guard d >= lowContext, d <= highContext else { continue }

            let u = simd_dot(rel, model.axisU)
            let v = simd_dot(rel, model.axisV)
            let cell = PlanarCell2D(cu: Int32(floor(u * invCell)), cv: Int32(floor(v * invCell)))

            var moment = normalMoments[cell] ?? CellMoments3D()
            moment.add(pt.position)
            normalMoments[cell] = moment

            guard d >= lowDepth, d <= highDepth else { continue }
            if var existing = slabCells[cell] {
                existing.minU = min(existing.minU, u)
                existing.maxU = max(existing.maxU, u)
                existing.minV = min(existing.minV, v)
                existing.maxV = max(existing.maxV, v)
                existing.count += 1
                slabCells[cell] = existing
            } else {
                slabCells[cell] = CellSlabBounds(minU: u, maxU: u, minV: v, maxV: v, count: 1)
            }
        }

        return PlanarGridData(
            cellSize: cellSize,
            slabCells: slabCells,
            normalMoments: normalMoments,
            seedRange: seedRange
        )
    }

    private static func classifyPlanarCells(
        grid: PlanarGridData,
        planeNormal: SIMD3<Float>
    ) -> PlanarCellClassification {
        var normalAligned = Set<PlanarCell2D>()
        var rimEligible = Set<PlanarCell2D>()

        for cell in grid.slabCells.keys {
            var pooled = CellMoments3D()
            for du in Int32(-1) ... Int32(1) {
                for dv in Int32(-1) ... Int32(1) {
                    if let m = grid.normalMoments[PlanarCell2D(cu: cell.cu + du, cv: cell.cv + dv)] {
                        pooled = CellMoments3D.combine(pooled, m)
                    }
                }
            }

            if pooled.count >= 4 {
                let eigen = pooled.eigenDecomposition()
                let l1 = eigen.eigenvalues[1]
                let l2 = eigen.eigenvalues[2]
                let alignment = l1 > 1e-6 ? abs(simd_dot(eigen.eigenvectors[0], planeNormal)) : 1.0
                let planarityRatio = l2 > 1e-6 ? (l1 / l2) : 1.0
                if alignment >= 0.85, planarityRatio >= 0.06 {
                    normalAligned.insert(cell)
                }
                if alignment >= 0.45 {
                    rimEligible.insert(cell)
                }
            } else {
                normalAligned.insert(cell)
                rimEligible.insert(cell)
            }
        }

        var manifoldCore = Set<PlanarCell2D>()
        for cell in normalAligned {
            let hasHoriz = normalAligned.contains(PlanarCell2D(cu: cell.cu - 1, cv: cell.cv))
                || normalAligned.contains(PlanarCell2D(cu: cell.cu + 1, cv: cell.cv))
            let hasVert = normalAligned.contains(PlanarCell2D(cu: cell.cu, cv: cell.cv - 1))
                || normalAligned.contains(PlanarCell2D(cu: cell.cu, cv: cell.cv + 1))
            if hasHoriz, hasVert {
                manifoldCore.insert(cell)
            }
        }

        return PlanarCellClassification(
            normalAligned: normalAligned,
            rimEligible: rimEligible,
            manifoldCore: manifoldCore
        )
    }

    private static func growPlanarComponent(
        model: PlanarSelectionModel,
        grid: PlanarGridData,
        classes: PlanarCellClassification
    ) -> Set<PlanarCell2D> {
        let invCell = 1.0 / grid.cellSize
        func seedQueue(in allowed: Set<PlanarCell2D>) -> [PlanarCell2D] {
            var seen = Set<PlanarCell2D>()
            var queue: [PlanarCell2D] = []
            for pt in model.pickedPoints {
                let rel = pt - model.origin
                let cu = Int32(floor(simd_dot(rel, model.axisU) * invCell))
                let cv = Int32(floor(simd_dot(rel, model.axisV) * invCell))
                for du in Int32(-1) ... Int32(1) {
                    for dv in Int32(-1) ... Int32(1) {
                        let c = PlanarCell2D(cu: cu + du, cv: cv + dv)
                        if allowed.contains(c), seen.insert(c).inserted {
                            queue.append(c)
                        }
                    }
                }
            }
            return queue
        }

        let activeCore: Set<PlanarCell2D>
        let initialQueue: [PlanarCell2D]
        let manifoldSeeds = seedQueue(in: classes.manifoldCore)
        if !manifoldSeeds.isEmpty {
            activeCore = classes.manifoldCore
            initialQueue = manifoldSeeds
        } else {
            let alignedSeeds = seedQueue(in: classes.normalAligned)
            if !alignedSeeds.isEmpty {
                activeCore = classes.normalAligned
                initialQueue = alignedSeeds
            } else {
                activeCore = classes.rimEligible
                initialQueue = seedQueue(in: classes.rimEligible)
            }
        }

        var visitedCore = Set<PlanarCell2D>(initialQueue)
        var queue = initialQueue
        var head = 0
        while head < queue.count {
            let curr = queue[head]
            head += 1
            for du in Int32(-1) ... Int32(1) {
                for dv in Int32(-1) ... Int32(1) {
                    if du == 0, dv == 0 { continue }
                    let next = PlanarCell2D(cu: curr.cu + du, cv: curr.cv + dv)
                    if activeCore.contains(next), visitedCore.insert(next).inserted {
                        queue.append(next)
                    }
                }
            }
        }

        var finalCells = visitedCore
        let cardinalOffsets: [(Int32, Int32)] = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        for cell in visitedCore {
            for (du, dv) in cardinalOffsets {
                let nb = PlanarCell2D(cu: cell.cu + du, cv: cell.cv + dv)
                if grid.slabCells[nb] != nil, classes.rimEligible.contains(nb) {
                    finalCells.insert(nb)
                }
            }
        }
        return finalCells
    }

    private static func trimPlanarOccupancyCliff(
        cells: Set<PlanarCell2D>,
        pickedPoints: [SIMD3<Float>],
        model: PlanarSelectionModel,
        cellSize: Float
    ) -> Set<PlanarCell2D> {
        guard !cells.isEmpty else { return cells }
        let invCell = 1.0 / cellSize

        var seedCuMin = Int32.max
        var seedCuMax = Int32.min
        var seedCvMin = Int32.max
        var seedCvMax = Int32.min
        for pt in pickedPoints {
            let rel = pt - model.origin
            let cu = Int32(floor(simd_dot(rel, model.axisU) * invCell))
            let cv = Int32(floor(simd_dot(rel, model.axisV) * invCell))
            seedCuMin = min(seedCuMin, cu)
            seedCuMax = max(seedCuMax, cu)
            seedCvMin = min(seedCvMin, cv)
            seedCvMax = max(seedCvMax, cv)
        }

        var colCounts: [Int32: Int] = [:]
        var rowCounts: [Int32: Int] = [:]
        for cell in cells {
            colCounts[cell.cu, default: 0] += 1
            rowCounts[cell.cv, default: 0] += 1
        }

        func medianValue(_ values: [Int]) -> Int {
            guard !values.isEmpty else { return 0 }
            let sorted = values.sorted()
            return sorted[sorted.count / 2]
        }

        let medCol = medianValue(Array(colCounts.values))
        let medRow = medianValue(Array(rowCounts.values))

        var minCol = colCounts.keys.min() ?? seedCuMin
        var maxCol = colCounts.keys.max() ?? seedCuMax
        if medCol >= 6 {
            while minCol < seedCuMin, (colCounts[minCol] ?? 0) <= 1 {
                minCol += 1
            }
            while maxCol > seedCuMax, (colCounts[maxCol] ?? 0) <= 1 {
                maxCol -= 1
            }
        }

        var minRow = rowCounts.keys.min() ?? seedCvMin
        var maxRow = rowCounts.keys.max() ?? seedCvMax
        if medRow >= 6 {
            while minRow < seedCvMin, (rowCounts[minRow] ?? 0) <= 1 {
                minRow += 1
            }
            while maxRow > seedCvMax, (rowCounts[maxRow] ?? 0) <= 1 {
                maxRow -= 1
            }
        }

        return cells.filter { cell in
            cell.cu >= minCol && cell.cu <= maxCol && cell.cv >= minRow && cell.cv <= maxRow
        }
    }

    /// Applies holistic `SceneTopologyGraph` role, edge summary, and optional patch-snapped bounds to a planar selection.
    public static func applyTopologyContext(
        for model: inout PlanarSelectionModel,
        topology: SceneTopologyGraph?,
        in cloud: [PointVertex],
        snapBounds: Bool = true
    ) {
        guard let patch = topology?.matchingPatch(for: model) else {
            model.matchedTopologyPatchID = nil
            model.matchedTopologyRole = nil
            model.topologyEdgeSummary = nil
            return
        }

        model.matchedTopologyPatchID = patch.id
        model.matchedTopologyRole = patch.role
        model.topologyEdgeSummary = "\(patch.role.displayTitle) • \(patch.edgeBadgeSummary)"

        guard snapBounds, model.useSeededConnectedBounds else { return }

        let corners = patch.worldQuadCorners()
        var patchMinU = Float.greatestFiniteMagnitude
        var patchMaxU = -Float.greatestFiniteMagnitude
        var patchMinV = Float.greatestFiniteMagnitude
        var patchMaxV = -Float.greatestFiniteMagnitude
        for corner in corners {
            let rel = corner - model.origin
            let u = simd_dot(rel, model.axisU)
            let v = simd_dot(rel, model.axisV)
            patchMinU = min(patchMinU, u)
            patchMaxU = max(patchMaxU, u)
            patchMinV = min(patchMinV, v)
            patchMaxV = max(patchMaxV, v)
        }

        var seedMinU = Float.greatestFiniteMagnitude
        var seedMaxU = -Float.greatestFiniteMagnitude
        var seedMinV = Float.greatestFiniteMagnitude
        var seedMaxV = -Float.greatestFiniteMagnitude
        var allSeedsContained = true
        for pt in model.pickedPoints {
            let rel = pt - model.origin
            let u = simd_dot(rel, model.axisU)
            let v = simd_dot(rel, model.axisV)
            seedMinU = min(seedMinU, u)
            seedMaxU = max(seedMaxU, u)
            seedMinV = min(seedMinV, v)
            seedMaxV = max(seedMaxV, v)
            if u < patchMinU - 0.15 || u > patchMaxU + 0.15 || v < patchMinV - 0.15 || v > patchMaxV + 0.15 {
                allSeedsContained = false
            }
        }

        if allSeedsContained, patchMaxU > patchMinU + 0.05, patchMaxV > patchMinV + 0.05 {
            model.minU = min(patchMinU, seedMinU) - 0.02
            model.maxU = max(patchMaxU, seedMaxU) + 0.02
            model.minV = min(patchMinV, seedMinV) - 0.02
            model.maxV = max(patchMaxV, seedMaxV) + 0.02
            evaluateMembership(for: &model, in: cloud)
        }
    }

    /// Evaluates Core, Fringe, Outer-Footprint, and Inverted point sets for the active planar primitive.
    public static func evaluateMembership(for model: inout PlanarSelectionModel, in cloud: [PointVertex]) {
        var core: [Int] = []
        var fringe: [Int] = []
        var outerFootprint: [Int] = []

        let ap1 = model.ap1Offset
        let ap2 = model.ap2Offset
        let ap3 = model.ap3Offset
        let ap4 = model.ap4Offset
        let lowOuter = ap3 ?? ap1
        let highOuter = ap4 ?? ap2
        let epsilon: Float = (highOuter - lowOuter) < 1e-5 ? 0.0005 : 0.0

        for (index, pt) in cloud.enumerated() {
            let rel = pt.position - model.origin
            let u = simd_dot(rel, model.axisU)
            let v = simd_dot(rel, model.axisV)
            let insideFootprint = (u >= model.minU && u <= model.maxU && v >= model.minV && v <= model.maxV)

            let d = simd_dot(rel, model.normal)
            let inCore = d >= (ap1 - epsilon) && d <= (ap2 + epsilon)
            let inOuterBand = !inCore && d >= (lowOuter - epsilon) && d <= (highOuter + epsilon)

            if insideFootprint {
                if inCore {
                    core.append(index)
                } else if inOuterBand {
                    fringe.append(index)
                } else {
                    // Inside T/B/L/R footprint but strictly outside the slab depth
                    outerFootprint.append(index)
                }
            }
        }

        model.coreIndices = core
        model.fringeIndices = fringe
        model.outerFootprintIndices = outerFootprint

        // Compute exact inverted complement according to InvertScope
        let innerSet = Set(model.innerZoneIndices)
        var inverted: [Int] = []
        inverted.reserveCapacity(max(0, cloud.count - innerSet.count))
        let scopeBox = model.invertScope == .withinParentBounds ? model.parentScopeBounds : nil

        for (index, pt) in cloud.enumerated() where !innerSet.contains(index) {
            if let scopeBox, !scopeBox.contains(pt.position) {
                continue
            }
            inverted.append(index)
        }
        model.invertedIndices = inverted
    }

    /// Infers pairwise spatial relationships across planar groups plus MEP banks and wall/slab penetrations.
    public static func inferRelationships(
        between groups: [PointGroup],
        mepRuns: [MEPRunPrimitive3D] = [],
        banks: [MEPBank3D] = [],
        penetrations: [Penetration3D] = []
    ) -> [SpatialRelationship] {
        var relationships = inferRelationships(between: groups)

        let runMap = Dictionary(uniqueKeysWithValues: mepRuns.map { ($0.id, $0) })
        for bank in banks {
            for memberID in bank.memberIDs {
                let name = runMap[memberID]?.name ?? "MEP Run"
                relationships.append(
                    SpatialRelationship(
                        sourceGroupID: memberID,
                        targetGroupID: bank.id,
                        sourceName: name,
                        targetName: bank.name,
                        kind: .memberOfBank(spacingMeters: bank.averageOCSpacingMeters)
                    )
                )
            }
        }

        for pen in penetrations {
            relationships.append(
                SpatialRelationship(
                    sourceGroupID: pen.mepRunID,
                    targetGroupID: pen.hostPlaneGroupID,
                    sourceName: pen.mepRunName,
                    targetName: pen.hostPlaneName,
                    kind: .penetrates(
                        elevationAFFMeters: pen.elevationAFFMeters,
                        cornerOffsetMeters: pen.nearestCornerOffsetMeters
                    )
                )
            )
        }

        return relationships
    }

    /// Infers pairwise spatial relationships (Coplanar, Parallel with offset, Orthogonal) across classified planar groups.
    public static func inferRelationships(between groups: [PointGroup]) -> [SpatialRelationship] {
        let planarGroups = groups.compactMap { group -> (PointGroup, PlanarObjectSummary)? in
            guard let summary = group.planeSummary else { return nil }
            return (group, summary)
        }

        var relationships: [SpatialRelationship] = []
        for i in 0 ..< planarGroups.count {
            for j in (i + 1) ..< planarGroups.count {
                let (gA, pA) = planarGroups[i]
                let (gB, pB) = planarGroups[j]
                let nA = simd_normalize(pA.normal)
                let nB = simd_normalize(pB.normal)
                let dotAbs = min(1.0, abs(simd_dot(nA, nB)))
                let angleDeg = acos(dotAbs) * 180.0 / .pi

                if angleDeg <= 6.0 {
                    let offset = abs(simd_dot(pB.origin - pA.origin, nA))
                    let kind: SpatialRelationshipKind = offset <= 0.08 ? .coplanar : .parallel(offsetMeters: offset)
                    relationships.append(
                        SpatialRelationship(
                            sourceGroupID: gA.id,
                            targetGroupID: gB.id,
                            sourceName: gA.name,
                            targetName: gB.name,
                            kind: kind
                        )
                    )
                } else if abs(angleDeg - 90.0) <= 6.0 {
                    relationships.append(
                        SpatialRelationship(
                            sourceGroupID: gA.id,
                            targetGroupID: gB.id,
                            sourceName: gA.name,
                            targetName: gB.name,
                            kind: .orthogonal(angleDegrees: angleDeg)
                        )
                    )
                }
            }
        }
        return relationships
    }

    /// Evaluates PCA + all well-conditioned C(N, 3) candidate planes against the LOCAL point cloud
    /// around the picked points, strongly penalizing excess perpendicular spread across the picked points,
    /// then refines the winning Central Plane (CP) normal using local coplanar inliers so CP never tilts.
    private static func selectBestCentralPlane(
        from pickedPoints: [SIMD3<Float>],
        in cloud: [PointVertex],
        pcaCentroid: SIMD3<Float>,
        pcaNormal: SIMD3<Float>
    ) -> (origin: SIMD3<Float>, normal: SIMD3<Float>, innerPoints: [SIMD3<Float>], outerPoints: [SIMD3<Float>]) {
        let count = pickedPoints.count

        let maxPickRadius = pickedPoints.map { simd_distance($0, pcaCentroid) }.max() ?? 0.5
        let searchRadius = max(0.6, maxPickRadius + 0.5)
        let searchRadiusSq = searchRadius * searchRadius

        var localSample: [SIMD3<Float>] = []
        if !cloud.isEmpty {
            let strideStep = max(1, cloud.count / 6000)
            localSample.reserveCapacity(min(cloud.count, 3000))
            for idx in Swift.stride(from: 0, to: cloud.count, by: strideStep) {
                let pt = cloud[idx]
                if pt.confidence == 0 { continue }
                let pos = pt.position
                if simd_distance_squared(pos, pcaCentroid) <= searchRadiusSq {
                    localSample.append(pos)
                }
            }
        }

        struct Candidate {
            let origin: SIMD3<Float>
            let normal: SIMD3<Float>
            let inner: [SIMD3<Float>]
            let outer: [SIMD3<Float>]
        }

        var candidates: [Candidate] = []
        candidates.reserveCapacity(40)

        let sortedByPCA = pickedPoints.sorted { simd_dot($0 - pcaCentroid, pcaNormal) < simd_dot($1 - pcaCentroid, pcaNormal) }
        let innerStart = (count - 3) / 2
        let pcaInner = Array(sortedByPCA[innerStart ..< (innerStart + 3)])
        let pcaOuter = Array(sortedByPCA[0 ..< innerStart]) + Array(sortedByPCA[(innerStart + 3) ..< count])
        let pcaInnerOrigin = (pcaInner[0] + pcaInner[1] + pcaInner[2]) / 3.0
        candidates.append(Candidate(origin: pcaInnerOrigin, normal: pcaNormal, inner: pcaInner, outer: pcaOuter))

        for i in 0 ..< count {
            for j in (i + 1) ..< count {
                for k in (j + 1) ..< count {
                    let p0 = pickedPoints[i]
                    let p1 = pickedPoints[j]
                    let p2 = pickedPoints[k]
                    let e0 = simd_distance(p0, p1)
                    let e1 = simd_distance(p1, p2)
                    let e2 = simd_distance(p2, p0)
                    let longestEdge = max(e0, max(e1, e2))
                    guard longestEdge > 0.02 else { continue }

                    let cross = simd_cross(p1 - p0, p2 - p0)
                    let area2 = simd_length(cross)
                    let altitude = area2 / longestEdge
                    guard altitude >= 0.04 else { continue }

                    var unitNormal = cross / area2
                    if simd_dot(unitNormal, pcaNormal) < 0 {
                        unitNormal = -unitNormal
                    }
                    let origin = (p0 + p1 + p2) / 3.0
                    let inner = [p0, p1, p2]
                    var outer: [SIMD3<Float>] = []
                    outer.reserveCapacity(count - 3)
                    for idx in 0 ..< count where idx != i && idx != j && idx != k {
                        outer.append(pickedPoints[idx])
                    }
                    candidates.append(Candidate(origin: origin, normal: unitNormal, inner: inner, outer: outer))
                }
            }
        }

        let inlierThreshold: Float = 0.022
        let sampleCount = max(1, localSample.count)
        var bestScore = -Double.greatestFiniteMagnitude
        var winner = candidates[0]

        for candidate in candidates {
            let allDists = pickedPoints.map { simd_dot($0 - candidate.origin, candidate.normal) }
            let totalSpan = Double((allDists.max() ?? 0) - (allDists.min() ?? 0))

            let outerDists = candidate.outer.map { simd_dot($0 - candidate.origin, candidate.normal) }
            let hasNeg = outerDists.contains { $0 < -1e-4 }
            let hasPos = outerDists.contains { $0 > 1e-4 }

            var localInliers = 0
            for s in localSample where abs(simd_dot(s - candidate.origin, candidate.normal)) <= inlierThreshold {
                localInliers += 1
            }
            let inlierRatio = Double(localInliers) / Double(sampleCount)

            let straddleBonus = (hasNeg && hasPos) ? 0.06 : 0.0
            let score = inlierRatio * 3.0 - totalSpan * 2.5 + straddleBonus
            if score > bestScore {
                bestScore = score
                winner = candidate
            }
        }

        var finalNormal = winner.normal
        var finalOrigin = winner.origin
        var finalInner = winner.inner
        var finalOuter = winner.outer

        let refineInliers = localSample.filter { abs(simd_dot($0 - winner.origin, winner.normal)) <= inlierThreshold }
        if refineInliers.count >= 25 {
            let refined = computePCANormal(of: refineInliers)
            if refined.isValid {
                var n = refined.normal
                if simd_dot(n, winner.normal) < 0 { n = -n }
                if simd_dot(n, winner.normal) > 0.99 {
                    finalNormal = n
                    let reSorted = pickedPoints.sorted { simd_dot($0 - pcaCentroid, finalNormal) < simd_dot($1 - pcaCentroid, finalNormal) }
                    finalInner = Array(reSorted[innerStart ..< (innerStart + 3)])
                    finalOuter = Array(reSorted[0 ..< innerStart]) + Array(reSorted[(innerStart + 3) ..< count])
                    finalOrigin = (finalInner[0] + finalInner[1] + finalInner[2]) / 3.0
                }
            }
        }

        return (origin: finalOrigin, normal: finalNormal, innerPoints: finalInner, outerPoints: finalOuter)
    }

    private static func buildLocalFrame(normal: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>) {
        let worldUp = SIMD3<Float>(0, 1, 0)
        if abs(simd_dot(normal, worldUp)) < 0.7 {
            let vProj = worldUp - normal * simd_dot(worldUp, normal)
            let axisV = simd_normalize(vProj)
            let axisU = simd_normalize(simd_cross(axisV, normal))
            return (axisU, axisV)
        } else {
            let refX = SIMD3<Float>(1, 0, 0)
            let uProj = refX - normal * simd_dot(refX, normal)
            let axisU = simd_length(uProj) > 1e-4 ? simd_normalize(uProj) : SIMD3<Float>(0, 0, 1)
            let axisV = simd_normalize(simd_cross(normal, axisU))
            return (axisU, axisV)
        }
    }

    /// Computes eigenvalues & eigenvectors of the 3x3 covariance matrix via cyclic Jacobi rotations.
    public static func computeEigenDecomposition(of points: [SIMD3<Float>]) -> (
        centroid: SIMD3<Float>,
        eigenvalues: [Double],
        eigenvectors: [SIMD3<Float>]
    ) {
        let n = Float(points.count)
        let centroid = points.reduce(SIMD3<Float>.zero, +) / max(n, 1)

        var a00: Double = 0, a01: Double = 0, a02: Double = 0
        var a11: Double = 0, a12: Double = 0, a22: Double = 0

        for p in points {
            let d = p - centroid
            let dx = Double(d.x), dy = Double(d.y), dz = Double(d.z)
            a00 += dx * dx
            a01 += dx * dy
            a02 += dx * dz
            a11 += dy * dy
            a12 += dy * dz
            a22 += dz * dz
        }

        var a = [
            [a00, a01, a02],
            [a01, a11, a12],
            [a02, a12, a22],
        ]
        var v = [
            [1.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            [0.0, 0.0, 1.0],
        ]

        for _ in 0 ..< 12 {
            let pairs = [(0, 1), (0, 2), (1, 2)]
            for (p, q) in pairs {
                let apq = a[p][q]
                if abs(apq) < 1e-12 { continue }
                let tau = (a[q][q] - a[p][p]) / (2.0 * apq)
                let t = tau >= 0 ? 1.0 / (tau + sqrt(1.0 + tau * tau)) : -1.0 / (-tau + sqrt(1.0 + tau * tau))
                let c = 1.0 / sqrt(1.0 + t * t)
                let s = t * c

                let app = a[p][p]
                let aqq = a[q][q]
                a[p][p] = app - t * apq
                a[q][q] = aqq + t * apq
                a[p][q] = 0.0
                a[q][p] = 0.0

                for r in 0 ..< 3 where r != p && r != q {
                    let arp = a[r][p]
                    let arq = a[r][q]
                    a[r][p] = c * arp - s * arq
                    a[p][r] = a[r][p]
                    a[r][q] = s * arp + c * arq
                    a[q][r] = a[r][q]
                }

                for r in 0 ..< 3 {
                    let vrp = v[r][p]
                    let vrq = v[r][q]
                    v[r][p] = c * vrp - s * vrq
                    v[r][q] = s * vrp + c * vrq
                }
            }
        }

        let rawVals = [a[0][0], a[1][1], a[2][2]]
        let order = [0, 1, 2].sorted { rawVals[$0] < rawVals[$1] }
        let sortedVals = order.map { rawVals[$0] }
        let sortedVecs = order.map { idx -> SIMD3<Float> in
            let vec = SIMD3<Float>(Float(v[0][idx]), Float(v[1][idx]), Float(v[2][idx]))
            let len = simd_length(vec)
            return len > 1e-6 ? vec / len : SIMD3<Float>(0, 1, 0)
        }
        return (centroid, sortedVals, sortedVecs)
    }

    /// Computes RMS signed perpendicular distance (in meters) from selected points to the fitted Central Plane.
    public static func computeFlatnessRMS(
        indices: [Int],
        plane: PlanarSelectionModel,
        in cloud: [PointVertex]
    ) -> Float {
        guard !indices.isEmpty else { return 0 }
        let n = simd_length(plane.normal) > 1e-5 ? simd_normalize(plane.normal) : SIMD3<Float>(0, 0, 1)
        var sumSq: Double = 0
        var count = 0
        for idx in indices where idx >= 0 && idx < cloud.count {
            let d = Double(simd_dot(cloud[idx].position - plane.origin, n))
            sumSq += d * d
            count += 1
        }
        guard count > 0 else { return 0 }
        return Float(sqrt(sumSq / Double(count)))
    }

    /// Orients a plane normal so `+normal` always points away from the room interior / scanner into the solid.
    public static func orientNormalAwayFromInterior(
        normal: SIMD3<Float>,
        origin: SIMD3<Float>,
        interiorCentroid: SIMD3<Float>,
        viewerPosition: SIMD3<Float>? = nil
    ) -> SIMD3<Float> {
        let len = simd_length(normal)
        guard len > 1e-6 else { return SIMD3<Float>(0, 0, -1) }
        let n = normal / len

        if abs(n.y) > 0.78 {
            if origin.y < interiorCentroid.y {
                return n.y > 0 ? -n : n
            } else {
                return n.y < 0 ? -n : n
            }
        }

        let dInterior = simd_dot(origin - interiorCentroid, n)
        if abs(dInterior) >= 0.40 {
            return dInterior < 0 ? -n : n
        }

        if let viewer = viewerPosition {
            let dViewer = simd_dot(origin - viewer, n)
            if abs(dViewer) > 0.05, dViewer < 0 {
                return -n
            }
        }
        return n
    }

    /// Re-orients an already fitted planar selection away from the room interior / viewer eye position.
    /// Perimeter walls (`>= 88%` of cloud on one side) always face outward; interior partitions face away from `viewerPosition`.
    public static func orientPlanarSelection(
        _ model: inout PlanarSelectionModel,
        in cloud: [PointVertex],
        viewerPosition: SIMD3<Float>?
    ) {
        let desired = resolveOrientedNormal(
            normal: model.normal,
            origin: model.origin,
            in: cloud,
            viewerPosition: viewerPosition
        )
        if simd_dot(desired, model.normal) < 0 {
            model.flipNormal()
            evaluateMembership(for: &model, in: cloud)
        }
    }

    private static func resolveOrientedNormal(
        normal: SIMD3<Float>,
        origin: SIMD3<Float>,
        in cloud: [PointVertex],
        viewerPosition: SIMD3<Float>?
    ) -> SIMD3<Float> {
        let len = simd_length(normal)
        guard len > 1e-6 else { return SIMD3<Float>(0, 0, -1) }
        let n = normal / len
        let centroid = cloudInteriorCentroid(of: cloud)

        // Horizontal planes: floors point downward (-Y), ceilings upward (+Y)
        if abs(n.y) > 0.78 {
            if origin.y < centroid.y {
                return n.y > 0 ? -n : n
            } else {
                return n.y < 0 ? -n : n
            }
        }

        // Two-sided cloud split check distinguishes perimeter walls from interior partitions
        let balance = cloudSideBalance(origin: origin, normal: n, in: cloud)
        let total = balance.posCount + balance.negCount
        if total >= 20 {
            let minorFraction = Double(min(balance.posCount, balance.negCount)) / Double(total)
            if minorFraction < 0.12 {
                return balance.posCount > balance.negCount ? -n : n
            }
            if let viewer = viewerPosition {
                let dViewer = simd_dot(origin - viewer, n)
                if abs(dViewer) > 0.05 {
                    return dViewer < 0 ? -n : n
                }
            }
        }

        return orientNormalAwayFromInterior(
            normal: n,
            origin: origin,
            interiorCentroid: centroid,
            viewerPosition: viewerPosition
        )
    }

    private static func cloudSideBalance(
        origin: SIMD3<Float>,
        normal: SIMD3<Float>,
        in cloud: [PointVertex]
    ) -> (posCount: Int, negCount: Int) {
        guard !cloud.isEmpty else { return (0, 0) }
        let step = max(1, cloud.count / 2048)
        let margin: Float = 0.25
        var posCount = 0
        var negCount = 0
        for idx in Swift.stride(from: 0, to: cloud.count, by: step) {
            let d = simd_dot(cloud[idx].position - origin, normal)
            if d > margin {
                posCount += 1
            } else if d < -margin {
                negCount += 1
            }
        }
        return (posCount, negCount)
    }

    private static func cloudInteriorCentroid(of cloud: [PointVertex]) -> SIMD3<Float> {
        guard !cloud.isEmpty else { return .zero }
        let step = max(1, cloud.count / 4096)
        var sum = SIMD3<Double>.zero
        var count: Double = 0
        for idx in Swift.stride(from: 0, to: cloud.count, by: step) {
            let pt = cloud[idx]
            sum += SIMD3<Double>(Double(pt.x), Double(pt.y), Double(pt.z))
            count += 1
        }
        guard count > 0 else { return .zero }
        let avg = sum / count
        return SIMD3<Float>(Float(avg.x), Float(avg.y), Float(avg.z))
    }

    private static func computePCANormal(of points: [SIMD3<Float>]) -> (centroid: SIMD3<Float>, normal: SIMD3<Float>, isValid: Bool) {
        let eigen = computeEigenDecomposition(of: points)
        let isValid = eigen.eigenvalues[1] > 1e-6
        return (eigen.centroid, eigen.eigenvectors[0], isValid)
    }
}
