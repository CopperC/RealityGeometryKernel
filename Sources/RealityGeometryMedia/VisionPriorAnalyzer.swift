import CoreGraphics
import CoreML
import Foundation
import ImageIO
import RealityGeometryCore
import simd
import Vision

/// Zero-cloud, Neural Engine visual analyzer running on posed upright/sensor keyframes.
public enum VisionPriorAnalyzer {
    public static func enrichPatches(
        _ patches: [TopologicalPatch],
        keyframes: [(keyframe: PosedKeyframe, jpegData: Data)]
    ) -> [UUID: PatchVisualSignature] {
        guard !patches.isEmpty, !keyframes.isEmpty else { return [:] }

        let decoded: [(kf: PosedKeyframe, cg: CGImage, worldToCV: simd_float4x4, fx: Float, fy: Float, cx: Float, cy: Float)] =
            keyframes.prefix(12).compactMap { pair in
                let kf = pair.keyframe
                guard kf.transformColumns.count == 16, kf.intrinsicsColumns.count == 9,
                      let src = CGImageSourceCreateWithData(pair.jpegData as CFData, nil),
                      let cg = CGImageSourceCreateThumbnailAtIndex(
                          src,
                          0,
                          [
                              kCGImageSourceCreateThumbnailFromImageAlways: true,
                              kCGImageSourceThumbnailMaxPixelSize: 1024,
                              kCGImageSourceCreateThumbnailWithTransform: false,
                          ] as CFDictionary
                      ) else {
                    return nil
                }
                let t = kf.transformColumns
                let camToWorld = simd_float4x4(
                    SIMD4(t[0], t[1], t[2], t[3]),
                    SIMD4(t[4], t[5], t[6], t[7]),
                    SIMD4(t[8], t[9], t[10], t[11]),
                    SIMD4(t[12], t[13], t[14], t[15])
                )
                let flipYZ = simd_float4x4(diagonal: SIMD4<Float>(1, -1, -1, 1))
                let k = kf.intrinsicsColumns
                let sx = Float(cg.width) / Float(max(1, kf.imageWidth))
                let sy = Float(cg.height) / Float(max(1, kf.imageHeight))
                return (kf, cg, flipYZ * camToWorld.inverse, k[0] * sx, k[4] * sy, k[6] * sx, k[7] * sy)
            }
        guard !decoded.isEmpty else { return [:] }

        // Prioritize walls, freestanding faces, and tabletops (skip giant floor/ceiling slabs)
        let targets = patches
            .filter { $0.role != .floor && $0.role != .ceiling && $0.areaSqMeters >= 0.12 }
            .sorted { $0.areaSqMeters > $1.areaSqMeters }
            .prefix(24)

        var signatures: [UUID: PatchVisualSignature] = [:]
        var featurePrints: [(id: UUID, print: VNFeaturePrintObservation)] = []

        for patch in targets {
            let corners = patch.worldQuadCorners()
            var bestEntry: (kf: PosedKeyframe, crop: CGImage, score: Float)?

            for entry in decoded {
                let toCam = entry.kf.cameraPosition - patch.origin
                let dist = simd_length(toCam)
                guard dist > 0.3, dist < 8.5 else { continue }
                let facing = abs(simd_dot(patch.normal, toCam / dist))
                guard facing > 0.25 else { continue }

                var minX = Float.greatestFiniteMagnitude
                var maxX = -Float.greatestFiniteMagnitude
                var minY = Float.greatestFiniteMagnitude
                var maxY = -Float.greatestFiniteMagnitude
                var validCorners = 0

                for corner in corners {
                    let p = entry.worldToCV * SIMD4<Float>(corner.x, corner.y, corner.z, 1.0)
                    guard p.z > 0.15 else { continue }
                    let px = entry.fx * p.x / p.z + entry.cx
                    let py = entry.fy * p.y / p.z + entry.cy
                    minX = min(minX, px); maxX = max(maxX, px)
                    minY = min(minY, py); maxY = max(maxY, py)
                    validCorners += 1
                }
                guard validCorners >= 2 else { continue }
                let clamped = CGRect(
                    x: Double(max(0, minX)),
                    y: Double(max(0, minY)),
                    width: Double(min(Float(entry.cg.width), maxX) - max(0, minX)),
                    height: Double(min(Float(entry.cg.height), maxY) - max(0, minY))
                )
                guard clamped.width >= 64, clamped.height >= 64,
                      let crop = entry.cg.cropping(to: clamped) else {
                    continue
                }
                let score = facing / max(0.5, dist)
                if score > (bestEntry?.score ?? 0) {
                    bestEntry = (entry.kf, crop, score)
                }
            }

            guard let chosen = bestEntry else { continue }
            let featureReq = VNGenerateImageFeaturePrintRequest()
            let classifyReq = VNClassifyImageRequest()
            let ocrReq = VNRecognizeTextRequest()
            ocrReq.recognitionLevel = .fast
            ocrReq.usesLanguageCorrection = false
            preferNeuralEngine(for: featureReq)
            preferNeuralEngine(for: classifyReq)

            let handler = VNImageRequestHandler(cgImage: chosen.crop, options: [:])
            try? handler.perform([featureReq, classifyReq, ocrReq])

            if let obs = featureReq.results?.first as? VNFeaturePrintObservation {
                featurePrints.append((patch.id, obs))
            }
            let labels = (classifyReq.results ?? [])
                .filter { $0.confidence >= 0.28 }
                .prefix(3)
                .map(\.identifier)
            let ocrTags = (ocrReq.results ?? [])
                .compactMap { observation -> String? in
                    guard let top = observation.topCandidates(1).first, top.confidence >= 0.80 else { return nil }
                    let cleaned = top.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard cleaned.count >= 2, cleaned.count <= 24 else { return nil }
                    let alnum = cleaned.unicodeScalars.count { CharacterSet.alphanumerics.contains($0) && $0.isASCII }
                    guard alnum >= 2, Double(alnum) / Double(cleaned.count) >= 0.80 else { return nil }
                    let uniqueChars = Set(cleaned.lowercased())
                    guard uniqueChars.count >= 2 else { return nil }
                    return cleaned
                }
                .prefix(4)
                .map(\.self)

            signatures[patch.id] = PatchVisualSignature(
                visualClusterID: nil,
                visualLabels: Array(labels),
                ocrTextTags: Array(ocrTags),
                sourceKeyframeFilename: chosen.kf.filename
            )
        }

        // Group visually similar patches via FeaturePrint embedding distance (< 0.55)
        var nextClusterID = 1
        var assignedCluster: [UUID: Int] = [:]
        for i in featurePrints.indices {
            let idA = featurePrints[i].id
            let cid: Int
            if let existing = assignedCluster[idA] {
                cid = existing
            } else {
                cid = nextClusterID
                nextClusterID += 1
                assignedCluster[idA] = cid
            }
            for j in (i + 1) ..< featurePrints.count {
                let idB = featurePrints[j].id
                guard assignedCluster[idB] == nil else { continue }
                var dist: Float = 999
                try? featurePrints[i].print.computeDistance(&dist, to: featurePrints[j].print)
                if dist < 0.55 {
                    assignedCluster[idB] = cid
                }
            }
        }
        for (patchID, cid) in assignedCluster {
            signatures[patchID]?.visualClusterID = cid
        }

        return signatures
    }

    private static func preferNeuralEngine(for request: VNRequest) {
        #if compiler(>=5.9)
            if #available(iOS 17.0, macOS 14.0, *) {
                let devices = MLComputeDevice.allComputeDevices
                if let ane = devices.first(where: {
                    if case .neuralEngine = $0 { return true }
                    return false
                }) {
                    request.setComputeDevice(ane, for: .main)
                }
            }
        #endif
    }
}
