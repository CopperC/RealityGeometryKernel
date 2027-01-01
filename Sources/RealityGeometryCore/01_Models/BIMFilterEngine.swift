import Foundation

public enum BIMReadinessFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case bimDataReady = "BIM Data Ready"
    case missingData = "Missing BIM Data"
    case fieldDraft = "Field Draft"
    case readyToSignOff = "Ready to Sign Off"

    public var id: String { rawValue }
}

public enum BIMElementCategoryScope: String, CaseIterable, Identifiable, Sendable {
    case all = "All Elements"
    case planarGroups = "Planar Groups"
    case hostedOpenings = "Hosted Openings"
    case mepRuns = "MEP Runs"
    case penetrations = "Penetrations"

    public var id: String { rawValue }
}

public struct BIMFilterCriteria: Equatable, Sendable {
    public var searchText = ""
    public var selectedClasses: Set<SemanticClass> = []
    public var readiness: BIMReadinessFilter = .all
    public var categoryScope: BIMElementCategoryScope = .all
    public var authoringIntent: APSAuthoringIntent?
    public var lifecycleStatus: IFCElementStatus?
    public var storey: String?
    public var zone: String?
    public var objectType: String?
    public var fireRating: String?
    public var materialOrSystem: String?
    public var missingFieldName: String?

    public init() {}

    public var activeFilterCount: Int {
        var count = 0
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
        if !selectedClasses.isEmpty { count += 1 }
        if readiness != .all { count += 1 }
        if categoryScope != .all { count += 1 }
        if authoringIntent != nil { count += 1 }
        if lifecycleStatus != nil { count += 1 }
        if storey != nil { count += 1 }
        if zone != nil { count += 1 }
        if objectType != nil { count += 1 }
        if fireRating != nil { count += 1 }
        if materialOrSystem != nil { count += 1 }
        if missingFieldName != nil { count += 1 }
        return count
    }

    public var isActive: Bool {
        activeFilterCount > 0
    }

    public mutating func reset() {
        self = BIMFilterCriteria()
    }
}

public struct BIMFilterFacets: Equatable, Sendable {
    public let presentClasses: [DistinctValueCount<SemanticClass>]
    public let storeys: [DistinctValueCount<String>]
    public let zones: [DistinctValueCount<String>]
    public let objectTypes: [DistinctValueCount<String>]
    public let fireRatings: [DistinctValueCount<String>]
    public let materialsAndSystems: [DistinctValueCount<String>]
    public let missingFields: [DistinctValueCount<String>]
    public let intents: [DistinctValueCount<APSAuthoringIntent>]
    public let lifecycleStatuses: [DistinctValueCount<IFCElementStatus>]
}

/// Pure-Swift multi-facet filtering & facet extraction across all IFC/BIM element types in `Relate`.
public enum BIMFilterEngine {
    public static let emptySentinel = "(Empty)"

    public static func filter(
        _ items: [BulkEditableBIMItem],
        criteria: BIMFilterCriteria
    ) -> [BulkEditableBIMItem] {
        guard criteria.isActive else { return items }
        let query = criteria.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return items.filter { item in
            let cls = item.semanticClass
            let p = item.profile

            if !criteria.selectedClasses.isEmpty, !criteria.selectedClasses.contains(cls) {
                return false
            }
            if !matchesCategoryScope(item.target, scope: criteria.categoryScope) {
                return false
            }
            if !matchesReadiness(p, semanticClass: cls, filter: criteria.readiness) {
                return false
            }
            if let intent = criteria.authoringIntent, p.apsReadiness.authoringIntent != intent {
                return false
            }
            if let status = criteria.lifecycleStatus, lifecycleStatus(of: p) != status {
                return false
            }
            if let storey = criteria.storey, normalizedFacet(p.spatialContainerStorey) != storey {
                return false
            }
            if let zone = criteria.zone, normalizedFacet(p.spatialContainerZone) != zone {
                return false
            }
            if let objType = criteria.objectType, normalizedFacet(p.objectType) != objType {
                return false
            }
            if let fire = criteria.fireRating, normalizedFacet(fireRating(of: p)) != fire {
                return false
            }
            if let matSys = criteria.materialOrSystem, !materialsAndSystems(of: p).contains(matSys) {
                return false
            }
            if let missing = criteria.missingFieldName {
                let names = p.missingDataHints(for: cls).map(\.fieldName)
                if !names.contains(missing) {
                    return false
                }
            }
            if !query.isEmpty, !matchesSearchQuery(item, query: query) {
                return false
            }
            return true
        }
    }

    public static func extractFacets(from items: [BulkEditableBIMItem]) -> BIMFilterFacets {
        let presentClasses = BIMBulkEditEngine.summarize(items.map(\.semanticClass)).distinctValues
        let storeys = BIMBulkEditEngine.summarize(items.map { normalizedFacet($0.profile.spatialContainerStorey) }).distinctValues
        let zones = BIMBulkEditEngine.summarize(items.map { normalizedFacet($0.profile.spatialContainerZone) }).distinctValues
        let objectTypes = BIMBulkEditEngine.summarize(items.map { normalizedFacet($0.profile.objectType) }).distinctValues
        let fireRatings = BIMBulkEditEngine.summarize(items.map { normalizedFacet(fireRating(of: $0.profile)) }).distinctValues

        var matSysList: [String] = []
        var missingList: [String] = []
        var statuses: [IFCElementStatus] = []
        for item in items {
            matSysList.append(contentsOf: materialsAndSystems(of: item.profile))
            for hint in item.profile.missingDataHints(for: item.semanticClass) {
                missingList.append(hint.fieldName)
            }
            if let st = lifecycleStatus(of: item.profile) {
                statuses.append(st)
            }
        }

        let materialsAndSystems = BIMBulkEditEngine.summarize(matSysList).distinctValues
        let missingFields = BIMBulkEditEngine.summarize(missingList).distinctValues
        let intents = BIMBulkEditEngine.summarize(items.map(\.profile.apsReadiness.authoringIntent)).distinctValues
        let lifecycleStatuses = BIMBulkEditEngine.summarize(statuses).distinctValues

        return BIMFilterFacets(
            presentClasses: presentClasses,
            storeys: storeys,
            zones: zones,
            objectTypes: objectTypes,
            fireRatings: fireRatings,
            materialsAndSystems: materialsAndSystems,
            missingFields: missingFields,
            intents: intents,
            lifecycleStatuses: lifecycleStatuses
        )
    }

    private static func matchesCategoryScope(_ target: SelectableBIMTarget, scope: BIMElementCategoryScope) -> Bool {
        switch scope {
        case .all: true
        case .planarGroups:
            if case .group = target { true } else { false }
        case .hostedOpenings:
            if case .opening = target { true } else { false }
        case .mepRuns:
            if case .mepRun = target { true } else { false }
        case .penetrations:
            if case .penetration = target { true } else { false }
        }
    }

    private static func matchesReadiness(_ profile: IFCBIMProfile, semanticClass: SemanticClass, filter: BIMReadinessFilter) -> Bool {
        switch filter {
        case .all:
            true
        case .bimDataReady:
            profile.apsReadiness.infillStatus == .fieldVerifiedReady
        case .missingData:
            profile.apsReadiness.infillStatus == .needsOfficeInfill
        case .fieldDraft:
            profile.apsReadiness.infillStatus == .draft
        case .readyToSignOff:
            profile.apsReadiness.infillStatus != .fieldVerifiedReady && profile.hasAllRequiredFieldsFilled(for: semanticClass)
        }
    }

    private static func normalizedFacet(_ raw: String?) -> String {
        let trimmed = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? emptySentinel : trimmed
    }

    private static func lifecycleStatus(of profile: IFCBIMProfile) -> IFCElementStatus? {
        profile.wallCommon?.status
            ?? profile.slabCovering?.status
            ?? profile.opening?.status
            ?? profile.mep?.status
    }

    private static func fireRating(of profile: IFCBIMProfile) -> String? {
        if let f = profile.wallCommon?.fireRating, !f.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return f
        }
        return profile.opening?.fireRating
    }

    private static func materialsAndSystems(of profile: IFCBIMProfile) -> [String] {
        var values: [String] = []
        if let mat = profile.revitWall?.structuralMaterial { values.append(normalizedFacet(mat)) }
        if let mat = profile.slabCovering?.finishMaterial { values.append(normalizedFacet(mat)) }
        if let mat = profile.mep?.material { values.append(normalizedFacet(mat)) }
        if let sys = profile.mep?.systemClassification { values.append(normalizedFacet(sys)) }
        if let spec = profile.opening?.specNotes, !spec.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            values.append(normalizedFacet(spec))
        }
        if let sleeve = profile.opening?.sleeveSpec, !sleeve.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            values.append(normalizedFacet(sleeve))
        }
        if values.isEmpty {
            values.append(emptySentinel)
        }
        return Array(Set(values))
    }

    private static func matchesSearchQuery(_ item: BulkEditableBIMItem, query: String) -> Bool {
        let p = item.profile
        var tokens: [String] = [
            item.element.displayName,
            item.semanticClass.title,
            item.semanticClass.ifcDisplayTitle,
            p.ifcEntity,
            p.predefinedType,
            p.tag,
            p.objectType,
            p.spatialContainerBuilding,
            p.spatialContainerStorey,
            p.spatialContainerZone,
            p.apsReadiness.authoringIntent.rawValue,
            p.apsReadiness.infillStatus.displayTitle,
            p.apsReadiness.automationNotes,
            p.wallCommon?.fireRating ?? "",
            p.wallCommon?.acousticRating ?? "",
            p.revitWall?.structuralMaterial ?? "",
            p.slabCovering?.finishMaterial ?? "",
            p.opening?.hostWallName ?? "",
            p.opening?.fireRating ?? "",
            p.opening?.specNotes ?? "",
            p.opening?.sleeveSpec ?? "",
            p.mep?.systemClassification ?? "",
            p.mep?.material ?? "",
            p.mep?.nominalSizeLabel ?? "",
        ]
        for param in p.customParameters {
            tokens.append(param.propertySetName)
            tokens.append(param.name)
            tokens.append(param.value)
        }
        return tokens.contains { $0.lowercased().contains(query) }
    }
}
