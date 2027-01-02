# Graph Report - RealityGeometryKernel  (2027-01-01)

## Corpus Check
- 84 files · ~115,743 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 2070 nodes · 6436 edges · 79 communities (63 shown, 16 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 465 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `43da6af3`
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
- RoomPlanPriorObject
- IFCConstraintKind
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
- AppleMeshClass
- Float
- ScanBundleStore
- SpatialVoxelGrid
- ScanBundleLayout
- .testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos
- IFCConstraintProposal
- BoundingBox3D
- DistinctValueCount
- Codable
- .testBinaryPointIOAndScanBundleStoreRoundTripHeadless
- .buildIFCShell
- ScanMetadata
- PlanarObjectSummary
- Measurement3D
- VoxelKey
- IFCBIMWallSelectionTests
- String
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
- PickHit
- PointVertex
- .export
- IFCTemplateImportError
- USDZExporter
- MeshExportPayload
- IFCInferredRelationship
- SpatialPrimitiveKind
- BIMParameterDataType
- .build

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 145 edges
2. `SemanticClass` - 113 edges
3. `ScanBundleStore` - 96 edges
4. `IFCBIMProfile` - 68 edges
5. `PointGroup` - 68 edges
6. `BoundingBox3D` - 60 edges
7. `ScanMetadata` - 55 edges
8. `simd` - 54 edges
9. `SceneTopologyGraph` - 53 edges
10. `PlanarObjectSummary` - 46 edges

## Surprising Connections (you probably didn't know these)
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `1. Workflow-Ordered Module Map` --references--> `StructuralIntersectionEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/StructuralIntersectionEngine.swift
- `1. Workflow-Ordered Module Map` --references--> `SpatialRelationshipEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialRelationshipEngine.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `SpatialRelationshipEngine`  [INFERRED]
  README.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialRelationshipEngine.swift

## Import Cycles
- None detected.

## Communities (79 total, 16 thin omitted)

### Community 0 - "StructuralEdge3D"
Cohesion: 0.15
Nodes (13): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown (+5 more)

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.05
Nodes (50): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+42 more)

### Community 2 - ".add"
Cohesion: 0.08
Nodes (15): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, LocalPlacement3D, .axisY, .axisZ, .origin, .refDirectionX (+7 more)

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.08
Nodes (35): SceneTopologyGraph, GlobalDatums, Moments3D, .centroid, PatchPair, SegmentationResult, .summary, VoxelCell (+27 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.08
Nodes (24): ElementAccuracyQA, .id, ReferenceBIMElement, .allVertices, .surfaceAreaSqMeters, .triangleCount, .vertexCount, ReferenceBIMModel (+16 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.09
Nodes (24): text, allCaptures(), E57Importer, firstCapture(), LASImporter, PointCloudImportResult, PTSImporter, RCPManifestParser (+16 more)

### Community 6 - ".classify"
Cohesion: 0.06
Nodes (35): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+27 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.06
Nodes (34): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+26 more)

### Community 8 - "Codable"
Cohesion: 0.10
Nodes (31): ChildAssemblyComponent, BIMFilterFacets, BIMMissingDataHint, CustomBIMParameter, EntityMapping, QtoWallBaseQuantities, PatchVisualSignature, SpatialRelationship (+23 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.11
Nodes (18): MEPBank3D, MEPPrimitiveEngine, MEPRunKind, cylinder, .id, rectangularDuct, .title, MEPRunPrimitive3D (+10 more)

### Community 10 - ".generate"
Cohesion: 0.17
Nodes (8): CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth, PlaneTruth

### Community 11 - "Identifiable"
Cohesion: 0.10
Nodes (19): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3, IFCSchemaCatalogValidation, .isSchemaCompliant (+11 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (40): IFCSchemaTemplate, IFCSchemaTemplateImporter, SPFStatement, IFCTemplateClassRule, IFCTemplatePropertyRule, SemanticClass, beam, ceiling (+32 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.07
Nodes (24): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+16 more)

### Community 15 - "RoomPlanIFCAuthoringEngine"
Cohesion: 0.23
Nodes (6): RoomPlanIFCAuthoringEngine, AlignmentSolution, AlignmentStats, GroupMatch, LocalFrame, ResolvedGeometry

### Community 16 - "SpatialRelationshipKind"
Cohesion: 0.20
Nodes (10): SpatialRelationshipKind, coplanar, hostedIn, meetsAtCorner, meetsAtEdge, memberOfBank, orthogonal, parallel (+2 more)

### Community 17 - "ConfidenceLevel"
Cohesion: 0.16
Nodes (8): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions

### Community 18 - "Int"
Cohesion: 0.28
Nodes (4): LivePointPatchBatch, VoxelHygieneStats, VoxelInsertContext, VoxelSlotPatch

### Community 19 - "PosedKeyframe"
Cohesion: 0.06
Nodes (20): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp, BinaryMeshIO, MeshVertex, .normal, .position (+12 more)

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 22 - "RoomPlanPriorObject"
Cohesion: 0.12
Nodes (10): RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix, .ifcPredefinedType (+2 more)

### Community 23 - "IFCConstraintKind"
Cohesion: 0.20
Nodes (9): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb, IFCConstraintStatus, preservedVariance (+1 more)

### Community 24 - "Foundation"
Cohesion: 0.06
Nodes (29): CoreGraphics, CoreML, 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification (+21 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 26 - "ScanStorageError"
Cohesion: 0.14
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 27 - "String"
Cohesion: 0.12
Nodes (10): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter, CaptureQualitySummary, .isEnvelopePlusMEP (+2 more)

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.16
Nodes (4): AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.17
Nodes (10): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+2 more)

### Community 31 - "IFCBIMProfile"
Cohesion: 0.18
Nodes (7): IFCBIMProfile, BuildContext, IFCOpeningParameters, .revitObjectType, JobsiteMetadata, .locationSummary, BIMBulkEditAndReadinessTests

### Community 32 - "VoxelAccumulator"
Cohesion: 0.18
Nodes (7): VoxelAccumulator, .averageNormal, .hygieneState, VoxelHygieneState, confirmed, converged, tentative

### Community 33 - "ExportFormat"
Cohesion: 0.10
Nodes (20): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+12 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.20
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.12
Nodes (16): RevitWallAssemblyPreset, cipConcrete8, cmu8, exteriorInsulated10, .familyName, .fireRating, generic6, .id (+8 more)

### Community 37 - ".picklist"
Cohesion: 0.19
Nodes (6): IFCStandardValueRegistry, IFCValueContext, StandardizedPicklistGroups, .allValues, .isEmpty, IFCStandardValueRegistryTests

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "AppleMeshClass"
Cohesion: 0.17
Nodes (11): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+3 more)

### Community 44 - ".testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos"
Cohesion: 0.24
Nodes (3): MetricOrthophotoConfig, MetricOrthophotoEngine, MetricOrthophotoResult

### Community 45 - "IFCConstraintProposal"
Cohesion: 0.18
Nodes (7): IFCConstraintProposal, .defaultAccepted, .rmsDeltaMeters, IFCRegularizationReport, .varianceCount, .verifiedCount, PhaseEConstraintAndCatalogTests

### Community 46 - "BoundingBox3D"
Cohesion: 0.29
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 47 - "DistinctValueCount"
Cohesion: 0.13
Nodes (11): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, BulkFieldEdit, .isEdited, set, unchanged, .value (+3 more)

### Community 48 - "Codable"
Cohesion: 0.29
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 51 - "ScanMetadata"
Cohesion: 0.12
Nodes (7): BIMExportContext, ScanToBIMQAReport, ScanMetadata, IFCandSTEPExporterTests, Phase1CoreTests, PhaseDAndFieldPhaseCTests, ScanBundleStorageTests

### Community 52 - "PlanarObjectSummary"
Cohesion: 0.29
Nodes (3): PlanarObjectSummary, .normal, .origin

### Community 53 - "Measurement3D"
Cohesion: 0.23
Nodes (5): Measurement3D, .distanceMeters, .end, .midpoint, .start

### Community 56 - "String"
Cohesion: 0.07
Nodes (39): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSAutomationReadiness (+31 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.19
Nodes (7): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult, SpatialReferenceSystem, .isAligned, .shortBadge, WKT2SpatialReferenceTests

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.17
Nodes (11): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40 (+3 more)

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
Cohesion: 0.23
Nodes (4): SurveyControlPoint, .localARKit, .localZUpMeters, WKT2ValidationResult

### Community 68 - "WallOpening3D"
Cohesion: 0.31
Nodes (4): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters

### Community 69 - "IFCWallPredefinedType"
Cohesion: 0.09
Nodes (22): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+14 more)

### Community 70 - "PickHit"
Cohesion: 0.27
Nodes (4): BIMHitTestScene, .isEmpty, PickHit, RaycastPicker

### Community 71 - "PointVertex"
Cohesion: 0.23
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 73 - ".export"
Cohesion: 0.19
Nodes (3): OBJExporter, XYZCSVExporter, Phase4ExporterTests

### Community 74 - "IFCTemplateImportError"
Cohesion: 0.14
Nodes (15): IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription, noEnabledControlPoints (+7 more)

### Community 78 - "IFCInferredRelationship"
Cohesion: 0.21
Nodes (10): IFCCornerQualification, anticipatedOccluded, observedTight, softOrDrifted, IFCInferredRelationship, IFCRelationshipKind, relConnectsElements, relConnectsPathElements (+2 more)

### Community 79 - "SpatialPrimitiveKind"
Cohesion: 0.16
Nodes (11): PointGroup, SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening (+3 more)

### Community 81 - "BIMParameterDataType"
Cohesion: 0.29
Nodes (6): BIMParameterDataType, boolean, .id, integer, length, number

### Community 83 - ".build"
Cohesion: 0.18
Nodes (6): CryptoKit, ScanUploadManifest, ScanUploadPackage, PackageInput, .totalByteCount, UploadArtifactManifest

## Knowledge Gaps
- **517 isolated node(s):** `.position`, `.end`, `.lengthMeters`, `.start`, `ceilingWallCrown` (+512 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 651 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `Codable`, `MEPRunPrimitive3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `RoomPlanIFCAuthoringEngine`, `ConfidenceLevel`, `Int`, `PosedKeyframe`, `.align`, `URL`, `Foundation`, `ScanStorageError`, `AdaptiveCoarseningConfig`, `VoxelAccumulator`, `ExportFormat`, `RoomPlanLiDARRebindResult`, `Float`, `ScanBundleStore`, `SpatialVoxelGrid`, `.testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos`, `IFCConstraintProposal`, `Codable`, `.buildIFCShell`, `ScanMetadata`, `PlanarObjectSummary`, `VoxelKey`, `SpatialReferenceSystem`, `LoGeoRefLevel`, `ScanThumbnailProviderRegistry`, `.analyze`, `.encode`, `WallOpening3D`, `PickHit`, `.export`, `USDZExporter`, `.build`?**
  _High betweenness centrality (0.140) - this node is a cross-community bridge._
- **Are the 30 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 30 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.position`, `.end`, `.lengthMeters` to the rest of the system?**
  _517 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.051893408134642355 - nodes in this community are weakly interconnected._
- **Why does `ScanBundleStore` connect `ScanBundleStore` to `Codable`, `URL`, `ScanStorageError`, `UUID`, `ScanBundleLayout`, `.testBinaryPointIOAndScanBundleStoreRoundTripHeadless`, `ScanThumbnailProviderRegistry`?**
  _High betweenness centrality (0.068) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `.add` be split into smaller, more focused modules?**
  _Cohesion score 0.0786056049213944 - nodes in this community are weakly interconnected._