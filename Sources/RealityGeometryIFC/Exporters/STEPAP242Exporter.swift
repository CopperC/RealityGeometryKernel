import Foundation
import RealityGeometryCore
import simd

/// Pure-Swift ISO 10303-21 **STEP AP242** exporter producing watertight manifold B-Rep solids (`mm` units)
/// and nested parent-child product assemblies for Autodesk Fusion 360 and Inventor.
public enum STEPAP242Exporter {
    public static func encode(context: BIMExportContext) -> Data {
        encode(tree: BIMAssemblyTreeBuilder.build(from: context))
    }

    public static func encode(tree: BIMAssemblyTree) -> Data {
        let writer = STEPFileWriter()
        let builder = STEPAP242Builder(writer: writer, tree: tree)
        return builder.emit()
    }
}

private final class STEPAP242Builder {
    let w: STEPFileWriter
    let tree: BIMAssemblyTree
    var geomContextID = 0
    var prodDefContextID = 0
    var prodContextID = 0
    var originPlacementID = 0
    let mmScale = 1000.0

    init(writer: STEPFileWriter, tree: BIMAssemblyTree) {
        w = writer
        self.tree = tree
    }

    func emit() -> Data {
        // 1. AP242 Application Context & Millimetre Units (Fusion / Inventor native)
        let appCtx = w.add("APPLICATION_CONTEXT('managed model based 3d engineering')")
        _ = w.add("APPLICATION_PROTOCOL_DEFINITION('international standard','ap242_managed_model_based_3d_engineering',2014,#\(appCtx))")
        prodContextID = w.add("PRODUCT_CONTEXT('',#\(appCtx),'mechanical')")
        prodDefContextID = w.add("PRODUCT_DEFINITION_CONTEXT('part definition',#\(appCtx),'design')")

        let lenUnit = w.add("(LENGTH_UNIT()NAMED_UNIT(*)SI_UNIT(.MILLI.,.METRE.))")
        let angUnit = w.add("(NAMED_UNIT(*)PLANE_ANGLE_UNIT()SI_UNIT($,.RADIAN.))")
        let saUnit = w.add("(NAMED_UNIT(*)SOLID_ANGLE_UNIT()SI_UNIT($,.STERADIAN.))")
        let uncertainty = w.add("UNCERTAINTY_MEASURE_WITH_UNIT(LENGTH_MEASURE(0.01),#\(lenUnit),'distance_accuracy_value','confusion accuracy')")
        geomContextID = w.add(
            "(GEOMETRIC_REPRESENTATION_CONTEXT(3)GLOBAL_UNCERTAINTY_ASSIGNED_CONTEXT((#\(uncertainty)))GLOBAL_UNIT_ASSIGNED_CONTEXT((#\(lenUnit),#\(angUnit),#\(saUnit)))REPRESENTATION_CONTEXT('Context #1','3D Context with UNIT and UNCERTAINTY'))"
        )

        originPlacementID = makeAxis2Placement3D(.identity)

        // 2. Root Assembly Product carrying WKT2 CRS & Forma Project reference metadata
        let rootName = tree.projectName
        let rootProd = w.add("PRODUCT(\(STEPFileWriter.quote(rootName)),\(STEPFileWriter.quote(rootName)),'AEC Field Reality Capture Assembly',(#\(prodContextID)))")
        let rootForm = w.add("PRODUCT_DEFINITION_FORMATION('1',$,#\(rootProd))")
        let rootPD = w.add("PRODUCT_DEFINITION('design',$,#\(rootForm),#\(prodDefContextID))")
        let rootPDS = w.add("PRODUCT_DEFINITION_SHAPE('',$,#\(rootPD))")
        let rootRep = w.add("SHAPE_REPRESENTATION('RootAssembly',(#\(originPlacementID)),#\(geomContextID))")
        _ = w.add("SHAPE_DEFINITION_REPRESENTATION(#\(rootPDS),#\(rootRep))")

        // Attach WKT2 CRS & Forma metadata as STEP descriptive property representation
        let crsItem = w.add("DESCRIPTIVE_REPRESENTATION_ITEM('WKT2_CRS',\(STEPFileWriter.quote(tree.spatialReference.wkt2)))")
        let formaItem = w.add("DESCRIPTIVE_REPRESENTATION_ITEM('FormaProject',\(STEPFileWriter.quote(tree.formaContext.formaProjectName)))")
        let propDef = w.add("PROPERTY_DEFINITION('Georeferencing_WKT2','WKT2 ISO 19162:2019 CRS Metadata',#\(rootPD))")
        let propRep = w.add("REPRESENTATION('WKT2_Properties',(#\(crsItem),#\(formaItem)),#\(geomContextID))")
        _ = w.add("PROPERTY_DEFINITION_REPRESENTATION(#\(propDef),#\(propRep))")

        // 3. Emit nested product assembly hierarchy recursively
        for node in tree.elements {
            emitAssemblyNode(node, parentPD: rootPD, parentPDS: rootPDS, parentRep: rootRep)
        }

        let header = STEPHeaderInfo(
            description: [
                "STEP AP242 Unified Manufacturing + AEC Assembly",
                "WKT2:\(tree.spatialReference.shortBadge)",
                "FormaProject:\(tree.formaContext.formaProjectName)",
            ],
            fileName: "\(tree.projectName).stp",
            schema: "AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"
        )
        return w.buildData(header: header)
    }

    private func emitAssemblyNode(_ node: BIMAssemblyNode, parentPD: Int, parentPDS: Int, parentRep: Int) {
        let label = STEPFileWriter.quote(node.name)
        let desc = STEPFileWriter.quote("\(node.ifcEntity) | \(node.objectType)")
        let partID = node.partNumber.flatMap { $0.isEmpty ? nil : $0 } ?? node.tag
        let prod = w.add("PRODUCT(\(STEPFileWriter.quote(partID)),\(label),\(desc),(#\(prodContextID)))")
        let form = w.add("PRODUCT_DEFINITION_FORMATION('1',$,#\(prod))")
        let pd = w.add("PRODUCT_DEFINITION('design',$,#\(form),#\(prodDefContextID))")
        let pds = w.add("PRODUCT_DEFINITION_SHAPE('',$,#\(pd))")

        var repItems: [Int] = [originPlacementID]
        if let solid = node.solid {
            let brepID: Int = switch solid {
            case let .extrudedBox(lx, wy, hz):
                emitBoxBRep(lengthX: lx * mmScale, widthY: wy * mmScale, heightZ: hz * mmScale, name: node.name)
            case let .extrudedCylinder(r, lz):
                emitCylinderBRep(radius: r * mmScale, lengthZ: lz * mmScale, name: node.name)
            }
            repItems.append(brepID)
        }
        let shapeRep = w.add("ADVANCED_BREP_SHAPE_REPRESENTATION(\(label),\(STEPFileWriter.refList(repItems)),#\(geomContextID))")
        _ = w.add("SHAPE_DEFINITION_REPRESENTATION(#\(pds),#\(shapeRep))")

        // Link child into parent via NEXT_ASSEMBLY_USAGE_OCCURRENCE + ITEM_DEFINED_TRANSFORMATION (mm)
        let childPlacementID = makeAxis2Placement3D(node.relativePlacement)
        let nauo = w.add("NEXT_ASSEMBLY_USAGE_OCCURRENCE(\(STEPFileWriter.quote(node.globalId)),\(label),$,#\(parentPD),#\(pd),$)")
        let uso = w.add("PRODUCT_DEFINITION_SHAPE('',$,#\(nauo))")
        let xform = w.add("ITEM_DEFINED_TRANSFORMATION('LocalPlacement',$,#\(originPlacementID),#\(childPlacementID))")
        let repRel = w.add("(REPRESENTATION_RELATIONSHIP('','',#\(shapeRep),#\(parentRep))REPRESENTATION_RELATIONSHIP_WITH_TRANSFORMATION(#\(xform))SHAPE_REPRESENTATION_RELATIONSHIP())")
        _ = w.add("CONTEXT_DEPENDENT_SHAPE_REPRESENTATION(#\(repRel),#\(uso))")

        // Recurse into openings, doors/windows, and manufactured child sub-assemblies (e.g. screws -> plate -> doorknob -> door)
        for child in node.children {
            emitAssemblyNode(child, parentPD: pd, parentPDS: pds, parentRep: shapeRep)
        }
    }

    private func makePoint(_ x: Double, _ y: Double, _ z: Double) -> Int {
        w.add("CARTESIAN_POINT('',(\(STEPFileWriter.real(x)),\(STEPFileWriter.real(y)),\(STEPFileWriter.real(z))))")
    }

    private func makeDir(_ x: Double, _ y: Double, _ z: Double) -> Int {
        w.add("DIRECTION('',(\(STEPFileWriter.real(x)),\(STEPFileWriter.real(y)),\(STEPFileWriter.real(z))))")
    }

    private func makeAxis2Placement3D(_ placement: LocalPlacement3D) -> Int {
        let o = placement.origin * mmScale
        let z = placement.axisZ
        let x = placement.refDirectionX
        let pt = makePoint(o.x, o.y, o.z)
        let dZ = makeDir(z.x, z.y, z.z)
        let dX = makeDir(x.x, x.y, x.z)
        return w.add("AXIS2_PLACEMENT_3D('',#\(pt),#\(dZ),#\(dX))")
    }

    /// Watertight 6-face closed box B-Rep (`8V, 12E, 6F`; Euler `8 - 12 + 6 = 2`) centered in XY, extruded `0...heightZ`.
    private func emitBoxBRep(lengthX: Double, widthY: Double, heightZ: Double, name: String) -> Int {
        let hx = max(0.5, lengthX * 0.5)
        let hy = max(0.5, widthY * 0.5)
        let h = max(0.5, heightZ)

        let coords: [(Double, Double, Double)] = [
            (-hx, -hy, 0), (hx, -hy, 0), (hx, hy, 0), (-hx, hy, 0),
            (-hx, -hy, h), (hx, -hy, h), (hx, hy, h), (-hx, hy, h),
        ]
        let pts = coords.map { makePoint($0.0, $0.1, $0.2) }
        let verts = pts.map { w.add("VERTEX_POINT('',#\($0))") }

        let edgePairs: [(Int, Int)] = [
            (0, 1), (1, 2), (2, 3), (3, 0), // 0..3 bottom
            (4, 5), (5, 6), (6, 7), (7, 4), // 4..7 top
            (0, 4), (1, 5), (2, 6), (3, 7), // 8..11 verticals
        ]
        let edges: [Int] = edgePairs.map { a, b in
            let ca = coords[a]
            let cb = coords[b]
            let dx = cb.0 - ca.0
            let dy = cb.1 - ca.1
            let dz = cb.2 - ca.2
            let len = max(1e-6, sqrt(dx * dx + dy * dy + dz * dz))
            let dir = makeDir(dx / len, dy / len, dz / len)
            let vec = w.add("VECTOR('',#\(dir),\(STEPFileWriter.real(len)))")
            let line = w.add("LINE('',#\(pts[a]),#\(vec))")
            return w.add("EDGE_CURVE('',#\(verts[a]),#\(verts[b]),#\(line),.T.)")
        }

        func makePlaneFace(loop: [(edge: Int, sense: Bool)], originIdx: Int, normal: (Double, Double, Double), refX: (Double, Double, Double)) -> Int {
            let oeIDs = loop.map { w.add("ORIENTED_EDGE('',*,*,#\(edges[$0.edge]),\(STEPFileWriter.bool($0.sense)))") }
            let edgeLoop = w.add("EDGE_LOOP('',\(STEPFileWriter.refList(oeIDs)))")
            let bound = w.add("FACE_OUTER_BOUND('',#\(edgeLoop),.T.)")
            let nDir = makeDir(normal.0, normal.1, normal.2)
            let xDir = makeDir(refX.0, refX.1, refX.2)
            let ax = w.add("AXIS2_PLACEMENT_3D('',#\(pts[originIdx]),#\(nDir),#\(xDir))")
            let surf = w.add("PLANE('',#\(ax))")
            return w.add("ADVANCED_FACE('',(#\(bound)),#\(surf),.T.)")
        }

        let faces = [
            makePlaneFace(loop: [(3, false), (2, false), (1, false), (0, false)], originIdx: 0, normal: (0, 0, -1), refX: (1, 0, 0)),
            makePlaneFace(loop: [(4, true), (5, true), (6, true), (7, true)], originIdx: 4, normal: (0, 0, 1), refX: (1, 0, 0)),
            makePlaneFace(loop: [(0, true), (9, true), (4, false), (8, false)], originIdx: 0, normal: (0, -1, 0), refX: (1, 0, 0)),
            makePlaneFace(loop: [(1, true), (10, true), (5, false), (9, false)], originIdx: 1, normal: (1, 0, 0), refX: (0, 1, 0)),
            makePlaneFace(loop: [(2, true), (11, true), (6, false), (10, false)], originIdx: 2, normal: (0, 1, 0), refX: (-1, 0, 0)),
            makePlaneFace(loop: [(3, true), (8, true), (7, false), (11, false)], originIdx: 3, normal: (-1, 0, 0), refX: (0, -1, 0)),
        ]
        let shell = w.add("CLOSED_SHELL('',\(STEPFileWriter.refList(faces)))")
        return w.add("MANIFOLD_SOLID_BREP(\(STEPFileWriter.quote(name)),#\(shell))")
    }

    /// Watertight analytical 2-half-cylinder B-Rep (`4V, 6E, 4F`; Euler `4 - 6 + 4 = 2`) with zero seam-edge ambiguity.
    private func emitCylinderBRep(radius: Double, lengthZ: Double, name: String) -> Int {
        let r = max(0.5, radius)
        let h = max(0.5, lengthZ)

        let p0 = makePoint(r, 0, 0)
        let p1 = makePoint(-r, 0, 0)
        let p2 = makePoint(r, 0, h)
        let p3 = makePoint(-r, 0, h)
        let v0 = w.add("VERTEX_POINT('',#\(p0))")
        let v1 = w.add("VERTEX_POINT('',#\(p1))")
        let v2 = w.add("VERTEX_POINT('',#\(p2))")
        let v3 = w.add("VERTEX_POINT('',#\(p3))")

        let cBotPt = makePoint(0, 0, 0)
        let cTopPt = makePoint(0, 0, h)
        let zUp = makeDir(0, 0, 1)
        let xPos = makeDir(1, 0, 0)
        let xNeg = makeDir(-1, 0, 0)
        let zDown = makeDir(0, 0, -1)

        let axBot = w.add("AXIS2_PLACEMENT_3D('',#\(cBotPt),#\(zUp),#\(xPos))")
        let axBotNeg = w.add("AXIS2_PLACEMENT_3D('',#\(cBotPt),#\(zUp),#\(xNeg))")
        let axTop = w.add("AXIS2_PLACEMENT_3D('',#\(cTopPt),#\(zUp),#\(xPos))")
        let axTopNeg = w.add("AXIS2_PLACEMENT_3D('',#\(cTopPt),#\(zUp),#\(xNeg))")

        let circB0 = w.add("CIRCLE('',#\(axBot),\(STEPFileWriter.real(r)))")
        let circB1 = w.add("CIRCLE('',#\(axBotNeg),\(STEPFileWriter.real(r)))")
        let circT0 = w.add("CIRCLE('',#\(axTop),\(STEPFileWriter.real(r)))")
        let circT1 = w.add("CIRCLE('',#\(axTopNeg),\(STEPFileWriter.real(r)))")

        let eb0 = w.add("EDGE_CURVE('',#\(v0),#\(v1),#\(circB0),.T.)")
        let eb1 = w.add("EDGE_CURVE('',#\(v1),#\(v0),#\(circB1),.T.)")
        let et0 = w.add("EDGE_CURVE('',#\(v2),#\(v3),#\(circT0),.T.)")
        let et1 = w.add("EDGE_CURVE('',#\(v3),#\(v2),#\(circT1),.T.)")

        let vUp = w.add("VECTOR('',#\(zUp),\(STEPFileWriter.real(h)))")
        let l0 = w.add("LINE('',#\(p0),#\(vUp))")
        let l1 = w.add("LINE('',#\(p1),#\(vUp))")
        let ev0 = w.add("EDGE_CURVE('',#\(v0),#\(v2),#\(l0),.T.)")
        let ev1 = w.add("EDGE_CURVE('',#\(v1),#\(v3),#\(l1),.T.)")

        func makeFace(_ loop: [(edge: Int, sense: Bool)], surface: Int) -> Int {
            let oeIDs = loop.map { w.add("ORIENTED_EDGE('',*,*,#\(edgesLookup($0.edge)),\(STEPFileWriter.bool($0.sense)))") }
            let el = w.add("EDGE_LOOP('',\(STEPFileWriter.refList(oeIDs)))")
            let fb = w.add("FACE_OUTER_BOUND('',#\(el),.T.)")
            return w.add("ADVANCED_FACE('',(#\(fb)),#\(surface),.T.)")
        }
        func edgesLookup(_ e: Int) -> Int { e }

        let botPlane = w.add("PLANE('',#\(w.add("AXIS2_PLACEMENT_3D('',#\(cBotPt),#\(zDown),#\(xPos))")))")
        let topPlane = w.add("PLANE('',#\(w.add("AXIS2_PLACEMENT_3D('',#\(cTopPt),#\(zUp),#\(xPos))")))")
        let cylSurf = w.add("CYLINDRICAL_SURFACE('',#\(axBot),\(STEPFileWriter.real(r)))")

        let faces = [
            makeFace([(eb1, false), (eb0, false)], surface: botPlane),
            makeFace([(et0, true), (et1, true)], surface: topPlane),
            makeFace([(eb0, true), (ev1, true), (et0, false), (ev0, false)], surface: cylSurf),
            makeFace([(eb1, true), (ev0, true), (et1, false), (ev1, false)], surface: cylSurf),
        ]
        let shell = w.add("CLOSED_SHELL('',\(STEPFileWriter.refList(faces)))")
        return w.add("MANIFOLD_SOLID_BREP(\(STEPFileWriter.quote(name)),#\(shell))")
    }
}
