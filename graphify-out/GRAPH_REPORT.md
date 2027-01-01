# Graph Report - RealityGeometryKernel  (2026-12-31)

## Corpus Check
- 80 files · ~105,717 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 1939 nodes · 5970 edges · 81 communities (64 shown, 17 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 428 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `952f7b07`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ConfidenceLevel
- SpatialRelationshipEngine.swift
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
- CaptureProfile
- Foundation
- PosedKeyframe
- .align
- URL
- 2. Clean-Room MIT `geomapi` Integration Roadmap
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
- PlanarSelectionModel
- SpatialVoxelGrid
- CodingKeys
- Identifiable
- IFCGlobalID
- ScanBundleStore
- ReconstructedMesh
- ScanBundleLayout
- ScanStorageError
- Int
- Sendable
- Codable
- IFCTemplateLibraryStore
- .encode
- ExportResult
- BoundingBox3D
- Measurement3D
- ScanMetadata
- Float
- String
- CRSLinearUnit
- SpatialReferenceSystem
- LoGeoRefLevel
- SpatialRelationshipEngine
- ScanThumbnailProviderRegistry
- .analyze
- RevitWallLocationLine
- VoxelAccumulator
- .swiftlint.yml
- SurveyControlPoint
- Package.swift
- WallOpening3D
- SpatialNodeKind
- PlanarConfidenceRating
- PointVertex
- .fitPlane
- .encode
- PlanarPickMode
- .encode
- SyntheticRoomPreset
- .testCRSBundlePersistenceLegacyDecodeAndManifestV16
- VoxelKey
- SceneTopologyGraphTests
- LASExporter

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 129 edges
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
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `1. Workflow-Ordered Module Map` --references--> `PointCloudProcessor`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/02_Hygiene/PointCloudProcessor.swift
- `1. Workflow-Ordered Module Map` --references--> `SpatialRelationshipEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialRelationshipEngine.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `SpatialRelationshipEngine`  [INFERRED]
  README.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialRelationshipEngine.swift
- `1. Workflow-Ordered Module Map` --references--> `CaptureConfiguration`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/CaptureConfiguration.swift

## Import Cycles
- None detected.

## Communities (81 total, 17 thin omitted)

### Community 0 - "ConfidenceLevel"
Cohesion: 0.17
Nodes (8): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions

### Community 1 - "SpatialRelationshipEngine.swift"
Cohesion: 0.10
Nodes (19): InvertScope, .id, wholeScan, withinParentBounds, PlaneLayerVisibility, SelectionPolarity, .id, inner (+11 more)

### Community 2 - "LocalPlacement3D"
Cohesion: 0.06
Nodes (24): 3. ISO 10303-21 Unification Contract, RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test, Package Architecture (Acyclic 3-Target DAG), RealityGeometryKernel, Standards Alignment, BIMAssemblyNode (+16 more)

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.07
Nodes (45): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+37 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.06
Nodes (29): ElementAccuracyQA, .id, ReferenceBIMElement, .allVertices, .surfaceAreaSqMeters, .triangleCount, .vertexCount, ReferenceBIMModel (+21 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.06
Nodes (35): text, IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription (+27 more)

### Community 6 - ".classify"
Cohesion: 0.07
Nodes (29): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+21 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.05
Nodes (36): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+28 more)

### Community 8 - "Codable"
Cohesion: 0.18
Nodes (9): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeRecord, SpatialNodeRelation, alignedTo, derivedFrom, observedBy, projectedFrom (+1 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.09
Nodes (23): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPRunKind, cylinder, .id (+15 more)

### Community 10 - ".generate"
Cohesion: 0.17
Nodes (8): CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth, PlaneTruth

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
Cohesion: 0.14
Nodes (8): SubmapLoopClosureStitcher, Cov3, Surfel, SubmapStitchConfig, SubmapStitchReport, .afterWallRMSmm, .beforeWallRMSmm, PhaseBHygieneAndStitchTests

### Community 15 - "1. Workflow-Ordered Module Map"
Cohesion: 0.27
Nodes (4): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, WKT2ValidationResult, WKT2Validator

### Community 16 - "PointGroup"
Cohesion: 0.16
Nodes (11): PointGroup, SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening (+3 more)

### Community 17 - "CaptureProfile"
Cohesion: 0.12
Nodes (16): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+8 more)

### Community 18 - "Foundation"
Cohesion: 0.11
Nodes (10): CoreGraphics, Foundation, ImageIO, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, simd, UniformTypeIdentifiers (+2 more)

### Community 19 - "PosedKeyframe"
Cohesion: 0.12
Nodes (8): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp, MeshTextureBaker, DecodedKeyframe, TextureBakeResult, VisionPriorAnalyzer

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 22 - "2. Clean-Room MIT `geomapi` Integration Roadmap"
Cohesion: 0.50
Nodes (4): 2. Clean-Room MIT `geomapi` Integration Roadmap, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`)

### Community 23 - "IFCConstraintProposal"
Cohesion: 0.07
Nodes (31): PlanarObjectSummary, .normal, .origin, IFCConstraintConfig, IFCConstraintKind, baseTopDatum, collinearCoplanar, level (+23 more)

### Community 24 - "StructuralEdge3D"
Cohesion: 0.17
Nodes (12): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown (+4 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 27 - "String"
Cohesion: 0.24
Nodes (7): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter, .dimensionsSummary

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.16
Nodes (4): AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.17
Nodes (10): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+2 more)

### Community 31 - "IFCBIMProfile"
Cohesion: 0.13
Nodes (6): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile, BuildContext, BIMBulkEditAndReadinessTests

### Community 32 - ".build"
Cohesion: 0.25
Nodes (3): ScanUploadManifest, .totalByteCount, UploadArtifactManifest

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.20
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.07
Nodes (29): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+21 more)

### Community 36 - "PlanarSelectionModel"
Cohesion: 0.14
Nodes (10): PlanarSelectionModel, .activeIndices, .areaSquareMeters, .coreThicknessMeters, .fullThicknessMeters, .heightMeters, .innerZoneIndices, .suggestedClass (+2 more)

### Community 37 - "SpatialVoxelGrid"
Cohesion: 0.27
Nodes (3): SpatialVoxelGrid, .count, VoxelInsertContext

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "Identifiable"
Cohesion: 0.26
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 42 - "ReconstructedMesh"
Cohesion: 0.06
Nodes (20): RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix, .ifcPredefinedType (+12 more)

### Community 44 - "ScanStorageError"
Cohesion: 0.16
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 46 - "Int"
Cohesion: 0.33
Nodes (3): LivePointPatchBatch, VoxelHygieneStats, VoxelSlotPatch

### Community 47 - "Sendable"
Cohesion: 0.08
Nodes (35): ChildAssemblyComponent, ParametricSolid3D, extrudedBox, extrudedCylinder, BulkFieldEdit, .isEdited, set, unchanged (+27 more)

### Community 48 - "Codable"
Cohesion: 0.24
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 51 - "ExportResult"
Cohesion: 0.26
Nodes (5): CryptoKit, ExportResult, .formattedSize, MeshExportPayload, PointCloudExportService

### Community 52 - "BoundingBox3D"
Cohesion: 0.24
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 53 - "Measurement3D"
Cohesion: 0.19
Nodes (6): Measurement3D, .distanceMeters, .end, .midpoint, .start, Phase1CoreTests

### Community 54 - "ScanMetadata"
Cohesion: 0.26
Nodes (6): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, CaptureQualitySummary, ScanMetadata

### Community 56 - "String"
Cohesion: 0.07
Nodes (41): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSAutomationReadiness (+33 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.25
Nodes (4): SpatialReferenceSystem, .isAligned, .shortBadge, WKT2SpatialReferenceTests

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.25
Nodes (8): LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40, loGeoRef50, .shortCode

### Community 60 - "SpatialRelationshipEngine"
Cohesion: 0.41
Nodes (6): SpatialRelationshipEngine, CellMoments3D, CellSlabBounds, PlanarCell2D, PlanarCellClassification, PlanarGridData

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

### Community 66 - "SurveyControlPoint"
Cohesion: 0.25
Nodes (6): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult, SurveyControlPoint, .localARKit, .localZUpMeters

### Community 68 - "WallOpening3D"
Cohesion: 0.22
Nodes (5): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters, PackageInput

### Community 69 - "SpatialNodeKind"
Cohesion: 0.25
Nodes (7): SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud, referenceBIM

### Community 70 - "PlanarConfidenceRating"
Cohesion: 0.29
Nodes (7): PlanarConfidenceRating, .badgeText, high, .isWarning, medium, notApplicable, warning

### Community 71 - "PointVertex"
Cohesion: 0.29
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 72 - ".fitPlane"
Cohesion: 0.23
Nodes (3): PhaseBStructuralAndOpeningsTests, ScanBundleStorageTests, SpatialRelationshipEngineTests

### Community 73 - ".encode"
Cohesion: 0.19
Nodes (3): OBJExporter, XYZCSVExporter, Phase4ExporterTests

### Community 74 - "PlanarPickMode"
Cohesion: 0.29
Nodes (7): PlanarPickMode, .description, fivePoint, .id, sevenPoint, .shortTitle, threePoint

### Community 76 - "SyntheticRoomPreset"
Cohesion: 0.29
Nodes (6): SyntheticRoomPreset, commercialStressSuite, .id, mechanicalRoom, officeCorner, studioRoom

## Knowledge Gaps
- **488 isolated node(s):** `high`, `.id`, `low`, `medium`, `.title` (+483 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 620 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **17 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `ConfidenceLevel`, `LocalPlacement3D`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `BIMEditableElement`, `Codable`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `1. Workflow-Ordered Module Map`, `.align`, `URL`, `IFCConstraintProposal`, `AdaptiveCoarseningConfig`, `PlanarSelectionModel`, `SpatialVoxelGrid`, `ScanBundleStore`, `ReconstructedMesh`, `ScanStorageError`, `Float`, `Int`, `Sendable`, `Codable`, `.encode`, `ExportResult`, `Float`, `SpatialReferenceSystem`, `SpatialRelationshipEngine`, `ScanThumbnailProviderRegistry`, `.analyze`, `VoxelAccumulator`, `WallOpening3D`, `.fitPlane`, `.encode`, `.encode`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`, `VoxelKey`, `SceneTopologyGraphTests`?**
  _High betweenness centrality (0.127) - this node is a cross-community bridge._
- **Are the 26 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 26 INFERRED edges - model-reasoned connections that need verification._
- **What connects `high`, `.id`, `low` to the rest of the system?**
  _488 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `SpatialRelationshipEngine.swift` be split into smaller, more focused modules?**
  _Cohesion score 0.1038961038961039 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `SemanticClass` to `LocalPlacement3D`, `SceneTopologyGraph`, `PointCloudImportError`, `.classify`, `BIMEditableElement`, `MEPRunPrimitive3D`, `.generate`, `PointGroup`, `Foundation`, `IFCConstraintProposal`, `String`, `IFCBIMProfile`, `IFC4FactoryContainer`, `PlanarSelectionModel`, `Identifiable`, `ReconstructedMesh`, `Sendable`, `Float`, `String`, `SpatialReferenceSystem`, `WallOpening3D`, `.encode`, `.encode`, `SyntheticRoomPreset`?**
  _High betweenness centrality (0.054) - this node is a cross-community bridge._
- **Should `LocalPlacement3D` be split into smaller, more focused modules?**
  _Cohesion score 0.05890603085553997 - nodes in this community are weakly interconnected._
- **Why does `ScanBundleStore` connect `ScanBundleStore` to `URL`, `UUID`, `Identifiable`, `ScanBundleLayout`, `Sendable`, `IFCTemplateLibraryStore`, `ScanThumbnailProviderRegistry`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`?**
  _High betweenness centrality (0.050) - this node is a cross-community bridge._