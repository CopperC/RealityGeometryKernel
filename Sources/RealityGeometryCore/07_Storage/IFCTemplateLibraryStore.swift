import Foundation

/// Dedicated persistence store for reusable contracted `IFCSchemaTemplate` libraries.
public struct IFCTemplateLibraryStore: Sendable, Equatable {
    public let rootDirectory: URL

    public init(rootDirectory: URL) {
        self.rootDirectory = rootDirectory
    }

    public func templatesDirectoryURL() -> URL {
        rootDirectory.appendingPathComponent("ifc_templates", isDirectory: true)
    }

    public func activeTemplateIDURL() -> URL {
        rootDirectory.appendingPathComponent("active_ifc_template.txt")
    }

    public func loadTemplates() -> [IFCSchemaTemplate] {
        let dir = templatesDirectoryURL()
        guard let urls = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return urls.filter { $0.pathExtension == "json" }.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? decoder.decode(IFCSchemaTemplate.self, from: data)
        }.sorted { $0.createdAt > $1.createdAt }
    }

    public func saveTemplate(_ template: IFCSchemaTemplate) throws {
        let dir = templatesDirectoryURL()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(template)
        try data.write(to: dir.appendingPathComponent("\(template.id.uuidString).json"), options: .atomic)
    }

    public func deleteTemplate(id: UUID) throws {
        let url = templatesDirectoryURL().appendingPathComponent("\(id.uuidString).json")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    public func loadActiveTemplateID() -> UUID? {
        let url = activeTemplateIDURL()
        guard let data = try? Data(contentsOf: url),
              let str = String(bytes: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let id = UUID(uuidString: str) else {
            return nil
        }
        return id
    }

    public func saveActiveTemplateID(_ id: UUID?) throws {
        let url = activeTemplateIDURL()
        if let id {
            try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
            try Data(id.uuidString.utf8).write(to: url, options: .atomic)
        } else if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }
}
