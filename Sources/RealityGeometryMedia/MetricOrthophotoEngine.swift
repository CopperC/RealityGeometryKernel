import CoreGraphics
import Foundation
import ImageIO
import RealityGeometryCore
import simd
import UniformTypeIdentifiers

public struct MetricOrthophotoConfig: Equatable, Sendable {
    /// Ground Sampling Distance in meters per pixel (default `0.01 m` = `10 mm/px`).
    public var gsdMetersPerPixel: Float
    /// Cut plane height above finished floor (meters) for floor plan slices.
    public var cutHeightAFFMeters: Float
    /// Half-thickness of the horizontal slice around `cutHeightAFFMeters` (meters).
    public var sliceHalfThicknessMeters: Float
    /// Padding around geometry bounds in meters.
    public var paddingMeters: Float
    /// Whether to draw projected IFC wall / opening / penetration vector linework.
    public var includeIFCLinework: Bool
    /// Hard pixel cap per axis to keep memory bounded on handheld devices.
    public var maxAxisPixels: Int

    public init(
        gsdMetersPerPixel: Float = 0.01,
        cutHeightAFFMeters: Float = 1.2,
        sliceHalfThicknessMeters: Float = 0.9,
        paddingMeters: Float = 0.25,
        includeIFCLinework: Bool = true,
        maxAxisPixels: Int = 2048
    ) {
        self.gsdMetersPerPixel = max(0.002, min(0.10, gsdMetersPerPixel))
        self.cutHeightAFFMeters = cutHeightAFFMeters
        self.sliceHalfThicknessMeters = max(0.05, sliceHalfThicknessMeters)
        self.paddingMeters = max(0.0, paddingMeters)
        self.includeIFCLinework = includeIFCLinework
        self.maxAxisPixels = max(256, min(4096, maxAxisPixels))
    }
}

public struct MetricOrthophotoResult: Sendable {
    public let title: String
    public let pngData: Data
    public let worldFileText: String
    public let wkt2Text: String
    public let widthPixels: Int
    public let heightPixels: Int
    public let effectiveGSDMeters: Float
    public let renderedPointCount: Int
    public let originWorldTopLeft: SIMD2<Double>
}

/// Clean-room native Apple Silicon port of `geomapi`'s `OrthoNode`:
/// generates true-scale metric **floor-plan cut slices** and **wall elevation orthophotos**
/// with 6-line `.pgw`/`.tfw` world files, `.wkt2` CRS sidecars, and optional projected IFC linework.
public enum MetricOrthophotoEngine {
    /// Generates a top-down horizontal floor-plan cut slice in ARKit `(X, Z)` coordinates.
    public static func generateFloorPlan(
        points: [PointVertex],
        groups: [PointGroup] = [],
        spatialReference: SpatialReferenceSystem = .localEngineeringDefault(),
        floorElevationY: Float? = nil,
        config: MetricOrthophotoConfig = MetricOrthophotoConfig()
    ) -> MetricOrthophotoResult? {
        guard !points.isEmpty else { return nil }
        let floorY = floorElevationY ?? (points.map(\.y).min() ?? 0)
        let cutCenterY = floorY + config.cutHeightAFFMeters
        let minY = cutCenterY - config.sliceHalfThicknessMeters
        let maxY = cutCenterY + config.sliceHalfThicknessMeters

        let sliced = points.filter { $0.y >= minY && $0.y <= maxY }
        let source = sliced.count >= 50 ? sliced : points

        var minX = Float.greatestFiniteMagnitude, maxX = -Float.greatestFiniteMagnitude
        var minZ = Float.greatestFiniteMagnitude, maxZ = -Float.greatestFiniteMagnitude
        for p in source {
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minZ = min(minZ, p.z); maxZ = max(maxZ, p.z)
        }
        minX -= config.paddingMeters; maxX += config.paddingMeters
        minZ -= config.paddingMeters; maxZ += config.paddingMeters

        let spanX = max(0.2, maxX - minX)
        let spanZ = max(0.2, maxZ - minZ)
        let maxSpan = max(spanX, spanZ)
        let gsd = max(config.gsdMetersPerPixel, maxSpan / Float(config.maxAxisPixels))
        let wPx = max(64, min(config.maxAxisPixels, Int(ceil(spanX / gsd))))
        let hPx = max(64, min(config.maxAxisPixels, Int(ceil(spanZ / gsd))))

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: wPx,
            height: hPx,
            bitsPerComponent: 8,
            bytesPerRow: wPx * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        // Blueprint slate background + subtle 1 m grid
        ctx.setFillColor(red: 0.06, green: 0.08, blue: 0.11, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: wPx, height: hPx))
        ctx.setStrokeColor(red: 0.18, green: 0.22, blue: 0.28, alpha: 0.65)
        ctx.setLineWidth(1.0)
        var gx = floor(minX)
        while gx <= maxX {
            let px = CGFloat((gx - minX) / gsd)
            ctx.move(to: CGPoint(x: px, y: 0))
            ctx.addLine(to: CGPoint(x: px, y: CGFloat(hPx)))
            gx += 1.0
        }
        var gz = floor(minZ)
        while gz <= maxZ {
            let py = CGFloat((maxZ - gz) / gsd)
            ctx.move(to: CGPoint(x: 0, y: py))
            ctx.addLine(to: CGPoint(x: CGFloat(wPx), y: py))
            gz += 1.0
        }
        ctx.strokePath()

        // Plot RGB points (CoreGraphics origin is bottom-left; Z increases upward in top-down plan)
        for p in source {
            let px = CGFloat((p.x - minX) / gsd)
            let py = CGFloat((maxZ - p.z) / gsd)
            ctx.setFillColor(
                red: CGFloat(p.r) / 255.0,
                green: CGFloat(p.g) / 255.0,
                blue: CGFloat(p.b) / 255.0,
                alpha: 0.85
            )
            ctx.fill(CGRect(x: px - 0.8, y: py - 0.8, width: 1.6, height: 1.6))
        }

        // Optional projected IFC wall linework overlay
        if config.includeIFCLinework {
            ctx.setLineWidth(2.4)
            for grp in groups where grp.semanticClass == .wall {
                guard let s = grp.planeSummary else { continue }
                let frame = s.resolvedLocalFrame(fallbackBounds: grp.bounds)
                let hw = s.widthMeters * 0.5
                let a = s.origin + frame.axisU * -hw
                let b = s.origin + frame.axisU * hw
                let pa = CGPoint(x: CGFloat((a.x - minX) / gsd), y: CGFloat((maxZ - a.z) / gsd))
                let pb = CGPoint(x: CGFloat((b.x - minX) / gsd), y: CGFloat((maxZ - b.z) / gsd))
                ctx.setStrokeColor(red: 0.25, green: 0.82, blue: 0.98, alpha: 0.95)
                ctx.move(to: pa)
                ctx.addLine(to: pb)
                ctx.strokePath()
            }
        }

        guard let pngData = encodePNG(ctx) else { return nil }
        let mc = spatialReference.mapConversion
        let topLeftE = mc.eastings + Double(minX)
        let topLeftN = mc.northings + Double(maxZ)
        let worldFile = formatWorldFile(gsd: Double(gsd), topLeftX: topLeftE, topLeftY: topLeftN)

        return MetricOrthophotoResult(
            title: "FloorPlan_Ortho",
            pngData: pngData,
            worldFileText: worldFile,
            wkt2Text: spatialReference.wkt2,
            widthPixels: wPx,
            heightPixels: hPx,
            effectiveGSDMeters: gsd,
            renderedPointCount: source.count,
            originWorldTopLeft: SIMD2<Double>(topLeftE, topLeftN)
        )
    }

    /// Generates a true-scale elevation orthophoto projected onto a wall / planar group's `(axisU, axisV)` frame.
    public static func generateWallElevation(
        points: [PointVertex],
        wallGroup: PointGroup,
        spatialReference: SpatialReferenceSystem = .localEngineeringDefault(),
        config: MetricOrthophotoConfig = MetricOrthophotoConfig()
    ) -> MetricOrthophotoResult? {
        guard !points.isEmpty, let summary = wallGroup.planeSummary else { return nil }
        let frame = summary.resolvedLocalFrame(fallbackBounds: wallGroup.bounds)
        let halfDepth = max(0.18, summary.depthThicknessMeters * 1.5)
        let uMin = frame.minU - config.paddingMeters
        let uMax = frame.maxU + config.paddingMeters
        let vMin = frame.minV - config.paddingMeters
        let vMax = frame.maxV + config.paddingMeters

        let spanU = max(0.2, uMax - uMin)
        let spanV = max(0.2, vMax - vMin)
        let gsd = max(config.gsdMetersPerPixel, max(spanU, spanV) / Float(config.maxAxisPixels))
        let wPx = max(64, min(config.maxAxisPixels, Int(ceil(spanU / gsd))))
        let hPx = max(64, min(config.maxAxisPixels, Int(ceil(spanV / gsd))))

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: wPx,
            height: hPx,
            bitsPerComponent: 8,
            bytesPerRow: wPx * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.setFillColor(red: 0.06, green: 0.08, blue: 0.11, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: wPx, height: hPx))

        var plotted = 0
        for p in points {
            let rel = p.position - summary.origin
            let d = simd_dot(rel, summary.normal)
            guard abs(d) <= halfDepth else { continue }
            let u = simd_dot(rel, frame.axisU)
            let v = simd_dot(rel, frame.axisV)
            guard u >= uMin, u <= uMax, v >= vMin, v <= vMax else { continue }
            let px = CGFloat((u - uMin) / gsd)
            let py = CGFloat((v - vMin) / gsd)
            ctx.setFillColor(
                red: CGFloat(p.r) / 255.0,
                green: CGFloat(p.g) / 255.0,
                blue: CGFloat(p.b) / 255.0,
                alpha: 0.90
            )
            ctx.fill(CGRect(x: px - 1.0, y: py - 1.0, width: 2.0, height: 2.0))
            plotted += 1
        }

        if config.includeIFCLinework {
            let x0 = CGFloat((frame.minU - uMin) / gsd)
            let y0 = CGFloat((frame.minV - vMin) / gsd)
            let rw = CGFloat((frame.maxU - frame.minU) / gsd)
            let rh = CGFloat((frame.maxV - frame.minV) / gsd)
            ctx.setStrokeColor(red: 0.25, green: 0.82, blue: 0.98, alpha: 0.95)
            ctx.setLineWidth(2.4)
            ctx.stroke(CGRect(x: x0, y: y0, width: rw, height: rh))
        }

        guard let pngData = encodePNG(ctx) else { return nil }
        let worldFile = formatWorldFile(gsd: Double(gsd), topLeftX: Double(uMin), topLeftY: Double(vMax))
        return MetricOrthophotoResult(
            title: "\(wallGroup.name)_Elevation",
            pngData: pngData,
            worldFileText: worldFile,
            wkt2Text: spatialReference.wkt2,
            widthPixels: wPx,
            heightPixels: hPx,
            effectiveGSDMeters: gsd,
            renderedPointCount: plotted,
            originWorldTopLeft: SIMD2<Double>(Double(uMin), Double(vMax))
        )
    }

    // MARK: - Helpers

    /// Standard 6-line Esri/CAD world file (`.pgw` / `.tfw`): `A, D, B, E, C, F`.
    public static func formatWorldFile(gsd: Double, topLeftX: Double, topLeftY: Double) -> String {
        [
            String(format: "%.8f", gsd),
            "0.00000000",
            "0.00000000",
            String(format: "%.8f", -gsd),
            String(format: "%.6f", topLeftX + gsd * 0.5),
            String(format: "%.6f", topLeftY - gsd * 0.5),
        ].joined(separator: "\n") + "\n"
    }

    private static func encodePNG(_ ctx: CGContext) -> Data? {
        guard let cgImage = ctx.makeImage() else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }
}
