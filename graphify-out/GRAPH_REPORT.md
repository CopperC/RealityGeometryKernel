# Graph Report - RealityGeometryKernel  (2026-12-31)

## Corpus Check
- 80 files · ~106,155 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 1947 nodes · 5991 edges · 87 communities (68 shown, 19 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 432 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `6c3d9c3c`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ConfidenceLevel
- PlanarSelectionModel
- .add
- SceneTopologyGraph
- ReferenceBIMElement
- PointCloudImportError
- SpatialAutoClassifier
- BIMFilterCriteria
- Codable
- MEPRunPrimitive3D
- Sendable
- Identifiable
- ReferenceIFCGeometryParser
- SemanticClass
- SubmapLoopClosureStitcher
- 1. Workflow-Ordered Module Map
- PointGroup
- LocalPlacement3D
- Foundation
- PosedKeyframe
- .align
- URL
- RoomPlanPriorObject
- IFCConstraintProposal
- StructuralEdge3D
- CRSPreset
- String
- String
- AdaptiveCoarseningConfig
- CaseIterable
- JobsiteMetadata
- .build
- ExportFormat
- IFC4FactoryContainer
- RevitWallAssemblyPreset
- AutoClassifyCandidate
- SpatialVoxelGrid
- CodingKeys
- Identifiable
- Float
- ScanBundleStore
- ReconstructedMesh
- ScanBundleLayout
- ScanStorageError
- IFCBIMProfile
- Int
- DistinctValueCount
- Codable
- IFCTemplateLibraryStore
- APSAuthoringIntent
- .makeUnifiedExportContext
- BoundingBox3D
- Measurement3D
- ScanMetadata
- BulkEditableBIMItem
- String
- CRSLinearUnit
- SpatialReferenceSystem
- LoGeoRefLevel
- .generate
- ScanThumbnailProviderRegistry
- .analyze
- RevitWallLocationLine
- VoxelAccumulator
- .swiftlint.yml
- SurveyControlPoint
- Package.swift
- WallOpening3D
- IFCWallPredefinedType
- PickHit
- PointVertex
- XCTestCase
- .export
- .classify
- USDZExporter
- BIMEditableElement
- .testCRSBundlePersistenceLegacyDecodeAndManifestV16
- VoxelKey
- BIMReadinessFilter
- SelectableBIMTarget
- BIMParameterDataType
- Double
- .build
- BIMHitTestScene
- StructuralEdgeKind
- .enrichPatches

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 131 edges
2. `SemanticClass` - 101 edges
3. `ScanBundleStore` - 96 edges
4. `IFCBIMProfile` - 66 edges
5. `BoundingBox3D` - 57 edges
6. `PointGroup` - 53 edges
7. `SceneTopologyGraph` - 53 edges
8. `ScanMetadata` - 53 edges
9. `simd` - 52 edges
10. `PlanarObjectSummary` - 45 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `1. Workflow-Ordered Module Map` --references--> `PointCloudProcessor`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/02_Hygiene/PointCloudProcessor.swift
- `1. Workflow-Ordered Module Map` --references--> `CommercialStressSuiteGenerator`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/06_SyntheticQA/CommercialStressSuiteGenerator.swift
- `1. Workflow-Ordered Module Map` --references--> `SyntheticGroundTruthManifest`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/06_SyntheticQA/CommercialStressSuiteGenerator.swift

## Import Cycles
- None detected.

## Communities (87 total, 19 thin omitted)

### Community 0 - "ConfidenceLevel"
Cohesion: 0.18
Nodes (8): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.05
Nodes (50): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+42 more)

### Community 2 - ".add"
Cohesion: 0.15
Nodes (4): IFC4Builder, STEPAP242Builder, STEPFileWriter, STEPHeaderInfo

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.07
Nodes (45): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+37 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.05
Nodes (33): ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified, ReferenceBIMElement (+25 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.09
Nodes (24): text, allCaptures(), E57Importer, firstCapture(), LASImporter, PointCloudImportResult, PTSImporter, RCPManifestParser (+16 more)

### Community 6 - "SpatialAutoClassifier"
Cohesion: 0.23
Nodes (8): floor, SpatialAutoClassifier, AnalysisVoxel, CellKey2D, CovarianceAccum3D, HorizontalDatumResult, PlaneCandidateHit, VoxelKey3D

### Community 7 - "BIMFilterCriteria"
Cohesion: 0.14
Nodes (10): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+2 more)

### Community 8 - "Codable"
Cohesion: 0.13
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.11
Nodes (17): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunPrimitive3D, .axis (+9 more)

### Community 10 - "Sendable"
Cohesion: 0.06
Nodes (35): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+27 more)

### Community 11 - "Identifiable"
Cohesion: 0.11
Nodes (19): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3, IFCSchemaCatalogValidation, .isSchemaCompliant (+11 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (35): SemanticClass, beam, ceiling, column, conduit, curtainWall, .defaultExtrusionThicknessMeters, distributionControl (+27 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.13
Nodes (8): SubmapLoopClosureStitcher, Cov3, Surfel, SubmapStitchConfig, SubmapStitchReport, .afterWallRMSmm, .beforeWallRMSmm, PhaseBHygieneAndStitchTests

### Community 15 - "1. Workflow-Ordered Module Map"
Cohesion: 0.28
Nodes (3): ControlPointRegistrationSolver, WKT2ValidationResult, WKT2Validator

### Community 16 - "PointGroup"
Cohesion: 0.08
Nodes (27): PointGroup, PostCropBIMBoundsPolicy, .id, lockAuthoredIntent, .shortTitle, shrinkToSurvivingInliers, SpatialPrimitiveKind, bank (+19 more)

### Community 17 - "LocalPlacement3D"
Cohesion: 0.15
Nodes (9): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, LocalPlacement3D, .axisY, .axisZ, .origin, .refDirectionX (+1 more)

### Community 18 - "Foundation"
Cohesion: 0.09
Nodes (13): CoreGraphics, CryptoKit, Foundation, ImageIO, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, simd (+5 more)

### Community 19 - "PosedKeyframe"
Cohesion: 0.05
Nodes (24): 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test (+16 more)

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 22 - "RoomPlanPriorObject"
Cohesion: 0.13
Nodes (11): PatchVisualSignature, RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix (+3 more)

### Community 23 - "IFCConstraintProposal"
Cohesion: 0.09
Nodes (25): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb, IFCConstraintProposal, .defaultAccepted (+17 more)

### Community 24 - "StructuralEdge3D"
Cohesion: 0.24
Nodes (7): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralIntersectionEngine

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 27 - "String"
Cohesion: 0.24
Nodes (6): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.16
Nodes (6): 1. Workflow-Ordered Module Map, AdaptiveCoarseningConfig, AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.09
Nodes (21): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+13 more)

### Community 31 - "JobsiteMetadata"
Cohesion: 0.19
Nodes (5): BuildContext, IFCGlobalID, JobsiteMetadata, .locationSummary, BIMBulkEditAndReadinessTests

### Community 32 - ".build"
Cohesion: 0.25
Nodes (3): ScanUploadManifest, .totalByteCount, UploadArtifactManifest

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.19
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.12
Nodes (16): RevitWallAssemblyPreset, cipConcrete8, cmu8, exteriorInsulated10, .familyName, .fireRating, generic6, .id (+8 more)

### Community 36 - "AutoClassifyCandidate"
Cohesion: 0.14
Nodes (15): AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup, AutoClassifyProposal (+7 more)

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "Identifiable"
Cohesion: 0.26
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 40 - "Float"
Cohesion: 0.23
Nodes (3): IFCConstraintConfig, IFCConstraintSolver, PhaseEConstraintAndCatalogTests

### Community 42 - "ReconstructedMesh"
Cohesion: 0.13
Nodes (10): BinaryMeshIO, MeshVertex, .normal, .position, .uv, ReconstructedMesh, .classifiedTriangleCount, .isEmpty (+2 more)

### Community 44 - "ScanStorageError"
Cohesion: 0.16
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 45 - "IFCBIMProfile"
Cohesion: 0.24
Nodes (5): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile, EntityMapping

### Community 46 - "Int"
Cohesion: 0.28
Nodes (4): LivePointPatchBatch, VoxelHygieneStats, VoxelInsertContext, VoxelSlotPatch

### Community 47 - "DistinctValueCount"
Cohesion: 0.17
Nodes (9): BulkFieldEdit, .isEdited, set, unchanged, .value, BulkValueSummary, .isVaries, DistinctValueCount (+1 more)

### Community 48 - "Codable"
Cohesion: 0.24
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 50 - "APSAuthoringIntent"
Cohesion: 0.13
Nodes (14): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSInfillStatus (+6 more)

### Community 52 - "BoundingBox3D"
Cohesion: 0.13
Nodes (10): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size, PlanarObjectSummary, .normal (+2 more)

### Community 53 - "Measurement3D"
Cohesion: 0.21
Nodes (6): Measurement3D, .distanceMeters, .end, .midpoint, .start, Phase1CoreTests

### Community 54 - "ScanMetadata"
Cohesion: 0.20
Nodes (8): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, CaptureQualitySummary, FormaProjectContext, ScanMetadata, .dimensionsSummary

### Community 55 - "BulkEditableBIMItem"
Cohesion: 0.32
Nodes (4): BIMFilterEngine, BulkEditableBIMItem, .id, .semanticClass

### Community 56 - "String"
Cohesion: 0.12
Nodes (25): ChildAssemblyComponent, ParametricSolid3D, extrudedBox, extrudedCylinder, APSAutomationReadiness, BIMMissingDataHint, CustomBIMParameter, IFCElementStatus (+17 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.25
Nodes (4): SpatialReferenceSystem, .isAligned, .shortBadge, WKT2SpatialReferenceTests

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.25
Nodes (8): LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40, loGeoRef50, .shortCode

### Community 62 - ".analyze"
Cohesion: 0.24
Nodes (5): AutoCleanupConfig, AutoCleanupReport, .keptPointCount, .totalRemovedCount, IntegrityAutoCleaner

### Community 63 - "RevitWallLocationLine"
Cohesion: 0.25
Nodes (8): RevitWallLocationLine, coreCenterline, coreFaceExterior, coreFaceInterior, finishFaceExterior, finishFaceInterior, .id, wallCenterline

### Community 64 - "VoxelAccumulator"
Cohesion: 0.18
Nodes (7): VoxelAccumulator, .averageNormal, .hygieneState, VoxelHygieneState, confirmed, converged, tentative

### Community 65 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 68 - "WallOpening3D"
Cohesion: 0.31
Nodes (4): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters

### Community 69 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 71 - "PointVertex"
Cohesion: 0.29
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 72 - "XCTestCase"
Cohesion: 0.22
Nodes (4): KernelSmokeAndContractTests, PhaseBStructuralAndOpeningsTests, PhaseDAndFieldPhaseCTests, ScanBundleStorageTests

### Community 73 - ".export"
Cohesion: 0.23
Nodes (4): ExportResult, .formattedSize, PointCloudExportService, Phase4ExporterTests

### Community 74 - ".classify"
Cohesion: 0.33
Nodes (3): AutoClassifyConfig, StageContext, SpatialAutoClassifierTests

### Community 76 - "BIMEditableElement"
Cohesion: 0.20
Nodes (8): BIMEditableElement, .displayName, group, .id, mepRun, opening, penetration, .semanticClass

### Community 79 - "BIMReadinessFilter"
Cohesion: 0.29
Nodes (7): BIMReadinessFilter, all, bimDataReady, fieldDraft, .id, missingData, readyToSignOff

### Community 80 - "SelectableBIMTarget"
Cohesion: 0.29
Nodes (5): SelectableBIMTarget, group, mepRun, opening, penetration

### Community 81 - "BIMParameterDataType"
Cohesion: 0.29
Nodes (6): BIMParameterDataType, boolean, .id, integer, length, number

### Community 82 - "Double"
Cohesion: 0.52
Nodes (3): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult

### Community 85 - "StructuralEdgeKind"
Cohesion: 0.40
Nodes (5): StructuralEdgeKind, ceilingWallCrown, floorWallBase, generalIntersection, verticalWallCorner

## Knowledge Gaps
- **492 isolated node(s):** `unclassified`, `floor`, `wall`, `ceiling`, `door` (+487 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 624 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **19 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `ConfidenceLevel`, `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `SpatialAutoClassifier`, `MEPRunPrimitive3D`, `Sendable`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `Foundation`, `PosedKeyframe`, `.align`, `URL`, `IFCConstraintProposal`, `AdaptiveCoarseningConfig`, `SpatialVoxelGrid`, `Float`, `ScanBundleStore`, `ScanStorageError`, `Int`, `Codable`, `.makeUnifiedExportContext`, `BoundingBox3D`, `String`, `SpatialReferenceSystem`, `.generate`, `ScanThumbnailProviderRegistry`, `.analyze`, `VoxelAccumulator`, `WallOpening3D`, `PickHit`, `XCTestCase`, `.export`, `.classify`, `USDZExporter`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`, `VoxelKey`, `.build`?**
  _High betweenness centrality (0.158) - this node is a cross-community bridge._
- **Are the 27 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 27 INFERRED edges - model-reasoned connections that need verification._
- **What connects `unclassified`, `floor`, `wall` to the rest of the system?**
  _492 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05147563486616335 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `SemanticClass` to `PlanarSelectionModel`, `SceneTopologyGraph`, `PointCloudImportError`, `BIMFilterCriteria`, `MEPRunPrimitive3D`, `Sendable`, `Identifiable`, `PointGroup`, `LocalPlacement3D`, `Foundation`, `PosedKeyframe`, `RoomPlanPriorObject`, `String`, `CaseIterable`, `JobsiteMetadata`, `IFC4FactoryContainer`, `AutoClassifyCandidate`, `Identifiable`, `Float`, `IFCBIMProfile`, `DistinctValueCount`, `BoundingBox3D`, `BulkEditableBIMItem`, `String`, `SpatialReferenceSystem`, `VoxelAccumulator`, `WallOpening3D`, `.classify`, `BIMEditableElement`?**
  _High betweenness centrality (0.044) - this node is a cross-community bridge._
- **Should `.add` be split into smaller, more focused modules?**
  _Cohesion score 0.1468599033816425 - nodes in this community are weakly interconnected._
- **Why does `Foundation` connect `Foundation` to `PlanarSelectionModel`, `.add`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `BIMFilterCriteria`, `Codable`, `MEPRunPrimitive3D`, `Sendable`, `Identifiable`, `SubmapLoopClosureStitcher`, `1. Workflow-Ordered Module Map`, `PointGroup`, `LocalPlacement3D`, `IFCConstraintProposal`, `IFC4FactoryContainer`, `AutoClassifyCandidate`, `Identifiable`, `ScanBundleLayout`, `ScanStorageError`, `Int`, `DistinctValueCount`, `IFCTemplateLibraryStore`, `ScanMetadata`, `String`, `ScanThumbnailProviderRegistry`, `.analyze`, `BIMEditableElement`, `BIMHitTestScene`?**
  _High betweenness centrality (0.041) - this node is a cross-community bridge._