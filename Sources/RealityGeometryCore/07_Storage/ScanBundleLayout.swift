import Foundation

/// Pure value-type resolver for `.pcscan` bundle directory and artifact paths.
public struct ScanBundleLayout: Sendable, Equatable {
    public let rootDirectory: URL

    public init(rootDirectory: URL) {
        self.rootDirectory = rootDirectory
    }

    public func bundleURL(for id: UUID) -> URL {
        rootDirectory.appendingPathComponent("\(id.uuidString).pcscan", isDirectory: true)
    }

    public func metadataURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("metadata.json")
    }

    public func rawPointsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("points_raw.bin")
    }

    public func editedPointsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("points_edited.bin")
    }

    public func measurementsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("measurements.json")
    }

    public func labelsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("labels.bin")
    }

    public func groupIndicesURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("group_ids.bin")
    }

    public func groupsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("groups.json")
    }

    public func openingsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("openings.json")
    }

    public func mepRunsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("mep_runs.json")
    }

    public func penetrationProfilesURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("penetration_bim.json")
    }

    public func suppressedPenetrationsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("suppressed_penetrations.json")
    }

    public func keyframesDirectoryURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("keyframes", isDirectory: true)
    }

    public func keyframesMetadataURL(for id: UUID) -> URL {
        keyframesDirectoryURL(for: id).appendingPathComponent("keyframes.json")
    }

    public func keyframeImageURL(for id: UUID, filename: String) -> URL {
        keyframesDirectoryURL(for: id).appendingPathComponent(filename)
    }

    public func thumbnailURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("thumbnail.png")
    }

    public func crsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("crs.json")
    }

    public func wkt2URL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("crs.wkt2")
    }

    public func topologyURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("topology.json")
    }

    public func meshURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("mesh.bin")
    }

    public func meshTextureURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("mesh_texture.jpg")
    }

    public func roomPlanPriorsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("roomplan_priors.json")
    }

    public func worldMapURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("worldmap.arworldmap")
    }

    public func referenceBIMURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("reference_bim.json")
    }

    public func qaReportURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("qa_report.json")
    }
}
