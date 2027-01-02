import Foundation
import simd

public struct WallOpening3D: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var parentWallName: String
    public var parentWallGroupID: UUID?
    public let openingClass: SemanticClass // .door, .window, or .penetration
    public let widthMeters: Float
    public let heightMeters: Float
    public var sillHeightAFFMeters: Float
    public var headerHeightAFFMeters: Float
    public var distanceFromLeftCornerMeters: Float
    public var distanceFromRightCornerMeters: Float
    /// 4 world-space frame corners (BL, BR, TR, TL) lying on the host wall plane.
    public var corners: [SIMD3<Float>]
    public var bimProfile: IFCBIMProfile?

    public init(
        id: UUID = UUID(),
        name: String? = nil,
        parentWallName: String,
        parentWallGroupID: UUID? = nil,
        openingClass: SemanticClass,
        widthMeters: Float,
        heightMeters: Float,
        sillHeightAFFMeters: Float,
        headerHeightAFFMeters: Float,
        distanceFromLeftCornerMeters: Float,
        distanceFromRightCornerMeters: Float,
        corners: [SIMD3<Float>],
        bimProfile: IFCBIMProfile? = nil
    ) {
        self.id = id
        self.name = name ?? "\(openingClass.title) — \(parentWallName)"
        self.parentWallName = parentWallName
        self.parentWallGroupID = parentWallGroupID
        self.openingClass = openingClass
        self.widthMeters = widthMeters
        self.heightMeters = heightMeters
        self.sillHeightAFFMeters = sillHeightAFFMeters
        self.headerHeightAFFMeters = headerHeightAFFMeters
        self.distanceFromLeftCornerMeters = distanceFromLeftCornerMeters
        self.distanceFromRightCornerMeters = distanceFromRightCornerMeters
        self.corners = corners
        self.bimProfile = bimProfile
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        parentWallName = try c.decode(String.self, forKey: .parentWallName)
        parentWallGroupID = try c.decodeIfPresent(UUID.self, forKey: .parentWallGroupID)
        openingClass = try c.decode(SemanticClass.self, forKey: .openingClass)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "\(openingClass.title) — \(parentWallName)"
        widthMeters = try c.decode(Float.self, forKey: .widthMeters)
        heightMeters = try c.decode(Float.self, forKey: .heightMeters)
        sillHeightAFFMeters = try c.decode(Float.self, forKey: .sillHeightAFFMeters)
        headerHeightAFFMeters = try c.decode(Float.self, forKey: .headerHeightAFFMeters)
        distanceFromLeftCornerMeters = try c.decode(Float.self, forKey: .distanceFromLeftCornerMeters)
        distanceFromRightCornerMeters = try c.decode(Float.self, forKey: .distanceFromRightCornerMeters)
        corners = try c.decode([SIMD3<Float>].self, forKey: .corners)
        bimProfile = try c.decodeIfPresent(IFCBIMProfile.self, forKey: .bimProfile)
    }

    public var areaSquareMeters: Float { widthMeters * heightMeters }
    public var nearestCornerOffsetMeters: Float { min(distanceFromLeftCornerMeters, distanceFromRightCornerMeters) }

    public var fieldCallout: String {
        String(
            format: "%.2f × %.2f m • Sill %.2f m AFF • Header %.2f m AFF • %.2f m from corner",
            widthMeters,
            heightMeters,
            sillHeightAFFMeters,
            headerHeightAFFMeters,
            nearestCornerOffsetMeters
        )
    }

    /// Projects this opening's 4 corners flush onto `hostWall`'s plane and updates host metadata,
    /// corner offsets, and sill/header AFF elevations.
    public func projected(onto hostWall: PointGroup, floorElevationY: Float? = nil) -> WallOpening3D {
        guard let s = hostWall.planeSummary, !corners.isEmpty else {
            var copy = self
            copy.parentWallGroupID = hostWall.id
            copy.parentWallName = hostWall.name
            if var opParams = copy.bimProfile?.opening {
                opParams.hostWallName = hostWall.name
                copy.bimProfile?.opening = opParams
            }
            return copy
        }

        let frame = s.resolvedLocalFrame(fallbackBounds: hostWall.bounds)
        var axisV = simd_length(frame.axisV) > 1e-5 ? simd_normalize(frame.axisV) : SIMD3<Float>(0, 1, 0)
        var axisU = simd_length(frame.axisU) > 1e-5 ? simd_normalize(frame.axisU) : SIMD3<Float>(1, 0, 0)
        if axisV.y < 0 {
            axisV = -axisV
        }
        // Re-orthogonalize U in case the frame flipped
        let n = simd_length(s.normal) > 1e-5 ? simd_normalize(s.normal) : SIMD3<Float>(0, 0, 1)
        let uProj = axisU - n * simd_dot(axisU, n) - axisV * simd_dot(axisU, axisV)
        if simd_length(uProj) > 1e-4 {
            axisU = simd_normalize(uProj)
        }

        let rawCenter = corners.reduce(SIMD3<Float>.zero, +) / Float(corners.count)
        let rel = rawCenter - s.origin
        let uCenter = simd_dot(rel, frame.axisU)
        let vCenter = simd_dot(rel, frame.axisV)
        let planeCenter = s.origin + frame.axisU * uCenter + frame.axisV * vCenter

        let hw = max(0.05, widthMeters * 0.5)
        let hh = max(0.05, heightMeters * 0.5)
        let newCorners: [SIMD3<Float>] = [
            planeCenter - axisU * hw - axisV * hh,
            planeCenter + axisU * hw - axisV * hh,
            planeCenter + axisU * hw + axisV * hh,
            planeCenter - axisU * hw + axisV * hh,
        ]

        var copy = self
        copy.parentWallGroupID = hostWall.id
        copy.parentWallName = hostWall.name
        copy.corners = newCorners
        copy.distanceFromLeftCornerMeters = max(0.0, (uCenter - hw) - frame.minU)
        copy.distanceFromRightCornerMeters = max(0.0, frame.maxU - (uCenter + hw))
        if let floorElevationY {
            let newSill = max(0.0, (planeCenter.y - hh) - floorElevationY)
            copy.sillHeightAFFMeters = newSill
            copy.headerHeightAFFMeters = max(newSill + 0.1, (planeCenter.y + hh) - floorElevationY)
        }
        if var opParams = copy.bimProfile?.opening {
            opParams.hostWallName = hostWall.name
            opParams.sillHeightAFFMeters = copy.sillHeightAFFMeters
            opParams.headerHeightAFFMeters = copy.headerHeightAFFMeters
            opParams.nearestCornerOffsetMeters = copy.nearestCornerOffsetMeters
            copy.bimProfile?.opening = opParams
        }
        return copy
    }
}

/// Detects hosted architectural openings (Doors, Windows, Wall Penetrations) inside a vertical wall plane
/// by analyzing solid (`confidence >= 1`) vs. void/glazed regions in the wall's local gravity-aligned 2D grid.
public enum WallOpeningDetector {
    public static func detectOpenings(
        on plane: PlanarSelectionModel,
        in cloud: [PointVertex],
        wallName: String = "Selected Wall",
        wallGroupID: UUID? = nil,
        floorElevationY: Float? = nil,
        gridCellMeters: Float = 0.08
    ) -> [WallOpening3D] {
        // Only detect architectural wall openings on roughly vertical planes
        guard abs(plane.normal.y) < 0.55 else { return [] }
        let width = plane.widthMeters
        let height = plane.heightMeters
        guard width >= 0.8, height >= 1.2 else { return [] }

        let cell = max(0.05, gridCellMeters)
        let cols = max(1, Int(ceil(width / cell)))
        let rows = max(1, Int(ceil(height / cell)))
        guard cols * rows <= 120_000 else { return [] }

        let lowDepth = min(plane.ap1Offset, -0.04)
        let highDepth = max(plane.ap2Offset, 0.04)

        // Build solid wall occupancy grid using medium/high-confidence points (glass/voids are empty or confidence 0)
        var solid = Array(repeating: false, count: cols * rows)
        for pt in cloud {
            guard pt.confidence >= 1 else { continue }
            let rel = pt.position - plane.origin
            let d = simd_dot(rel, plane.normal)
            guard d >= lowDepth, d <= highDepth else { continue }

            let u = simd_dot(rel, plane.axisU)
            let v = simd_dot(rel, plane.axisV)
            guard u >= plane.minU, u <= plane.maxU, v >= plane.minV, v <= plane.maxV else { continue }

            let c = min(cols - 1, max(0, Int((u - plane.minU) / cell)))
            let r = min(rows - 1, max(0, Int((v - plane.minV) / cell)))
            solid[r * cols + c] = true
        }

        // Morphological 1-cell closing check for isolated single-cell LiDAR pinholes
        var filled = solid
        for r in 1 ..< max(1, rows - 1) {
            for c in 1 ..< max(1, cols - 1) {
                let idx = r * cols + c
                if !solid[idx] {
                    let solidNeighbors =
                        (solid[idx - 1] ? 1 : 0) +
                        (solid[idx + 1] ? 1 : 0) +
                        (solid[idx - cols] ? 1 : 0) +
                        (solid[idx + cols] ? 1 : 0)
                    if solidNeighbors >= 3 {
                        filled[idx] = true
                    }
                }
            }
        }

        // Find connected components of VOID cells
        var visited = Array(repeating: false, count: cols * rows)
        let floorY = floorElevationY ?? (plane.origin + plane.axisV * plane.minV).y
        var openings: [WallOpening3D] = []

        for startR in 0 ..< rows {
            for startC in 0 ..< cols {
                let startIdx = startR * cols + startC
                guard !filled[startIdx], !visited[startIdx] else { continue }

                var queue: [(Int, Int)] = [(startR, startC)]
                visited[startIdx] = true
                var head = 0

                var minC = startC, maxC = startC
                var minR = startR, maxR = startR
                var cellCount = 0

                while head < queue.count {
                    let (r, c) = queue[head]
                    head += 1
                    cellCount += 1
                    minC = min(minC, c)
                    maxC = max(maxC, c)
                    minR = min(minR, r)
                    maxR = max(maxR, r)

                    let neighbors = [(r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)]
                    for (nr, nc) in neighbors where nr >= 0 && nr < rows && nc >= 0 && nc < cols {
                        let nIdx = nr * cols + nc
                        if !filled[nIdx], !visited[nIdx] {
                            visited[nIdx] = true
                            queue.append((nr, nc))
                        }
                    }
                }

                // Require meaningful architectural opening dimensions (skip tiny edge slivers or missing wall corners)
                let touchesLeft = minC == 0
                let touchesRight = maxC == cols - 1
                let touchesTop = maxR == rows - 1
                if touchesLeft || touchesRight || touchesTop {
                    continue
                }

                let openW = Float(maxC - minC + 1) * cell
                let openH = Float(maxR - minR + 1) * cell
                let area = Float(cellCount) * cell * cell
                let rectangularity = area / max(openW * openH, 1e-4)

                guard openW >= 0.42, openH >= 0.42, area >= 0.28, rectangularity >= 0.55 else {
                    continue
                }

                let u0 = plane.minU + Float(minC) * cell
                let u1 = plane.minU + Float(maxC + 1) * cell
                let v0 = plane.minV + Float(minR) * cell
                let v1 = plane.minV + Float(maxR + 1) * cell

                let bl = plane.origin + plane.axisU * u0 + plane.axisV * v0
                let br = plane.origin + plane.axisU * u1 + plane.axisV * v0
                let tr = plane.origin + plane.axisU * u1 + plane.axisV * v1
                let tl = plane.origin + plane.axisU * u0 + plane.axisV * v1

                let sillAFF = max(0, min(bl.y, br.y) - floorY)
                let headerAFF = max(sillAFF, max(tl.y, tr.y) - floorY)
                let distLeft = max(0, u0 - plane.minU)
                let distRight = max(0, plane.maxU - u1)

                let openingClass: SemanticClass = if sillAFF <= 0.24, openH >= 1.55 {
                    .door
                } else if sillAFF > 0.24 {
                    .window
                } else {
                    .penetration
                }

                openings.append(
                    WallOpening3D(
                        parentWallName: wallName,
                        parentWallGroupID: wallGroupID,
                        openingClass: openingClass,
                        widthMeters: openW,
                        heightMeters: openH,
                        sillHeightAFFMeters: sillAFF,
                        headerHeightAFFMeters: headerAFF,
                        distanceFromLeftCornerMeters: distLeft,
                        distanceFromRightCornerMeters: distRight,
                        corners: [bl, br, tr, tl]
                    )
                )
            }
        }

        return openings.sorted { $0.distanceFromLeftCornerMeters < $1.distanceFromLeftCornerMeters }
    }
}
