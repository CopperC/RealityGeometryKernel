import Foundation
import simd

/// Seeded PRNG for deterministic synthetic rooms in Simulator, Demo mode, and unit tests.
private struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0xDEAD_BEEF : seed
    }

    mutating func next() -> UInt64 {
        state = 6_364_136_223_846_793_005 &* state &+ 1_442_695_040_888_963_407
        return state
    }

    mutating func nextFloat(in range: ClosedRange<Float>) -> Float {
        let unit = Float(next() >> 40) / Float(1 << 24)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}

public enum SyntheticRoomPreset: String, CaseIterable, Identifiable, Sendable {
    case studioRoom = "Studio Room (4.4m × 3.6m)"
    case officeCorner = "Office Desk & Bookshelf"
    case mechanicalRoom = "Mechanical Room (MEP Pipes, Conduit Bank & Duct)"
    case commercialStressSuite = "QA/QC Commercial Floorplate (12m × 9m, Noisy ~220k)"

    public var id: String { rawValue }
}

/// Generates realistic metric room point clouds with walls, floor, furniture, RGB colors,
/// LiDAR confidence variation, and intentional stray noise outliers for testing filters & crop.
public enum SyntheticRoomGenerator {
    public static func generate(
        preset: SyntheticRoomPreset = .studioRoom,
        voxelSize: Float = 0.03,
        includeOutliers: Bool = true,
        seed: UInt64 = 42
    ) -> [PointVertex] {
        if preset == .commercialStressSuite {
            return CommercialStressSuiteGenerator.generate(includeOutliers: includeOutliers, seed: seed == 42 ? 101 : seed)
        }
        var rng = SeededRNG(seed: seed)
        var points: [PointVertex] = []
        points.reserveCapacity(90000)

        let step = max(0.025, voxelSize)
        let width: Float = preset == .officeCorner ? 3.2 : 4.4
        let depth: Float = preset == .officeCorner ? 2.8 : 3.6
        let height: Float = 2.65
        let halfW = width * 0.5
        let halfD = depth * 0.5

        func addPlane(
            uRange: ClosedRange<Float>,
            vRange: ClosedRange<Float>,
            step: Float,
            confidence: UInt8 = 2,
            makePoint: (Float, Float, inout SeededRNG) -> PointVertex?
        ) {
            var u = uRange.lowerBound
            while u <= uRange.upperBound {
                var v = vRange.lowerBound
                while v <= vRange.upperBound {
                    if let pt = makePoint(u, v, &rng) {
                        points.append(pt)
                    }
                    v += step
                }
                u += step
            }
        }

        // 1. Hardwood floor (y = 0)
        addPlane(uRange: -halfW ... halfW, vRange: -halfD ... halfD, step: step) { x, z, rng in
            let plank = Int(floor((x + halfW) / 0.18)) % 3
            let jitter = rng.nextFloat(in: -0.005 ... 0.005)
            let shade = UInt8(145 + plank * 14 + Int(rng.nextFloat(in: -8 ... 8)))
            return PointVertex(
                x: x,
                y: jitter,
                z: z,
                r: shade,
                g: UInt8(max(0, Int(shade) - 38)),
                b: UInt8(max(0, Int(shade) - 76)),
                confidence: 2
            )
        }

        // 2. Back wall (z = -halfD) with framed artwork
        addPlane(uRange: -halfW ... halfW, vRange: 0 ... height, step: step) { x, y, rng in
            let jitter = rng.nextFloat(in: -0.006 ... 0.006)
            let inArt = abs(x) < 0.65 && y > 1.25 && y < 2.05
            if inArt {
                let isFrame = abs(x) > 0.58 || y < 1.32 || y > 1.98
                if isFrame {
                    return PointVertex(x: x, y: y, z: -halfD + 0.025, r: 52, g: 46, b: 42, confidence: 2)
                }
                let t = (x + 0.65) / 1.3
                let r = UInt8(50 + t * 170)
                let g = UInt8(110 + (1 - t) * 90)
                let b = UInt8(190 - t * 60)
                return PointVertex(x: x, y: y, z: -halfD + 0.02, r: r, g: g, b: b, confidence: 2)
            }
            return PointVertex(
                x: x,
                y: y,
                z: -halfD + jitter,
                r: 224,
                g: 220,
                b: 212,
                confidence: y > 2.3 ? 1 : 2
            )
        }

        // 3. Left wall (x = -halfW) with doorway cutout
        addPlane(uRange: -halfD ... halfD, vRange: 0 ... height, step: step) { z, y, rng in
            // Doorway opening
            if z > 0.2, z < 1.1, y < 2.05 { return nil }
            let jitter = rng.nextFloat(in: -0.006 ... 0.006)
            return PointVertex(
                x: -halfW + jitter,
                y: y,
                z: z,
                r: 212,
                g: 216,
                b: 222,
                confidence: 2
            )
        }

        // 4. Right wall (x = halfW) with window band (lower LiDAR confidence on glass)
        addPlane(uRange: -halfD ... halfD, vRange: 0 ... height, step: step) { z, y, rng in
            let inWindow = abs(z) < 0.75 && y > 0.95 && y < 2.1
            let jitter = rng.nextFloat(in: -0.006 ... 0.006)
            if inWindow {
                return PointVertex(
                    x: halfW + 0.04 + rng.nextFloat(in: -0.02 ... 0.02),
                    y: y,
                    z: z,
                    r: 145,
                    g: 196,
                    b: 235,
                    confidence: 0
                )
            }
            return PointVertex(
                x: halfW + jitter,
                y: y,
                z: z,
                r: 216,
                g: 214,
                b: 206,
                confidence: 2
            )
        }

        // 5. Work table (center-back)
        let tableW: Float = 1.4
        let tableD: Float = 0.75
        let tableH: Float = 0.76
        let tableZ: Float = -0.35

        addPlane(uRange: -tableW * 0.5 ... tableW * 0.5, vRange: tableZ - tableD * 0.5 ... tableZ + tableD * 0.5, step: step * 0.8) { x, z, _ in
            PointVertex(x: x, y: tableH, z: z, r: 108, g: 78, b: 56, confidence: 2)
        }

        // Table legs
        let legOffsets: [(Float, Float)] = [
            (-tableW * 0.45, tableZ - tableD * 0.42),
            (tableW * 0.45, tableZ - tableD * 0.42),
            (-tableW * 0.45, tableZ + tableD * 0.42),
            (tableW * 0.45, tableZ + tableD * 0.42),
        ]
        for (lx, lz) in legOffsets {
            var y: Float = 0
            while y <= tableH {
                points.append(PointVertex(x: lx, y: y, z: lz, r: 46, g: 48, b: 54, confidence: 2))
                points.append(PointVertex(x: lx + 0.02, y: y, z: lz, r: 46, g: 48, b: 54, confidence: 2))
                y += step * 0.8
            }
        }

        // 6. Bookshelf against back-right corner
        let shelfX: Float = halfW - 0.35
        let shelfZ: Float = -halfD + 0.28
        for shelfLevel in [Float(0.45), 0.9, 1.35, 1.8] {
            addPlane(uRange: shelfX - 0.25 ... shelfX + 0.25, vRange: shelfZ - 0.2 ... shelfZ + 0.2, step: step * 0.8) { x, z, _ in
                PointVertex(x: x, y: shelfLevel, z: z, r: 92, g: 68, b: 48, confidence: 2)
            }
        }

        // 7. Accent chair in front of table (or MEP equipment runs in Mechanical Room)
        if preset == .mechanicalRoom {
            func addCylinder(
                start: SIMD3<Float>,
                end: SIMD3<Float>,
                radius: Float,
                color: (UInt8, UInt8, UInt8),
                ringSegments: Int = 14
            ) {
                let lengthStep: Float = 0.035
                let delta = end - start
                let len = simd_length(delta)
                guard len > 0.01 else { return }
                let axis = delta / len
                let ref = abs(axis.y) < 0.9 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
                let u = simd_normalize(simd_cross(axis, ref))
                let v = simd_normalize(simd_cross(axis, u))
                var t: Float = 0
                while t <= len {
                    let center = start + axis * t
                    for s in 0 ..< ringSegments {
                        let ang = (Float(s) / Float(ringSegments)) * (.pi * 2)
                        let p = center + (u * cos(ang) + v * sin(ang)) * radius
                        points.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                    }
                    t += lengthStep
                }
            }

            func addRectangularDuct(
                start: SIMD3<Float>,
                end: SIMD3<Float>,
                size: SIMD2<Float>,
                color: (UInt8, UInt8, UInt8)
            ) {
                let stepD: Float = 0.045
                let halfW = size.x * 0.5
                let halfH = size.y * 0.5
                var x = start.x
                while x <= end.x {
                    var z = start.z - halfW
                    while z <= start.z + halfW {
                        points.append(PointVertex(x: x, y: start.y - halfH, z: z, r: color.0, g: color.1, b: color.2, confidence: 2))
                        points.append(PointVertex(x: x, y: start.y + halfH, z: z, r: color.0, g: color.1, b: color.2, confidence: 2))
                        z += stepD
                    }
                    var y = start.y - halfH
                    while y <= start.y + halfH {
                        points.append(PointVertex(x: x, y: y, z: start.z - halfW, r: color.0, g: color.1, b: color.2, confidence: 2))
                        points.append(PointVertex(x: x, y: y, z: start.z + halfW, r: color.0, g: color.1, b: color.2, confidence: 2))
                        y += stepD
                    }
                    x += stepD
                }
            }

            // 3-Conduit Parallel Horizontal Bank along Z (y=2.05m, 12cm OC at x=-0.36, -0.24, -0.12), penetrating Back Wall (z=-halfD)
            for cx in [Float(-0.36), Float(-0.24), Float(-0.12)] {
                addCylinder(
                    start: SIMD3<Float>(cx, 2.05, -halfD - 0.12),
                    end: SIMD3<Float>(cx, 2.05, 1.35),
                    radius: 0.022,
                    color: (238, 204, 54),
                    ringSegments: 12
                )
            }

            // Overhead 4-inch Pipe (OD ~0.114m, radius 0.057m) along X (y=2.25m, z=-0.75m), penetrating Left Wall (x=-halfW)
            addCylinder(
                start: SIMD3<Float>(-halfW - 0.12, 2.25, -0.75),
                end: SIMD3<Float>(1.45, 2.25, -0.75),
                radius: 0.057,
                color: (222, 78, 78),
                ringSegments: 16
            )

            // Overhead Rectangular HVAC Duct (0.45m W x 0.30m H) along X (y=2.20m, z=0.45m), penetrating Right Wall (x=+halfW)
            addRectangularDuct(
                start: SIMD3<Float>(-1.25, 2.20, 0.45),
                end: SIMD3<Float>(halfW + 0.12, 2.20, 0.45),
                size: SIMD2<Float>(0.45, 0.30),
                color: (146, 208, 228)
            )
        } else {
            let chairZ: Float = 0.65
            addPlane(uRange: -0.28 ... 0.28, vRange: chairZ - 0.26 ... chairZ + 0.26, step: step * 0.8) { x, z, _ in
                PointVertex(x: x, y: 0.46, z: z, r: 46, g: 122, b: 148, confidence: 2)
            }
            addPlane(uRange: -0.28 ... 0.28, vRange: 0.46 ... 0.92, step: step * 0.8) { x, y, _ in
                PointVertex(x: x, y: y, z: chairZ + 0.26, r: 42, g: 112, b: 138, confidence: 2)
            }
        }

        // 8. Optional floating sensor noise / stray outliers (great for testing denoise & crop)
        if includeOutliers {
            let outlierCount = max(250, points.count / 60)
            for _ in 0 ..< outlierCount {
                let ox = rng.nextFloat(in: -(halfW + 0.6) ... (halfW + 0.6))
                let oy = rng.nextFloat(in: -0.15 ... (height + 0.4))
                let oz = rng.nextFloat(in: -(halfD + 0.6) ... (halfD + 0.6))
                points.append(PointVertex(x: ox, y: oy, z: oz, r: 235, g: 80, b: 70, confidence: 0))
            }
        }

        return points
    }
}
