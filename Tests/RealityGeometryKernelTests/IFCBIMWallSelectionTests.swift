import Foundation
@testable import RealityGeometryCore
@testable import RealityGeometryIFC
@testable import RealityGeometryMedia
import simd
import XCTest

final class IFCBIMWallSelectionTests: XCTestCase {
    func testIFCGlobalIDIsDeterministicValid22CharBase64() throws {
        let uuidA = try XCTUnwrap(UUID(uuidString: "E16A640A-7A60-46ED-B46F-3988B80D3F19"))
        let uuidB = try XCTUnwrap(UUID(uuidString: "06021EC9-45AC-4666-9FBB-8C33E3694920"))

        let gidA1 = IFCGlobalID.encode(uuid: uuidA)
        let gidA2 = IFCGlobalID.encode(uuid: uuidA)
        let gidB = IFCGlobalID.encode(uuid: uuidB)

        XCTAssertEqual(gidA1.count, 22)
        XCTAssertEqual(gidA1, gidA2)
        XCTAssertNotEqual(gidA1, gidB)
        XCTAssertTrue(IFCGlobalID.isValid(gidA1))
        XCTAssertTrue(IFCGlobalID.isValid(gidB))
        XCTAssertFalse(IFCGlobalID.isValid("invalid"))
        XCTAssertFalse(IFCGlobalID.isValid("9AAAAAAAAAAAAAAAAAAAAA"))
    }

    func testDefaultIFCWallProfileNamingAssemblyAndQuantities() throws {
        let summary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.35, -1.8),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 4.0,
            heightMeters: 2.7,
            depthThicknessMeters: 0.025
        )
        let jobsite = JobsiteMetadata(
            projectName: "Hospital Wing B",
            buildingLevel: "Level 3",
            roomZone: "Corridor 302",
            trade: .architectural
        )

        let wall1ID = UUID()
        var profile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: wall1ID,
                semanticClass: .wall,
                sequenceIndex: 1,
                planeSummary: summary,
                jobsite: jobsite,
                floorElevationY: 0.0,
                flatnessRMSMeters: 0.004,
                deductedOpeningAreaSqM: 1.8
            )
        )

        let name1 = IFCBIMProfile.defaultGroupName(semanticClass: .wall, predefinedType: profile.predefinedType, mark: profile.tag)
        let name2 = IFCBIMProfile.defaultGroupName(semanticClass: .wall, predefinedType: "STANDARD", mark: "W-02")
        XCTAssertEqual(name1, "IfcWall [STANDARD] - W-01")
        XCTAssertEqual(name2, "IfcWall [STANDARD] - W-02")

        XCTAssertEqual(profile.schemaTarget, .ifc4)
        XCTAssertEqual(profile.ifcEntity, "IfcWall")
        XCTAssertEqual(profile.ifc2x3FallbackEntity, "IfcWallStandardCase")
        XCTAssertEqual(profile.wallCommon?.status, .existing)
        XCTAssertEqual(profile.revitWall?.locationLine, .finishFaceInterior)
        XCTAssertEqual(profile.spatialContainerBuilding, "Hospital Wing B")
        XCTAssertEqual(profile.spatialContainerStorey, "Level 3")
        XCTAssertEqual(profile.spatialContainerZone, "Corridor 302")

        // Verify Finish Face: Interior extrudes behind the scanned interior face along +normal (0 ... +thickness)
        let offsets = RevitWallLocationLine.finishFaceInterior.extrusionOffsets(thicknessMeters: 0.1524)
        XCTAssertEqual(offsets.minOffset, 0.0, accuracy: 0.0001)
        XCTAssertEqual(offsets.maxOffset, 0.1524, accuracy: 0.0001)

        // Verify Qto_WallBaseQuantities deducts hosted opening area cleanly
        let qto = try XCTUnwrap(profile.wallQuantities)
        XCTAssertEqual(qto.grossSideAreaSqM, 10.8, accuracy: 0.01)
        XCTAssertEqual(qto.netSideAreaSqM, 9.0, accuracy: 0.01)

        // Apply Revit assembly preset and refresh quantities
        profile.applyAssemblyPreset(.cmu8)
        profile.refreshWallQuantities(from: summary, deductedOpeningAreaSqM: 1.8)
        XCTAssertEqual(profile.predefinedType, "SOLIDWALL")
        XCTAssertEqual(profile.objectType, "Basic Wall:Generic - 8\" CMU")
        XCTAssertEqual(profile.wallCommon?.loadBearing, true)
        XCTAssertEqual(profile.wallQuantities?.widthMeters ?? 0, 0.2032, accuracy: 0.0001)
        XCTAssertEqual(profile.wallQuantities?.netVolumeCubicM ?? 0, 9.0 * 0.2032, accuracy: 0.01)
    }

    func testLegacyGroupAndPlaneSummaryDecodingBackwardCompatibility() throws {
        let legacyJSON = """
        [
          {
            "createdAt" : "2026-12-30T01:19:22Z",
            "id" : "E16A640A-7A60-46ED-B46F-3988B80D3F19",
            "name" : "S. Wall",
            "planeSummary" : {
              "areaSquareMeters" : 9.78,
              "depthThicknessMeters" : 0.005,
              "heightMeters" : 2.68,
              "normalX" : 1,
              "normalY" : 0,
              "normalZ" : 0,
              "originX" : -2.2,
              "originY" : 1.34,
              "originZ" : 0,
              "widthMeters" : 3.65
            },
            "pointCount" : 2368,
            "semanticClass" : 2
          }
        ]
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode([PointGroup].self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded[0].primitiveKind, .plane)
        XCTAssertNil(decoded[0].bimProfile)
        let quad = try XCTUnwrap(decoded[0].planeSummary?.worldQuadCorners())
        XCTAssertEqual(quad.count, 4)
    }

    func testMultiWallRaycastSelectionAndPersistenceRoundTrip() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("IFCBIMTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let store = ScanBundleStore(rootDirectory: tempRoot)
        let points: [PointVertex] = [
            PointVertex(position: SIMD3<Float>(0, 1.4, -2.0), color: SIMD3<UInt8>(200, 200, 200), confidence: 2),
            PointVertex(position: SIMD3<Float>(-2.0, 1.4, 0), color: SIMD3<UInt8>(200, 200, 200), confidence: 2),
        ]
        let meta = try store.saveNewScan(
            name: "BIM Test Scan",
            points: points,
            voxelSizeMeters: 0.04,
            deviceModel: "iPhone",
            isSimulated: true
        )

        var northSummary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.4, -2.0),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 4.0,
            heightMeters: 2.8,
            depthThicknessMeters: 0.02
        )
        northSummary.setLocalFrame(
            axisU: SIMD3<Float>(1, 0, 0),
            axisV: SIMD3<Float>(0, 1, 0),
            uRange: -2.0 ... 2.0,
            vRange: -1.4 ... 1.4
        )
        var westSummary = PlanarObjectSummary(
            origin: SIMD3<Float>(-2.0, 1.4, 0),
            normal: SIMD3<Float>(1, 0, 0),
            widthMeters: 4.0,
            heightMeters: 2.8,
            depthThicknessMeters: 0.02
        )
        westSummary.setLocalFrame(
            axisU: SIMD3<Float>(0, 0, -1),
            axisV: SIMD3<Float>(0, 1, 0),
            uRange: -2.0 ... 2.0,
            vRange: -1.4 ... 1.4
        )

        let northID = UUID()
        let westID = UUID()
        var northProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: northID,
                semanticClass: .wall,
                sequenceIndex: 1,
                planeSummary: northSummary
            )
        )
        northProfile.customParameters.append(
            CustomBIMParameter(propertySetName: "Revit_Shared_Params", name: "Acoustic_Zone", value: "Quiet", dataType: .text)
        )
        let northGroup = PointGroup(
            id: northID,
            name: "IfcWall [STANDARD] - W-01",
            semanticClass: .wall,
            pointCount: 1,
            planeSummary: northSummary,
            bimProfile: northProfile
        )
        let westGroup = PointGroup(
            id: westID,
            name: "IfcWall [STANDARD] - W-02",
            semanticClass: .wall,
            pointCount: 1,
            planeSummary: westSummary,
            bimProfile: IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: westID,
                    semanticClass: .wall,
                    sequenceIndex: 2,
                    planeSummary: westSummary
                )
            )
        )

        let groups = [northGroup, westGroup]
        let groupIDs: [UInt16] = [1, 2]
        try store.saveGroups(groups, for: meta.id)
        try store.saveGroupIndices(groupIDs, for: meta.id)

        // Exact group_ids.bin hit test
        let hitWest = RaycastPicker.pickNearestHit(
            rayOrigin: SIMD3<Float>(0, 1.4, 0),
            rayDirection: SIMD3<Float>(-1, 0, 0),
            in: points
        )
        let selectedWest = RaycastPicker.hitTestGroup(
            hit: hitWest,
            rayOrigin: SIMD3<Float>(0, 1.4, 0),
            rayDirection: SIMD3<Float>(-1, 0, 0),
            groups: groups,
            groupIndices: groupIDs
        )
        XCTAssertEqual(selectedWest?.id, westID)

        // Legacy fallback hit test (no group_ids.bin)
        let selectedNorthLegacy = RaycastPicker.hitTestGroup(
            hit: nil,
            rayOrigin: SIMD3<Float>(0, 1.4, 0),
            rayDirection: SIMD3<Float>(0, 0, -1),
            groups: groups,
            groupIndices: []
        )
        XCTAssertEqual(selectedNorthLegacy?.id, northID)

        // Persistence round-trip
        let reloadedGroups = try store.loadGroups(for: meta.id)
        let reloadedIDs = store.loadGroupIndices(for: meta.id, expectedCount: points.count)
        XCTAssertEqual(reloadedIDs, groupIDs)
        XCTAssertEqual(reloadedGroups.first?.bimProfile?.customParameters.first?.name, "Acoustic_Zone")
        XCTAssertEqual(reloadedGroups.first?.bimProfile?.ifc2x3FallbackEntity, "IfcWallStandardCase")

        // Upload manifest v1.5 carries full BIM profile
        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: meta,
                points: points,
                groups: reloadedGroups,
                formats: [.plyBinary],
                stagingRoot: tempRoot.appendingPathComponent("staging")
            )
        )
        XCTAssertEqual(pkg.manifest.schemaVersion, "1.6")
        XCTAssertEqual(pkg.manifest.groups.first?.bimProfile?.globalId, northProfile.globalId)
    }

    func testLegacySummarySnapsQuadToFallbackBounds() {
        // Simulates a legacy wall whose `origin` is near the top (causing symmetric fallback to overshoot above ceiling)
        let summary = PlanarObjectSummary(
            origin: SIMD3<Float>(-2.2, 1.91, -0.19),
            normal: SIMD3<Float>(1, 0, 0),
            widthMeters: 3.65,
            heightMeters: 2.68,
            depthThicknessMeters: 0.01
        )
        let bounds = BoundingBox3D(
            min: SIMD3<Float>(-2.22, 0.0, -1.8),
            max: SIMD3<Float>(-2.18, 2.7, 1.8)
        )
        let snapped = summary.worldQuadCorners(atNormalOffset: 0, fallbackBounds: bounds)
        let minY = snapped.map(\.y).min() ?? 99
        let maxY = snapped.map(\.y).max() ?? -99
        XCTAssertEqual(minY, 0.0, accuracy: 0.01)
        XCTAssertEqual(maxY, 2.7, accuracy: 0.01)
    }

    func testUnifiedIFCTaxonomyAndLASPreservation() {
        XCTAssertEqual(SemanticClass.wall.ifcDisplayTitle, "Wall • IfcWall")
        XCTAssertEqual(SemanticClass.floor.ifcDisplayTitle, "Floor • IfcSlab")
        XCTAssertEqual(SemanticClass.ceiling.ifcDisplayTitle, "Ceiling • IfcCovering")
        XCTAssertEqual(SemanticClass.pipe.ifcDisplayTitle, "Pipe • IfcPipeSegment")
        XCTAssertEqual(SemanticClass.conduit.ifcDisplayTitle, "Conduit • IfcCableCarrierSegment")
        XCTAssertEqual(SemanticClass.duct.ifcDisplayTitle, "Duct • IfcDuctSegment")
        XCTAssertEqual(SemanticClass.penetration.ifcDisplayTitle, "Penetration • IfcOpeningElement")
        XCTAssertEqual(SemanticClass.wall.lasCode, 6)
        XCTAssertEqual(SemanticClass.floor.lasCode, 2)
    }

    func testUnifiedHitTestDisambiguatesAllArchAndMEPTargetsAndAPSReadinessPersists() throws {
        let wallID = UUID()
        var wallSummary = PlanarObjectSummary(
            origin: SIMD3<Float>(0, 1.4, -2.0),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 4.0,
            heightMeters: 2.8,
            depthThicknessMeters: 0.03
        )
        wallSummary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2 ... 2, vRange: -1.4 ... 1.4)
        let wallGroup = PointGroup(id: wallID, name: "IfcWall [STANDARD] - W-01", semanticClass: .wall, pointCount: 100, planeSummary: wallSummary)

        let door = WallOpening3D(
            parentWallName: wallGroup.name,
            parentWallGroupID: wallID,
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 0.5,
            distanceFromRightCornerMeters: 2.6,
            corners: [
                SIMD3<Float>(-1.5, 0.0, -1.99),
                SIMD3<Float>(-0.6, 0.0, -1.99),
                SIMD3<Float>(-0.6, 2.1, -1.99),
                SIMD3<Float>(-1.5, 2.1, -1.99),
            ]
        )

        let pipe = MEPRunPrimitive3D(
            name: "Main 4\" Pipe",
            semanticClass: .pipe,
            kind: .cylinder,
            start: SIMD3<Float>(0.5, 2.0, -2.0),
            end: SIMD3<Float>(0.5, 2.0, 0.0),
            axis: SIMD3<Float>(0, 0, 1),
            radiusMeters: 0.057,
            widthMeters: 0.114,
            heightMeters: 0.114,
            centerlineElevationAFFMeters: 2.0,
            bottomElevationAFFMeters: 1.943,
            pointCount: 60,
            tradeSizeLabel: "4\""
        )

        var pen = Penetration3D(
            mepRunID: pipe.id,
            mepRunName: pipe.name,
            mepClass: .pipe,
            hostPlaneName: wallGroup.name,
            hostPlaneGroupID: wallID,
            position: SIMD3<Float>(0.5, 2.0, -2.0),
            hostNormal: SIMD3<Float>(0, 0, 1),
            openingDiameterOrWidthMeters: 0.12,
            openingHeightMeters: nil,
            elevationAFFMeters: 2.0,
            nearestCornerOffsetMeters: 1.5
        )
        var penProfile = IFCBIMProfile.makeForPenetration(pen, sequenceIndex: 1)
        penProfile.apsReadiness.infillStatus = .fieldVerifiedReady
        penProfile.apsReadiness.authoringIntent = .createNew
        pen.bimProfile = penProfile

        let scene = BIMHitTestScene(groups: [wallGroup], openings: [door], mepRuns: [pipe], penetrations: [pen])

        // Aim at Door (should beat host Wall)
        XCTAssertEqual(
            RaycastPicker.hitTestBIMTarget(hit: nil, rayOrigin: SIMD3(-1.0, 1.0, 0), rayDirection: SIMD3(0, 0, -1), scene: scene),
            .opening(door.id)
        )
        // Aim at Pipe mid-span
        XCTAssertEqual(
            RaycastPicker.hitTestBIMTarget(hit: nil, rayOrigin: SIMD3(0.5, 1.0, -1.0), rayDirection: SIMD3(0, 1, 0), scene: scene),
            .mepRun(pipe.id)
        )
        // Aim directly at Penetration (should beat both Pipe and Wall)
        XCTAssertEqual(
            RaycastPicker.hitTestBIMTarget(hit: nil, rayOrigin: SIMD3(0.5, 2.0, 0), rayDirection: SIMD3(0, 0, -1), scene: scene),
            .penetration(pen.id)
        )
        // Aim at bare Wall region
        XCTAssertEqual(
            RaycastPicker.hitTestBIMTarget(hit: nil, rayOrigin: SIMD3(1.5, 1.0, 0), rayDirection: SIMD3(0, 0, -1), scene: scene),
            .group(wallID)
        )

        // Verify penetration_bim.json persistence round-trip
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("PenBIMTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let store = ScanBundleStore(rootDirectory: tempRoot)
        let meta = try store.saveNewScan(
            name: "Pen Test",
            points: [PointVertex(position: .zero, color: SIMD3(255, 255, 255), confidence: 2)],
            voxelSizeMeters: 0.04,
            deviceModel: "iPhone",
            isSimulated: true
        )
        try store.savePenetrationProfiles([pen.persistenceKey: penProfile], for: meta.id)
        let loaded = store.loadPenetrationProfiles(for: meta.id)
        XCTAssertEqual(loaded[pen.persistenceKey]?.apsReadiness.infillStatus, .fieldVerifiedReady)
        XCTAssertEqual(loaded[pen.persistenceKey]?.apsReadiness.authoringIntent, .createNew)
    }
}
