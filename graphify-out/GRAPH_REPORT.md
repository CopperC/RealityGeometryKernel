# Graph Report - RealityGeometryKernel  (2026-12-31)

## Corpus Check
- 66 files · ~93,796 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 1795 nodes · 5315 edges · 72 communities (61 shown, 11 thin omitted)
- Extraction: 95% EXTRACTED · 5% INFERRED · 0% AMBIGUOUS · INFERRED: 277 edges (avg confidence: 0.87)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `6bdc57ae`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- PointVertex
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
- IFCElementStatus
- ReferenceIFCGeometryParser
- SemanticClass
- SubmapLoopClosureStitcher
- SpatialReferenceSystem
- PointGroup
- WallOpening3D
- Foundation
- PosedKeyframe
- .align
- CaptureProfile
- Package Architecture (Acyclic 3-Target DAG)
- IFCConstraintProposal
- StructuralEdge3D
- CRSPreset
- String
- String
- IFCBIMProfile
- AdaptiveCoarseningConfig
- CaseIterable
- BIMBulkPatch
- Float
- ExportFormat
- IFC4FactoryContainer
- RevitWallAssemblyPreset
- PlanarObjectSummary
- MetricOrthophotoConfig
- CodingKeys
- Identifiable
- Hashable
- ScanBundleStore
- ReconstructedMesh
- ScanBundleLayout
- ScanStorageError
- IFCWallPredefinedType
- CaseIterable
- Sendable
- Codable
- IFCTemplateLibraryStore
- AppleMeshClass
- MetricOrthophotoEngine.swift
- BoundingBox3D
- Measurement3D
- ScanMetadata
- PosedKeyframe
- IFCBIMModel.swift
- CRSLinearUnit
- SpatialReferenceSystem
- LoGeoRefLevel
- BIMParameterDataType
- TopologicalSurfaceRole
- Float
- DeviceCaptureCapability
- .swiftlint.yml
- KernelSmokeAndContractTests
- Package.swift
- APSInfillStatus
- ScanThumbnailProviderRegistry

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 110 edges
2. `SemanticClass` - 101 edges
3. `ScanBundleStore` - 90 edges
4. `IFCBIMProfile` - 59 edges
5. `SceneTopologyGraph` - 51 edges
6. `BoundingBox3D` - 51 edges
7. `PlanarSelectionModel` - 43 edges
8. `PointGroup` - 43 edges
9. `ScanMetadata` - 43 edges
10. `simd` - 42 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `IntegrityAutoCleaner`  [INFERRED]
  README.md → Sources/RealityGeometryCore/02_Hygiene/IntegrityAutoCleaner.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `SpatialVoxelGrid`  [INFERRED]
  README.md → Sources/RealityGeometryCore/02_Hygiene/SpatialVoxelGrid.swift
- `1. Workflow-Ordered Module Map` --references--> `SpatialRelationshipEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialRelationshipEngine.swift

## Import Cycles
- None detected.

## Communities (72 total, 11 thin omitted)

### Community 0 - "PointVertex"
Cohesion: 0.06
Nodes (32): 1. Workflow-Ordered Module Map, ConfidenceLevel, high, .id, low, medium, .title, PointVertex (+24 more)

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.09
Nodes (29): PlanarConfidenceRating, .badgeText, high, .isWarning, medium, notApplicable, warning, PlanarPickMode (+21 more)

### Community 2 - "LocalPlacement3D"
Cohesion: 0.07
Nodes (17): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, BIMExportContext, ChildAssemblyComponent, LocalPlacement3D, .axisY, .axisZ (+9 more)

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.11
Nodes (25): SceneTopologyGraph, GlobalDatums, Moments3D, .centroid, PatchPair, SegmentationResult, .summary, VoxelCell (+17 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.07
Nodes (30): ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified, ReferenceBIMElement (+22 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.09
Nodes (23): text, allCaptures(), E57Importer, firstCapture(), LASImporter, PointCloudImportResult, PTSImporter, RCPManifestParser (+15 more)

### Community 6 - ".classify"
Cohesion: 0.10
Nodes (26): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+18 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.06
Nodes (34): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+26 more)

### Community 8 - "Codable"
Cohesion: 0.11
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.10
Nodes (22): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunKind, cylinder (+14 more)

### Community 10 - ".generate"
Cohesion: 0.06
Nodes (32): IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription, noEnabledControlPoints (+24 more)

### Community 11 - "IFCElementStatus"
Cohesion: 0.18
Nodes (11): IFCElementStatus, demolish, existing, .id, new, other, .revitPhaseDefault, temporary (+3 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (34): SemanticClass, beam, ceiling, column, conduit, curtainWall, .defaultExtrusionThicknessMeters, distributionControl (+26 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.14
Nodes (8): SubmapLoopClosureStitcher, Cov3, Surfel, SubmapStitchConfig, SubmapStitchReport, .afterWallRMSmm, .beforeWallRMSmm, PhaseBHygieneAndStitchTests

### Community 15 - "SpatialReferenceSystem"
Cohesion: 0.19
Nodes (7): ControlPointRegistrationSolver, RegistrationSolveResult, SurveyControlPoint, .localARKit, .localZUpMeters, WKT2ValidationResult, WKT2Validator

### Community 16 - "PointGroup"
Cohesion: 0.10
Nodes (22): PointGroup, SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening (+14 more)

### Community 17 - "WallOpening3D"
Cohesion: 0.15
Nodes (8): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters, BIMHitTestScene, .isEmpty, PickHit, RaycastPicker

### Community 18 - "Foundation"
Cohesion: 0.15
Nodes (6): Foundation, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, simd, XCTest

### Community 19 - "PosedKeyframe"
Cohesion: 0.29
Nodes (3): MeshTextureBaker, DecodedKeyframe, TextureBakeResult

### Community 20 - ".align"
Cohesion: 0.18
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 21 - "CaptureProfile"
Cohesion: 0.18
Nodes (10): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+2 more)

### Community 22 - "Package Architecture (Acyclic 3-Target DAG)"
Cohesion: 0.08
Nodes (16): 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test (+8 more)

### Community 23 - "IFCConstraintProposal"
Cohesion: 0.09
Nodes (25): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb, IFCConstraintProposal, .defaultAccepted (+17 more)

### Community 24 - "StructuralEdge3D"
Cohesion: 0.18
Nodes (12): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown (+4 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 27 - "String"
Cohesion: 0.29
Nodes (5): MeasurementUnitSystem, .id, imperial, metric, .title

### Community 28 - "IFCBIMProfile"
Cohesion: 0.30
Nodes (4): BuildContext, .ifcEntity, JobsiteMetadata, .locationSummary

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.17
Nodes (5): AdaptiveCoarseningConfig, AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.20
Nodes (10): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+2 more)

### Community 31 - "BIMBulkPatch"
Cohesion: 0.32
Nodes (4): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile

### Community 33 - "ExportFormat"
Cohesion: 0.06
Nodes (23): E57Exporter, ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc (+15 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.20
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.12
Nodes (16): RevitWallAssemblyPreset, cipConcrete8, cmu8, exteriorInsulated10, .familyName, .fireRating, generic6, .id (+8 more)

### Community 36 - "PlanarObjectSummary"
Cohesion: 0.21
Nodes (5): PlanarObjectSummary, .normal, .origin, .summary, PhaseEConstraintAndCatalogTests

### Community 37 - "MetricOrthophotoConfig"
Cohesion: 0.22
Nodes (4): MetricOrthophotoConfig, MetricOrthophotoEngine, MetricOrthophotoResult, PhaseDAndFieldPhaseCTests

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "Identifiable"
Cohesion: 0.19
Nodes (9): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3, IFCSchemaTemplate, IFCTemplateClassRule (+1 more)

### Community 40 - "Hashable"
Cohesion: 0.16
Nodes (11): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSAutomationReadiness (+3 more)

### Community 42 - "ReconstructedMesh"
Cohesion: 0.06
Nodes (21): PatchVisualSignature, RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix (+13 more)

### Community 44 - "ScanStorageError"
Cohesion: 0.10
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 45 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 46 - "CaseIterable"
Cohesion: 0.11
Nodes (18): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, InvertScope, .id, wholeScan, withinParentBounds (+10 more)

### Community 47 - "Sendable"
Cohesion: 0.18
Nodes (10): BulkFieldEdit, .isEdited, set, unchanged, .value, BulkValueSummary, .isVaries, DistinctValueCount (+2 more)

### Community 48 - "Codable"
Cohesion: 0.35
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 50 - "AppleMeshClass"
Cohesion: 0.17
Nodes (11): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+3 more)

### Community 51 - "MetricOrthophotoEngine.swift"
Cohesion: 0.31
Nodes (5): CoreGraphics, CryptoKit, ImageIO, UniformTypeIdentifiers, Vision

### Community 52 - "BoundingBox3D"
Cohesion: 0.24
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 53 - "Measurement3D"
Cohesion: 0.29
Nodes (5): Measurement3D, .distanceMeters, .end, .midpoint, .start

### Community 54 - "ScanMetadata"
Cohesion: 0.21
Nodes (5): AECUnitFormatter, CaptureQualitySummary, FormaProjectContext, ScanMetadata, .dimensionsSummary

### Community 55 - "PosedKeyframe"
Cohesion: 0.27
Nodes (4): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp

### Community 56 - "IFCBIMModel.swift"
Cohesion: 0.14
Nodes (12): BIMMissingDataHint, IFCGlobalID, RevitWallLocationLine, coreCenterline, coreFaceExterior, coreFaceInterior, finishFaceExterior, finishFaceInterior (+4 more)

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "SpatialReferenceSystem"
Cohesion: 0.29
Nodes (5): IFCMapConversion, .trueNorthAzimuthDegrees, SpatialReferenceSystem, .isAligned, .shortBadge

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.25
Nodes (8): LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40, loGeoRef50, .shortCode

### Community 60 - "BIMParameterDataType"
Cohesion: 0.33
Nodes (6): BIMParameterDataType, boolean, .id, integer, length, number

### Community 62 - "TopologicalSurfaceRole"
Cohesion: 0.22
Nodes (9): TopologicalSurfaceRole, ceiling, .displayTitle, elevatedHorizontalSurface, freestandingFace, interiorPartition, perimeterWall, slopedOrOther (+1 more)

### Community 63 - "Float"
Cohesion: 0.36
Nodes (3): IFCSlabCoveringParameters, .revitObjectType, QtoWallBaseQuantities

### Community 64 - "DeviceCaptureCapability"
Cohesion: 0.29
Nodes (6): DeviceCaptureCapability, cameraPhotogrammetryOnly, lidarDualSensor, simulatorDemo, .subtitleSummary, .supportsDirectLiDAR

### Community 65 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 68 - "APSInfillStatus"
Cohesion: 0.29
Nodes (7): APSInfillStatus, .displayTitle, draft, fieldVerifiedReady, .id, needsOfficeInfill, .shortBadge

## Knowledge Gaps
- **482 isolated node(s):** `invalidBinaryHeader`, `corruptedPointBuffer`, `scanNotFound`, `.errorDescription`, `.rootDirectory` (+477 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 605 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **11 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `PlanarSelectionModel`, `LocalPlacement3D`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `Codable`, `MEPRunPrimitive3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `WallOpening3D`, `.align`, `Package Architecture (Acyclic 3-Target DAG)`, `AdaptiveCoarseningConfig`, `Float`, `ExportFormat`, `PlanarObjectSummary`, `MetricOrthophotoConfig`, `Hashable`, `ScanBundleStore`, `ReconstructedMesh`, `ScanStorageError`, `Sendable`, `Codable`, `Data`, `KernelSmokeAndContractTests`, `.readPointCloudBinary`?**
  _High betweenness centrality (0.120) - this node is a cross-community bridge._
- **Are the 14 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 14 INFERRED edges - model-reasoned connections that need verification._
- **What connects `invalidBinaryHeader`, `corruptedPointBuffer`, `scanNotFound` to the rest of the system?**
  _482 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PointVertex` be split into smaller, more focused modules?**
  _Cohesion score 0.05518207282913165 - nodes in this community are weakly interconnected._
- **Why does `ScanBundleStore` connect `ScanBundleStore` to `.generate`, `ScanBundleLayout`, `ScanStorageError`, `IFCTemplateLibraryStore`, `Data`, `ScanThumbnailProviderRegistry`?**
  _High betweenness centrality (0.055) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.08852459016393442 - nodes in this community are weakly interconnected._