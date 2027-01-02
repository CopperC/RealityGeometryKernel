import Foundation

/// User-authored reusable BIM assembly archetype (walls, slabs, ceilings, roofs, doors, windows,
/// structural members, MEP runs, or equipment) persisted locally across scans.
public struct CustomAssemblyArchetype: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var semanticClass: SemanticClass
    public var ifcEntity: String
    public var predefinedType: String
    public var familyName: String
    public var typeName: String
    public var nominalThicknessMeters: Float
    public var material: String
    public var fireRating: String
    public var isExternal: Bool
    public var loadBearing: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        semanticClass: SemanticClass,
        ifcEntity: String? = nil,
        predefinedType: String = "NOTDEFINED",
        familyName: String = "",
        typeName: String = "",
        nominalThicknessMeters: Float = 0.1524,
        material: String = "",
        fireRating: String = "",
        isExternal: Bool = false,
        loadBearing: Bool = false
    ) {
        self.id = id
        self.name = name
        self.semanticClass = semanticClass
        self.ifcEntity = (ifcEntity?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? ifcEntity!.trimmingCharacters(in: .whitespacesAndNewlines)
            : semanticClass.ifcEntity
        self.predefinedType = predefinedType
        self.familyName = familyName
        self.typeName = typeName.isEmpty ? name : typeName
        self.nominalThicknessMeters = max(0.005, nominalThicknessMeters)
        self.material = material
        self.fireRating = fireRating
        self.isExternal = isExternal
        self.loadBearing = loadBearing
    }

    public var objectTypeLabel: String {
        let fam = familyName.trimmingCharacters(in: .whitespacesAndNewlines)
        let typ = typeName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !fam.isEmpty, !typ.isEmpty { return "\(fam):\(typ)" }
        if !typ.isEmpty { return typ }
        return name
    }
}

/// Codable library persisting user-defined custom dropdown entries and reusable assembly archetypes.
public struct CustomFieldVocabularyLibrary: Codable, Equatable, Sendable {
    public var customFieldValues: [String: [String]]
    public var customArchetypes: [CustomAssemblyArchetype]

    public init(
        customFieldValues: [String: [String]] = [:],
        customArchetypes: [CustomAssemblyArchetype] = []
    ) {
        self.customFieldValues = customFieldValues
        self.customArchetypes = customArchetypes
    }

    public func values(forKey key: String) -> [String] {
        customFieldValues[key] ?? []
    }

    public mutating func addValue(_ rawValue: String, forKey key: String) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var list = customFieldValues[key] ?? []
        if !list.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            list.append(trimmed)
            customFieldValues[key] = list
        }
    }

    public mutating func removeValue(_ value: String, forKey key: String) {
        guard var list = customFieldValues[key] else { return }
        list.removeAll { $0.caseInsensitiveCompare(value) == .orderedSame }
        customFieldValues[key] = list.isEmpty ? nil : list
    }

    public func archetypes(for semanticClass: SemanticClass) -> [CustomAssemblyArchetype] {
        customArchetypes.filter { $0.semanticClass == semanticClass }
    }

    public mutating func upsertArchetype(_ archetype: CustomAssemblyArchetype) {
        if let idx = customArchetypes.firstIndex(where: { $0.id == archetype.id }) {
            customArchetypes[idx] = archetype
        } else {
            customArchetypes.append(archetype)
        }
    }

    public mutating func deleteArchetype(id: UUID) {
        customArchetypes.removeAll { $0.id == id }
    }
}
