# Graph Report - RealityGeometryKernel  (2026-12-31)

## Corpus Check
- 80 files · ~105,429 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 1938 nodes · 5961 edges · 79 communities (62 shown, 17 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 425 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `1d40c0db`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ConfidenceLevel
- PlanarSelectionModel
- LocalPlacement3D
- SceneTopologyGraph
- ReferenceBIMElement
- PointCloudImportError
- .classify
- BIMEditableElement
- Codable
- MEPRunPrimitive3D
- .generate
- Identifiable
- ReferenceIFCGeometryParser
- SemanticClass
- SubmapLoopClosureStitcher
- 1. Workflow-Ordered Module Map
- PointGroup
- PickHit
- Foundation
- PosedKeyframe
- .align
- LocalPlacement3D
- RealityGeometryKernel
- IFCConstraintProposal
- StructuralEdge3D
- CRSPreset
- String
- String
- AdaptiveCoarseningConfig
- CaseIterable
- IFCBIMProfile
- .build
- ExportFormat
- IFC4FactoryContainer
- RevitWallAssemblyPreset
- ReconstructedMesh
- SpatialVoxelGrid
- CodingKeys
- Identifiable
- IFCBIMModel.swift
- ScanBundleStore
- RoomPlanPriorObject
- ScanBundleLayout
- ScanStorageError
- IFCWallPredefinedType
- Int
- Sendable
- Codable
- IFCTemplateLibraryStore
- .encode
- ExportResult
- BoundingBox3D
- Measurement3D
- ScanMetadata
- MeshVertex
- String
- CRSLinearUnit
- SpatialReferenceSystem
- LoGeoRefLevel
- Codable
- .analyze
- VoxelAccumulator
- .swiftlint.yml
- SurveyControlPoint
- Package.swift
- WallOpening3D
- ScanThumbnailProviderRegistry
- USDZExporter
- PointVertex
- .export
- .encode
- Penetration3D
- Double
- SyntheticRoomPreset
- VoxelKey

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 128 edges
2. `SemanticClass` - 101 edges
3. `ScanBundleStore` - 96 edges
4. `IFCBIMProfile` - 66 edges
5. `BoundingBox3D` - 56 edges
6. `PointGroup` - 53 edges
7. `SceneTopologyGraph` - 53 edges
8. `ScanMetadata` - 53 edges
9. `simd` - 52 edges
10. `SpatialReferenceSystem` - 45 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `1. Workflow-Ordered Module Map` --references--> `PointVertex`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/PointVertex.swift
- `1. Workflow-Ordered Module Map` --references--> `IntegrityAutoCleaner`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/02_Hygiene/IntegrityAutoCleaner.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `IntegrityAutoCleaner`  [INFERRED]
  README.md → Sources/RealityGeometryCore/02_Hygiene/IntegrityAutoCleaner.swift

## Import Cycles
- None detected.

## Communities (79 total, 17 thin omitted)

### Community 0 - "ConfidenceLevel"
Cohesion: 0.18
Nodes (8): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.05
Nodes (49): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+41 more)

### Community 2 - "LocalPlacement3D"
Cohesion: 0.14
Nodes (5): IFC4Builder, IFC4Exporter, STEPAP242Builder, STEPFileWriter, STEPHeaderInfo

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.06
Nodes (46): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+38 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.07
Nodes (31): BIMExportContext, ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified (+23 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.09
Nodes (24): text, allCaptures(), E57Importer, firstCapture(), LASImporter, PointCloudImportResult, PTSImporter, RCPManifestParser (+16 more)

### Community 6 - ".classify"
Cohesion: 0.07
Nodes (30): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+22 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.06
Nodes (33): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, BIMFilterCriteria, .activeFilterCount (+25 more)

### Community 8 - "Codable"
Cohesion: 0.11
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.11
Nodes (18): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunKind, cylinder (+10 more)

### Community 10 - ".generate"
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
Cohesion: 0.27
Nodes (4): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, WKT2ValidationResult, WKT2Validator

### Community 16 - "PointGroup"
Cohesion: 0.09
Nodes (23): planarGroups, PointGroup, SpatialPrimitiveKind, bank, corner, cylinder, edge, .id (+15 more)

### Community 18 - "Foundation"
Cohesion: 0.05
Nodes (23): CoreGraphics, Foundation, ImageIO, Package Architecture (Acyclic 3-Target DAG), RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, simd (+15 more)

### Community 19 - "PosedKeyframe"
Cohesion: 0.15
Nodes (7): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp, MeshTextureBaker, DecodedKeyframe, TextureBakeResult

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 21 - "LocalPlacement3D"
Cohesion: 0.12
Nodes (14): 3. ISO 10303-21 Unification Contract, BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, ChildAssemblyComponent, LocalPlacement3D, .axisY, .axisZ (+6 more)

### Community 22 - "RealityGeometryKernel"
Cohesion: 0.18
Nodes (9): 2. Clean-Room MIT `geomapi` Integration Roadmap, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test, RealityGeometryKernel (+1 more)

### Community 23 - "IFCConstraintProposal"
Cohesion: 0.06
Nodes (32): PlanarObjectSummary, .normal, .origin, IFCConstraintConfig, IFCConstraintKind, baseTopDatum, collinearCoplanar, level (+24 more)

### Community 24 - "StructuralEdge3D"
Cohesion: 0.17
Nodes (12): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown (+4 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 27 - "String"
Cohesion: 0.25
Nodes (6): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.17
Nodes (5): AdaptiveCoarseningConfig, AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.20
Nodes (10): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+2 more)

### Community 31 - "IFCBIMProfile"
Cohesion: 0.18
Nodes (6): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile, EntityMapping, BIMBulkEditAndReadinessTests

### Community 32 - ".build"
Cohesion: 0.20
Nodes (5): ScanUploadManifest, ScanUploadPackage, PackageInput, .totalByteCount, UploadArtifactManifest

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.20
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.12
Nodes (16): RevitWallAssemblyPreset, cipConcrete8, cmu8, exteriorInsulated10, .familyName, .fireRating, generic6, .id (+8 more)

### Community 36 - "ReconstructedMesh"
Cohesion: 0.21
Nodes (6): BinaryMeshIO, ReconstructedMesh, .classifiedTriangleCount, .isEmpty, .triangleCount, MeshExportPayload

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "Identifiable"
Cohesion: 0.26
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 40 - "IFCBIMModel.swift"
Cohesion: 0.12
Nodes (16): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSAutomationReadiness (+8 more)

### Community 42 - "RoomPlanPriorObject"
Cohesion: 0.15
Nodes (10): PatchVisualSignature, RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix (+2 more)

### Community 44 - "ScanStorageError"
Cohesion: 0.16
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 45 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 46 - "Int"
Cohesion: 0.28
Nodes (4): LivePointPatchBatch, VoxelHygieneStats, VoxelInsertContext, VoxelSlotPatch

### Community 47 - "Sendable"
Cohesion: 0.18
Nodes (9): BulkFieldEdit, .isEdited, set, unchanged, .value, BulkValueSummary, .isVaries, DistinctValueCount (+1 more)

### Community 48 - "Codable"
Cohesion: 0.24
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 51 - "ExportResult"
Cohesion: 0.33
Nodes (4): CryptoKit, ExportResult, .formattedSize, PointCloudExportService

### Community 52 - "BoundingBox3D"
Cohesion: 0.24
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 53 - "Measurement3D"
Cohesion: 0.20
Nodes (6): Measurement3D, .distanceMeters, .end, .midpoint, .start, Phase1CoreTests

### Community 54 - "ScanMetadata"
Cohesion: 0.20
Nodes (7): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, CaptureQualitySummary, ScanMetadata, .dimensionsSummary

### Community 55 - "MeshVertex"
Cohesion: 0.23
Nodes (4): MeshVertex, .normal, .position, .uv

### Community 56 - "String"
Cohesion: 0.09
Nodes (27): BIMMissingDataHint, IFCElementStatus, demolish, existing, .id, new, other, .revitPhaseDefault (+19 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.25
Nodes (4): SpatialReferenceSystem, .isAligned, .shortBadge, WKT2SpatialReferenceTests

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.25
Nodes (8): LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40, loGeoRef50, .shortCode

### Community 60 - "Codable"
Cohesion: 0.19
Nodes (11): BIMParameterDataType, boolean, .id, integer, length, number, CustomBIMParameter, BuildContext (+3 more)

### Community 62 - ".analyze"
Cohesion: 0.24
Nodes (5): AutoCleanupConfig, AutoCleanupReport, .keptPointCount, .totalRemovedCount, IntegrityAutoCleaner

### Community 64 - "VoxelAccumulator"
Cohesion: 0.18
Nodes (7): VoxelAccumulator, .averageNormal, .hygieneState, VoxelHygieneState, confirmed, converged, tentative

### Community 65 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 66 - "SurveyControlPoint"
Cohesion: 0.33
Nodes (3): SurveyControlPoint, .localARKit, .localZUpMeters

### Community 68 - "WallOpening3D"
Cohesion: 0.31
Nodes (4): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters

### Community 71 - "PointVertex"
Cohesion: 0.29
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 74 - "Penetration3D"
Cohesion: 0.28
Nodes (6): Penetration3D, .hostNormal, .persistenceKey, .position, BIMHitTestScene, .isEmpty

### Community 75 - "Double"
Cohesion: 0.52
Nodes (3): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult

### Community 76 - "SyntheticRoomPreset"
Cohesion: 0.33
Nodes (6): SyntheticRoomPreset, commercialStressSuite, .id, mechanicalRoom, officeCorner, studioRoom

## Knowledge Gaps
- **488 isolated node(s):** `SQLite3`, `.id`, `.id`, `.id`, `.id` (+483 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 620 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **17 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `ConfidenceLevel`, `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `MEPRunPrimitive3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `1. Workflow-Ordered Module Map`, `PickHit`, `Foundation`, `.align`, `LocalPlacement3D`, `IFCConstraintProposal`, `AdaptiveCoarseningConfig`, `.build`, `SpatialVoxelGrid`, `ScanBundleStore`, `ScanStorageError`, `Int`, `Sendable`, `Codable`, `.encode`, `ExportResult`, `SpatialReferenceSystem`, `Codable`, `Data`, `.analyze`, `VoxelAccumulator`, `WallOpening3D`, `USDZExporter`, `.export`, `.encode`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`, `VoxelKey`?**
  _High betweenness centrality (0.156) - this node is a cross-community bridge._
- **Are the 26 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 26 INFERRED edges - model-reasoned connections that need verification._
- **What connects `SQLite3`, `.id`, `.id` to the rest of the system?**
  _488 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05372405372405373 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `SemanticClass` to `PlanarSelectionModel`, `SceneTopologyGraph`, `PointCloudImportError`, `.classify`, `BIMEditableElement`, `MEPRunPrimitive3D`, `.generate`, `Identifiable`, `PointGroup`, `Foundation`, `LocalPlacement3D`, `IFCConstraintProposal`, `String`, `IFCBIMProfile`, `IFC4FactoryContainer`, `Identifiable`, `IFCBIMModel.swift`, `RoomPlanPriorObject`, `Sendable`, `ScanMetadata`, `MeshVertex`, `String`, `SpatialReferenceSystem`, `Codable`, `WallOpening3D`, `.encode`, `Penetration3D`?**
  _High betweenness centrality (0.055) - this node is a cross-community bridge._
- **Should `LocalPlacement3D` be split into smaller, more focused modules?**
  _Cohesion score 0.13520408163265307 - nodes in this community are weakly interconnected._
- **Why does `ScanBundleStore` connect `ScanBundleStore` to `.generate`, `UUID`, `Identifiable`, `ScanBundleLayout`, `IFCTemplateLibraryStore`, `Data`, `.testBinaryPointIOAndScanBundleStoreRoundTripHeadless`, `ScanThumbnailProviderRegistry`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`?**
  _High betweenness centrality (0.044) - this node is a cross-community bridge._