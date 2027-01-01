import CoreGraphics
import Foundation
import ImageIO
import RealityGeometryCore
import simd
import UniformTypeIdentifiers

public struct TextureBakeResult: Sendable {
    public let mesh: ReconstructedMesh
    public let atlasJPEGData: Data
    public let atlasWidth: Int
    public let atlasHeight: Int
    public let texturedTriangleCount: Int
}

/// Projects posed RGB keyframes onto reconstructed mesh triangles and packs a compact
/// UV texture atlas (`mesh_texture.jpg`) suitable for Metal, Wavefront OBJ, and USDZ export.
public enum MeshTextureBaker {
    private struct DecodedKeyframe {
        let width: Int
        let height: Int
        let pixels: [UInt8] // RGBA8
        let worldToCV: simd_float4x4
        let cameraPos: SIMD3<Float>
        let fx: Float
        let fy: Float
        let cx: Float
        let cy: Float

        func sample(worldPoint: SIMD3<Float>) -> (r: UInt8, g: UInt8, b: UInt8)? {
            let p = worldToCV * SIMD4<Float>(worldPoint.x, worldPoint.y, worldPoint.z, 1.0)
            guard p.z > 0.15 else { return nil }
            let px = Int((fx * p.x / p.z + cx).rounded())
            let py = Int((fy * p.y / p.z + cy).rounded())
            guard px >= 0, px < width, py >= 0, py < height else { return nil }
            let off = (py * width + px) * 4
            return (pixels[off], pixels[off + 1], pixels[off + 2])
        }

        func projectsInside(worldPoint: SIMD3<Float>) -> Bool {
            let p = worldToCV * SIMD4<Float>(worldPoint.x, worldPoint.y, worldPoint.z, 1.0)
            guard p.z > 0.15 else { return false }
            let px = fx * p.x / p.z + cx
            let py = fy * p.y / p.z + cy
            return px >= 0 && px < Float(width) && py >= 0 && py < Float(height)
        }
    }

    public static func bakeTextureAtlas(
        mesh: ReconstructedMesh,
        keyframes: [(keyframe: PosedKeyframe, jpegData: Data)],
        atlasSize: Int = 1024
    ) -> TextureBakeResult? {
        guard !mesh.isEmpty, !keyframes.isEmpty else { return nil }
        let safeAtlas = max(256, min(2048, atlasSize))
        let decoded = keyframes.prefix(12).compactMap { decodeKeyframe($0.keyframe, jpegData: $0.jpegData) }
        guard !decoded.isEmpty else { return nil }

        let totalTris = min(mesh.triangleCount, 40000)
        guard totalTris > 0 else { return nil }
        let cellCount = max(1, (totalTris + 1) / 2)
        let gridCols = Int(ceil(sqrt(Double(cellCount))))
        let tilePx = max(4, min(32, safeAtlas / max(1, gridCols)))
        let finalAtlas = max(tilePx, gridCols * tilePx)

        var atlas = [UInt8](repeating: 48, count: finalAtlas * finalAtlas * 4)
        for i in Swift.stride(from: 3, to: atlas.count, by: 4) {
            atlas[i] = 255
        }

        var outVerts: [MeshVertex] = []
        var outIndices: [UInt32] = []
        var outClasses: [UInt8] = []
        outVerts.reserveCapacity(totalTris * 3)
        outIndices.reserveCapacity(totalTris * 3)
        outClasses.reserveCapacity(totalTris)

        let invAtlas = 1.0 / Float(finalAtlas)
        var texturedCount = 0

        for t in 0 ..< totalTris {
            let base = t * 3
            let i0 = Int(mesh.indices[base])
            let i1 = Int(mesh.indices[base + 1])
            let i2 = Int(mesh.indices[base + 2])
            guard i0 < mesh.vertices.count, i1 < mesh.vertices.count, i2 < mesh.vertices.count else { continue }

            var v0 = mesh.vertices[i0]
            var v1 = mesh.vertices[i1]
            var v2 = mesh.vertices[i2]
            let p0 = v0.position
            let p1 = v1.position
            let p2 = v2.position
            let center = (p0 + p1 + p2) / 3.0
            let cross = simd_cross(p1 - p0, p2 - p0)
            let normLen = simd_length(cross)
            let faceNormal = normLen > 1e-6 ? cross / normLen : SIMD3<Float>(0, 1, 0)

            let bestKF = selectBestKeyframe(for: (p0, p1, p2), normal: faceNormal, center: center, keyframes: decoded)
            let cellIdx = t / 2
            let upperHalf = (t % 2) == 1
            let gx = cellIdx % gridCols
            let gy = cellIdx / gridCols
            let x0 = gx * tilePx
            let y0 = gy * tilePx
            let span = Float(max(1, tilePx - 1))

            // Inset by 0.5 px to avoid bleeding across neighboring triangle tiles
            let uv0: SIMD2<Float>
            let uv1: SIMD2<Float>
            let uv2: SIMD2<Float>
            if !upperHalf {
                uv0 = SIMD2((Float(x0) + 0.5) * invAtlas, 1.0 - (Float(y0) + 0.5) * invAtlas)
                uv1 = SIMD2((Float(x0 + tilePx - 1) + 0.5) * invAtlas, 1.0 - (Float(y0) + 0.5) * invAtlas)
                uv2 = SIMD2((Float(x0) + 0.5) * invAtlas, 1.0 - (Float(y0 + tilePx - 1) + 0.5) * invAtlas)
            } else {
                uv0 = SIMD2((Float(x0 + tilePx - 1) + 0.5) * invAtlas, 1.0 - (Float(y0 + tilePx - 1) + 0.5) * invAtlas)
                uv1 = SIMD2((Float(x0) + 0.5) * invAtlas, 1.0 - (Float(y0 + tilePx - 1) + 0.5) * invAtlas)
                uv2 = SIMD2((Float(x0 + tilePx - 1) + 0.5) * invAtlas, 1.0 - (Float(y0) + 0.5) * invAtlas)
            }

            if bestKF != nil { texturedCount += 1 }

            for py in 0 ..< tilePx {
                for px in 0 ..< tilePx {
                    let s = Float(px) / span
                    let r = Float(py) / span
                    let inHalf = upperHalf ? (s + r >= 0.95) : (s + r <= 1.05)
                    guard inHalf else { continue }
                    let w1 = upperHalf ? max(0, 1.0 - s) : max(0, s)
                    let w2 = upperHalf ? max(0, 1.0 - r) : max(0, r)
                    let w0 = max(0, 1.0 - w1 - w2)
                    let wp = p0 * w0 + p1 * w1 + p2 * w2

                    let rgb: (r: UInt8, g: UInt8, b: UInt8)
                    if let kf = bestKF, let sampled = kf.sample(worldPoint: wp) {
                        rgb = sampled
                    } else {
                        let rr = Float(v0.r) * w0 + Float(v1.r) * w1 + Float(v2.r) * w2
                        let gg = Float(v0.g) * w0 + Float(v1.g) * w1 + Float(v2.g) * w2
                        let bb = Float(v0.b) * w0 + Float(v1.b) * w1 + Float(v2.b) * w2
                        rgb = (UInt8(clamping: Int(rr.rounded())), UInt8(clamping: Int(gg.rounded())), UInt8(clamping: Int(bb.rounded())))
                    }
                    let ax = x0 + px
                    let ay = y0 + py
                    if ax < finalAtlas, ay < finalAtlas {
                        let off = (ay * finalAtlas + ax) * 4
                        atlas[off] = rgb.r
                        atlas[off + 1] = rgb.g
                        atlas[off + 2] = rgb.b
                    }
                }
            }

            v0.u = uv0.x; v0.v = uv0.y
            v1.u = uv1.x; v1.v = uv1.y
            v2.u = uv2.x; v2.v = uv2.y
            let newBase = UInt32(outVerts.count)
            outVerts.append(v0)
            outVerts.append(v1)
            outVerts.append(v2)
            outIndices.append(contentsOf: [newBase, newBase + 1, newBase + 2])
            let cls = t < mesh.faceClassifications.count ? mesh.faceClassifications[t] : AppleMeshClass.none.rawValue
            outClasses.append(cls)
        }

        guard let jpegData = encodeJPEG(pixels: atlas, width: finalAtlas, height: finalAtlas) else {
            return nil
        }

        let bakedMesh = ReconstructedMesh(
            vertices: outVerts,
            indices: outIndices,
            faceClassifications: outClasses,
            hasUVTexture: true,
            bounds: mesh.bounds
        )
        return TextureBakeResult(
            mesh: bakedMesh,
            atlasJPEGData: jpegData,
            atlasWidth: finalAtlas,
            atlasHeight: finalAtlas,
            texturedTriangleCount: texturedCount
        )
    }

    private static func selectBestKeyframe(
        for tri: (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>),
        normal: SIMD3<Float>,
        center: SIMD3<Float>,
        keyframes: [DecodedKeyframe]
    ) -> DecodedKeyframe? {
        var best: DecodedKeyframe?
        var bestScore: Float = 0.0
        for kf in keyframes {
            let toCam = kf.cameraPos - center
            let dist = simd_length(toCam)
            guard dist > 0.25, dist < 9.0 else { continue }
            let facing = abs(simd_dot(normal, toCam / dist))
            guard facing > 0.18,
                  kf.projectsInside(worldPoint: tri.0),
                  kf.projectsInside(worldPoint: tri.1),
                  kf.projectsInside(worldPoint: tri.2) else {
                continue
            }
            let score = facing / max(0.5, dist)
            if score > bestScore {
                bestScore = score
                best = kf
            }
        }
        return best
    }

    private static func decodeKeyframe(_ kf: PosedKeyframe, jpegData: Data) -> DecodedKeyframe? {
        guard kf.transformColumns.count == 16, kf.intrinsicsColumns.count == 9,
              let src = CGImageSourceCreateWithData(jpegData as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            return nil
        }
        // Downscale oversized stills for fast mobile texture baking while keeping UV projection exact
        let maxDim = 1024
        let rawW = cg.width
        let rawH = cg.height
        let scale = min(1.0, Float(maxDim) / Float(max(1, max(rawW, rawH))))
        let dstW = max(1, Int((Float(rawW) * scale).rounded()))
        let dstH = max(1, Int((Float(rawH) * scale).rounded()))

        var pixels = [UInt8](repeating: 0, count: dstW * dstH * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: dstW,
            height: dstH,
            bitsPerComponent: 8,
            bytesPerRow: dstW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: dstW, height: dstH))

        let t = kf.transformColumns
        let camToWorld = simd_float4x4(
            SIMD4(t[0], t[1], t[2], t[3]),
            SIMD4(t[4], t[5], t[6], t[7]),
            SIMD4(t[8], t[9], t[10], t[11]),
            SIMD4(t[12], t[13], t[14], t[15])
        )
        let flipYZ = simd_float4x4(diagonal: SIMD4<Float>(1, -1, -1, 1))
        let worldToCV = flipYZ * camToWorld.inverse

        let k = kf.intrinsicsColumns
        let sX = Float(dstW) / Float(max(1, kf.imageWidth))
        let sY = Float(dstH) / Float(max(1, kf.imageHeight))
        return DecodedKeyframe(
            width: dstW,
            height: dstH,
            pixels: pixels,
            worldToCV: worldToCV,
            cameraPos: kf.cameraPosition,
            fx: k[0] * sX,
            fy: k[4] * sY,
            cx: k[6] * sX,
            cy: k[7] * sY
        )
    }

    private static func encodeJPEG(pixels: [UInt8], width: Int, height: Int) -> Data? {
        var copy = pixels
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
                  data: &copy,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width * 4,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ),
              let cgImg = ctx.makeImage() else {
            return nil
        }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cgImg, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }
}
