import Foundation
import simd

/// Exact ground-truth metadata for the noisy QA/QC Commercial Floorplate synthetic scan.
public struct SyntheticGroundTruthManifest: Sendable {
    public struct PlaneTruth: Sendable {
        public let name: String
        public let semanticClass: SemanticClass
        public let origin: SIMD3<Float>
        public let outwardNormal: SIMD3<Float>
        public let thicknessMeters: Float
    }

    public struct OpeningTruth: Sendable {
        public let name: String
        public let openingClass: SemanticClass
        public let hostWallName: String
        public let widthMeters: Float
        public let heightMeters: Float
        public let sillY: Float
        public let center: SIMD3<Float>
    }

    public struct BoxTruth: Sendable {
        public let name: String
        public let semanticClass: SemanticClass
        public let min: SIMD3<Float>
        public let max: SIMD3<Float>
    }

    public struct MEPTruth: Sendable {
        public let name: String
        public let semanticClass: SemanticClass
        public let start: SIMD3<Float>
        public let end: SIMD3<Float>
        public let radiusMeters: Float
        public let ductSize: SIMD2<Float>?
    }

    public let widthMeters: Float
    public let depthMeters: Float
    public let heightMeters: Float
    public let interiorCentroid: SIMD3<Float>
    public let rmsNoiseHalfBandMeters: Float
    public let planes: [PlaneTruth]
    public let openings: [OpeningTruth]
    public let boxes: [BoxTruth]
    public let mepRuns: [MEPTruth]
}

private struct StressSeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0xCAFE_BABE : seed
    }

    mutating func next() -> UInt64 {
        state = 6_364_136_223_846_793_005 &* state &+ 1_442_695_040_888_963_407
        return state
    }

    mutating func nextFloat(in range: ClosedRange<Float>) -> Float {
        let unit = Float(next() >> 40) / Float(1 << 24)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    /// Approximate zero-mean Gaussian via Irwin-Hall sum of 3 uniforms, scaled to `±maxAbs`.
    mutating func nextRMSNoise(maxAbs: Float) -> Float {
        let u1 = nextFloat(in: -1 ... 1)
        let u2 = nextFloat(in: -1 ... 1)
        let u3 = nextFloat(in: -1 ... 1)
        return ((u1 + u2 + u3) / 3.0) * maxAbs
    }

    /// Standard normal sample (`N(0, 1)`) via Box-Muller transform for continuous depth noise.
    mutating func nextGaussian() -> Float {
        let u1 = max(1e-6, nextFloat(in: 0 ... 1))
        let u2 = nextFloat(in: 0 ... 1)
        return sqrt(-2.0 * log(u1)) * cos(2.0 * .pi * u2)
    }
}

private struct StructuralSampleSpec {
    let base: SIMD3<Float>
    let normal: SIMD3<Float>
    let tangentU: SIMD3<Float>
    let tangentV: SIMD3<Float>
    let cellStep: Float
    let color: (UInt8, UInt8, UInt8)
}

/// Generates an extra-heavy (`~220k` pts) `12m × 9m × 3.4m` commercial remodel & mechanical suite
/// with randomly interstitially spaced points, continuous broad-RMS Gaussian depth noise (no hollow gap),
/// localized multipath clutter blobs, and all IFC/MEP object types.
public enum CommercialStressSuiteGenerator {
    public static func groundTruth() -> SyntheticGroundTruthManifest {
        let halfW: Float = 6.0
        let halfD: Float = 4.5
        let h: Float = 3.4
        let mechX: Float = -1.8
        let mechZ: Float = -0.9

        let planes: [SyntheticGroundTruthManifest.PlaneTruth] = [
            .init(name: "North Exterior Wall", semanticClass: .wall, origin: SIMD3(0, 1.7, -halfD), outwardNormal: SIMD3(0, 0, -1), thicknessMeters: 0.2032),
            .init(name: "East Exterior Wall", semanticClass: .wall, origin: SIMD3(halfW, 1.7, 0), outwardNormal: SIMD3(1, 0, 0), thicknessMeters: 0.2032),
            .init(name: "South Exterior Wall", semanticClass: .wall, origin: SIMD3(0, 1.7, halfD), outwardNormal: SIMD3(0, 0, 1), thicknessMeters: 0.2032),
            .init(name: "West Exterior Wall", semanticClass: .wall, origin: SIMD3(-halfW, 1.7, 0), outwardNormal: SIMD3(-1, 0, 0), thicknessMeters: 0.2032),
            .init(name: "Mech East Partition", semanticClass: .wall, origin: SIMD3(mechX, 1.7, -2.7), outwardNormal: SIMD3(1, 0, 0), thicknessMeters: 0.1524),
            .init(name: "Mech South Partition", semanticClass: .wall, origin: SIMD3(-3.9, 1.7, mechZ), outwardNormal: SIMD3(0, 0, 1), thicknessMeters: 0.1524),
            .init(name: "Main Concrete Slab", semanticClass: .floor, origin: SIMD3(0, 0, 0), outwardNormal: SIMD3(0, -1, 0), thicknessMeters: 0.1524),
            .init(name: "Main ACT Ceiling", semanticClass: .ceiling, origin: SIMD3(2.1, 2.95, 0), outwardNormal: SIMD3(0, 1, 0), thicknessMeters: 0.05),
            .init(name: "Mechanical Exposed Deck", semanticClass: .ceiling, origin: SIMD3(-3.9, h, -2.7), outwardNormal: SIMD3(0, 1, 0), thicknessMeters: 0.10),
        ]

        let openings: [SyntheticGroundTruthManifest.OpeningTruth] = [
            .init(name: "Double Mech Door", openingClass: .door, hostWallName: "South Exterior Wall", widthMeters: 1.80, heightMeters: 2.15, sillY: 0.0, center: SIMD3(-3.6, 1.075, halfD)),
            .init(name: "Partition Door", openingClass: .door, hostWallName: "Mech East Partition", widthMeters: 0.92, heightMeters: 2.10, sillY: 0.0, center: SIMD3(mechX, 1.05, -2.1)),
            .init(name: "East Egress Door", openingClass: .door, hostWallName: "East Exterior Wall", widthMeters: 0.96, heightMeters: 2.12, sillY: 0.0, center: SIMD3(halfW, 1.06, 2.2)),
            .init(name: "North Window W1", openingClass: .window, hostWallName: "North Exterior Wall", widthMeters: 1.80, heightMeters: 1.30, sillY: 0.95, center: SIMD3(0.4, 1.60, -halfD)),
            .init(name: "North Window W2", openingClass: .window, hostWallName: "North Exterior Wall", widthMeters: 2.00, heightMeters: 1.30, sillY: 0.95, center: SIMD3(3.6, 1.60, -halfD)),
            .init(name: "East Window W3", openingClass: .window, hostWallName: "East Exterior Wall", widthMeters: 1.60, heightMeters: 1.30, sillY: 0.95, center: SIMD3(halfW, 1.60, -1.6)),
        ]

        let boxes: [SyntheticGroundTruthManifest.BoxTruth] = [
            .init(name: "Housekeeping Pad", semanticClass: .floor, min: SIMD3(-5.5, 0.0, -4.1), max: SIMD3(-3.3, 0.12, -2.3)),
            .init(name: "Layout Workbench", semanticClass: .surface, min: SIMD3(1.2, 0.0, -0.6), max: SIMD3(3.4, 0.88, 0.4)),
            .init(name: "Wall Plan Counter", semanticClass: .surface, min: SIMD3(-0.9, 0.0, 3.6), max: SIMD3(2.5, 0.92, 4.35)),
            .init(name: "Work Table", semanticClass: .surface, min: SIMD3(2.2, 0.0, 1.8), max: SIMD3(3.8, 0.76, 2.7)),
            .init(name: "AHU Cabinet", semanticClass: .object, min: SIMD3(-5.3, 0.12, -3.9), max: SIMD3(-3.5, 2.15, -2.5)),
            .init(name: "Electrical Switchgear", semanticClass: .object, min: SIMD3(-5.7, 0.0, 0.2), max: SIMD3(-5.0, 2.10, 2.8)),
            .init(name: "Boiler Tank", semanticClass: .object, min: SIMD3(-3.0, 0.0, -4.1), max: SIMD3(-2.3, 1.95, -3.4)),
            .init(name: "Equipment Rack", semanticClass: .object, min: SIMD3(4.8, 0.0, -3.8), max: SIMD3(5.6, 2.10, -2.8)),
            .init(name: "North Baseboard Trim", semanticClass: .trim, min: SIMD3(-1.6, 0.0, -4.46), max: SIMD3(5.9, 0.14, -4.42)),
            .init(name: "Chair Rail Bumper", semanticClass: .trim, min: SIMD3(-1.6, 0.90, -0.94), max: SIMD3(5.9, 1.02, -0.88)),
            .init(name: "Partition Door Header Trim", semanticClass: .trim, min: SIMD3(-1.86, 2.10, -2.62), max: SIMD3(-1.74, 2.22, -1.58)),
            .init(name: "Overhead Unistrut Channel", semanticClass: .trim, min: SIMD3(-1.5, 2.68, -2.5), max: SIMD3(4.2, 2.76, -2.42)),
        ]

        let mepRuns: [SyntheticGroundTruthManifest.MEPTruth] = [
            .init(name: "4\" Chilled Water Pipe", semanticClass: .pipe, start: SIMD3(-4.2, 2.35, -3.1), end: SIMD3(3.8, 2.35, -3.1), radiusMeters: 0.057, ductSize: nil),
            .init(name: "2\" Domestic Water Pipe", semanticClass: .pipe, start: SIMD3(-4.2, 2.15, -3.5), end: SIMD3(2.8, 2.15, -3.5), radiusMeters: 0.030, ductSize: nil),
            .init(name: "Conduit 1", semanticClass: .conduit, start: SIMD3(-4.8, 2.25, -3.9), end: SIMD3(-4.8, 2.25, 2.4), radiusMeters: 0.022, ductSize: nil),
            .init(name: "Conduit 2", semanticClass: .conduit, start: SIMD3(-4.68, 2.25, -3.9), end: SIMD3(-4.68, 2.25, 2.4), radiusMeters: 0.022, ductSize: nil),
            .init(name: "Conduit 3", semanticClass: .conduit, start: SIMD3(-4.56, 2.25, -3.9), end: SIMD3(-4.56, 2.25, 2.4), radiusMeters: 0.022, ductSize: nil),
            .init(name: "Supply Duct (55×35 cm)", semanticClass: .duct, start: SIMD3(-3.8, 2.55, -2.0), end: SIMD3(4.4, 2.55, -2.0), radiusMeters: 0.275, ductSize: SIMD2(0.55, 0.35)),
            .init(name: "Return Duct (40×28 cm)", semanticClass: .duct, start: SIMD3(-3.8, 2.55, -1.25), end: SIMD3(3.4, 2.55, -1.25), radiusMeters: 0.20, ductSize: SIMD2(0.40, 0.28)),
            .init(name: "4\" Vertical Riser Pipe", semanticClass: .pipe, start: SIMD3(-2.65, 0.0, -3.75), end: SIMD3(-2.65, 3.35, -3.75), radiusMeters: 0.057, ductSize: nil),
        ]

        return SyntheticGroundTruthManifest(
            widthMeters: 12.0,
            depthMeters: 9.0,
            heightMeters: h,
            interiorCentroid: SIMD3(0, 1.7, 0),
            rmsNoiseHalfBandMeters: 0.06,
            planes: planes,
            openings: openings,
            boxes: boxes,
            mepRuns: mepRuns
        )
    }

    public static func generate(includeOutliers: Bool = true, seed: UInt64 = 101) -> [PointVertex] {
        let truth = groundTruth()
        var rng = StressSeededRNG(seed: seed)
        var points: [PointVertex] = []
        points.reserveCapacity(255_000)

        let step: Float = 0.056
        let halfW = truth.widthMeters * 0.5
        let halfD = truth.depthMeters * 0.5
        let height = truth.heightMeters
        let mechX: Float = -1.8
        let mechZ: Float = -0.9

        // Emits organically jittered interstitial points with a continuous two-component Gaussian mixture in depth
        // (zero Cartesian lattice and zero hollow RMS gap between core and noisy sheath).
        func emitStructural(_ spec: StructuralSampleSpec) {
            if rng.nextFloat(in: 0 ... 1) < 0.06 { return }

            let du = rng.nextFloat(in: -0.46 ... 0.46) * spec.cellStep
            let dv = rng.nextFloat(in: -0.46 ... 0.46) * spec.cellStep
            let coreDepth = max(-0.045, min(0.045, rng.nextGaussian() * 0.014))
            let p = spec.base + spec.tangentU * du + spec.tangentV * dv + spec.normal * coreDepth
            let shadeJitter = Int(rng.nextFloat(in: -6 ... 6))
            let r = UInt8(max(0, min(255, Int(spec.color.0) + shadeJitter)))
            let g = UInt8(max(0, min(255, Int(spec.color.1) + shadeJitter)))
            let b = UInt8(max(0, min(255, Int(spec.color.2) + shadeJitter)))
            points.append(PointVertex(x: p.x, y: p.y, z: p.z, r: r, g: g, b: b, confidence: 2))

            // ~58% randomly interstitially spaced broad-RMS Gaussian tail (fills 0...9.5 cm continuously)
            if rng.nextFloat(in: 0 ... 1) < 0.58 {
                let du2 = rng.nextFloat(in: -0.85 ... 0.85) * spec.cellStep
                let dv2 = rng.nextFloat(in: -0.85 ... 0.85) * spec.cellStep
                let broadDepth = max(-0.095, min(0.095, rng.nextGaussian() * 0.042))
                let np = spec.base + spec.tangentU * du2 + spec.tangentV * dv2 + spec.normal * broadDepth
                let dimShift = Int(rng.nextFloat(in: -22 ... -6))
                let nr = UInt8(max(0, min(255, Int(spec.color.0) + dimShift)))
                let ng = UInt8(max(0, min(255, Int(spec.color.1) + dimShift)))
                let nb = UInt8(max(0, min(255, Int(spec.color.2) + dimShift)))
                let conf: UInt8 = abs(broadDepth) > 0.068 ? 0 : 1
                points.append(PointVertex(x: np.x, y: np.y, z: np.z, r: nr, g: ng, b: nb, confidence: conf))
            }
        }

        // 1. Floor slab (y = 0)
        var fx = -halfW
        while fx <= halfW {
            var fz = -halfD
            while fz <= halfD {
                let gridDark = (Int(floor((fx + halfW) / 1.2)) + Int(floor((fz + halfD) / 1.2))) % 2 == 0
                let col: (UInt8, UInt8, UInt8) = gridDark ? (126, 124, 120) : (138, 134, 128)
                emitStructural(StructuralSampleSpec(
                    base: SIMD3(fx, 0, fz),
                    normal: SIMD3(0, -1, 0),
                    tangentU: SIMD3(1, 0, 0),
                    tangentV: SIMD3(0, 0, 1),
                    cellStep: step,
                    color: col
                ))
                fz += step
            }
            fx += step
        }

        // 2. Ceilings: Main ACT at y = 2.95 and Exposed Deck at y = 3.40
        var cx = -halfW
        while cx <= halfW {
            var cz = -halfD
            while cz <= halfD {
                let inMech = cx < mechX && cz < mechZ
                let cy: Float = inMech ? height : 2.95
                let col: (UInt8, UInt8, UInt8) = inMech ? (102, 106, 114) : (210, 212, 216)
                emitStructural(StructuralSampleSpec(
                    base: SIMD3(cx, cy, cz),
                    normal: SIMD3(0, 1, 0),
                    tangentU: SIMD3(1, 0, 0),
                    tangentV: SIMD3(0, 0, 1),
                    cellStep: step,
                    color: col
                ))
                cz += step
            }
            cx += step
        }

        // 3. North & South Exterior Walls
        func emitWallZ(z: Float, normal: SIMD3<Float>, color: (UInt8, UInt8, UInt8), isNorth: Bool) {
            var x = -halfW
            while x <= halfW {
                var y: Float = 0
                while y <= height {
                    if isNorth {
                        let inW1 = abs(x - 0.4) < 0.90 && y > 0.95 && y < 2.25
                        let inW2 = abs(x - 3.6) < 1.00 && y > 0.95 && y < 2.25
                        if inW1 || inW2 {
                            let gx = x + rng.nextFloat(in: -0.028 ... 0.028)
                            let gy = y + rng.nextFloat(in: -0.028 ... 0.028)
                            let gz = z + rng.nextFloat(in: -0.06 ... 0.11)
                            points.append(PointVertex(x: gx, y: gy, z: gz, r: 120, g: 185, b: 225, confidence: 0))
                            y += step * 1.4
                            continue
                        }
                    } else {
                        let inDoubleDoor = abs(x - -3.6) < 0.90 && y < 2.15
                        if inDoubleDoor {
                            y += step
                            continue
                        }
                    }
                    emitStructural(StructuralSampleSpec(
                        base: SIMD3(x, y, z),
                        normal: normal,
                        tangentU: SIMD3(1, 0, 0),
                        tangentV: SIMD3(0, 1, 0),
                        cellStep: step,
                        color: color
                    ))
                    y += step
                }
                x += step
            }
        }
        emitWallZ(z: -halfD, normal: SIMD3(0, 0, -1), color: (208, 204, 196), isNorth: true)
        emitWallZ(z: halfD, normal: SIMD3(0, 0, 1), color: (202, 198, 192), isNorth: false)

        // 4. West & East Exterior Walls
        func emitWallX(x: Float, normal: SIMD3<Float>, color: (UInt8, UInt8, UInt8), isEast: Bool) {
            var z = -halfD
            while z <= halfD {
                var y: Float = 0
                while y <= height {
                    if isEast {
                        let inDoor = abs(z - 2.2) < 0.48 && y < 2.12
                        let inWin = abs(z - -1.6) < 0.80 && y > 0.95 && y < 2.25
                        if inDoor {
                            y += step
                            continue
                        }
                        if inWin {
                            let gx = x + rng.nextFloat(in: -0.06 ... 0.11)
                            let gy = y + rng.nextFloat(in: -0.028 ... 0.028)
                            let gz = z + rng.nextFloat(in: -0.028 ... 0.028)
                            points.append(PointVertex(x: gx, y: gy, z: gz, r: 120, g: 185, b: 225, confidence: 0))
                            y += step * 1.4
                            continue
                        }
                    }
                    emitStructural(StructuralSampleSpec(
                        base: SIMD3(x, y, z),
                        normal: normal,
                        tangentU: SIMD3(0, 0, 1),
                        tangentV: SIMD3(0, 1, 0),
                        cellStep: step,
                        color: color
                    ))
                    y += step
                }
                z += step
            }
        }
        emitWallX(x: -halfW, normal: SIMD3(-1, 0, 0), color: (198, 200, 204), isEast: false)
        emitWallX(x: halfW, normal: SIMD3(1, 0, 0), color: (206, 202, 194), isEast: true)

        // 5. Mechanical Closet Interior Partitions
        var pz = -halfD
        while pz <= mechZ {
            var y: Float = 0
            while y <= height {
                let inDoor = abs(pz - -2.1) < 0.46 && y < 2.10
                if !inDoor {
                    emitStructural(StructuralSampleSpec(
                        base: SIMD3(mechX, y, pz),
                        normal: SIMD3(1, 0, 0),
                        tangentU: SIMD3(0, 0, 1),
                        tangentV: SIMD3(0, 1, 0),
                        cellStep: step,
                        color: (190, 196, 208)
                    ))
                }
                y += step
            }
            pz += step
        }
        var px = -halfW
        while px <= mechX {
            var y: Float = 0
            while y <= height {
                emitStructural(StructuralSampleSpec(
                    base: SIMD3(px, y, mechZ),
                    normal: SIMD3(0, 0, 1),
                    tangentU: SIMD3(1, 0, 0),
                    tangentV: SIMD3(0, 1, 0),
                    cellStep: step,
                    color: (188, 194, 206)
                ))
                y += step
            }
            px += step
        }

        // 6. Boxes: Housekeeping pad, Surfaces (3), Objects (4), Trim (4) with interstitial jitter
        for box in truth.boxes {
            let color: (UInt8, UInt8, UInt8) = switch box.semanticClass {
            case .floor: (155, 148, 138)
            case .surface: (118, 86, 60)
            case .object: (78, 128, 110)
            case .trim: (224, 96, 174)
            default: (160, 160, 160)
            }
            let bStep: Float = box.semanticClass == .trim ? 0.045 : 0.065
            let jTan = bStep * 0.42
            var x = box.min.x
            while x <= box.max.x {
                var z = box.min.z
                while z <= box.max.z {
                    let jy = max(-0.035, min(0.035, rng.nextGaussian() * 0.012))
                    let jx = rng.nextFloat(in: -jTan ... jTan)
                    let jz = rng.nextFloat(in: -jTan ... jTan)
                    points.append(PointVertex(x: x + jx, y: box.max.y + jy, z: z + jz, r: color.0, g: color.1, b: color.2, confidence: 2))
                    z += bStep
                }
                var y = box.min.y
                while y <= box.max.y {
                    let jz1 = max(-0.035, min(0.035, rng.nextGaussian() * 0.012))
                    let jz2 = max(-0.035, min(0.035, rng.nextGaussian() * 0.012))
                    let jx = rng.nextFloat(in: -jTan ... jTan)
                    let jy = rng.nextFloat(in: -jTan ... jTan)
                    points.append(PointVertex(x: x + jx, y: y + jy, z: box.min.z + jz1, r: color.0, g: color.1, b: color.2, confidence: 2))
                    points.append(PointVertex(x: x + jx, y: y + jy, z: box.max.z + jz2, r: color.0, g: color.1, b: color.2, confidence: 2))
                    y += bStep
                }
                x += bStep
            }
            var z = box.min.z
            while z <= box.max.z {
                var y = box.min.y
                while y <= box.max.y {
                    let jx1 = max(-0.035, min(0.035, rng.nextGaussian() * 0.012))
                    let jx2 = max(-0.035, min(0.035, rng.nextGaussian() * 0.012))
                    let jz = rng.nextFloat(in: -jTan ... jTan)
                    let jy = rng.nextFloat(in: -jTan ... jTan)
                    points.append(PointVertex(x: box.min.x + jx1, y: y + jy, z: z + jz, r: color.0, g: color.1, b: color.2, confidence: 2))
                    points.append(PointVertex(x: box.max.x + jx2, y: y + jy, z: z + jz, r: color.0, g: color.1, b: color.2, confidence: 2))
                    y += bStep
                }
                z += bStep
            }
        }

        // 7. MEP Runs (pipes, 3-conduit bank, rectangular supply & return ducts, vertical riser) with organic jitter
        for run in truth.mepRuns {
            let color: (UInt8, UInt8, UInt8) = switch run.semanticClass {
            case .pipe: (224, 78, 78)
            case .conduit: (242, 206, 54)
            case .duct: (140, 208, 228)
            default: (180, 180, 180)
            }
            let delta = run.end - run.start
            let len = simd_length(delta)
            guard len > 0.05 else { continue }
            let axis = delta / len
            let ref = abs(axis.y) < 0.9 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
            let u = simd_normalize(simd_cross(axis, ref))
            let v = simd_normalize(simd_cross(axis, u))

            if let ductSize = run.ductSize {
                let dStep: Float = 0.06
                let hw = ductSize.x * 0.5
                let hh = ductSize.y * 0.5
                var t: Float = 0
                while t <= len {
                    let c = run.start + axis * (t + rng.nextFloat(in: -0.025 ... 0.025))
                    var a = -hw
                    while a <= hw {
                        let ja = rng.nextFloat(in: -0.024 ... 0.024)
                        let p1 = c + SIMD3(0, -hh + rng.nextGaussian() * 0.011, a + ja)
                        let p2 = c + SIMD3(0, hh + rng.nextGaussian() * 0.011, a + ja)
                        points.append(PointVertex(x: p1.x, y: p1.y, z: p1.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                        points.append(PointVertex(x: p2.x, y: p2.y, z: p2.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                        a += dStep
                    }
                    var b = -hh
                    while b <= hh {
                        let jb = rng.nextFloat(in: -0.024 ... 0.024)
                        let p1 = c + SIMD3(0, b + jb, -hw + rng.nextGaussian() * 0.011)
                        let p2 = c + SIMD3(0, b + jb, hw + rng.nextGaussian() * 0.011)
                        points.append(PointVertex(x: p1.x, y: p1.y, z: p1.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                        points.append(PointVertex(x: p2.x, y: p2.y, z: p2.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                        b += dStep
                    }
                    t += dStep
                }
            } else {
                let rings = run.radiusMeters >= 0.04 ? 14 : 10
                var t: Float = 0
                while t <= len {
                    let jt = rng.nextFloat(in: -0.02 ... 0.02)
                    let c = run.start + axis * (t + jt)
                    for s in 0 ..< rings {
                        let baseAng = (Float(s) / Float(rings)) * (.pi * 2)
                        let ang = baseAng + rng.nextFloat(in: -0.22 ... 0.22)
                        let radial = u * cos(ang) + v * sin(ang)
                        let jitter = max(-0.015, min(0.015, rng.nextGaussian() * 0.006))
                        let p = c + radial * (run.radiusMeters + jitter)
                        points.append(PointVertex(x: p.x, y: p.y, z: p.z, r: color.0, g: color.1, b: color.2, confidence: 2))
                    }
                    t += 0.045
                }
            }
        }

        // 8. Localized multipath/debris clutter blobs + heavy sparse room dust outliers
        if includeOutliers {
            let blobCenters: [SIMD3<Float>] = [
                SIMD3(-5.8, 0.9, -4.3),
                SIMD3(5.7, 1.4, -4.2),
                SIMD3(-1.8, 1.1, -2.1),
                SIMD3(-3.6, 1.2, 4.3),
                SIMD3(5.8, 1.3, 2.2),
                SIMD3(2.4, 1.2, -0.1),
                SIMD3(-4.4, 1.5, -3.2),
                SIMD3(-5.3, 1.2, 1.4),
                SIMD3(0.4, 1.6, -4.3),
                SIMD3(3.6, 1.6, -4.3),
            ]
            for center in blobCenters {
                let sigma = rng.nextFloat(in: 0.14 ... 0.34)
                for _ in 0 ..< 350 {
                    let ox = center.x + rng.nextGaussian() * sigma
                    let oy = center.y + rng.nextGaussian() * sigma * 0.85
                    let oz = center.z + rng.nextGaussian() * sigma
                    points.append(PointVertex(x: ox, y: oy, z: oz, r: 215, g: 112, b: 86, confidence: 0))
                }
            }

            for _ in 0 ..< 6000 {
                let ox = rng.nextFloat(in: -(halfW + 0.5) ... (halfW + 0.5))
                let oy = rng.nextFloat(in: -0.15 ... (height + 0.35))
                let oz = rng.nextFloat(in: -(halfD + 0.5) ... (halfD + 0.5))
                points.append(PointVertex(x: ox, y: oy, z: oz, r: 235, g: 82, b: 72, confidence: 0))
            }
        }

        return points
    }
}
