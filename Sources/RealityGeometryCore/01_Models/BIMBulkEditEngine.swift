import Foundation

public struct DistinctValueCount<T: Hashable & Sendable>: Identifiable, Equatable, Sendable {
    public let id: Int
    public let value: T
    public let count: Int

    public init(id: Int, value: T, count: Int) {
        self.id = id
        self.value = value
        self.count = count
    }
}

public struct BulkValueSummary<T: Hashable & Sendable>: Equatable, Sendable {
    public let commonValue: T?
    public let distinctValues: [DistinctValueCount<T>]

    public var isVaries: Bool {
        commonValue == nil && distinctValues.count > 1
    }

    public init(commonValue: T?, distinctValues: [DistinctValueCount<T>]) {
        self.commonValue = commonValue
        self.distinctValues = distinctValues
    }
}

public enum BulkFieldEdit<T: Equatable & Sendable>: Equatable, Sendable {
    case unchanged
    case set(T)

    public var isEdited: Bool {
        if case .set = self { return true }
        return false
    }

    public var value: T? {
        if case let .set(v) = self { return v }
        return nil
    }
}

/// Selective non-destructive patch applied across a multi-object BIM selection.
/// Any field left `.unchanged` preserves each object's existing value (including `<Varies>` fields).
public struct BIMBulkPatch: Equatable, Sendable {
    // Common
    public var customArchetype: BulkFieldEdit<CustomAssemblyArchetype> = .unchanged
    public var infillStatus: BulkFieldEdit<APSInfillStatus> = .unchanged
    public var authoringIntent: BulkFieldEdit<APSAuthoringIntent> = .unchanged
    public var predefinedType: BulkFieldEdit<String> = .unchanged
    public var objectType: BulkFieldEdit<String> = .unchanged
    public var spatialContainerBuilding: BulkFieldEdit<String> = .unchanged
    public var spatialContainerStorey: BulkFieldEdit<String> = .unchanged
    public var spatialContainerZone: BulkFieldEdit<String> = .unchanged
    public var automationNotes: BulkFieldEdit<String> = .unchanged
    public var addCustomMissingNote: String?
    public var addSharedParameter: CustomBIMParameter?

    // Wall
    public var wallAssemblyPreset: BulkFieldEdit<RevitWallAssemblyPreset> = .unchanged
    public var wallLocationLine: BulkFieldEdit<RevitWallLocationLine> = .unchanged
    public var wallThicknessMeters: BulkFieldEdit<Float> = .unchanged
    public var wallPredefinedType: BulkFieldEdit<IFCWallPredefinedType> = .unchanged
    public var wallStatus: BulkFieldEdit<IFCElementStatus> = .unchanged
    public var wallFireRating: BulkFieldEdit<String> = .unchanged
    public var wallAcousticRating: BulkFieldEdit<String> = .unchanged
    public var wallStructuralMaterial: BulkFieldEdit<String> = .unchanged
    public var wallIsExternal: BulkFieldEdit<Bool> = .unchanged
    public var wallLoadBearing: BulkFieldEdit<Bool> = .unchanged
    public var wallBaseConstraint: BulkFieldEdit<String> = .unchanged
    public var wallTopConstraint: BulkFieldEdit<String> = .unchanged

    // Floor / Ceiling
    public var slabThicknessMeters: BulkFieldEdit<Float> = .unchanged
    public var slabFinishMaterial: BulkFieldEdit<String> = .unchanged
    public var slabStatus: BulkFieldEdit<IFCElementStatus> = .unchanged
    public var slabIsExternal: BulkFieldEdit<Bool> = .unchanged
    public var slabLoadBearing: BulkFieldEdit<Bool> = .unchanged

    // Opening / Penetration
    public var openingStatus: BulkFieldEdit<IFCElementStatus> = .unchanged
    public var openingFireRating: BulkFieldEdit<String> = .unchanged
    public var openingSpecNotes: BulkFieldEdit<String> = .unchanged
    public var openingSleeveSpec: BulkFieldEdit<String> = .unchanged

    // MEP
    public var mepSystemClassification: BulkFieldEdit<String> = .unchanged
    public var mepTypeName: BulkFieldEdit<String> = .unchanged
    public var mepMaterial: BulkFieldEdit<String> = .unchanged
    public var mepStatus: BulkFieldEdit<IFCElementStatus> = .unchanged
    public var mepInsulationThicknessMeters: BulkFieldEdit<Float> = .unchanged

    public init() {}

    public var hasAnyChanges: Bool {
        customArchetype.isEdited
            || infillStatus.isEdited || authoringIntent.isEdited || predefinedType.isEdited || objectType.isEdited
            || spatialContainerBuilding.isEdited || spatialContainerStorey.isEdited
            || spatialContainerZone.isEdited || automationNotes.isEdited
            || addCustomMissingNote != nil || addSharedParameter != nil
            || wallAssemblyPreset.isEdited || wallLocationLine.isEdited
            || wallThicknessMeters.isEdited || wallPredefinedType.isEdited
            || wallStatus.isEdited || wallFireRating.isEdited
            || wallAcousticRating.isEdited || wallStructuralMaterial.isEdited
            || wallIsExternal.isEdited || wallLoadBearing.isEdited
            || wallBaseConstraint.isEdited || wallTopConstraint.isEdited
            || slabThicknessMeters.isEdited || slabFinishMaterial.isEdited
            || slabStatus.isEdited || slabIsExternal.isEdited || slabLoadBearing.isEdited
            || openingStatus.isEdited || openingFireRating.isEdited
            || openingSpecNotes.isEdited || openingSleeveSpec.isEdited
            || mepSystemClassification.isEdited || mepTypeName.isEdited
            || mepMaterial.isEdited || mepStatus.isEdited
            || mepInsulationThicknessMeters.isEdited
    }
}

/// Computes Revit-style common vs. `<Varies>` summaries and applies selective bulk patches safely.
public enum BIMBulkEditEngine {
    public static func summarize<T: Hashable & Sendable>(_ values: [T]) -> BulkValueSummary<T> {
        guard let first = values.first else {
            return BulkValueSummary(commonValue: nil, distinctValues: [])
        }
        var counts: [T: Int] = [:]
        for v in values {
            counts[v, default: 0] += 1
        }
        let sorted = counts.sorted { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value > rhs.value }
            return "\(lhs.key)" < "\(rhs.key)"
        }.enumerated().map { idx, pair in
            DistinctValueCount(id: idx, value: pair.key, count: pair.value)
        }
        if counts.count == 1 {
            return BulkValueSummary(commonValue: first, distinctValues: sorted)
        }
        return BulkValueSummary(commonValue: nil, distinctValues: sorted)
    }

    public static func apply(
        patch: BIMBulkPatch,
        to profile: IFCBIMProfile,
        semanticClass: SemanticClass
    ) -> IFCBIMProfile {
        var result = profile

        // Custom assembly archetype applied first so explicit field overrides win
        if case let .set(archetype) = patch.customArchetype {
            result.applyCustomArchetype(archetype)
        }

        // Common fields
        if case let .set(v) = patch.infillStatus {
            result.apsReadiness.infillStatus = v
        }
        if case let .set(v) = patch.authoringIntent {
            result.apsReadiness.authoringIntent = v
        }
        if case let .set(v) = patch.predefinedType {
            result.predefinedType = v
        }
        if case let .set(v) = patch.objectType {
            result.objectType = v
            if var common = result.wallCommon {
                common.reference = v
                result.wallCommon = common
            }
        }
        if case let .set(v) = patch.spatialContainerBuilding {
            result.spatialContainerBuilding = v
        }
        if case let .set(v) = patch.spatialContainerStorey {
            result.spatialContainerStorey = v
        }
        if case let .set(v) = patch.spatialContainerZone {
            result.spatialContainerZone = v
        }
        if case let .set(v) = patch.automationNotes {
            result.apsReadiness.automationNotes = v
        }
        if let note = patch.addCustomMissingNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            if !result.apsReadiness.fieldsNeedingInfill.contains(note) {
                result.apsReadiness.fieldsNeedingInfill.append(note)
            }
        }
        if let param = patch.addSharedParameter {
            if let existing = result.customParameters.firstIndex(where: { $0.propertySetName == param.propertySetName && $0.name == param.name }) {
                result.customParameters[existing] = param
            } else {
                result.customParameters.append(param)
            }
        }

        // Discipline-specific updates
        switch semanticClass {
        case .wall:
            applyWallPatch(patch, to: &result)
        case .floor, .ceiling:
            applySlabPatch(patch, to: &result)
        case .door, .window, .penetration:
            applyOpeningPatch(patch, to: &result)
        case .pipe, .duct, .conduit:
            applyMEPPatch(patch, to: &result)
        default:
            break
        }

        return result
    }

    private static func applyWallPatch(_ patch: BIMBulkPatch, to result: inout IFCBIMProfile) {
        if case let .set(preset) = patch.wallAssemblyPreset {
            result.applyAssemblyPreset(preset)
        }
        var revit = result.revitWall ?? RevitWallParameters(mark: result.tag)
        var common = result.wallCommon ?? PsetWallCommon(reference: result.objectType)

        if case let .set(v) = patch.wallLocationLine { revit.locationLine = v }
        if case let .set(v) = patch.wallThicknessMeters { revit.nominalThicknessMeters = v }
        if case let .set(v) = patch.wallPredefinedType { result.predefinedType = v.rawValue }
        if case let .set(v) = patch.wallStatus {
            common.status = v
            revit.phaseCreated = v.revitPhaseDefault
        }
        if case let .set(v) = patch.wallFireRating { common.fireRating = v }
        if case let .set(v) = patch.wallAcousticRating { common.acousticRating = v }
        if case let .set(v) = patch.wallStructuralMaterial { revit.structuralMaterial = v }
        if case let .set(v) = patch.wallIsExternal { common.isExternal = v }
        if case let .set(v) = patch.wallLoadBearing { common.loadBearing = v }
        if case let .set(v) = patch.wallBaseConstraint { revit.baseConstraintLevel = v }
        if case let .set(v) = patch.wallTopConstraint { revit.topConstraint = v }

        result.revitWall = revit
        result.wallCommon = common
        if case .set = patch.wallAssemblyPreset {
            common.reference = result.objectType
            result.wallCommon = common
        }
    }

    private static func applySlabPatch(_ patch: BIMBulkPatch, to result: inout IFCBIMProfile) {
        var slab = result.slabCovering ?? IFCSlabCoveringParameters(
            familyName: result.ifcEntity == "IfcSlab" ? "Floor" : "Compound Ceiling",
            typeName: result.ifcEntity == "IfcSlab" ? "Generic 6\" Concrete" : "2'×4' ACT System",
            nominalThicknessMeters: result.ifcEntity == "IfcSlab" ? 0.1524 : 0.038,
            areaSquareMeters: 0
        )
        if case let .set(v) = patch.slabThicknessMeters { slab.nominalThicknessMeters = v }
        if case let .set(v) = patch.slabFinishMaterial { slab.finishMaterial = v }
        if case let .set(v) = patch.slabStatus { slab.status = v }
        if case let .set(v) = patch.slabIsExternal { slab.isExternal = v }
        if case let .set(v) = patch.slabLoadBearing { slab.loadBearing = v }
        result.slabCovering = slab
    }

    private static func applyOpeningPatch(_ patch: BIMBulkPatch, to result: inout IFCBIMProfile) {
        var op = result.opening ?? IFCOpeningParameters(familyName: "Opening", typeName: "Generic", hostWallName: "", widthMeters: 0, heightMeters: 0)
        if case let .set(v) = patch.openingStatus { op.status = v }
        if case let .set(v) = patch.openingFireRating { op.fireRating = v }
        if case let .set(v) = patch.openingSpecNotes { op.specNotes = v }
        if case let .set(v) = patch.openingSleeveSpec { op.sleeveSpec = v }
        result.opening = op
    }

    private static func applyMEPPatch(_ patch: BIMBulkPatch, to result: inout IFCBIMProfile) {
        var mep = result.mep ?? IFCMEPParameters(systemClassification: "MEP", familyName: "MEP Segment", typeName: "", nominalSizeLabel: "", outerDiameterOrWidthMeters: 0, heightMeters: 0, lengthMeters: 0)
        if case let .set(v) = patch.mepSystemClassification { mep.systemClassification = v }
        if case let .set(v) = patch.mepTypeName { mep.typeName = v }
        if case let .set(v) = patch.mepMaterial { mep.material = v }
        if case let .set(v) = patch.mepStatus { mep.status = v }
        if case let .set(v) = patch.mepInsulationThicknessMeters { mep.insulationThicknessMeters = v }
        result.mep = mep
    }
}
