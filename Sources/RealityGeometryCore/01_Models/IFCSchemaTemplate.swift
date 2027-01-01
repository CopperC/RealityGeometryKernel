import Foundation

public struct IFCTemplatePropertyRule: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var propertySetName: String
    public var propertyName: String
    public var dataType: BIMParameterDataType
    public var defaultValue: String
    public var allowedValues: [String]
    public var isRequired: Bool
    /// Empty array applies to all semantic classes.
    public var applicableClasses: [SemanticClass]

    public init(
        id: UUID = UUID(),
        propertySetName: String,
        propertyName: String,
        dataType: BIMParameterDataType = .text,
        defaultValue: String = "",
        allowedValues: [String] = [],
        isRequired: Bool = false,
        applicableClasses: [SemanticClass] = []
    ) {
        self.id = id
        self.propertySetName = propertySetName
        self.propertyName = propertyName
        self.dataType = dataType
        self.defaultValue = defaultValue
        self.allowedValues = allowedValues
        self.isRequired = isRequired
        self.applicableClasses = applicableClasses
    }
}

public struct IFCTemplateClassRule: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var semanticClass: SemanticClass
    public var preferredIFCEntity: String
    public var defaultPredefinedType: String
    public var availableObjectTypes: [String]
    public var defaultObjectType: String

    public init(
        id: UUID = UUID(),
        semanticClass: SemanticClass,
        preferredIFCEntity: String,
        defaultPredefinedType: String = "NOTDEFINED",
        availableObjectTypes: [String] = [],
        defaultObjectType: String = ""
    ) {
        self.id = id
        self.semanticClass = semanticClass
        self.preferredIFCEntity = preferredIFCEntity
        self.defaultPredefinedType = defaultPredefinedType
        self.availableObjectTypes = availableObjectTypes
        self.defaultObjectType = defaultObjectType
    }
}

/// Reusable, zero-geometry normalized IFC Schema Template extracted from a Revit (or third-party) `.ifc` export.
/// Dictates contracted Property Set containers, `Family:Type` catalogs, defaults, and required BIM Data Ready fields.
public struct IFCSchemaTemplate: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var contractedEntityName: String
    public var sourceFilename: String
    public var createdAt: Date
    public var schemaTarget: IFCSchemaTarget
    public var defaultProjectName: String
    public var defaultBuildingName: String
    public var storeyLevels: [String]
    public var defaultSpatialReference: SpatialReferenceSystem?
    public var classRules: [IFCTemplateClassRule]
    public var propertyRules: [IFCTemplatePropertyRule]

    public init(
        id: UUID = UUID(),
        name: String,
        contractedEntityName: String = "",
        sourceFilename: String = "Imported.ifc",
        createdAt: Date = Date(),
        schemaTarget: IFCSchemaTarget = .ifc4,
        defaultProjectName: String = "",
        defaultBuildingName: String = "",
        storeyLevels: [String] = [],
        defaultSpatialReference: SpatialReferenceSystem? = nil,
        classRules: [IFCTemplateClassRule] = [],
        propertyRules: [IFCTemplatePropertyRule] = []
    ) {
        self.id = id
        self.name = name
        self.contractedEntityName = contractedEntityName
        self.sourceFilename = sourceFilename
        self.createdAt = createdAt
        self.schemaTarget = schemaTarget
        self.defaultProjectName = defaultProjectName
        self.defaultBuildingName = defaultBuildingName
        self.storeyLevels = storeyLevels
        self.defaultSpatialReference = defaultSpatialReference
        self.classRules = classRules
        self.propertyRules = propertyRules
    }

    public func classRule(for semanticClass: SemanticClass) -> IFCTemplateClassRule? {
        classRules.first { $0.semanticClass == semanticClass }
    }

    public func propertyRules(for semanticClass: SemanticClass) -> [IFCTemplatePropertyRule] {
        propertyRules.filter { $0.applicableClasses.isEmpty || $0.applicableClasses.contains(semanticClass) }
    }

    /// Applies this normalized schema template to an `IFCBIMProfile`, populating containers and defaults
    /// without clobbering existing non-empty values unless `overwriteExisting == true`.
    public func apply(
        to profile: IFCBIMProfile,
        semanticClass: SemanticClass,
        overwriteExisting: Bool = false
    ) -> IFCBIMProfile {
        var result = profile
        result.schemaTarget = schemaTarget

        let defaultBuilding = defaultBuildingName.isEmpty ? defaultProjectName : defaultBuildingName
        let curBuilding = result.spatialContainerBuilding.trimmingCharacters(in: .whitespacesAndNewlines)
        if !defaultBuilding.isEmpty, overwriteExisting || curBuilding.isEmpty || curBuilding == "Building 1" {
            result.spatialContainerBuilding = defaultBuilding
        }
        let curStorey = result.spatialContainerStorey.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstStorey = storeyLevels.first,
           overwriteExisting || curStorey.isEmpty || curStorey == "Level 1" {
            result.spatialContainerStorey = firstStorey
        }

        if let cRule = classRule(for: semanticClass) {
            if !cRule.defaultPredefinedType.isEmpty, cRule.defaultPredefinedType != "NOTDEFINED",
               overwriteExisting || result.predefinedType == "NOTDEFINED" || result.predefinedType.isEmpty {
                result.predefinedType = cRule.defaultPredefinedType
            }
            if !cRule.defaultObjectType.isEmpty,
               overwriteExisting || result.objectType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || result.objectType.contains("Generic - 6\"") {
                result.objectType = cRule.defaultObjectType
                if var revit = result.revitWall {
                    let parts = cRule.defaultObjectType.split(separator: ":", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        revit.familyName = parts[0]
                        revit.typeName = parts[1]
                    } else {
                        revit.typeName = cRule.defaultObjectType
                    }
                    result.revitWall = revit
                }
                if var common = result.wallCommon {
                    common.reference = cRule.defaultObjectType
                    result.wallCommon = common
                }
            }
        }

        for rule in propertyRules(for: semanticClass) {
            // Map well-known standard Pset_WallCommon properties cleanly when applicable
            if semanticClass == .wall, rule.propertySetName == "Pset_WallCommon", var common = result.wallCommon {
                switch rule.propertyName {
                case "FireRating":
                    if !rule.defaultValue.isEmpty, overwriteExisting || common.fireRating.isEmpty {
                        common.fireRating = rule.defaultValue
                    }
                    result.wallCommon = common
                    continue
                case "AcousticRating":
                    if !rule.defaultValue.isEmpty, overwriteExisting || common.acousticRating.isEmpty {
                        common.acousticRating = rule.defaultValue
                    }
                    result.wallCommon = common
                    continue
                case "IsExternal":
                    if let b = parseBool(rule.defaultValue), overwriteExisting || !common.isExternal {
                        common.isExternal = b
                    }
                    result.wallCommon = common
                    continue
                case "LoadBearing":
                    if let b = parseBool(rule.defaultValue), overwriteExisting || !common.loadBearing {
                        common.loadBearing = b
                    }
                    result.wallCommon = common
                    continue
                case "Status":
                    if let st = IFCElementStatus(rawValue: rule.defaultValue.uppercased()), overwriteExisting || common.status == .existing {
                        common.status = st
                    }
                    result.wallCommon = common
                    continue
                default:
                    break
                }
            }

            // Ensure contracted custom/Pset parameter container exists on the element
            if let existingIdx = result.customParameters.firstIndex(where: {
                $0.propertySetName == rule.propertySetName && $0.name == rule.propertyName
            }) {
                let existingVal = result.customParameters[existingIdx].value.trimmingCharacters(in: .whitespacesAndNewlines)
                if overwriteExisting || (existingVal.isEmpty && !rule.defaultValue.isEmpty) {
                    result.customParameters[existingIdx].value = rule.defaultValue
                }
                result.customParameters[existingIdx].dataType = rule.dataType
            } else {
                result.customParameters.append(
                    CustomBIMParameter(
                        propertySetName: rule.propertySetName,
                        name: rule.propertyName,
                        value: rule.defaultValue,
                        dataType: rule.dataType
                    )
                )
            }
        }

        return result
    }

    public func missingRequiredFieldNames(for profile: IFCBIMProfile, semanticClass: SemanticClass) -> [String] {
        var missing: [String] = []
        for rule in propertyRules(for: semanticClass) where rule.isRequired {
            if semanticClass == .wall, rule.propertySetName == "Pset_WallCommon" {
                switch rule.propertyName {
                case "FireRating":
                    if (profile.wallCommon?.fireRating ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        missing.append(rule.propertyName)
                    }
                    continue
                case "AcousticRating":
                    if (profile.wallCommon?.acousticRating ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        missing.append(rule.propertyName)
                    }
                    continue
                default:
                    break
                }
            }
            let match = profile.customParameters.first {
                $0.propertySetName == rule.propertySetName && $0.name == rule.propertyName
            }
            if (match?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                missing.append(rule.propertyName)
            }
        }
        return missing
    }

    private func parseBool(_ raw: String) -> Bool? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "true", "yes", "1", ".t.": true
        case "false", "no", "0", ".f.": false
        default: nil
        }
    }
}

public enum IFCTemplateImportError: Error, LocalizedError, Sendable {
    case invalidSPF
    case noSchemaFound

    public var errorDescription: String? {
        switch self {
        case .invalidSPF:
            "File is not a valid ISO 10303-21 (.ifc) STEP physical file."
        case .noSchemaFound:
            "No IFC schema (IFC4, IFC4X3, or IFC2X3) header was found in the file."
        }
    }
}

/// Pure-Swift ISO 10303-21 `.ifc` parser that strips instance geometry/GUIDs and extracts
/// a reusable, normalized `IFCSchemaTemplate` (Revit `Family:Type` catalogs, `Pset_*`, Shared Parameters, and CRS).
public enum IFCSchemaTemplateImporter {
    private struct SPFStatement {
        let id: Int
        let entity: String
        let args: [String]
    }

    public static func importTemplate(from url: URL) throws -> IFCSchemaTemplate {
        let data = try Data(contentsOf: url)
        return try importTemplate(from: data, sourceFilename: url.lastPathComponent)
    }

    public static func importTemplate(from data: Data, sourceFilename: String = "Imported.ifc") throws -> IFCSchemaTemplate {
        guard let text = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .isoLatin1),
              text.contains("ISO-10303-21") else {
            throw IFCTemplateImportError.invalidSPF
        }

        let schemaTarget = parseSchemaTarget(from: text)
        let statements = parseStatements(from: text)
        var byID: [Int: SPFStatement] = Dictionary(minimumCapacity: statements.count)
        for stmt in statements {
            byID[stmt.id] = stmt
        }

        var defaultProjectName = ""
        var defaultBuildingName = ""
        var storeySet: [String] = []
        var classObjectTypes: [SemanticClass: Set<String>] = [:]
        var classPredefined: [SemanticClass: [String]] = [:]
        var classEntityName: [SemanticClass: String] = [:]
        var elementIDToClass: [Int: SemanticClass] = [:]

        // 1. Scan spatial hierarchy & element classes/types
        for stmt in statements {
            switch stmt.entity {
            case "IFCPROJECT":
                if let name = unquote(arg(stmt, 2)), !name.isEmpty { defaultProjectName = name }
            case "IFCBUILDING":
                if let name = unquote(arg(stmt, 2)), !name.isEmpty { defaultBuildingName = name }
            case "IFCBUILDINGSTOREY":
                if let name = unquote(arg(stmt, 2)), !name.isEmpty, !storeySet.contains(name) {
                    storeySet.append(name)
                }
            default:
                if let semClass = mapIFCEntity(stmt.entity) {
                    elementIDToClass[stmt.id] = semClass
                    if classEntityName[semClass] == nil {
                        classEntityName[semClass] = canonicalDisplayEntity(for: semClass, raw: stmt.entity)
                    }
                    if let objType = unquote(arg(stmt, 4)), !objType.isEmpty {
                        classObjectTypes[semClass, default: []].insert(objType)
                    } else if let name = unquote(arg(stmt, 2)), name.contains(":") {
                        // Revit often encodes Family:Type in Name when ObjectType is blank
                        let familyType = name.components(separatedBy: ":").prefix(2).joined(separator: ":")
                        classObjectTypes[semClass, default: []].insert(familyType)
                    }
                    if let pred = parseEnum(stmt.args.last), !pred.isEmpty, pred != "NOTDEFINED" {
                        classPredefined[semClass, default: []].append(pred)
                    }
                }
            }
        }

        // 2. Parse optional IfcProjectedCRS & IfcMapConversion
        let crs = parseSpatialReference(statements: statements)

        // 3. Parse IFCPROPERTYSINGLEVALUE & IFCPROPERTYENUMERATEDVALUE
        struct RawProp {
            let name: String
            let dataType: BIMParameterDataType
            let value: String
            let enumChoices: [String]
        }
        var propsByID: [Int: RawProp] = [:]
        for stmt in statements {
            if stmt.entity == "IFCPROPERTYSINGLEVALUE", let name = unquote(arg(stmt, 0)) {
                let parsed = parseTypedValue(arg(stmt, 2))
                propsByID[stmt.id] = RawProp(name: name, dataType: parsed.type, value: parsed.value, enumChoices: [])
            } else if stmt.entity == "IFCPROPERTYENUMERATEDVALUE", let name = unquote(arg(stmt, 0)) {
                let vals = extractRefOrValueList(arg(stmt, 2)).map { parseTypedValue($0).value }.filter { !$0.isEmpty }
                propsByID[stmt.id] = RawProp(name: name, dataType: .text, value: vals.first ?? "", enumChoices: vals)
            }
        }

        // 4. Link PropertySets -> target SemanticClasses via IFCRELDEFINESBYPROPERTIES
        var psetTargetClasses: [Int: Set<SemanticClass>] = [:]
        for stmt in statements where stmt.entity == "IFCRELDEFINESBYPROPERTIES" {
            let targetIDs = extractRefs(arg(stmt, 4))
            guard let psetID = extractRef(arg(stmt, 5)) else { continue }
            for tid in targetIDs {
                if let cls = elementIDToClass[tid] {
                    psetTargetClasses[psetID, default: []].insert(cls)
                }
            }
        }

        // 5. Aggregate normalized Property Rules (deduplicated by psetName + propName)
        struct PropKey: Hashable {
            let pset: String
            let name: String
        }
        struct PropAgg {
            var dataType: BIMParameterDataType
            var values = Set<String>()
            var classes = Set<SemanticClass>()
        }
        var aggregated: [PropKey: PropAgg] = [:]
        for stmt in statements where stmt.entity == "IFCPROPERTYSET" {
            let psetName = unquote(arg(stmt, 2)) ?? "Custom_Pset"
            if psetName == "Pset_CaptureQuality" || psetName == "Pset_GeoreferencingWKT2" { continue }
            let propRefs = extractRefs(arg(stmt, 4))
            let targetClasses = psetTargetClasses[stmt.id] ?? []
            for pref in propRefs {
                guard let prop = propsByID[pref] else { continue }
                let key = PropKey(pset: psetName, name: prop.name)
                var agg = aggregated[key] ?? PropAgg(dataType: prop.dataType)
                if !prop.value.isEmpty { agg.values.insert(prop.value) }
                for choice in prop.enumChoices where !choice.isEmpty {
                    agg.values.insert(choice)
                }
                agg.classes.formUnion(targetClasses)
                aggregated[key] = agg
            }
        }

        let classRules: [IFCTemplateClassRule] = classEntityName.keys.sorted { $0.rawValue < $1.rawValue }.map { cls in
            let types = Array(classObjectTypes[cls] ?? []).sorted()
            let preds = classPredefined[cls] ?? []
            let commonPred = preds.first ?? "NOTDEFINED"
            return IFCTemplateClassRule(
                semanticClass: cls,
                preferredIFCEntity: classEntityName[cls] ?? cls.ifcEntity,
                defaultPredefinedType: commonPred,
                availableObjectTypes: types,
                defaultObjectType: types.count == 1 ? types[0] : (types.first ?? "")
            )
        }

        let propertyRules: [IFCTemplatePropertyRule] = aggregated.keys.sorted {
            if $0.pset != $1.pset { return $0.pset < $1.pset }
            return $0.name < $1.name
        }.compactMap { key in
            guard let agg = aggregated[key] else { return nil }
            let allowed = Array(agg.values).sorted()
            // Unanimous single non-empty value becomes the normalized default
            let defaultVal = allowed.count == 1 ? allowed[0] : ""
            return IFCTemplatePropertyRule(
                propertySetName: key.pset,
                propertyName: key.name,
                dataType: agg.dataType,
                defaultValue: defaultVal,
                allowedValues: allowed,
                isRequired: key.name == "FireRating" || key.name == "Status",
                applicableClasses: Array(agg.classes).sorted { $0.rawValue < $1.rawValue }
            )
        }

        let baseName = (sourceFilename as NSString).deletingPathExtension
        return IFCSchemaTemplate(
            name: "\(baseName) Template",
            contractedEntityName: defaultProjectName,
            sourceFilename: sourceFilename,
            schemaTarget: schemaTarget,
            defaultProjectName: defaultProjectName,
            defaultBuildingName: defaultBuildingName,
            storeyLevels: storeySet,
            defaultSpatialReference: crs,
            classRules: classRules,
            propertyRules: propertyRules
        )
    }

    private static func parseSchemaTarget(from text: String) -> IFCSchemaTarget {
        let upper = text.uppercased()
        if upper.contains("FILE_SCHEMA(('IFC4X3") || upper.contains("FILE_SCHEMA(('IFC4.3") {
            return .ifc4x3
        }
        if upper.contains("FILE_SCHEMA(('IFC2X3") {
            return .ifc2x3
        }
        return .ifc4
    }

    private static func parseSpatialReference(statements: [SPFStatement]) -> SpatialReferenceSystem? {
        guard let projCRS = statements.first(where: { $0.entity == "IFCPROJECTEDCRS" }) else { return nil }
        var crs = SpatialReferenceSystem()
        if let name = unquote(arg(projCRS, 0)), !name.isEmpty {
            crs.name = name
            if name.uppercased().hasPrefix("EPSG:") {
                crs.epsgCode = name.uppercased()
            }
        }
        if let mapConv = statements.first(where: { $0.entity == "IFCMAPCONVERSION" }) {
            crs.mapConversion.eastings = Double(arg(mapConv, 2) ?? "") ?? 0
            crs.mapConversion.northings = Double(arg(mapConv, 3) ?? "") ?? 0
            crs.mapConversion.orthogonalHeight = Double(arg(mapConv, 4) ?? "") ?? 0
            crs.loGeoRefLevel = .loGeoRef30
        }
        crs.wkt2 = crs.preset.buildWKT2(name: crs.name)
        return crs
    }

    private static func mapIFCEntity(_ upper: String) -> SemanticClass? {
        switch upper {
        case "IFCWALL", "IFCWALLSTANDARDCASE", "IFCWALLTYPE": .wall
        case "IFCSLAB", "IFCSLABSTANDARDCASE", "IFCSLABTYPE": .floor
        case "IFCCOVERING", "IFCCOVERINGTYPE": .ceiling
        case "IFCDOOR", "IFCDOORSTANDARDCASE", "IFCDOORTYPE": .door
        case "IFCWINDOW", "IFCWINDOWSTANDARDCASE", "IFCWINDOWTYPE": .window
        case "IFCFURNISHINGELEMENT", "IFCFURNITURE", "IFCFURNITURETYPE": .surface
        case "IFCBUILDINGELEMENTPROXY", "IFCBUILDINGELEMENTPROXYTYPE": .object
        case "IFCMEMBER", "IFCMEMBERTYPE": .trim
        case "IFCPIPESEGMENT", "IFCPIPESEGMENTTYPE": .pipe
        case "IFCCABLECARRIERSEGMENT", "IFCCABLECARRIERSEGMENTTYPE": .conduit
        case "IFCDUCTSEGMENT", "IFCDUCTSEGMENTTYPE": .duct
        case "IFCOPENINGELEMENT": .penetration
        default: nil
        }
    }

    private static func canonicalDisplayEntity(for cls: SemanticClass, raw: String) -> String {
        if raw.hasPrefix("IFCWALL") { return "IfcWall" }
        return cls.ifcEntity
    }

    private static func parseStatements(from text: String) -> [SPFStatement] {
        guard let dataRange = text.range(of: "DATA;") else { return [] }
        let body = text[dataRange.upperBound...]
        var results: [SPFStatement] = []
        var current = ""
        var inQuote = false
        for ch in body {
            if ch == "'" {
                inQuote.toggle()
                current.append(ch)
            } else if ch == ";", !inQuote {
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                current = ""
                if trimmed == "ENDSEC" { break }
                if let stmt = parseSingleStatement(trimmed) {
                    results.append(stmt)
                }
            } else {
                current.append(ch)
            }
        }
        return results
    }

    private static func parseSingleStatement(_ line: String) -> SPFStatement? {
        guard line.hasPrefix("#"),
              let eqIdx = line.firstIndex(of: "="),
              let openParen = line.firstIndex(of: "("),
              let closeParen = line.lastIndex(of: ")"),
              openParen > eqIdx,
              closeParen > openParen else {
            return nil
        }
        let idStr = line[line.index(after: line.startIndex) ..< eqIdx].trimmingCharacters(in: .whitespaces)
        guard let id = Int(idStr) else { return nil }
        let entity = line[line.index(after: eqIdx) ..< openParen].trimmingCharacters(in: .whitespaces).uppercased()
        let argBody = String(line[line.index(after: openParen) ..< closeParen])
        return SPFStatement(id: id, entity: entity, args: splitTopLevelArgs(argBody))
    }

    private static func splitTopLevelArgs(_ raw: String) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        var inQuote = false
        for ch in raw {
            if ch == "'" {
                inQuote.toggle()
                current.append(ch)
            } else if !inQuote {
                if ch == "(" {
                    depth += 1
                    current.append(ch)
                } else if ch == ")" {
                    depth = max(0, depth - 1)
                    current.append(ch)
                } else if ch == ",", depth == 0 {
                    parts.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                } else {
                    current.append(ch)
                }
            } else {
                current.append(ch)
            }
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty || !parts.isEmpty {
            parts.append(tail)
        }
        return parts
    }

    private static func arg(_ stmt: SPFStatement, _ index: Int) -> String? {
        stmt.args.indices.contains(index) ? stmt.args[index] : nil
    }

    private static func unquote(_ raw: String?) -> String? {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), s != "$", s != "*", s.hasPrefix("'"), s.hasSuffix("'"), s.count >= 2 else { return nil }
        return String(s.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
    }

    private static func parseEnum(_ raw: String?) -> String? {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), s.hasPrefix("."), s.hasSuffix("."), s.count > 2 else { return nil }
        return String(s.dropFirst().dropLast()).uppercased()
    }

    private static func parseTypedValue(_ raw: String?) -> (type: BIMParameterDataType, value: String) {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), s != "$", s != "*" else {
            return (.text, "")
        }
        guard let open = s.firstIndex(of: "("), let close = s.lastIndex(of: ")"), close > open else {
            if let q = unquote(s) { return (.text, q) }
            return (.text, s)
        }
        let wrapper = s[..<open].uppercased()
        let inner = String(s[s.index(after: open) ..< close]).trimmingCharacters(in: .whitespaces)
        if wrapper.contains("BOOLEAN") || wrapper.contains("LOGICAL") {
            let norm = inner.uppercased() == ".T." ? "True" : (inner.uppercased() == ".F." ? "False" : "")
            return (.boolean, norm)
        }
        if wrapper.contains("LENGTH") {
            return (.length, inner)
        }
        if wrapper.contains("INTEGER") {
            return (.integer, inner)
        }
        if wrapper.contains("REAL") || wrapper.contains("NUMBER") || wrapper.contains("MEASURE") {
            return (.number, inner)
        }
        return (.text, unquote(inner) ?? inner)
    }

    private static func extractRef(_ raw: String?) -> Int? {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), s.hasPrefix("#") else { return nil }
        return Int(s.dropFirst())
    }

    private static func extractRefs(_ raw: String?) -> [Int] {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), s.hasPrefix("("), s.hasSuffix(")") else { return [] }
        return String(s.dropFirst().dropLast())
            .split(separator: ",")
            .compactMap { extractRef(String($0)) }
    }

    private static func extractRefOrValueList(_ raw: String?) -> [String] {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), s.hasPrefix("("), s.hasSuffix(")") else { return [] }
        return splitTopLevelArgs(String(s.dropFirst().dropLast()))
    }
}
