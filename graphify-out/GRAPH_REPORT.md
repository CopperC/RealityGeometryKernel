# Graph Report - RealityGeometryKernel  (2027-01-01)

## Corpus Check
- 86 files · ~117,769 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 2106 nodes · 6522 edges · 78 communities (62 shown, 16 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 475 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `cd46bf12`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- StructuralEdge3D
- PlanarSelectionModel
- .add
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
- RoomPlanIFCAuthoringEngine
- SpatialRelationshipKind
- ConfidenceLevel
- Int
- PosedKeyframe
- .align
- Sendable
- RoomPlanPriorObject
- ReconstructedMesh
- Foundation
- CRSPreset
- ScanStorageError
- String
- AdaptiveCoarseningConfig
- CaseIterable
- IFCBIMProfile
- VoxelAccumulator
- ExportFormat
- IFC4FactoryContainer
- RevitWallAssemblyPreset
- RoomPlanLiDARRebindResult
- .picklist
- CodingKeys
- CaptureProfile
- BoundingBox3D
- ScanBundleStore
- SpatialVoxelGrid
- ScanBundleLayout
- .importTemplate
- IFCSchemaTemplate
- CustomAssemblyArchetype
- DistinctValueCount
- .testBinaryPointIOAndScanBundleStoreRoundTripHeadless
- ScanMetadata
- 1. Workflow-Ordered Module Map
- Measurement3D
- RevitWallLocationLine
- SyntheticRoomPreset
- IFCBIMProfile
- CRSLinearUnit
- SpatialReferenceSystem
- LoGeoRefLevel
- IFCStandardFieldKind
- ScanThumbnailProviderRegistry
- .analyze
- .encode
- .swiftlint.yml
- SurveyControlPoint
- Package.swift
- WallOpening3D
- IFCWallPredefinedType
- .encode
- PointVertex
- 2. Clean-Room MIT `geomapi` Integration Roadmap
- .export
- LASExporter
- USDZExporter
- MeshExportPayload
- .build

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 145 edges
2. `SemanticClass` - 116 edges
3. `ScanBundleStore` - 96 edges
4. `IFCBIMProfile` - 69 edges
5. `PointGroup` - 68 edges
6. `BoundingBox3D` - 60 edges
7. `ScanMetadata` - 55 edges
8. `simd` - 54 edges
9. `SceneTopologyGraph` - 53 edges
10. `PlanarObjectSummary` - 46 edges

## Surprising Connections (you probably didn't know these)
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `1. Workflow-Ordered Module Map` --references--> `BIMBulkEditEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMBulkEditEngine.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `BIMBulkEditEngine`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMBulkEditEngine.swift
- `1. Workflow-Ordered Module Map` --references--> `StructuralIntersectionEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/StructuralIntersectionEngine.swift
- `1. Workflow-Ordered Module Map` --references--> `SpatialRelationshipEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialRelationshipEngine.swift

## Import Cycles
- None detected.

## Communities (78 total, 16 thin omitted)

### Community 0 - "StructuralEdge3D"
Cohesion: 0.23
Nodes (8): PointGroup, StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralIntersectionEngine

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.05
Nodes (50): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+42 more)

### Community 2 - ".add"
Cohesion: 0.06
Nodes (24): 3. ISO 10303-21 Unification Contract, RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test, Package Architecture (Acyclic 3-Target DAG), RealityGeometryKernel, Standards Alignment, BIMAssemblyNode (+16 more)

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.07
Nodes (45): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+37 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.06
Nodes (30): ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified, ReferenceBIMElement (+22 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.06
Nodes (35): text, IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription (+27 more)

### Community 6 - ".classify"
Cohesion: 0.07
Nodes (29): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+21 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.06
Nodes (33): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, BIMFilterCriteria, .activeFilterCount (+25 more)

### Community 8 - "Codable"
Cohesion: 0.11
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.07
Nodes (27): planarGroups, MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunKind (+19 more)

### Community 10 - ".generate"
Cohesion: 0.17
Nodes (8): CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth, PlaneTruth

### Community 11 - "Identifiable"
Cohesion: 0.07
Nodes (35): BIMParameterDataType, boolean, .id, integer, length, number, IFCSchemaTarget, .displayTitle (+27 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (35): SemanticClass, beam, ceiling, column, conduit, curtainWall, .defaultExtrusionThicknessMeters, distributionControl (+27 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.14
Nodes (8): SubmapLoopClosureStitcher, Cov3, Surfel, SubmapStitchConfig, SubmapStitchReport, .afterWallRMSmm, .beforeWallRMSmm, PhaseBHygieneAndStitchTests

### Community 15 - "RoomPlanIFCAuthoringEngine"
Cohesion: 0.23
Nodes (6): RoomPlanIFCAuthoringEngine, AlignmentSolution, AlignmentStats, GroupMatch, LocalFrame, ResolvedGeometry

### Community 16 - "SpatialRelationshipKind"
Cohesion: 0.13
Nodes (16): PostCropBIMBoundsPolicy, .id, lockAuthoredIntent, .shortTitle, shrinkToSurvivingInliers, SpatialRelationship, SpatialRelationshipKind, coplanar (+8 more)

### Community 17 - "ConfidenceLevel"
Cohesion: 0.16
Nodes (8): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions

### Community 18 - "Int"
Cohesion: 0.28
Nodes (4): LivePointPatchBatch, VoxelHygieneStats, VoxelInsertContext, VoxelSlotPatch

### Community 19 - "PosedKeyframe"
Cohesion: 0.07
Nodes (17): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp, MeshTextureBaker, DecodedKeyframe, GPUBakeUniforms, GPUKeyframeRecord (+9 more)

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 21 - "Sendable"
Cohesion: 0.08
Nodes (32): ChildAssemblyComponent, ParametricSolid3D, extrudedBox, extrudedCylinder, BulkValueSummary, .isVaries, DistinctValueCount, BIMFilterFacets (+24 more)

### Community 22 - "RoomPlanPriorObject"
Cohesion: 0.11
Nodes (12): RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix, .ifcPredefinedType (+4 more)

### Community 23 - "ReconstructedMesh"
Cohesion: 0.13
Nodes (9): MeshVertex, .normal, .position, .uv, ReconstructedMesh, .classifiedTriangleCount, .isEmpty, .triangleCount (+1 more)

### Community 24 - "Foundation"
Cohesion: 0.06
Nodes (20): CoreGraphics, CoreML, Foundation, ImageIO, Metal, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia (+12 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 26 - "ScanStorageError"
Cohesion: 0.16
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 27 - "String"
Cohesion: 0.24
Nodes (6): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.16
Nodes (4): AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.17
Nodes (10): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+2 more)

### Community 31 - "IFCBIMProfile"
Cohesion: 0.14
Nodes (6): BuildContext, IFCGlobalID, JobsiteMetadata, .locationSummary, BIMBulkEditAndReadinessTests, IFCBIMWallSelectionTests

### Community 32 - "VoxelAccumulator"
Cohesion: 0.18
Nodes (7): VoxelAccumulator, .averageNormal, .hygieneState, VoxelHygieneState, confirmed, converged, tentative

### Community 33 - "ExportFormat"
Cohesion: 0.09
Nodes (21): CryptoKit, ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc (+13 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.20
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.07
Nodes (30): RevitWallAssemblyPreset, acousticDemisingSTC55, chaseWallDouble12, cipConcrete12, cipConcrete8, cmu12, cmu4, cmu6 (+22 more)

### Community 37 - ".picklist"
Cohesion: 0.17
Nodes (6): IFCStandardValueRegistry, IFCValueContext, StandardizedPicklistGroups, .allValues, .isEmpty, IFCStandardValueRegistryTests

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "CaptureProfile"
Cohesion: 0.12
Nodes (16): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+8 more)

### Community 40 - "BoundingBox3D"
Cohesion: 0.05
Nodes (38): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size, PlanarObjectSummary, .normal (+30 more)

### Community 42 - "SpatialVoxelGrid"
Cohesion: 0.25
Nodes (3): SpatialVoxelGrid, .count, VoxelKey

### Community 45 - "IFCSchemaTemplate"
Cohesion: 0.26
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 46 - "CustomAssemblyArchetype"
Cohesion: 0.26
Nodes (3): CustomAssemblyArchetype, .objectTypeLabel, CustomFieldVocabularyLibrary

### Community 47 - "DistinctValueCount"
Cohesion: 0.18
Nodes (8): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, BulkFieldEdit, .isEdited, set, unchanged, .value

### Community 51 - "ScanMetadata"
Cohesion: 0.18
Nodes (9): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, CaptureQualitySummary, .isEnvelopePlusMEP, .isRoomPlanEnvelopeOnly, ScanMetadata (+1 more)

### Community 52 - "1. Workflow-Ordered Module Map"
Cohesion: 0.27
Nodes (4): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, WKT2ValidationResult, WKT2Validator

### Community 53 - "Measurement3D"
Cohesion: 0.24
Nodes (5): Measurement3D, .distanceMeters, .end, .midpoint, .start

### Community 54 - "RevitWallLocationLine"
Cohesion: 0.25
Nodes (8): RevitWallLocationLine, coreCenterline, coreFaceExterior, coreFaceInterior, finishFaceExterior, finishFaceInterior, .id, wallCenterline

### Community 55 - "SyntheticRoomPreset"
Cohesion: 0.33
Nodes (6): SyntheticRoomPreset, commercialStressSuite, .id, mechanicalRoom, officeCorner, studioRoom

### Community 56 - "IFCBIMProfile"
Cohesion: 0.13
Nodes (21): BIMMissingDataHint, CustomBIMParameter, IFCBIMProfile, IFCElementStatus, demolish, existing, .id, new (+13 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.25
Nodes (4): SpatialReferenceSystem, .isAligned, .shortBadge, WKT2SpatialReferenceTests

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.25
Nodes (8): LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40, loGeoRef50, .shortCode

### Community 60 - "IFCStandardFieldKind"
Cohesion: 0.11
Nodes (19): IFCStandardFieldKind, acousticRating, building, familyName, fireRating, mepMaterial, mepSystemClassification, mepTypeSchedule (+11 more)

### Community 62 - ".analyze"
Cohesion: 0.24
Nodes (5): AutoCleanupConfig, AutoCleanupReport, .keptPointCount, .totalRemovedCount, IntegrityAutoCleaner

### Community 65 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 66 - "SurveyControlPoint"
Cohesion: 0.24
Nodes (6): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult, SurveyControlPoint, .localARKit, .localZUpMeters

### Community 68 - "WallOpening3D"
Cohesion: 0.21
Nodes (5): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters, PackageInput

### Community 69 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 71 - "PointVertex"
Cohesion: 0.29
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 72 - "2. Clean-Room MIT `geomapi` Integration Roadmap"
Cohesion: 0.50
Nodes (4): 2. Clean-Room MIT `geomapi` Integration Roadmap, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`)

### Community 73 - ".export"
Cohesion: 0.19
Nodes (3): OBJExporter, XYZCSVExporter, Phase4ExporterTests

### Community 83 - ".build"
Cohesion: 0.23
Nodes (4): ScanUploadManifest, ScanUploadPackage, .totalByteCount, UploadArtifactManifest

## Knowledge Gaps
- **532 isolated node(s):** `.isVaries`, `unchanged`, `set`, `.isEdited`, `.value` (+527 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 667 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `StructuralEdge3D`, `PlanarSelectionModel`, `.add`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `Codable`, `MEPRunPrimitive3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `RoomPlanIFCAuthoringEngine`, `ConfidenceLevel`, `Int`, `PosedKeyframe`, `.align`, `Sendable`, `RoomPlanPriorObject`, `ReconstructedMesh`, `Foundation`, `ScanStorageError`, `AdaptiveCoarseningConfig`, `VoxelAccumulator`, `ExportFormat`, `RoomPlanLiDARRebindResult`, `BoundingBox3D`, `ScanBundleStore`, `SpatialVoxelGrid`, `Data`, `1. Workflow-Ordered Module Map`, `IFCBIMProfile`, `SpatialReferenceSystem`, `.analyze`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`, `.encode`, `WallOpening3D`, `.encode`, `.export`, `USDZExporter`, `.build`?**
  _High betweenness centrality (0.150) - this node is a cross-community bridge._
- **Are the 30 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 30 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.isVaries`, `unchanged`, `set` to the rest of the system?**
  _532 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05 - nodes in this community are weakly interconnected._
- **Why does `ScanMetadata` connect `ScanMetadata` to `StructuralEdge3D`, `PlanarSelectionModel`, `.add`, `ReferenceBIMElement`, `PointCloudImportError`, `Codable`, `Identifiable`, `Sendable`, `String`, `IFCBIMProfile`, `ExportFormat`, `CodingKeys`, `BoundingBox3D`, `ScanBundleStore`, `1. Workflow-Ordered Module Map`, `IFCBIMProfile`, `SpatialReferenceSystem`, `.encode`, `WallOpening3D`, `.export`, `USDZExporter`, `MeshExportPayload`, `.build`?**
  _High betweenness centrality (0.056) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `.add` be split into smaller, more focused modules?**
  _Cohesion score 0.05906357388316151 - nodes in this community are weakly interconnected._