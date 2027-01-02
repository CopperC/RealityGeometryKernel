# Graph Report - RealityGeometryKernel  (2027-01-01)

## Corpus Check
- 86 files · ~120,728 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 2131 nodes · 6621 edges · 98 communities (78 shown, 20 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 491 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `7c8441ab`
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
- BulkEditableBIMItem
- Codable
- Penetration3D
- .generate
- Identifiable
- ReferenceIFCGeometryParser
- SemanticClass
- SubmapLoopClosureStitcher
- LocalPlacement3D
- SpatialRelationshipKind
- ConfidenceLevel
- Int
- .bakeTextureAtlas
- .align
- Sendable
- PointGroup
- ReconstructedMesh
- RealityGeometryCore
- CRSPreset
- ScanStorageError
- String
- AdaptiveCoarseningConfig
- Codable
- .makeUnifiedExportContext
- VoxelAccumulator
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
- .importTemplate
- IFCSchemaTemplate
- CustomAssemblyArchetype
- IFCBIMProfile
- .testBinaryPointIOAndScanBundleStoreRoundTripHeadless
- ScanMetadata
- 1. Workflow-Ordered Module Map
- Measurement3D
- RevitWallLocationLine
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
- PackageInput
- IFCWallPredefinedType
- .encode
- PointVertex
- Package Architecture (Acyclic 3-Target DAG)
- .export
- MEPRunPrimitive3D
- USDZExporter
- BIMHitTestScene
- MeshExportPayload
- Foundation
- Float
- MetricOrthophotoConfig
- .testRealCuPhoneScanEndToEndPressureSuite
- .export
- .build
- ScanMetadata
- BoundingBox3D
- XCTestCase
- PosedKeyframe
- AppleMeshClass
- PlanarObjectSummary
- PointCloudExporter.swift
- SpatialPrimitiveKind
- IFCValueContext
- BIMEditableElement
- Double
- IFCConstraintKind
- .enrichPatches
- KernelSmokeAndContractTests

## God Nodes (most connected - your core abstractions)
1. `PointVertex` - 145 edges
2. `SemanticClass` - 116 edges
3. `ScanBundleStore` - 96 edges
4. `PointGroup` - 74 edges
5. `IFCBIMProfile` - 69 edges
6. `BoundingBox3D` - 60 edges
7. `ScanMetadata` - 55 edges
8. `simd` - 54 edges
9. `SceneTopologyGraph` - 53 edges
10. `RoomPlanPriorObject` - 51 edges

## Surprising Connections (you probably didn't know these)
- `Standards Alignment` --references--> `BIMAssemblyTree`  [INFERRED]
  README.md → Sources/RealityGeometryCore/01_Models/BIMAssemblyModel.swift
- `Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)` --references--> `IFCSchemaTemplate`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/01_Models/IFCSchemaTemplate.swift
- `1. Workflow-Ordered Module Map` --references--> `SpatialAutoClassifier`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialAutoClassifier.swift
- `Package Architecture (Acyclic 3-Target DAG)` --references--> `SpatialAutoClassifier`  [INFERRED]
  README.md → Sources/RealityGeometryCore/04_TopologyAndModeling/SpatialAutoClassifier.swift
- `1. Workflow-Ordered Module Map` --references--> `RaycastPicker`  [INFERRED]
  docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md → Sources/RealityGeometryCore/05_VerificationQA/RaycastPicker.swift

## Import Cycles
- None detected.

## Communities (98 total, 20 thin omitted)

### Community 0 - "StructuralEdge3D"
Cohesion: 0.16
Nodes (12): StructuralCorner3D, .position, StructuralEdge3D, .end, .lengthMeters, .start, StructuralEdgeKind, ceilingWallCrown (+4 more)

### Community 1 - "PlanarSelectionModel"
Cohesion: 0.05
Nodes (50): InvertScope, .id, wholeScan, withinParentBounds, PlanarConfidenceRating, .badgeText, high, .isWarning (+42 more)

### Community 2 - ".add"
Cohesion: 0.14
Nodes (4): IFC4Builder, STEPAP242Builder, STEPFileWriter, STEPHeaderInfo

### Community 3 - "SceneTopologyGraph"
Cohesion: 0.08
Nodes (36): SceneTopologyGraph, GlobalDatums, Moments3D, .centroid, PatchPair, SegmentationResult, .summary, VoxelCell (+28 more)

### Community 4 - "ReferenceBIMElement"
Cohesion: 0.07
Nodes (29): ElementAccuracyQA, .id, ElementCoverageStatus, missing, occluded, outOfTolerance, verified, ReferenceBIMElement (+21 more)

### Community 5 - "PointCloudImportError"
Cohesion: 0.06
Nodes (35): text, IFCTemplateImportError, .errorDescription, invalidSPF, noSchemaFound, RegistrationSolverError, degenerateBaseline, .errorDescription (+27 more)

### Community 6 - ".classify"
Cohesion: 0.09
Nodes (27): floor, wall, AutoClassifyCandidate, .highlightPointIndices, AutoClassifyCandidatePayload, mepRun, opening, penetration (+19 more)

### Community 7 - "BulkEditableBIMItem"
Cohesion: 0.17
Nodes (9): BIMFilterEngine, BulkEditableBIMItem, .id, .semanticClass, SelectableBIMTarget, group, mepRun, opening (+1 more)

### Community 8 - "Codable"
Cohesion: 0.11
Nodes (16): SpatialNodeEdge, SpatialNodeGraph, SpatialNodeKind, ifcElement, keyframe, mesh, orthophoto, pointCloud (+8 more)

### Community 9 - "Penetration3D"
Cohesion: 0.20
Nodes (6): MEPBank3D, MEPPrimitiveEngine, Penetration3D, .hostNormal, .persistenceKey, .position

### Community 10 - ".generate"
Cohesion: 0.10
Nodes (11): 1. Workflow-Ordered Module Map, CommercialStressSuiteGenerator, StressSeededRNG, StructuralSampleSpec, SyntheticGroundTruthManifest, BoxTruth, MEPTruth, OpeningTruth (+3 more)

### Community 11 - "Identifiable"
Cohesion: 0.11
Nodes (17): IFCSchemaTarget, .displayTitle, .id, ifc2x3, ifc4, ifc4x3, IFCSchemaCatalogValidation, .isSchemaCompliant (+9 more)

### Community 12 - "ReferenceIFCGeometryParser"
Cohesion: 0.20
Nodes (4): ReferenceIFCGeometryParser, EntityRecord, MeshBuilder, PhaseCReferenceAndLOATests

### Community 13 - "SemanticClass"
Cohesion: 0.06
Nodes (33): SemanticClass, beam, ceiling, column, conduit, curtainWall, .defaultExtrusionThicknessMeters, distributionControl (+25 more)

### Community 14 - "SubmapLoopClosureStitcher"
Cohesion: 0.07
Nodes (24): CaptureConfiguration, .minCosIncidence, CaptureProfile, custom, detailMEP, .id, largeSpace, .shortTitle (+16 more)

### Community 15 - "LocalPlacement3D"
Cohesion: 0.15
Nodes (12): BIMAssemblyNode, BIMAssemblyTree, BIMAssemblyTreeBuilder, ChildAssemblyComponent, LocalPlacement3D, .axisY, .axisZ, .origin (+4 more)

### Community 16 - "SpatialRelationshipKind"
Cohesion: 0.14
Nodes (11): SpatialRelationship, SpatialRelationshipKind, coplanar, hostedIn, meetsAtCorner, meetsAtEdge, memberOfBank, orthogonal (+3 more)

### Community 17 - "ConfidenceLevel"
Cohesion: 0.18
Nodes (8): ConfidenceLevel, high, .id, low, medium, .title, PointCloudProcessor, ProcessingOptions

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
Cohesion: 0.11
Nodes (18): BulkFieldEdit, .isEdited, set, unchanged, .value, BulkValueSummary, .isVaries, DistinctValueCount (+10 more)

### Community 22 - "PointGroup"
Cohesion: 0.07
Nodes (27): PatchVisualSignature, RoomPlanPriorObject, .bounds, .center, .dimensions, .displayTitle, .ifcEntityHint, .ifcMarkPrefix (+19 more)

### Community 23 - "ReconstructedMesh"
Cohesion: 0.24
Nodes (4): MeshVertex, .normal, .position, .uv

### Community 24 - "RealityGeometryCore"
Cohesion: 0.28
Nodes (4): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, XCTest

### Community 25 - "CRSPreset"
Cohesion: 0.10
Nodes (18): CRSPreset, customWKT2, .displayName, .epsgCode, .id, .linearUnit, localEngineeringFeet, localEngineeringMeters (+10 more)

### Community 26 - "ScanStorageError"
Cohesion: 0.16
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 27 - "String"
Cohesion: 0.20
Nodes (7): MeasurementUnitSystem, .id, imperial, metric, .title, AECUnitFormatter, .dimensionsSummary

### Community 29 - "AdaptiveCoarseningConfig"
Cohesion: 0.16
Nodes (4): AdaptiveCoarseningReport, .reductionRatio, AdaptiveSurfaceCoarsener, CellBucket

### Community 30 - "Codable"
Cohesion: 0.11
Nodes (20): APSInfillStatus, .displayTitle, draft, fieldVerifiedReady, .id, needsOfficeInfill, .shortBadge, AECTrade (+12 more)

### Community 31 - ".makeUnifiedExportContext"
Cohesion: 0.22
Nodes (3): CustomBIMParameter, BuildContext, IFCandSTEPExporterTests

### Community 32 - "VoxelAccumulator"
Cohesion: 0.18
Nodes (7): VoxelAccumulator, .averageNormal, .hygieneState, VoxelHygieneState, confirmed, converged, tentative

### Community 33 - "ExportFormat"
Cohesion: 0.11
Nodes (17): ExportFormat, csv, .displayName, e57, .fileExtension, .id, ifc, las (+9 more)

### Community 34 - "IFC4FactoryContainer"
Cohesion: 0.20
Nodes (10): IFC4EntityCatalog, IFC4FactoryContainer, .id, IFCDiscipline, architectural, .id, mep, spatial (+2 more)

### Community 35 - "RevitWallAssemblyPreset"
Cohesion: 0.07
Nodes (30): RevitWallAssemblyPreset, acousticDemisingSTC55, chaseWallDouble12, cipConcrete12, cipConcrete8, cmu12, cmu4, cmu6 (+22 more)

### Community 36 - "BIMFilterCriteria"
Cohesion: 0.10
Nodes (17): BIMElementCategoryScope, all, hostedOpenings, .id, mepRuns, penetrations, planarGroups, BIMFilterCriteria (+9 more)

### Community 37 - ".picklist"
Cohesion: 0.30
Nodes (4): IFCStandardValueRegistry, StandardizedPicklistGroups, .allValues, .isEmpty

### Community 38 - "CodingKeys"
Cohesion: 0.12
Nodes (15): CodingKeys, bounds, captureQuality, coordinateSystem, createdAt, deviceModel, editedPointCount, id (+7 more)

### Community 39 - "OrientedBoundingBox3D"
Cohesion: 0.21
Nodes (7): OrientedBoundingBox3D, .axisU, .axisV, .axisW, .center, .dimensions, .halfExtents

### Community 40 - "IFCConstraintProposal"
Cohesion: 0.12
Nodes (19): IFCConstraintProposal, .defaultAccepted, .rmsDeltaMeters, IFCConstraintStatus, preservedVariance, verifiedRegularized, IFCCornerQualification, anticipatedOccluded (+11 more)

### Community 42 - "SpatialVoxelGrid"
Cohesion: 0.25
Nodes (3): SpatialVoxelGrid, .count, VoxelKey

### Community 45 - "IFCSchemaTemplate"
Cohesion: 0.26
Nodes (3): IFCSchemaTemplate, IFCTemplateClassRule, IFCTemplatePropertyRule

### Community 46 - "CustomAssemblyArchetype"
Cohesion: 0.26
Nodes (3): CustomAssemblyArchetype, .objectTypeLabel, CustomFieldVocabularyLibrary

### Community 47 - "IFCBIMProfile"
Cohesion: 0.18
Nodes (7): BIMBulkEditEngine, BIMBulkPatch, .hasAnyChanges, IFCBIMProfile, RevitWallParameters, .revitObjectType, BIMBulkEditAndReadinessTests

### Community 51 - "ScanMetadata"
Cohesion: 0.17
Nodes (7): CaptureLightingQuality, lowLightUntextured, mixedLowLight, optimal, CaptureQualitySummary, .isEnvelopePlusMEP, .isRoomPlanEnvelopeOnly

### Community 52 - "1. Workflow-Ordered Module Map"
Cohesion: 0.28
Nodes (3): ControlPointRegistrationSolver, WKT2ValidationResult, WKT2Validator

### Community 53 - "Measurement3D"
Cohesion: 0.23
Nodes (5): Measurement3D, .distanceMeters, .end, .midpoint, .start

### Community 54 - "RevitWallLocationLine"
Cohesion: 0.22
Nodes (8): RevitWallLocationLine, coreCenterline, coreFaceExterior, coreFaceInterior, finishFaceExterior, finishFaceInterior, .id, wallCenterline

### Community 55 - "Identifiable"
Cohesion: 0.11
Nodes (19): BIMParameterDataType, boolean, .id, integer, length, number, PostCropBIMBoundsPolicy, .id (+11 more)

### Community 56 - "IFCBIMProfile"
Cohesion: 0.12
Nodes (19): APSAutomationReadiness, BIMMissingDataHint, IFCElementStatus, demolish, existing, .id, new, other (+11 more)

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
Cohesion: 0.33
Nodes (3): SurveyControlPoint, .localARKit, .localZUpMeters

### Community 69 - "IFCWallPredefinedType"
Cohesion: 0.15
Nodes (13): IFCWallPredefinedType, elementedWall, .id, movable, notDefined, parapet, partitioning, polygonal (+5 more)

### Community 71 - "PointVertex"
Cohesion: 0.21
Nodes (4): PointVertex, .position, .rgb, UnifiedRealityCaptureTests

### Community 72 - "Package Architecture (Acyclic 3-Target DAG)"
Cohesion: 0.09
Nodes (15): 2. Clean-Room MIT `geomapi` Integration Roadmap, 3. ISO 10303-21 Unification Contract, Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch), Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`), Phase D — Deliver (`True-Scale 2D Metric Orthophotos`), RealityGeometryKernel — Geometry & BIM Engine Specification, Documentation, Headless macOS Build & Test (+7 more)

### Community 74 - "MEPRunPrimitive3D"
Cohesion: 0.12
Nodes (16): MEPFitError, degenerateGeometry, .errorDescription, insufficientPoints, MEPRunKind, cylinder, .id, rectangularDuct (+8 more)

### Community 76 - "BIMHitTestScene"
Cohesion: 0.27
Nodes (4): BIMHitTestScene, .isEmpty, PickHit, RaycastPicker

### Community 77 - "MeshExportPayload"
Cohesion: 0.20
Nodes (6): BinaryMeshIO, ReconstructedMesh, .classifiedTriangleCount, .isEmpty, .triangleCount, MeshExportPayload

### Community 80 - "MetricOrthophotoConfig"
Cohesion: 0.24
Nodes (3): MetricOrthophotoConfig, MetricOrthophotoEngine, MetricOrthophotoResult

### Community 81 - ".testRealCuPhoneScanEndToEndPressureSuite"
Cohesion: 0.29
Nodes (6): FieldScanPressureTests, CandidateMetric, EdgeSegmentDTO, OldGroupMetric, PressureTestReport, WallOverlayDTO

### Community 82 - ".export"
Cohesion: 0.25
Nodes (4): ExportResult, .formattedSize, PointCloudExportService, Phase4ExporterTests

### Community 83 - ".build"
Cohesion: 0.21
Nodes (5): CryptoKit, ScanUploadManifest, ScanUploadPackage, .totalByteCount, UploadArtifactManifest

### Community 84 - "ScanMetadata"
Cohesion: 0.30
Nodes (3): BIMExportContext, ScanToBIMQAReport, ScanMetadata

### Community 85 - "BoundingBox3D"
Cohesion: 0.23
Nodes (6): BoundingBox3D, .center, .diagonalLength, .maxPoint, .minPoint, .size

### Community 86 - "XCTestCase"
Cohesion: 0.15
Nodes (6): CustomBIMArchetypeTests, Phase1CoreTests, PhaseBStructuralAndOpeningsTests, PhaseDAndFieldPhaseCTests, PhaseEConstraintAndCatalogTests, ScanBundleStorageTests

### Community 87 - "PosedKeyframe"
Cohesion: 0.27
Nodes (4): PosedKeyframe, .cameraForward, .cameraPosition, .cameraUp

### Community 88 - "AppleMeshClass"
Cohesion: 0.17
Nodes (11): AppleMeshClass, ceiling, .displayTitle, door, floor, none, seat, .suggestedSemanticClass (+3 more)

### Community 89 - "PlanarObjectSummary"
Cohesion: 0.20
Nodes (4): PlanarObjectSummary, .normal, .origin, IFCBIMWallSelectionTests

### Community 90 - "PointCloudExporter.swift"
Cohesion: 0.27
Nodes (6): CoreGraphics, CoreML, ImageIO, Metal, UniformTypeIdentifiers, Vision

### Community 91 - "SpatialPrimitiveKind"
Cohesion: 0.20
Nodes (10): SpatialPrimitiveKind, bank, corner, cylinder, edge, .id, opening, penetration (+2 more)

### Community 93 - "BIMEditableElement"
Cohesion: 0.22
Nodes (8): BIMEditableElement, .displayName, group, .id, mepRun, opening, penetration, .semanticClass

### Community 94 - "Double"
Cohesion: 0.52
Nodes (3): IFCMapConversion, .trueNorthAzimuthDegrees, RegistrationSolveResult

### Community 95 - "IFCConstraintKind"
Cohesion: 0.33
Nodes (6): IFCConstraintKind, baseTopDatum, collinearCoplanar, level, parallelOrthogonal, plumb

## Knowledge Gaps
- **536 isolated node(s):** `.polygonCorners`, `.center`, `.dimensions`, `.bounds`, `.displayTitle` (+531 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 673 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **20 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PointVertex` connect `PointVertex` to `StructuralEdge3D`, `PlanarSelectionModel`, `SceneTopologyGraph`, `ReferenceBIMElement`, `PointCloudImportError`, `.classify`, `Penetration3D`, `.generate`, `ReferenceIFCGeometryParser`, `SubmapLoopClosureStitcher`, `ConfidenceLevel`, `Int`, `.align`, `Sendable`, `PointGroup`, `ScanStorageError`, `AdaptiveCoarseningConfig`, `Codable`, `.makeUnifiedExportContext`, `VoxelAccumulator`, `ScanBundleStore`, `SpatialVoxelGrid`, `Data`, `SpatialReferenceSystem`, `.analyze`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`, `.encode`, `PackageInput`, `.encode`, `.export`, `USDZExporter`, `BIMHitTestScene`, `Float`, `MetricOrthophotoConfig`, `.testRealCuPhoneScanEndToEndPressureSuite`, `.export`, `.build`, `ScanMetadata`, `PlanarObjectSummary`, `KernelSmokeAndContractTests`?**
  _High betweenness centrality (0.148) - this node is a cross-community bridge._
- **Are the 30 inferred relationships involving `PointVertex` (e.g. with `1. Workflow-Ordered Module Map` and `.clear()`) actually correct?**
  _`PointVertex` has 30 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.polygonCorners`, `.center`, `.dimensions` to the rest of the system?**
  _536 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlanarSelectionModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05255613951266125 - nodes in this community are weakly interconnected._
- **Why does `ScanBundleStore` connect `ScanBundleStore` to `Sendable`, `UUID`, `ScanBundleLayout`, `IFCSchemaTemplate`, `.testBinaryPointIOAndScanBundleStoreRoundTripHeadless`, `.testBinaryPointIOAndScanBundleStoreRoundTripHeadless`, `Data`, `ScanThumbnailProviderRegistry`, `.testCRSBundlePersistenceLegacyDecodeAndManifestV16`?**
  _High betweenness centrality (0.058) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `SemanticClass` (e.g. with `.encode()` and `.encode()`) actually correct?**
  _`SemanticClass` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `.add` be split into smaller, more focused modules?**
  _Cohesion score 0.13918439716312056 - nodes in this community are weakly interconnected._