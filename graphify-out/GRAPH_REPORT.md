# Graph Report - RealityGeometryKernel  (2027-01-01)

## Corpus Check
- 83 files · ~111,357 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 2030 nodes · 6246 edges · 85 communities (71 shown, 14 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 455 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `b0f5a0af`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- BoundingBox3D
- PlanarSelectionModel
- .add
- SceneTopologyGraph
- ReferenceBIMElement
- PointCloudImportError
- .classify
- BIMFilterCriteria
- Codable
- MEPRunPrimitive3D
- .generate
- Identifiable
- ReferenceIFCGeometryParser
- SemanticClass
- SubmapLoopClosureStitcher
- 1. Workflow-Ordered Module Map
- PointGroup
- LocalPlacement3D
- RealityGeometryCore
- PosedKeyframe
- .align
- URL
- RoomPlanPriorObject
- IFCConstraintProposal
- Package Architecture (Acyclic 3-Target DAG)
- CRSPreset
- String
- String
- UUID
- AdaptiveCoarseningConfig
- CaseIterable
- Codable
- SpatialRelationshipEngine
- ExportFormat
- IFC4FactoryContainer
- RevitWallAssemblyPreset
- Foundation
- .picklist
- CodingKeys
- Identifiable
- Float
- .saveNewScan
- ReconstructedMesh
- ScanBundleLayout
- .testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos
- IFCBIMProfile
- IFCSchemaTarget
- DistinctValueCount
- Codable
- .testBinaryPointIOAndScanBundleStoreRoundTripHeadless
- APSAuthoringIntent
- ScanMetadata
- PlanarObjectSummary
- Measurement3D
- ScanMetadata
- BulkEditableBIMItem
- String
- 1. Workflow-Ordered Module Map
- SpatialReferenceSystem
- LoGeoRefLevel
- IFCStandardFieldKind
- ScanThumbnailProviderRegistry
- .analyze
- RevitWallLocationLine
- .encode
- .swiftlint.yml
- SurveyControlPoint
- Package.swift
- WallOpening3D
- IFCWallPredefinedType
- PickHit
- PointVertex
- .fitPlane
- .export
- IFCTemplateImportError
- USDZExporter
- BIMEditableElement
- ExportResult
- IFCInferredRelationship
- SpatialPrimitiveKind
- PlanarConfidenceRating
- BIMParameterDataType
- .build
- MeshTextureBaker.swift

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 136 edges
2. `SemanticClass` - 111 edges
3. `ScanBundleStore` - 96 edges
4. `IFCBIMProfile` - 68 edges
5. `PointGroup` - 58 edges
6. `BoundingBox3D` - 57 edges
7. `ScanMetadata` - 55 edges
8. `simd` - 53 edges
9. `SceneTopologyGraph` - 53 edges
10. `PlanarObjectSummary` - 46 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `1. Workflow-Ordered Module Map` --references--> `BIMBulkEditEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMBulkEditEngine.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `BIMBulkEditEngine`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMBulkEditEngine.swift
- `1. Workflow-Ordered Module Map` --references--> `ScanMetadata`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/ScanMetadata.swift

## Import Cycles
- None detected.

## Communities (85 total, 14 thin omitted)

### Community 0 - "BoundingBox3D"
Cohesion: 0.06
Nodes (29): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size, ConfidenceLevel, high (+21 more)

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.06
Nodes (34): InvertScope, .id, wholeScan, withinParentBounds, PlanarPickMode, .description, fivePoint, .id (+26 more)

### Community 2 - ".add"
Cohesion: 0.14
Nodes (4): IFC4Builder, STEPAP242Builder, STEPFileWriter, STEPHeaderInfo

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.07
Nodes (45): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+37 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.07
Nodes (29): ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified, ReferenceBIMElement (+21 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.09
Nodes (24): text, allCaptures(), E57Importer, firstCapture(), LASImporter, PointCloudImportResult, PTSImporter, RCPManifestParser (+16 more)

### Community 6 - ".classify"
Cohesion: 0.07
Nodes (30): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+22 more)

### Community 7 - "BIMFilterCriteria"
Cohesion: 0.10
Nodes (16): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, BIMFilterCriteria, .activeFilterCount (+8 more)

### Community 8 - "Codable"
Cohesion: 0.11
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.11
Nodes (18): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunKind, cylinder (+10 more)

### Community 10 - ".generate"
Cohesion: 0.17
Nodes (8): CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth, PlaneTruth

### Community 11 - "Identifiable"
Cohesion: 0.17
Nodes (11): IFCSchemaCatalogValidation, .isSchemaCompliant, IFCStandardEntityRecord, .id, IFCStandardPredefinedType, .id, IFCStandardPropertyRecord, .id (+3 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (35): SemanticClass, beam, ceiling, column, conduit, curtainWall, .defaultExtrusionThicknessMeters, distributionControl (+27 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.07
Nodes (24): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+16 more)

### Community 16 - "PointGroup"
Cohesion: 0.11
Nodes (18): planarGroups, PointGroup, PostCropBIMBoundsPolicy, .id, lockAuthoredIntent, .shortTitle, shrinkToSurvivingInliers, SpatialRelationship (+10 more)

### Community 17 - "LocalPlacement3D"
Cohesion: 0.14
Nodes (13): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, ChildAssemblyComponent, LocalPlacement3D, .axisY, .axisZ, .origin (+5 more)

### Community 18 - "RealityGeometryCore"
Cohesion: 0.28
Nodes (4): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, XCTest

### Community 19 - "PosedKeyframe"
Cohesion: 0.12
Nodes (10): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp, MeshTextureBaker, DecodedKeyframe, GPUBakeUniforms, GPUKeyframeRecord (+2 more)

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 22 - "RoomPlanPriorObject"
Cohesion: 0.11
Nodes (12): RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix, .ifcPredefinedType (+4 more)

### Community 23 - "IFCConstraintProposal"
Cohesion: 0.15
Nodes (15): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb, IFCConstraintProposal, .defaultAccepted (+7 more)

### Community 24 - "Package Architecture (Acyclic 3-Target DAG)"
Cohesion: 0.08
Nodes (15): 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test (+7 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 27 - "String"
Cohesion: 0.23
Nodes (7): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter, .dimensionsSummary

### Community 28 - "UUID"
Cohesion: 0.11
Nodes (3): ScanBundleStore, .rootDirectory, ScanUploadPackage

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.17
Nodes (5): AdaptiveCoarseningConfig, AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.12
Nodes (16): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+8 more)

### Community 31 - "Codable"
Cohesion: 0.15
Nodes (10): CustomBIMParameter, BuildContext, FormaProjectContext, JobsiteMetadata, .locationSummary, Penetration3D, .hostNormal, .persistenceKey (+2 more)

### Community 32 - "SpatialRelationshipEngine"
Cohesion: 0.24
Nodes (6): SpatialRelationshipEngine, CellMoments3D, CellSlabBounds, PlanarCell2D, PlanarCellClassification, PlanarGridData

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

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

### Community 39 - "Identifiable"
Cohesion: 0.27
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 41 - ".saveNewScan"
Cohesion: 0.09
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 42 - "ReconstructedMesh"
Cohesion: 0.06
Nodes (24): BinaryMeshIO, MeshVertex, .normal, .position, .uv, ReconstructedMesh, .classifiedTriangleCount, .isEmpty (+16 more)

### Community 44 - ".testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos"
Cohesion: 0.19
Nodes (4): MetricOrthophotoConfig, MetricOrthophotoEngine, MetricOrthophotoResult, PhaseDAndFieldPhaseCTests

### Community 45 - "IFCBIMProfile"
Cohesion: 0.16
Nodes (5): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile, BIMBulkEditAndReadinessTests

### Community 46 - "IFCSchemaTarget"
Cohesion: 0.21
Nodes (8): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3, IFCStandardCatalogStore, .isAvailable

### Community 47 - "DistinctValueCount"
Cohesion: 0.16
Nodes (12): BulkFieldEdit, .isEdited, set, unchanged, .value, BulkValueSummary, .isVaries, DistinctValueCount (+4 more)

### Community 48 - "Codable"
Cohesion: 0.24
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 50 - "APSAuthoringIntent"
Cohesion: 0.13
Nodes (14): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSInfillStatus (+6 more)

### Community 51 - "ScanMetadata"
Cohesion: 0.25
Nodes (4): BIMExportContext, ScanToBIMQAReport, ScanMetadata, ScanBundleStorageTests

### Community 52 - "PlanarObjectSummary"
Cohesion: 0.23
Nodes (4): PlanarObjectSummary, .normal, .origin, PhaseEConstraintAndCatalogTests

### Community 53 - "Measurement3D"
Cohesion: 0.19
Nodes (6): Measurement3D, .distanceMeters, .end, .midpoint, .start, Phase1CoreTests

### Community 54 - "ScanMetadata"
Cohesion: 0.17
Nodes (7): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, CaptureQualitySummary, .isEnvelopePlusMEP, .isRoomPlanEnvelopeOnly

### Community 56 - "String"
Cohesion: 0.13
Nodes (20): BIMMissingDataHint, IFCElementStatus, demolish, existing, .id, new, other, .revitPhaseDefault (+12 more)

### Community 57 - "1. Workflow-Ordered Module Map"
Cohesion: 0.13
Nodes (15): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre (+7 more)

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

### Community 63 - "RevitWallLocationLine"
Cohesion: 0.25
Nodes (8): RevitWallLocationLine, coreCenterline, coreFaceExterior, coreFaceInterior, finishFaceExterior, finishFaceInterior, .id, wallCenterline

### Community 65 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 66 - "SurveyControlPoint"
Cohesion: 0.35
Nodes (3): SurveyControlPoint, .localARKit, .localZUpMeters

### Community 68 - "WallOpening3D"
Cohesion: 0.27
Nodes (5): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters, WallOpeningDetector

### Community 69 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 70 - "PickHit"
Cohesion: 0.27
Nodes (4): BIMHitTestScene, .isEmpty, PickHit, RaycastPicker

### Community 71 - "PointVertex"
Cohesion: 0.22
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 72 - ".fitPlane"
Cohesion: 0.22
Nodes (3): PhaseBStructuralAndOpeningsTests, SceneTopologyGraphTests, SpatialRelationshipEngineTests

### Community 73 - ".export"
Cohesion: 0.19
Nodes (3): OBJExporter, XYZCSVExporter, Phase4ExporterTests

### Community 74 - "IFCTemplateImportError"
Cohesion: 0.18
Nodes (11): IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription, noEnabledControlPoints (+3 more)

### Community 76 - "BIMEditableElement"
Cohesion: 0.12
Nodes (16): BIMEditableElement, .displayName, group, .id, mepRun, opening, penetration, .semanticClass (+8 more)

### Community 77 - "ExportResult"
Cohesion: 0.26
Nodes (5): CryptoKit, ExportResult, .formattedSize, MeshExportPayload, PointCloudExportService

### Community 78 - "IFCInferredRelationship"
Cohesion: 0.21
Nodes (10): IFCCornerQualification, anticipatedOccluded, observedTight, softOrDrifted, IFCInferredRelationship, IFCRelationshipKind, relConnectsElements, relConnectsPathElements (+2 more)

### Community 79 - "SpatialPrimitiveKind"
Cohesion: 0.20
Nodes (10): SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening, penetration (+2 more)

### Community 80 - "PlanarConfidenceRating"
Cohesion: 0.20
Nodes (7): PlanarConfidenceRating, .badgeText, high, .isWarning, medium, notApplicable, warning

### Community 81 - "BIMParameterDataType"
Cohesion: 0.29
Nodes (6): BIMParameterDataType, boolean, .id, integer, length, number

### Community 86 - "MeshTextureBaker.swift"
Cohesion: 0.17
Nodes (7): CoreGraphics, CoreML, ImageIO, Metal, VisionPriorAnalyzer, UniformTypeIdentifiers, Vision

## Knowledge Gaps
- **516 isolated node(s):** `.isVaries`, `unchanged`, `set`, `.isEdited`, `.value` (+511 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 650 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **14 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `BoundingBox3D`, `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `MEPRunPrimitive3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `.align`, `URL`, `RoomPlanPriorObject`, `Package Architecture (Acyclic 3-Target DAG)`, `UUID`, `AdaptiveCoarseningConfig`, `Codable`, `SpatialRelationshipEngine`, `Float`, `.saveNewScan`, `ReconstructedMesh`, `.testCuPhoneScanPhaseCRoundTripAndPhaseDOrthophotos`, `DistinctValueCount`, `Codable`, `ScanMetadata`, `PlanarObjectSummary`, `String`, `1. Workflow-Ordered Module Map`, `SpatialReferenceSystem`, `.analyze`, `.encode`, `WallOpening3D`, `PickHit`, `.fitPlane`, `.export`, `USDZExporter`, `ExportResult`, `PlanarConfidenceRating`, `.build`?**
  _High betweenness centrality (0.109) - this node is a cross-community bridge._
- **Are the 29 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 29 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.isVaries`, `unchanged`, `set` to the rest of the system?**
  _516 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `BoundingBox3D` be split into smaller, more focused modules?**
  _Cohesion score 0.05673076923076923 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `SemanticClass` to `PlanarSelectionModel`, `SceneTopologyGraph`, `PointCloudImportError`, `.classify`, `BIMFilterCriteria`, `MEPRunPrimitive3D`, `.generate`, `Identifiable`, `PointGroup`, `LocalPlacement3D`, `RoomPlanPriorObject`, `Package Architecture (Acyclic 3-Target DAG)`, `String`, `String`, `CaseIterable`, `Codable`, `IFC4FactoryContainer`, `.picklist`, `Identifiable`, `ReconstructedMesh`, `IFCBIMProfile`, `DistinctValueCount`, `PlanarObjectSummary`, `BulkEditableBIMItem`, `SpatialReferenceSystem`, `WallOpening3D`, `.export`, `BIMEditableElement`?**
  _High betweenness centrality (0.070) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.06072874493927125 - nodes in this community are weakly interconnected._