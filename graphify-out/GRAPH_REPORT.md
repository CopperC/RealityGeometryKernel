# Graph Report - RealityGeometryKernel  (2026-12-31)

## Corpus Check
- 61 files · ~90,684 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 2 file(s) not represented in the graph (top: (none) 2)

## Summary
- 1634 nodes · 4725 edges · 68 communities (56 shown, 12 thin omitted)
- Extraction: 95% EXTRACTED · 5% INFERRED · 0% AMBIGUOUS · INFERRED: 231 edges (avg confidence: 0.88)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `04828d68`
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
- Hashable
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
- APSAutomationReadiness
- .encode
- RoomPlanPriorObject
- .export
- IFCInferredRelationship
- IFCWallPredefinedType
- ReconstructedMesh
- Sendable
- BIMExportContext
- ScanMetadata
- AppleMeshClass
- MetricOrthophotoEngine.swift
- BoundingBox3D
- Measurement3D
- CaptureQualitySummary
- .encode
- RevitWallLocationLine
- CRSLinearUnit
- MeshVertex
- LoGeoRefLevel
- BIMParameterDataType
- IFCSchemaTarget
- .encode
- PatchVisualSignature
- .swiftlint.yml
- KernelSmokeAndContractTests
- Package.swift

## God Nodes (most connected - your core abstractions)
1. `SemanticClass` - 101 edges
2. `PointVertex` - 101 edges
3. `IFCBIMProfile` - 57 edges
4. `BoundingBox3D` - 51 edges
5. `SceneTopologyGraph` - 49 edges
6. `PlanarSelectionModel` - 43 edges
7. `simd` - 41 edges
8. `PointGroup` - 41 edges
9. `ScanMetadata` - 37 edges
10. `SpatialReferenceSystem` - 36 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `3. ISO 10303-21 Unification Contract` --references--> `BIMAssemblyTree`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `3. ISO 10303-21 Unification Contract` --references--> `BIMAssemblyTreeBuilder`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `1. Workflow-Ordered Module Map` --references--> `BIMBulkEditEngine`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/BIMBulkEditEngine.swift

## Import Cycles
- None detected.

## Communities (68 total, 12 thin omitted)

### Community 0 - "PointVertex"
Cohesion: 0.06
Nodes (30): ConfidenceLevel, high, .id, low, medium, .title, PointVertex, .position (+22 more)

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.06
Nodes (47): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+39 more)

### Community 2 - "LocalPlacement3D"
Cohesion: 0.08
Nodes (17): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, ChildAssemblyComponent, LocalPlacement3D, .axisY, .axisZ, .origin (+9 more)

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.09
Nodes (34): SceneTopologyGraph, GlobalDatums, Moments3D, .centroid, PatchPair, SegmentationResult, .summary, VoxelCell (+26 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.07
Nodes (30): ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified, ReferenceBIMElement (+22 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.07
Nodes (34): text, IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription (+26 more)

### Community 6 - ".classify"
Cohesion: 0.10
Nodes (26): floor, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration, planarGroup (+18 more)

### Community 7 - "BIMEditableElement"
Cohesion: 0.06
Nodes (34): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+26 more)

### Community 8 - "Codable"
Cohesion: 0.09
Nodes (22): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+14 more)

### Community 9 - "MEPRunPrimitive3D"
Cohesion: 0.10
Nodes (22): MEPBank3D, MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPPrimitiveEngine, MEPRunKind, cylinder (+14 more)

### Community 10 - ".generate"
Cohesion: 0.09
Nodes (16): CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth, PlaneTruth (+8 more)

### Community 11 - "Hashable"
Cohesion: 0.13
Nodes (21): BIMMissingDataHint, CustomBIMParameter, IFCElementStatus, demolish, existing, .id, new, other (+13 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (35): SemanticClass, beam, ceiling, column, conduit, curtainWall, .defaultExtrusionThicknessMeters, distributionControl (+27 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.14
Nodes (8): SubmapLoopClosureStitcher, Cov3, Surfel, SubmapStitchConfig, SubmapStitchReport, .afterWallRMSmm, .beforeWallRMSmm, PhaseBHygieneAndStitchTests

### Community 15 - "SpatialReferenceSystem"
Cohesion: 0.15
Nodes (12): 1. Workflow-Ordered Module Map, ControlPointRegistrationSolver, IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult, SpatialReferenceSystem, .isAligned, .shortBadge (+4 more)

### Community 16 - "PointGroup"
Cohesion: 0.10
Nodes (22): PointGroup, SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening (+14 more)

### Community 17 - "WallOpening3D"
Cohesion: 0.15
Nodes (8): WallOpening3D, .areaSquareMeters, .fieldCallout, .nearestCornerOffsetMeters, BIMHitTestScene, .isEmpty, PickHit, RaycastPicker

### Community 18 - "Foundation"
Cohesion: 0.17
Nodes (6): Foundation, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, simd, XCTest

### Community 19 - "PosedKeyframe"
Cohesion: 0.15
Nodes (7): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp, MeshTextureBaker, DecodedKeyframe, TextureBakeResult

### Community 20 - ".align"
Cohesion: 0.19
Nodes (7): ScanToBIMAlignmentConfig, ScanToBIMAlignmentEngine, EvalContext, RefSample, ScanToBIMAlignmentResult, .afterRMSmm, .beforeRMSmm

### Community 21 - "CaptureProfile"
Cohesion: 0.12
Nodes (16): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+8 more)

### Community 22 - "Package Architecture (Acyclic 3-Target DAG)"
Cohesion: 0.09
Nodes (15): 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test (+7 more)

### Community 23 - "IFCConstraintProposal"
Cohesion: 0.13
Nodes (15): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb, IFCConstraintProposal, .defaultAccepted (+7 more)

### Community 24 - "StructuralEdge3D"
Cohesion: 0.18
Nodes (12): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown (+4 more)

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 27 - "String"
Cohesion: 0.22
Nodes (7): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter, .dimensionsSummary

### Community 28 - "IFCBIMProfile"
Cohesion: 0.24
Nodes (4): IFCBIMProfile, BuildContext, JobsiteMetadata, .locationSummary

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.17
Nodes (5): AdaptiveCoarseningConfig, AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "CaseIterable"
Cohesion: 0.12
Nodes (15): AECTrade, architectural, electrical, general, .id, mechanical, plumbing, punchList (+7 more)

### Community 31 - "BIMBulkPatch"
Cohesion: 0.18
Nodes (8): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, BulkFieldEdit, .isEdited, set, unchanged, .value

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.18
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.12
Nodes (16): RevitWallAssemblyPreset, cipConcrete8, cmu8, exteriorInsulated10, .familyName, .fireRating, generic6, .id (+8 more)

### Community 36 - "PlanarObjectSummary"
Cohesion: 0.20
Nodes (6): PlanarObjectSummary, .normal, .origin, .summary, PhaseDAndFieldPhaseCTests, PhaseEConstraintAndCatalogTests

### Community 37 - "MetricOrthophotoConfig"
Cohesion: 0.25
Nodes (3): MetricOrthophotoConfig, MetricOrthophotoEngine, MetricOrthophotoResult

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "Identifiable"
Cohesion: 0.30
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 40 - "APSAutomationReadiness"
Cohesion: 0.14
Nodes (15): APSAuthoringIntent, createNew, flagClash, flagDemolition, .id, matchExisting, referenceOnly, APSAutomationReadiness (+7 more)

### Community 42 - "RoomPlanPriorObject"
Cohesion: 0.19
Nodes (9): RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix, .ifcPredefinedType (+1 more)

### Community 43 - ".export"
Cohesion: 0.26
Nodes (5): CryptoKit, ExportResult, .formattedSize, MeshExportPayload, PointCloudExportService

### Community 44 - "IFCInferredRelationship"
Cohesion: 0.19
Nodes (10): IFCCornerQualification, anticipatedOccluded, observedTight, softOrDrifted, IFCInferredRelationship, IFCRelationshipKind, relConnectsElements, relConnectsPathElements (+2 more)

### Community 45 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 46 - "ReconstructedMesh"
Cohesion: 0.22
Nodes (5): BinaryMeshIO, ReconstructedMesh, .classifiedTriangleCount, .isEmpty, .triangleCount

### Community 47 - "Sendable"
Cohesion: 0.30
Nodes (6): BulkValueSummary, .isVaries, DistinctValueCount, BIMFilterFacets, EntityMapping, PlaneLayerVisibility

### Community 50 - "AppleMeshClass"
Cohesion: 0.17
Nodes (11): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+3 more)

### Community 51 - "MetricOrthophotoEngine.swift"
Cohesion: 0.24
Nodes (5): CoreGraphics, ImageIO, VisionPriorAnalyzer, UniformTypeIdentifiers, Vision

### Community 52 - "BoundingBox3D"
Cohesion: 0.25
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 53 - "Measurement3D"
Cohesion: 0.29
Nodes (5): Measurement3D, .distanceMeters, .end, .midpoint, .start

### Community 56 - "RevitWallLocationLine"
Cohesion: 0.22
Nodes (8): RevitWallLocationLine, coreCenterline, coreFaceExterior, coreFaceInterior, finishFaceExterior, finishFaceInterior, .id, wallCenterline

### Community 57 - "CRSLinearUnit"
Cohesion: 0.22
Nodes (9): CRSLinearUnit, .displayName, .id, internationalFoot, .metersPerUnit, metre, .symbol, usSurveyFoot (+1 more)

### Community 58 - "MeshVertex"
Cohesion: 0.32
Nodes (4): MeshVertex, .normal, .position, .uv

### Community 59 - "LoGeoRefLevel"
Cohesion: 0.25
Nodes (8): LoGeoRefLevel, .id, loGeoRef10, loGeoRef20, loGeoRef30, loGeoRef40, loGeoRef50, .shortCode

### Community 60 - "BIMParameterDataType"
Cohesion: 0.33
Nodes (6): BIMParameterDataType, boolean, .id, integer, length, number

### Community 61 - "IFCSchemaTarget"
Cohesion: 0.33
Nodes (6): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3

### Community 65 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

## Knowledge Gaps
- **477 isolated node(s):** `PackageDescription`, `.origin`, `.axisZ`, `.refDirectionX`, `.axisY` (+472 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 593 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **12 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `Codable`, `MEPRunPrimitive3D`, `.generate`, `Hashable`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `SpatialReferenceSystem`, `WallOpening3D`, `.align`, `IFCConstraintProposal`, `AdaptiveCoarseningConfig`, `Float`, `PlanarObjectSummary`, `MetricOrthophotoConfig`, `.encode`, `.export`, `Sendable`, `BIMExportContext`, `ScanMetadata`, `.encode`, `.encode`, `KernelSmokeAndContractTests`?**
  _High betweenness centrality (0.134) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `PackageDescription`, `.origin`, `.axisZ` to the rest of the system?**
  _477 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PointVertex` be split into smaller, more focused modules?**
  _Cohesion score 0.05642080517190714 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `SemanticClass` to `PlanarSelectionModel`, `LocalPlacement3D`, `SceneTopologyGraph`, `PointCloudImportError`, `.classify`, `BIMEditableElement`, `Codable`, `MEPRunPrimitive3D`, `.generate`, `Hashable`, `PointGroup`, `WallOpening3D`, `String`, `IFCBIMProfile`, `CaseIterable`, `BIMBulkPatch`, `IFC4FactoryContainer`, `PlanarObjectSummary`, `Identifiable`, `RoomPlanPriorObject`, `Sendable`, `BIMExportContext`, `AppleMeshClass`, `.encode`, `MeshVertex`, `.encode`?**
  _High betweenness centrality (0.066) - this node is a cross-community bridge._
- **Are the 14 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 14 INFERRED edges - model-reasoned connections that need verification._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.058333333333333334 - nodes in this community are weakly interconnected._