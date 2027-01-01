# RealityGeometryKernel

Pure-Swift, zero-external-dependency Scan-to-Geometry & Scan-to-BIM geometric kernel powering **Field Reality Capture** (`PointCloudScanner`) across **iOS 18+**, **iPadOS 18+**, **macOS 15+**, and **visionOS 2+**.

---

## Package Architecture (Acyclic 3-Target DAG)

```text
RealityGeometryCore   (Foundation + simd — 100% pure cross-platform Swift)
   ├── RealityGeometryIFC    (ISO 10303-21 IFC4 & STEP AP242 + LAS/E57/PLY/USDZ/OBJ/PTS/RCP I/O)
   └── RealityGeometryMedia  (CoreGraphics + ImageIO + Vision — UV Atlas Baker, Vision Priors, future OrthoNode)
```

| Target | Responsibility | Dependencies |
| :--- | :--- | :--- |
| **`RealityGeometryCore`** | Point cloud models, `PosedKeyframe`, pure neural prior DTOs, `SpatialVoxelGrid` (ray carving & `ARAnchor` submaps), `IntegrityAutoCleaner`, `AdaptiveSurfaceCoarsener`, `SpatialReferenceSystem` (OGC WKT2 + Helmert solver), `SceneTopologyGraph`, `SpatialRelationshipEngine`, `MEPPrimitiveEngine`, `WallOpeningDetector`, `SpatialAutoClassifier`, `BIMFilterEngine`, `BIMBulkEditEngine`, `IFCSchemaTemplate`, `RaycastPicker`, and synthetic QA/QC suites. | None (Apple `Foundation` + `simd` only) |
| **`RealityGeometryIFC`** | Shared ISO 10303-21 `STEPFileWriter`, `IFC4Exporter`, `STEPAP242Exporter`, `LASExporter` (VLR 2112 WKT2), `E57Exporter`, `PLYExporter`, `USDZExporter`, `XYZCSVOBJExporters`, `PointCloudExporter`, and `PointCloudImporter` / `IndustrialPointCloudImporters` (`.las`, `.e57`, `.pts`, `.rcp`, `.ply`, `.xyz`, `.csv`). | `RealityGeometryCore` |
| **`RealityGeometryMedia`** | `MeshTextureBaker` (UV atlas baking from posed keyframes) and `VisionPriorAnalyzer` (on-device Neural Engine `VNGenerateImageFeaturePrintRequest` + `VNClassifyImageRequest` + `VNRecognizeTextRequest`). Planned Phase D: `MetricOrthophotoEngine` (`.png` + `.pgw`/`.tfw` + WKT2). | `RealityGeometryCore` |

---

## Standards Alignment

- **ISO 10303-21:** Unified `BIMAssemblyTree` driving both **`IFC4`** (`.ifc`) and **`STEP AP242`** (`.stp`).
- **OGC WKT2 (`ISO 19162:2019`):** First-class `ENGCRS` / EPSG `PROJCRS` + IFC4 `IfcMapConversion` + LAS 1.4 VLR 2112.
- **buildingSMART IFC4 & Revit/CSI Nomenclature:** Strict entity/predefined-type/mark formatting (e.g., `IfcFurniture [USERDEFINED] - Casework CW-01`).
- **USIBD LOA 10–50** *(Phase C)* & **MIT Clean-Room `geomapi` Concepts:** Mathematical reimplementation only — zero Python or third-party runtime dependencies.

---

## Headless macOS Build & Test

Run all kernel unit tests directly on macOS in **< 1 second** without booting an iOS simulator:

```bash
swiftformat --lint .
swiftlint lint --strict
swift test
```

## Documentation

- [GEOMETRY_AND_BIM_ENGINE_SPEC.md](docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md) — Algorithms, data contracts, and phased `geomapi` clean-room roadmap.
