@testable import RealityGeometryCore
@testable import RealityGeometryIFC
import XCTest

final class CustomBIMArchetypeTests: XCTestCase {
    func testAllTwentyFiveSemanticClassesHaveNonEmptyArchetypePicklists() {
        for unitSystem in [MeasurementUnitSystem.imperial, .metric] {
            for cls in SemanticClass.allCases where cls != .unclassified {
                let ctx = IFCValueContext(
                    schemaTarget: .ifc4,
                    ifcEntity: cls.ifcEntity,
                    semanticClass: cls,
                    unitSystem: unitSystem
                )
                let families = IFCStandardValueRegistry.picklist(for: .familyName, context: ctx)
                let types = IFCStandardValueRegistry.picklist(for: .typeName, context: ctx)
                let objects = IFCStandardValueRegistry.picklist(for: .objectType, context: ctx)
                XCTAssertFalse(families.isEmpty, "Missing familyName presets for \(cls) (\(unitSystem))")
                XCTAssertFalse(types.isEmpty, "Missing typeName presets for \(cls) (\(unitSystem))")
                XCTAssertFalse(objects.isEmpty, "Missing objectType presets for \(cls) (\(unitSystem))")
            }
        }
    }

    func testExpandedTwentyWallAssemblyPresets() {
        XCTAssertEqual(RevitWallAssemblyPreset.allCases.count, 20)
        for preset in RevitWallAssemblyPreset.allCases {
            XCTAssertGreaterThan(preset.nominalThicknessMeters, 0.04, "Invalid thickness for \(preset.rawValue)")
            XCTAssertFalse(preset.structuralMaterial.isEmpty, "Missing material for \(preset.rawValue)")
        }
    }

    func testCustomVocabularyDeduplicationAndBulkArchetypeApplication() {
        var library = CustomFieldVocabularyLibrary()
        let key = "wallMaterial|2"
        library.addValue("Autoclaved Aerated Concrete", forKey: key)
        library.addValue("autoclaved aerated concrete", forKey: key) // case-insensitive dedupe
        XCTAssertEqual(library.values(forKey: key).count, 1)

        let ctx = IFCValueContext(schemaTarget: .ifc4, ifcEntity: "IfcWall", semanticClass: .wall)
        let picklist = IFCStandardValueRegistry.picklist(
            for: .wallMaterial,
            context: ctx,
            customValues: library.values(forKey: key)
        )
        XCTAssertEqual(picklist.customValues, ["Autoclaved Aerated Concrete"])

        let customWall = CustomAssemblyArchetype(
            name: "CMU 10\" Insulated Acoustic",
            semanticClass: .wall,
            ifcEntity: "IfcWall",
            predefinedType: "SOLIDWALL",
            familyName: "Basic Wall",
            typeName: "CMU 10\" Insulated Acoustic",
            nominalThicknessMeters: 0.254,
            material: "Autoclaved Aerated Concrete",
            fireRating: "3 HR",
            isExternal: true,
            loadBearing: true
        )
        library.upsertArchetype(customWall)
        XCTAssertEqual(library.archetypes(for: .wall).count, 1)

        var profile = IFCBIMProfile.makeDefault(
            context: .init(groupID: UUID(), semanticClass: .wall, sequenceIndex: 1)
        )
        var patch = BIMBulkPatch()
        patch.customArchetype = .set(customWall)
        patch.wallFireRating = .set("4 HR") // explicit override must win
        profile = BIMBulkEditEngine.apply(patch: patch, to: profile, semanticClass: .wall)

        XCTAssertEqual(profile.objectType, "Basic Wall:CMU 10\" Insulated Acoustic")
        XCTAssertEqual(profile.predefinedType, "SOLIDWALL")
        XCTAssertEqual(profile.revitWall?.nominalThicknessMeters ?? 0, 0.254, accuracy: 0.001)
        XCTAssertEqual(profile.revitWall?.structuralMaterial, "Autoclaved Aerated Concrete")
        XCTAssertEqual(profile.wallCommon?.fireRating, "4 HR")
        XCTAssertEqual(profile.wallCommon?.isExternal, true)
        XCTAssertEqual(profile.wallCommon?.loadBearing, true)
    }
}
