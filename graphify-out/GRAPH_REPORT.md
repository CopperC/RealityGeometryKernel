# Graph Report - RealityGeometryKernel  (2027-01-01)

## Corpus Check
- 86 files · ~121,645 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 2135 nodes · 6648 edges · 83 communities (68 shown, 15 thin omitted)
- Extraction: 92% EXTRACTED · 8% INFERRED · 0% AMBIGUOUS · INFERRED: 505 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `1e043bad`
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
- Penetration3D
- .generate
- Identifiable
- ReferenceIFCGeometryParser
- SemanticClass
- SubmapLoopClosureStitcher
- CaptureProfile
- SpatialRelationshipKind
- ConfidenceLevel
- Int
- .bakeTextureAtlas
- .align
- Sendable
- PointGroup
- ReconstructedMesh
- Foundation
- CRSPreset
- ScanStorageError
- String
- AdaptiveCoarseningConfig
- AECTrade
- .makeUnifiedExportContext
- VoxelHygieneState
- ExportFormat
- IFC4FactoryContainer
- RevitWallAssemblyPreset
- BIMFilterCriteria
- .picklist
- CodingKeys
- OrientedBoundingBox3D
- IFCConstraintProposal
- ScanBundleStore
- SpatialVoxelGrid
- ScanBundleLayout
- ElementCoverageStatus
- CustomAssemblyArchetype
- IFCBIMProfile
- 1. Workflow-Ordered Module Map
- Measurement3D
- Identifiable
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
- IFCWallPredefinedType
- PointVertex
- .export
- MEPRunKind
- USDZExporter
- BIMHitTestScene
- MeshExportPayload
- Float
- .testRealCuPhoneScanEndToEndPressureSuite
- .export
- .build
- ScanMetadata
- BoundingBox3D
- IFCConstraintProposal
- PosedKeyframe
- AppleMeshClass
- PlanarObjectSummary
- Double
- KernelSmokeAndContractTests

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 145 edges
2. `SemanticClass` - 116 edges
3. `ScanBundleStore` - 96 edges
4. `PointGroup` - 77 edges
5. `IFCBIMProfile` - 69 edges
6. `BoundingBox3D` - 61 edges
7. `ScanMetadata` - 56 edges
8. `simd` - 54 edges
9. `SceneTopologyGraph` - 53 edges
10. `RoomPlanPriorObject` - 52 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `3. ISO 10303-21 Unification Contract` --references--> `BIMAssemblyTree`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `3. ISO 10303-21 Unification Contract` --references--> `BIMAssemblyTreeBuilder`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `WallOpeningDetector`  [INFERRED]
  README.md → Sources/RealityGeometryCore/04_TopologyAndModeling/WallOpeningDetector.swift

## Import Cycles
- None detected.

## Communities (83 total, 15 thin omitted)

### Community 0 - "StructuralEdge3D"
Cohesion: 0.16
Nodes (11): StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown, floorWallBase, generalIntersection (+3 more)

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.05
Nodes (50): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+42 more)

### Community 2 - ".add"
Cohesion: 0.08
Nodes (15): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, LocalPlacement3D, .axisY, .axisZ, .origin, .refDirectionX (+7 more)

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.08
Nodes (36): SceneTopologyGraph, GlobalDatums, Moments3D, .centroid, PatchPair, SegmentationResult, .summary, VoxelCell (+28 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.06
Nodes (29): ElementAccuracyQA, .id, ReferenceBIMElement, .allVertices, .surfaceAreaSqMeters, .triangleCount, .vertexCount, ReferenceBIMModel (+21 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.06
Nodes (35): text, IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription (+27 more)

### Community 6 - ".classify"
Cohesion: 0.07
Nodes (28): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+20 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.12
Nodes (16): BIMEditableElement, .displayName, group, .id, mepRun, opening, penetration, .semanticClass (+8 more)

### Community 8 - "Codable"
Cohesion: 0.11
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "Penetration3D"
Cohesion: 0.12
Nodes (17): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunPrimitive3D, .axis (+9 more)

### Community 10 - ".generate"
Cohesion: 0.17
Nodes (8): CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth, PlaneTruth

### Community 11 - "Identifiable"
Cohesion: 0.11
Nodes (15): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3, IFCSchemaCatalogValidation, .isSchemaCompliant (+7 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.05
Nodes (40): IFCSchemaTemplate, IFCSchemaTemplateImporter, SPFStatement, IFCTemplateClassRule, IFCTemplatePropertyRule, SemanticClass, beam, ceiling (+32 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.14
Nodes (8): SubmapLoopClosureStitcher, Cov3, Surfel, SubmapStitchConfig, SubmapStitchReport, .afterWallRMSmm, .beforeWallRMSmm, PhaseBHygieneAndStitchTests

### Community 15 - "CaptureProfile"
Cohesion: 0.12
Nodes (16): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+8 more)

### Community 16 - "SpatialRelationshipKind"
Cohesion: 0.10
Nodes (21): SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening, penetration (+13 more)

### Community 17 - "ConfidenceLevel"
Cohesion: 0.13
Nodes (9): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions (+1 more)

### Community 18 - "Int"
Cohesion: 0.28
Nodes (4): LivePointPatchBatch, VoxelHygieneStats, VoxelInsertContext, VoxelSlotPatch

### Community 19 - ".bakeTextureAtlas"
Cohesion: 0.20
Nodes (6): MeshTextureBaker, DecodedKeyframe, GPUBakeUniforms, GPUKeyframeRecord, GPUTriRecord, TextureBakeResult

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 21 - "Sendable"
Cohesion: 0.18
Nodes (8): BulkFieldEdit, .isEdited, set, unchanged, .value, BulkValueSummary, .isVaries, DistinctValueCount

### Community 22 - "PointGroup"
Cohesion: 0.07
Nodes (25): RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix, .ifcPredefinedType (+17 more)

### Community 23 - "ReconstructedMesh"
Cohesion: 0.18
Nodes (8): MeshVertex, .normal, .position, .uv, ReconstructedMesh, .classifiedTriangleCount, .isEmpty, .triangleCount

### Community 24 - "Foundation"
Cohesion: 0.05
Nodes (29): CoreGraphics, CoreML, CryptoKit, 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`) (+21 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 26 - "ScanStorageError"
Cohesion: 0.16
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 27 - "String"
Cohesion: 0.11
Nodes (10): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter, CaptureQualitySummary, .isEnvelopePlusMEP (+2 more)

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.16
Nodes (4): AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "AECTrade"
Cohesion: 0.17
Nodes (10): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+2 more)

### Community 32 - "VoxelHygieneState"
Cohesion: 0.50
Nodes (4): VoxelHygieneState, confirmed, converged, tentative

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.18
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.07
Nodes (30): RevitWallAssemblyPreset, acousticDemisingSTC55, chaseWallDouble12, cipConcrete12, cipConcrete8, cmu12, cmu4, cmu6 (+22 more)

### Community 36 - "BIMFilterCriteria"
Cohesion: 0.10
Nodes (19): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+11 more)

### Community 37 - ".picklist"
Cohesion: 0.20
Nodes (6): IFCStandardValueRegistry, IFCValueContext, StandardizedPicklistGroups, .allValues, .isEmpty, IFCStandardValueRegistryTests

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "OrientedBoundingBox3D"
Cohesion: 0.17
Nodes (7): OrientedBoundingBox3D, .axisU, .axisV, .axisW, .center, .dimensions, .halfExtents

### Community 40 - "IFCConstraintProposal"
Cohesion: 0.11
Nodes (19): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb, IFCConstraintStatus, preservedVariance (+11 more)

### Community 42 - "SpatialVoxelGrid"
Cohesion: 0.20
Nodes (5): SpatialVoxelGrid, .count, VoxelAccumulator, .averageNormal, .hygieneState

### Community 44 - "ElementCoverageStatus"
Cohesion: 0.40
Nodes (5): ElementCoverageStatus, missing, occluded, outOfTolerance, verified

### Community 46 - "CustomAssemblyArchetype"
Cohesion: 0.22
Nodes (4): CustomAssemblyArchetype, .objectTypeLabel, CustomFieldVocabularyLibrary, CustomBIMArchetypeTests

### Community 47 - "IFCBIMProfile"
Cohesion: 0.13
Nodes (8): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile, BuildContext, JobsiteMetadata, .locationSummary, BIMBulkEditAndReadinessTests

### Community 52 - "1. Workflow-Ordered Module Map"
Cohesion: 0.33
Nodes (5): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, WKT2Validator, WallOpeningDetector, SyntheticRoomGenerator

### Community 53 - "Measurement3D"
Cohesion: 0.23
Nodes (5): Measurement3D, .distanceMeters, .end, .midpoint, .start

### Community 55 - "Identifiable"
Cohesion: 0.05
Nodes (38): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, BIMParameterDataType (+30 more)

### Community 56 - "IFCBIMProfile"
Cohesion: 0.10
Nodes (38): ChildAssemblyComponent, APSAutomationReadiness, APSInfillStatus, .displayTitle, draft, fieldVerifiedReady, .id, needsOfficeInfill (+30 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.22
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
Nodes (4): SurveyControlPoint, .localARKit, .localZUpMeters, WKT2ValidationResult

### Community 69 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 71 - "PointVertex"
Cohesion: 0.23
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 74 - "MEPRunKind"
Cohesion: 0.40
Nodes (5): MEPRunKind, cylinder, .id, rectangularDuct, .title

### Community 76 - "BIMHitTestScene"
Cohesion: 0.27
Nodes (4): BIMHitTestScene, .isEmpty, PickHit, RaycastPicker

### Community 81 - ".testRealCuPhoneScanEndToEndPressureSuite"
Cohesion: 0.29
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 82 - ".export"
Cohesion: 0.25
Nodes (4): ExportResult, .formattedSize, PointCloudExportService, Phase4ExporterTests

### Community 83 - ".build"
Cohesion: 0.20
Nodes (5): ScanUploadManifest, ScanUploadPackage, PackageInput, .totalByteCount, UploadArtifactManifest

### Community 84 - "ScanMetadata"
Cohesion: 0.33
Nodes (3): BIMExportContext, ScanMetadata, ScanBundleStorageTests

### Community 85 - "BoundingBox3D"
Cohesion: 0.25
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 86 - "IFCConstraintProposal"
Cohesion: 0.21
Nodes (7): IFCConstraintProposal, .defaultAccepted, .rmsDeltaMeters, IFCRegularizationReport, .varianceCount, .verifiedCount, PhaseEConstraintAndCatalogTests

### Community 87 - "PosedKeyframe"
Cohesion: 0.27
Nodes (4): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp

### Community 88 - "AppleMeshClass"
Cohesion: 0.17
Nodes (11): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+3 more)

### Community 89 - "PlanarObjectSummary"
Cohesion: 0.21
Nodes (4): PlanarObjectSummary, .normal, .origin, IFCBIMWallSelectionTests

### Community 94 - "Double"
Cohesion: 0.52
Nodes (3): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult

## Knowledge Gaps
- **536 isolated node(s):** `.origin`, `.axisZ`, `.refDirectionX`, `.axisY`, `extrudedBox` (+531 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 673 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **15 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `Penetration3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `ConfidenceLevel`, `Int`, `.align`, `PointGroup`, `Foundation`, `ScanStorageError`, `AdaptiveCoarseningConfig`, `.makeUnifiedExportContext`, `ScanBundleStore`, `SpatialVoxelGrid`, `Data`, `1. Workflow-Ordered Module Map`, `IFCBIMProfile`, `SpatialReferenceSystem`, `.analyze`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`, `.encode`, `.export`, `USDZExporter`, `BIMHitTestScene`, `Float`, `.testRealCuPhoneScanEndToEndPressureSuite`, `.export`, `.build`, `ScanMetadata`, `IFCConstraintProposal`, `PlanarObjectSummary`, `KernelSmokeAndContractTests`?**
  _High betweenness centrality (0.128) - this node is a cross-community bridge._
- **Are the 30 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 30 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.origin`, `.axisZ`, `.refDirectionX` to the rest of the system?**
  _536 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.051893408134642355 - nodes in this community are weakly interconnected._
- **Why does `ScanBundleStore` connect `ScanBundleStore` to `SemanticClass`, `UUID`, `ScanBundleLayout`, `.testBinaryPointIOAndScanBundleStoreRoundTripHeadless`, `Data`, `IFCBIMProfile`, `ScanThumbnailProviderRegistry`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`?**
  _High betweenness centrality (0.099) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `.add` be split into smaller, more focused modules?**
  _Cohesion score 0.07659850697825381 - nodes in this community are weakly interconnected._