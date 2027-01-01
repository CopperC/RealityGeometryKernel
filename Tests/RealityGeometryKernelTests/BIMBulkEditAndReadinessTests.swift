import Foundation
@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class BIMBulkEditAndReadinessTests: XCTestCase {
    func testDynamicMissingDataHintsAndManualSignOffReadiness() {
        let jobsite = JobsiteMetadata(projectName: "Hospital", buildingLevel: "L2", roomZone: "Room 201")
        var wallProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(groupID: UUID(), semanticClass: .wall, sequenceIndex: 1, planeSummary: nil, jobsite: jobsite)
        )
        // Fire Rating and Structural Material start blank -> flagged dynamically
        let initialHints = wallProfile.missingDataHints(for: .wall)
        XCTAssertTrue(initialHints.contains { $0.fieldName == "Fire Rating" })
        XCTAssertTrue(initialHints.contains { $0.fieldName == "Structural Material" })
        XCTAssertFalse(wallProfile.hasAllRequiredFieldsFilled(for: .wall))
        XCTAssertEqual(wallProfile.apsReadiness.infillStatus.displayTitle, "Missing BIM Data")

        // Fill all required wall fields
        wallProfile.wallCommon?.fireRating = "2 HR"
        wallProfile.revitWall?.structuralMaterial = "Concrete Masonry Unit"
        XCTAssertTrue(wallProfile.hasAllRequiredFieldsFilled(for: .wall))
        // Must NOT auto-promote — manual sign-off required
        XCTAssertEqual(wallProfile.apsReadiness.infillStatus, .needsOfficeInfill)

        // Manual sign-off flips to BIM Data Ready
        wallProfile.apsReadiness.infillStatus = .fieldVerifiedReady
        XCTAssertEqual(wallProfile.apsReadiness.infillStatus.displayTitle, "BIM Data Ready")
        XCTAssertEqual(wallProfile.apsReadiness.infillStatus.shortBadge, "BIM Ready")

        // Custom reminder shows up without blocking dynamic completeness
        wallProfile.apsReadiness.fieldsNeedingInfill.append("Verify UL Joint Detail")
        XCTAssertTrue(wallProfile.missingDataHints(for: .wall).contains { $0.isCustomNote && $0.fieldName == "Verify UL Joint Detail" })
        XCTAssertTrue(wallProfile.hasAllRequiredFieldsFilled(for: .wall))
    }

    func testBulkValueSummaryDetectsCommonVsVariesWithDistinctCounts() {
        let same = BIMBulkEditEngine.summarize(["L2", "L2", "L2"])
        XCTAssertEqual(same.commonValue, "L2")
        XCTAssertFalse(same.isVaries)
        XCTAssertEqual(same.distinctValues.count, 1)

        let varied = BIMBulkEditEngine.summarize(["1 HR", "2 HR", "1 HR", "", "1 HR"])
        XCTAssertNil(varied.commonValue)
        XCTAssertTrue(varied.isVaries)
        XCTAssertEqual(varied.distinctValues.first?.value, "1 HR")
        XCTAssertEqual(varied.distinctValues.first?.count, 3)
        XCTAssertEqual(varied.distinctValues.count, 3)
    }

    func testBulkPatchAppliesSelectivelyToMixedDisciplinesAndPreservesVaries() {
        let jobsite = JobsiteMetadata(projectName: "Suite A", buildingLevel: "L1", roomZone: "Bay 1")

        var wall1 = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(groupID: UUID(), semanticClass: .wall, sequenceIndex: 1, planeSummary: nil, jobsite: jobsite)
        )
        wall1.wallCommon?.fireRating = "1 HR"
        wall1.revitWall?.structuralMaterial = "Metal Stud"

        var wall2 = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(groupID: UUID(), semanticClass: .wall, sequenceIndex: 2, planeSummary: nil, jobsite: jobsite)
        )
        wall2.wallCommon?.fireRating = "2 HR"
        wall2.revitWall?.structuralMaterial = "CMU"

        let pipeRun = MEPRunPrimitive3D(
            name: "CHW-1",
            semanticClass: .pipe,
            kind: .cylinder,
            start: .zero,
            end: SIMD3(2, 0, 0),
            axis: SIMD3(1, 0, 0),
            radiusMeters: 0.057,
            widthMeters: 0.114,
            heightMeters: 0.114,
            centerlineElevationAFFMeters: 2.3,
            bottomElevationAFFMeters: 2.243,
            pointCount: 100,
            tradeSizeLabel: "4\""
        )
        let pipe = IFCBIMProfile.makeForMEPRun(pipeRun, sequenceIndex: 1, jobsite: jobsite)

        let doorOpening = WallOpening3D(
            name: "D-01",
            parentWallName: "W-01",
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 0.5,
            distanceFromRightCornerMeters: 2.0,
            corners: []
        )
        let door = IFCBIMProfile.makeForOpening(doorOpening, sequenceIndex: 1, jobsite: jobsite)

        var patch = BIMBulkPatch()
        patch.spatialContainerZone = .set("Mech Closet 101")
        patch.wallFireRating = .set("2 HR")
        patch.mepMaterial = .set("Schedule 40 Steel")
        patch.mepSystemClassification = .set("Chilled Water Supply")
        // Intentionally leave wallStructuralMaterial & objectType .unchanged (<Varies>)!

        let updatedW1 = BIMBulkEditEngine.apply(patch: patch, to: wall1, semanticClass: .wall)
        let updatedW2 = BIMBulkEditEngine.apply(patch: patch, to: wall2, semanticClass: .wall)
        let updatedPipe = BIMBulkEditEngine.apply(patch: patch, to: pipe, semanticClass: .pipe)
        let updatedDoor = BIMBulkEditEngine.apply(patch: patch, to: door, semanticClass: .door)

        // Common field updated everywhere
        XCTAssertEqual(updatedW1.spatialContainerZone, "Mech Closet 101")
        XCTAssertEqual(updatedW2.spatialContainerZone, "Mech Closet 101")
        XCTAssertEqual(updatedPipe.spatialContainerZone, "Mech Closet 101")
        XCTAssertEqual(updatedDoor.spatialContainerZone, "Mech Closet 101")

        // Edited wall field unified, untouched <Varies> field preserved on each wall!
        XCTAssertEqual(updatedW1.wallCommon?.fireRating, "2 HR")
        XCTAssertEqual(updatedW2.wallCommon?.fireRating, "2 HR")
        XCTAssertEqual(updatedW1.revitWall?.structuralMaterial, "Metal Stud")
        XCTAssertEqual(updatedW2.revitWall?.structuralMaterial, "CMU")

        // MEP patch only applied to Pipe, never leaked onto Door
        XCTAssertEqual(updatedPipe.mep?.material, "Schedule 40 Steel")
        XCTAssertEqual(updatedPipe.mep?.systemClassification, "Chilled Water Supply")
        XCTAssertNil(updatedDoor.mep)
    }

    func testBulkEditedBIMReadyProfileExportsCleanIFC4() throws {
        let jobsite = JobsiteMetadata(projectName: "QA Tower", buildingLevel: "L1", roomZone: "R1")
        let wallID = UUID()
        var wallSummary = PlanarObjectSummary(origin: SIMD3(0, 1.5, -2), normal: SIMD3(0, 0, -1), widthMeters: 4, heightMeters: 3, depthThicknessMeters: 0.04)
        wallSummary.setLocalFrame(axisU: SIMD3(-1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2 ... 2, vRange: -1.5 ... 1.5)
        let wallProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(groupID: wallID, semanticClass: .wall, sequenceIndex: 1, planeSummary: wallSummary, jobsite: jobsite)
        )
        var patch = BIMBulkPatch()
        patch.wallFireRating = .set("2 HR")
        patch.wallStructuralMaterial = .set("Concrete Masonry Unit")
        patch.infillStatus = .set(.fieldVerifiedReady)
        let edited = BIMBulkEditEngine.apply(patch: patch, to: wallProfile, semanticClass: .wall)

        let group = PointGroup(id: wallID, name: "IfcWall [STANDARD] - W-01", semanticClass: .wall, pointCount: 500, planeSummary: wallSummary, bimProfile: edited)
        let meta = ScanMetadata(name: "Bulk QA", voxelSizeMeters: 0.03, rawPointCount: 500, bounds: BoundingBox3D(min: SIMD3(-2, 0, -2), max: SIMD3(2, 3, 2)), jobsite: jobsite)
        let ifcText = try XCTUnwrap(String(bytes: IFC4Exporter.encode(context: BIMExportContext(metadata: meta, groups: [group])), encoding: .utf8))

        XCTAssertTrue(ifcText.contains("2 HR"))
        XCTAssertTrue(ifcText.contains("Field Verified — APS Ready"))
        XCTAssertTrue(ifcText.contains("Pset_APSAutomationReadiness"))
    }
}
