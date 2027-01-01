# RealityGeometryKernel — Geometry & BIM Engine Specification

## 1. Workflow-Ordered Module Map

`RealityGeometryCore` mirrors the exact Scan-to-BIM pipeline:

1. **`01_Models/`** — `PointVertex`, `BoundingBox3D`, `Measurement3D`, `ScanMetadata`, `CaptureConfiguration`, `PosedKeyframe`, `SceneMeshModel`, `PointClassification` (pure Swift — no `SwiftUI`), `NeuralPriorModels`, `IFCBIMModel`, `BIMAssemblyModel`, `IFCSchemaTemplate`, `BIMFilterEngine`, `BIMBulkEditEngine`, `BulkEditableBIMItem` (`BIMEditableElement` + `BulkEditableBIMItem`).
2. **`02_Hygiene/`** — `SpatialVoxelGrid` (inverse-distance `confidence / d²` fusion, free-space ray carving, `ARAnchor` submap realignment, `Tentative → Confirmed → Converged`), `IntegrityAutoCleaner` (**0 raw XYZ coordinates mutated**), `AdaptiveSurfaceCoarsener`, `PointCloudProcessor`.
3. **`03_DatumAndAlignment/`** — `SpatialReferenceSystem` (`ENGCRS`/EPSG `PROJCRS` WKT2, `WKT2Validator`, `IfcMapConversion`, closed-form 2D+Z Helmert `ControlPointRegistrationSolver`).
4. **`04_TopologyAndModeling/`** — `SceneTopologyGraph` (bulk Voxel-PCA surface field, stack-allocated Jacobi 3×3 eigensolver, normal-consistent coplanar patch segmentation, occupied-cell concave L-shaped contour `.freeSilhouette` & dihedral edges), `SpatialRelationshipEngine` (3/5/7-pt conditioned local-consensus planes, 4-stage open-edge limits, `+Normal` extrusion), `MEPPrimitiveEngine` (Kåsa circle fit, rectangular ducts, parallel banks), `StructuralIntersectionEngine`, `WallOpeningDetector`, `SpatialAutoClassifier` (6-stage deterministic constraint solver fusing topology + neural priors).
5. **`05_VerificationQA/`** — `RaycastPicker` (snap-to-point picking & 3D overlay projection).
6. **`06_SyntheticQA/`** — `SyntheticRoomGenerator` & `CommercialStressSuiteGenerator` (`12m × 9m` noisy ~220k QA/QC floorplate with `SyntheticGroundTruthManifest`).

---

## 2. Clean-Room MIT `geomapi` Integration Roadmap

All algorithms below are clean-room native Swift 6 + `simd` + `Accelerate` reimplementations of concepts studied from `KU-Leuven-Geomatics/geomapi` (MIT License) — zero Python or C++ runtime dependencies:

### Phase B — Raw Scan Hygiene (Submap Loop-Closure Stitch)
- **Huber / Normal-Consistent Surfel Voxels:** Track running unit normal `n_avg` + Welford variance `M2` per voxel; reject backface bleed (`dot(n_new, n_avg) < 0.35`) and apply Huber weight decay when residual `> 1.5 × voxelSize`.
- **1-Tap Submap Loop-Closure ICP Stitch:** Fast Point-to-Plane ICP across overlapping `ARAnchor` submaps + eigen-quaternion pose averaging (`Σ w_i q_i q_iᵀ`, solved with our zero-alloc Jacobi solver), preserving immutable `raw_points.bin`.

### Phase C — Datum & Verify (`3D Reference IFC` + `USIBD LOA 10–50`)
- **Unified Pure-Swift 3D Reference IFC Parser:** Single `.ifc` import extracts both schema templates (`IFCSchemaTemplate`) and world-space 3D geometry (`IfcLocalPlacement` transform chain + `IfcExtrudedAreaSolid`, `IfcFacetedBrep`, `IfcTriangulatedFaceSet`) → OBBs + triangle meshes.
- **Scan-to-BIM Auto-Alignment Engine:** WKT2 CRS pre-alignment → coarse 2D footprint / PCA orientation → fine Point-to-Plane ICP (Kabsch/SVD via `Accelerate`/`simd`).
- **Normal-Weighted Scan-vs-BIM Matching & LOA Grading:**
  - Similarity score: `S = w_n · |n_scan · n_ref|³ + w_d · (t_00 - d) / t_00` (`w_d = 0.62`, `w_n = 0.38`, `t_00 = 0.15 m`, acceptance `S ≥ 0.70`).
  - Full **USIBD LOA 10–50** grading at 95% confidence (with optional custom Trade Tolerance override) persisted to **`Pset_ScanToBIMAccuracy`** inside IFC4 exports.
- **Occlusion-Aware Percentage of Coverage (PoC):** Sample reference BIM faces uniformly and cast posed keyframe rays to distinguish **Verified**, **Out-of-Tolerance**, **Occluded (Never Seen)**, and **Truly Missing**.

### Phase D — Deliver (`True-Scale 2D Metric Orthophotos`)
- **Floor Plan Cut Slice:** Configurable AFF cut height (`5–10 mm/px` GSD), top-down orthographic rasterization.
- **Selected Wall Elevation Orthos:** Projected onto wall local `(U, V)` plane.
- **Outputs:** `.png` + 6-line georeferenced **`.pgw`/`.tfw` world file** + `.wkt2` CRS sidecar + optional projected `IfcWall`/opening/penetration vector linework for Revit/AutoCAD/Civil 3D underlays.

---

## 3. ISO 10303-21 Unification Contract

Both `IFC4Exporter` (`.ifc`) and `STEPAP242Exporter` (`.stp`) consume the exact same right-handed Z-Up **`BIMAssemblyTree`** produced by `BIMAssemblyTreeBuilder`:
- Preserves parent-child hierarchy (`Project → Site → Building → Storey → Space → Element → Opening/Penetration`).
- Guarantees `+Normal` extrusion direction away from the scanned surface.
- Ready for future recursive MCAD child assemblies (screws → plate → doorknob → door) under `[BACKLOG-MCAD-CHILD-UI]`.
