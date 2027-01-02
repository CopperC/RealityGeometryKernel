import CoreGraphics
import Foundation
import ImageIO
import RealityGeometryCore
import simd
import UniformTypeIdentifiers
#if canImport(Metal)
    import Metal
#endif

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

        #if canImport(Metal)
            if totalTris >= 16, let gpuAtlas = bakeAtlasOnGPU(
                layout: (atlasSize: finalAtlas, tilePx: tilePx, gridCols: gridCols),
                mesh: mesh,
                totalTris: totalTris,
                keyframes: decoded
            ) {
                atlas = gpuAtlas
            }
        #endif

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

    #if canImport(Metal)
        private struct GPUTriRecord {
            var p0: SIMD4<Float>
            var p1: SIMD4<Float>
            var p2: SIMD4<Float>
            var c0: SIMD4<Float>
            var c1: SIMD4<Float>
            var c2: SIMD4<Float>
            var kfIndex: Int32
            var pad0: Int32 = 0
            var pad1: Int32 = 0
            var pad2: Int32 = 0
        }

        private struct GPUKeyframeRecord {
            var worldToCV: simd_float4x4
            var intrinsics: SIMD4<Float> // fx, fy, cx, cy
            var dims: SIMD2<UInt32>
            var pad0: UInt32 = 0
            var pad1: UInt32 = 0
        }

        private struct GPUBakeUniforms {
            var atlasSize: UInt32
            var tilePx: UInt32
            var gridCols: UInt32
            var triCount: UInt32
            var keyframeCount: UInt32
        }

        private static let gpuBakerMSL = """
        #include <metal_stdlib>
        using namespace metal;
        struct TriRecord {
            float4 p0; float4 p1; float4 p2;
            float4 c0; float4 c1; float4 c2;
            int kfIndex; int pad0; int pad1; int pad2;
        };
        struct KFRecord {
            float4x4 worldToCV;
            float4 intrinsics;
            uint2 dims;
            uint pad0; uint pad1;
        };
        struct BakeUniforms {
            uint atlasSize; uint tilePx; uint gridCols; uint triCount; uint keyframeCount;
        };
        kernel void bakeTriangleTileAtlas(
            constant BakeUniforms &u [[buffer(0)]],
            const device TriRecord *tris [[buffer(1)]],
            const device KFRecord *kfs [[buffer(2)]],
            device uchar4 *outAtlas [[buffer(3)]],
            texture2d_array<float, access::sample> kfArray [[texture(0)]],
            uint2 gid [[thread_position_in_grid]])
        {
            if (gid.x >= u.atlasSize || gid.y >= u.atlasSize) return;
            uint gx = gid.x / u.tilePx;
            uint gy = gid.y / u.tilePx;
            uint cellIdx = gy * u.gridCols + gx;
            uint px = gid.x - gx * u.tilePx;
            uint py = gid.y - gy * u.tilePx;
            float span = max(1.0, float(u.tilePx - 1));
            float s = float(px) / span;
            float r = float(py) / span;
            bool upperHalf = (s + r) > 1.0;
            uint triIdx = cellIdx * 2u + (upperHalf ? 1u : 0u);
            if (triIdx >= u.triCount) {
                outAtlas[gid.y * u.atlasSize + gid.x] = uchar4(48, 48, 48, 255);
                return;
            }
            TriRecord tri = tris[triIdx];
            float w1 = upperHalf ? max(0.0, 1.0 - s) : max(0.0, s);
            float w2 = upperHalf ? max(0.0, 1.0 - r) : max(0.0, r);
            float w0 = max(0.0, 1.0 - w1 - w2);
            float3 wp = tri.p0.xyz * w0 + tri.p1.xyz * w1 + tri.p2.xyz * w2;
            float3 col = tri.c0.xyz * w0 + tri.c1.xyz * w1 + tri.c2.xyz * w2;
            if (tri.kfIndex >= 0 && uint(tri.kfIndex) < u.keyframeCount) {
                KFRecord kf = kfs[tri.kfIndex];
                float4 p = kf.worldToCV * float4(wp, 1.0);
                if (p.z > 0.15) {
                    float uCoord = (kf.intrinsics.x * p.x / p.z + kf.intrinsics.z) / max(1.0, float(kf.dims.x));
                    float vCoord = (kf.intrinsics.y * p.y / p.z + kf.intrinsics.w) / max(1.0, float(kf.dims.y));
                    if (uCoord >= 0.0 && uCoord <= 1.0 && vCoord >= 0.0 && vCoord <= 1.0) {
                        constexpr sampler smp(filter::linear, address::clamp_to_edge);
                        col = kfArray.sample(smp, float2(uCoord, vCoord), uint(tri.kfIndex)).rgb * 255.0;
                    }
                }
            }
            outAtlas[gid.y * u.atlasSize + gid.x] = uchar4(
                uchar(clamp(int(rint(col.r)), 0, 255)),
                uchar(clamp(int(rint(col.g)), 0, 255)),
                uchar(clamp(int(rint(col.b)), 0, 255)),
                255
            );
        }
        """

        private static func bakeAtlasOnGPU(
            layout: (atlasSize: Int, tilePx: Int, gridCols: Int),
            mesh: ReconstructedMesh,
            totalTris: Int,
            keyframes: [DecodedKeyframe]
        ) -> [UInt8]? {
            let atlasSize = layout.atlasSize
            let tilePx = layout.tilePx
            let gridCols = layout.gridCols
            guard let device = MTLCreateSystemDefaultDevice(),
                  let queue = device.makeCommandQueue(),
                  let lib = try? device.makeLibrary(source: gpuBakerMSL, options: nil),
                  let fn = lib.makeFunction(name: "bakeTriangleTileAtlas"),
                  let pipeline = try? device.makeComputePipelineState(function: fn) else {
                return nil
            }
            let maxKF = max(1, min(keyframes.count, 12))
            let texW = keyframes.map(\.width).max() ?? 1
            let texH = keyframes.map(\.height).max() ?? 1
            let arrDesc = MTLTextureDescriptor()
            arrDesc.textureType = .type2DArray
            arrDesc.pixelFormat = .rgba8Unorm
            arrDesc.width = texW
            arrDesc.height = texH
            arrDesc.arrayLength = maxKF
            arrDesc.usage = .shaderRead
            arrDesc.storageMode = .shared
            guard let kfArrayTex = device.makeTexture(descriptor: arrDesc) else { return nil }

            var gpuKFs: [GPUKeyframeRecord] = []
            for (slice, kf) in keyframes.prefix(maxKF).enumerated() {
                kf.pixels.withUnsafeBytes { raw in
                    if let base = raw.baseAddress {
                        kfArrayTex.replace(
                            region: MTLRegionMake2D(0, 0, kf.width, kf.height),
                            mipmapLevel: 0,
                            slice: slice,
                            withBytes: base,
                            bytesPerRow: kf.width * 4,
                            bytesPerImage: kf.width * kf.height * 4
                        )
                    }
                }
                gpuKFs.append(GPUKeyframeRecord(
                    worldToCV: kf.worldToCV,
                    intrinsics: SIMD4(kf.fx, kf.fy, kf.cx, kf.cy),
                    dims: SIMD2(UInt32(texW), UInt32(texH))
                ))
            }

            var triRecords: [GPUTriRecord] = []
            triRecords.reserveCapacity(totalTris)
            for t in 0 ..< totalTris {
                let base = t * 3
                let v0 = mesh.vertices[Int(mesh.indices[base])]
                let v1 = mesh.vertices[Int(mesh.indices[base + 1])]
                let v2 = mesh.vertices[Int(mesh.indices[base + 2])]
                let center = (v0.position + v1.position + v2.position) / 3.0
                let cr = simd_cross(v1.position - v0.position, v2.position - v0.position)
                let nl = simd_length(cr)
                let nrm = nl > 1e-6 ? cr / nl : SIMD3<Float>(0, 1, 0)
                let kfIdx = keyframes.prefix(maxKF).enumerated().compactMap { idx, kf -> (Int, Float)? in
                    let toCam = kf.cameraPos - center
                    let d = simd_length(toCam)
                    guard d > 0.25, d < 9.0 else { return nil }
                    let facing = abs(simd_dot(nrm, toCam / d))
                    guard facing > 0.18,
                          kf.projectsInside(worldPoint: v0.position),
                          kf.projectsInside(worldPoint: v1.position),
                          kf.projectsInside(worldPoint: v2.position) else { return nil }
                    return (idx, facing / max(0.5, d))
                }.max(by: { $0.1 < $1.1 })?.0 ?? -1
                triRecords.append(GPUTriRecord(
                    p0: SIMD4(v0.position, 1), p1: SIMD4(v1.position, 1), p2: SIMD4(v2.position, 1),
                    c0: SIMD4(Float(v0.r), Float(v0.g), Float(v0.b), 255),
                    c1: SIMD4(Float(v1.r), Float(v1.g), Float(v1.b), 255),
                    c2: SIMD4(Float(v2.r), Float(v2.g), Float(v2.b), 255),
                    kfIndex: Int32(kfIdx)
                ))
            }

            let outByteCount = atlasSize * atlasSize * 4
            guard let triBuf = triRecords.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
                  let kfBuf = gpuKFs.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
                  let outBuf = device.makeBuffer(length: outByteCount, options: .storageModeShared),
                  let cmd = queue.makeCommandBuffer(),
                  let enc = cmd.makeComputeCommandEncoder() else {
                return nil
            }
            var uniforms = GPUBakeUniforms(
                atlasSize: UInt32(atlasSize),
                tilePx: UInt32(tilePx),
                gridCols: UInt32(gridCols),
                triCount: UInt32(totalTris),
                keyframeCount: UInt32(gpuKFs.count)
            )
            enc.setComputePipelineState(pipeline)
            enc.setBytes(&uniforms, length: MemoryLayout<GPUBakeUniforms>.stride, index: 0)
            enc.setBuffer(triBuf, offset: 0, index: 1)
            enc.setBuffer(kfBuf, offset: 0, index: 2)
            enc.setBuffer(outBuf, offset: 0, index: 3)
            enc.setTexture(kfArrayTex, index: 0)
            let tg = MTLSize(width: 16, height: 16, depth: 1)
            let grid = MTLSize(width: (atlasSize + 15) / 16, height: (atlasSize + 15) / 16, depth: 1)
            enc.dispatchThreadgroups(grid, threadsPerThreadgroup: tg)
            enc.endEncoding()
            cmd.commit()
            cmd.waitUntilCompleted()

            var result = [UInt8](repeating: 0, count: outByteCount)
            result.withUnsafeMutableBytes { dst in
                dst.copyMemory(from: UnsafeRawBufferPointer(start: outBuf.contents(), count: outByteCount))
            }
            return result
        }
    #endif
}
