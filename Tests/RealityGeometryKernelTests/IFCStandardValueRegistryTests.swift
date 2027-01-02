import Foundation
import RealityGeometryCore
import RealityGeometryIFC
import XCTest

final class IFCStandardValueRegistryTests: XCTestCase {
    private func loadCatalog() -> IFCStandardCatalogStore? {
        let thisFile = URL(fileURLWithPath: #filePath)
        let repoRoot = thisFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let dbURL = repoRoot
            .deletingLastPathComponent()
            .appendingPathComponent("PointCloudScanner/Sources/Resources/ifc_catalog.sqlite")
        guard FileManager.default.fileExists(atPath: dbURL.path) else { return nil }
        let store = IFCStandardCatalogStore(databaseURL: dbURL)
        return store.isAvailable ? store : nil
    }

    func testPredefinedTypesAcrossEntitiesFromCatalog() throws {
        let catalog = try XCTUnwrap(loadCatalog(), "Expected bundled ifc_catalog.sqlite in sibling PointCloudScanner repo")

        let wallTypes = IFCStandardValueRegistry.picklist(
            for: .predefinedType,
            context: IFCValueContext(schemaTarget: .ifc4x3, ifcEntity: "IfcWall", semanticClass: .wall),
            catalog: catalog
        ).standardEnumValues
        XCTAssertTrue(wallTypes.contains("STANDARD"))
        XCTAssertTrue(wallTypes.contains("PARTITIONING"))

        let slabTypes = IFCStandardValueRegistry.picklist(
            for: .predefinedType,
            context: IFCValueContext(schemaTarget: .ifc4x3, ifcEntity: "IfcSlab", semanticClass: .floor),
            catalog: catalog
        ).standardEnumValues
        XCTAssertTrue(slabTypes.contains("FLOOR"))
        XCTAssertTrue(slabTypes.contains("ROOF"))

        let coveringTypes = IFCStandardValueRegistry.picklist(
            for: .predefinedType,
            context: IFCValueContext(schemaTarget: .ifc4x3, ifcEntity: "IfcCovering", semanticClass: .ceiling),
            catalog: catalog
        ).standardEnumValues
        XCTAssertTrue(coveringTypes.contains("CEILING"))

        let doorTypes = IFCStandardValueRegistry.picklist(
            for: .predefinedType,
            context: IFCValueContext(schemaTarget: .ifc4x3, ifcEntity: "IfcDoor", semanticClass: .door),
            catalog: catalog
        ).standardEnumValues
        XCTAssertTrue(doorTypes.contains("DOOR"))

        let pipeTypes = IFCStandardValueRegistry.picklist(
            for: .predefinedType,
            context: IFCValueContext(schemaTarget: .ifc4x3, ifcEntity: "IfcPipeSegment", semanticClass: .pipe),
            catalog: catalog
        ).standardEnumValues
        XCTAssertTrue(pipeTypes.contains("RIGIDSEGMENT"))
        XCTAssertTrue(pipeTypes.contains("FLEXIBLESEGMENT"))
    }

    func testRegionalFireAndAcousticPresetsSwitchByUnitSystem() {
        let naFire = IFCStandardValueRegistry.picklist(
            for: .fireRating,
            context: IFCValueContext(unitSystem: .imperial)
        ).industryPresets
        XCTAssertTrue(naFire.contains("2-Hr (UL)"))

        let metricFire = IFCStandardValueRegistry.picklist(
            for: .fireRating,
            context: IFCValueContext(unitSystem: .metric)
        ).industryPresets
        XCTAssertTrue(metricFire.contains("EI 120"))

        let naAcoustic = IFCStandardValueRegistry.picklist(
            for: .acousticRating,
            context: IFCValueContext(unitSystem: .imperial)
        ).industryPresets
        XCTAssertTrue(naAcoustic.contains("STC 50"))

        let metricAcoustic = IFCStandardValueRegistry.picklist(
            for: .acousticRating,
            context: IFCValueContext(unitSystem: .metric)
        ).industryPresets
        XCTAssertTrue(metricAcoustic.contains("Rw 50 dB"))
    }

    func testTemplateValuesFloatToTopAndDeduplicate() {
        let template = IFCSchemaTemplate(
            name: "Owner BEP",
            storeyLevels: ["Level 1", "Podium Deck"],
            propertyRules: [
                IFCTemplatePropertyRule(
                    propertySetName: "Pset_WallCommon",
                    propertyName: "FireRating",
                    allowedValues: ["2-Hr (UL)", "UL-U419 2-Hr"],
                    applicableClasses: [.wall]
                ),
            ]
        )

        let firePick = IFCStandardValueRegistry.picklist(
            for: .fireRating,
            context: IFCValueContext(unitSystem: .imperial, activeTemplate: template)
        )
        XCTAssertEqual(firePick.templateValues, ["2-Hr (UL)", "UL-U419 2-Hr"])
        XCTAssertFalse(firePick.industryPresets.contains("2-Hr (UL)"))

        let storeyPick = IFCStandardValueRegistry.picklist(
            for: .storey,
            context: IFCValueContext(unitSystem: .imperial, activeTemplate: template)
        )
        XCTAssertEqual(storeyPick.templateValues, ["Level 1", "Podium Deck"])
        XCTAssertFalse(storeyPick.industryPresets.contains("Level 1"))
    }

    func testDisciplineTailoredMEPPicklists() {
        let pipeMats = IFCStandardValueRegistry.picklist(
            for: .mepMaterial,
            context: IFCValueContext(ifcEntity: "IfcPipeSegment", semanticClass: .pipe)
        ).industryPresets
        let ductMats = IFCStandardValueRegistry.picklist(
            for: .mepMaterial,
            context: IFCValueContext(ifcEntity: "IfcDuctSegment", semanticClass: .duct)
        ).industryPresets
        let conduitMats = IFCStandardValueRegistry.picklist(
            for: .mepMaterial,
            context: IFCValueContext(ifcEntity: "IfcCableCarrierSegment", semanticClass: .conduit)
        ).industryPresets

        XCTAssertTrue(pipeMats.contains("Copper Type L"))
        XCTAssertFalse(pipeMats.contains("EMT"))
        XCTAssertTrue(ductMats.contains("Galvanized Sheet Metal"))
        XCTAssertTrue(conduitMats.contains("EMT"))
    }

    func testEnrichedCatalogPropertyDataTypesAndAllowedValues() throws {
        let catalog = try XCTUnwrap(loadCatalog(), "Expected bundled ifc_catalog.sqlite in sibling PointCloudScanner repo")

        let isExternal = try XCTUnwrap(catalog.property(schema: .ifc4x3, psetName: "Pset_WallCommon", propName: "IsExternal"))
        XCTAssertEqual(isExternal.dataType, .boolean)
        XCTAssertEqual(isExternal.allowedValues, ["True", "False"])

        let status = try XCTUnwrap(catalog.property(schema: .ifc4x3, psetName: "Pset_WallCommon", propName: "Status"))
        XCTAssertTrue(status.allowedValues.contains("NEW"))
        XCTAssertTrue(status.allowedValues.contains("EXISTING"))
        XCTAssertTrue(status.allowedValues.contains("DEMOLISH"))
        XCTAssertTrue(status.allowedValues.contains("TEMPORARY"))
    }

    func testBulkPatchGenericPredefinedTypeAppliesToNonWalls() {
        let profile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: UUID(),
                semanticClass: .ceiling,
                sequenceIndex: 1,
                planeSummary: nil,
                jobsite: JobsiteMetadata(),
                floorElevationY: 0
            )
        )
        var patch = BIMBulkPatch()
        patch.predefinedType = .set("CEILING")
        XCTAssertTrue(patch.hasAnyChanges)

        let updated = BIMBulkEditEngine.apply(patch: patch, to: profile, semanticClass: .ceiling)
        XCTAssertEqual(updated.predefinedType, "CEILING")
    }
}
