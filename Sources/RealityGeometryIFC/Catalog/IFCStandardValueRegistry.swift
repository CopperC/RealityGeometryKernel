import Foundation
import RealityGeometryCore

/// Standardized IFC authoring field categories backed by the 3-tier picklist hierarchy.
public enum IFCStandardFieldKind: String, CaseIterable, Sendable {
    case predefinedType
    case objectType
    case building
    case storey
    case zone
    case fireRating
    case acousticRating
    case wallMaterial
    case slabFinishMaterial
    case mepSystemClassification
    case mepMaterial
    case mepTypeSchedule
    case openingHardwareGlazing
    case penetrationFirestop
    case wallBaseConstraint
    case wallTopConstraint
    case familyName
    case typeName
}

/// Deduplicated 4-tier picklist: Project Template -> My Custom Values -> buildingSMART Standard -> Regional Industry Presets.
public struct StandardizedPicklistGroups: Equatable, Sendable {
    public var templateValues: [String]
    public var customValues: [String]
    public var standardEnumValues: [String]
    public var industryPresets: [String]
    public var industrySectionTitle: String

    public init(
        templateValues: [String] = [],
        customValues: [String] = [],
        standardEnumValues: [String] = [],
        industryPresets: [String] = [],
        industrySectionTitle: String = "Industry Standard (NA)"
    ) {
        self.templateValues = templateValues
        self.customValues = customValues
        self.standardEnumValues = standardEnumValues
        self.industryPresets = industryPresets
        self.industrySectionTitle = industrySectionTitle
    }

    public var allValues: [String] {
        templateValues + customValues + standardEnumValues + industryPresets
    }

    public var isEmpty: Bool {
        templateValues.isEmpty && customValues.isEmpty && standardEnumValues.isEmpty && industryPresets.isEmpty
    }
}

/// Element and project context driving catalog lookups and regional preset selection.
public struct IFCValueContext: Sendable {
    public var schemaTarget: IFCSchemaTarget
    public var ifcEntity: String
    public var semanticClass: SemanticClass
    public var unitSystem: MeasurementUnitSystem
    public var activeTemplate: IFCSchemaTemplate?

    public init(
        schemaTarget: IFCSchemaTarget = .ifc4,
        ifcEntity: String = "IfcWall",
        semanticClass: SemanticClass = .wall,
        unitSystem: MeasurementUnitSystem = .imperial,
        activeTemplate: IFCSchemaTemplate? = nil
    ) {
        self.schemaTarget = schemaTarget
        self.ifcEntity = ifcEntity
        self.semanticClass = semanticClass
        self.unitSystem = unitSystem
        self.activeTemplate = activeTemplate
    }
}

/// Zero-dependency 3-tier standardized IFC value provider uniting active Project Templates,
/// the bundled buildingSMART SQLite schema catalog (`IFC4` / `IFC4X3_ADD2`), and regional
/// North America (`IBC`/`UL`/`ASTM`/`STC`) or Metric/EN (`EI`/`Rw`/`mm`) controlled vocabularies.
public enum IFCStandardValueRegistry {
    public static func picklist(
        for field: IFCStandardFieldKind,
        context: IFCValueContext,
        catalog: IFCStandardCatalogStore = .shared,
        customValues: [String] = []
    ) -> StandardizedPicklistGroups {
        let isMetric = context.unitSystem == .metric
        let industryTitle = isMetric ? "Industry Standard (Metric / EN)" : "Industry Standard (NA)"

        var tier1: [String] = []
        var tier2: [String] = []
        var tier3: [String] = []

        switch field {
        case .predefinedType:
            if let rule = context.activeTemplate?.classRule(for: context.semanticClass),
               !rule.defaultPredefinedType.isEmpty,
               rule.defaultPredefinedType.uppercased() != "NOTDEFINED" {
                tier1 = [rule.defaultPredefinedType.uppercased()]
            }
            let catalogTypes = catalog.predefinedTypes(schema: context.schemaTarget, entityName: context.ifcEntity).map(\.typeName)
            if !catalogTypes.isEmpty {
                tier2 = catalogTypes
            } else if context.semanticClass == .wall {
                tier2 = IFCWallPredefinedType.allCases.map(\.rawValue)
            } else {
                tier2 = ["NOTDEFINED", "USERDEFINED"]
            }

        case .objectType:
            if let rule = context.activeTemplate?.classRule(for: context.semanticClass) {
                tier1 = rule.availableObjectTypes
            }
            tier3 = defaultObjectTypes(for: context.semanticClass, isMetric: isMetric)

        case .building:
            if let tmpl = context.activeTemplate {
                tier1 = [tmpl.defaultBuildingName, tmpl.defaultProjectName].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            }

        case .storey:
            tier1 = context.activeTemplate?.storeyLevels ?? []
            tier3 = standardLevels

        case .zone:
            tier3 = standardZones

        case .fireRating:
            tier1 = templateAllowedValues(matching: "FireRating", in: context.activeTemplate)
            tier3 = isMetric ? metricFireRatings : naFireRatings

        case .acousticRating:
            tier1 = templateAllowedValues(matching: "AcousticRating", in: context.activeTemplate)
            tier3 = isMetric ? metricAcousticRatings : naAcousticRatings

        case .wallMaterial:
            tier1 = templateAllowedValues(matching: "Material", in: context.activeTemplate)
            tier3 = wallMaterials

        case .slabFinishMaterial:
            tier1 = templateAllowedValues(matching: "FinishMaterial", in: context.activeTemplate)
            tier3 = isMetric ? metricSlabFinishes : naSlabFinishes

        case .mepSystemClassification:
            tier1 = templateAllowedValues(matching: "SystemClassification", in: context.activeTemplate)
            tier3 = mepSystems(for: context.semanticClass)

        case .mepMaterial:
            tier1 = templateAllowedValues(matching: "Material", in: context.activeTemplate)
            tier3 = mepMaterials(for: context.semanticClass)

        case .mepTypeSchedule:
            tier3 = mepSchedules(for: context.semanticClass, isMetric: isMetric)

        case .openingHardwareGlazing:
            tier3 = openingHardwarePresets

        case .penetrationFirestop:
            tier3 = penetrationFirestopPresets

        case .wallBaseConstraint:
            tier1 = context.activeTemplate?.storeyLevels ?? []
            tier3 = standardLevels

        case .wallTopConstraint:
            tier1 = context.activeTemplate?.storeyLevels ?? []
            tier3 = ["Unconnected", "Up to Level: Above", "Bottom of Deck / Structure"] + standardLevels

        case .familyName:
            tier3 = defaultFamilies(for: context.semanticClass)

        case .typeName:
            tier3 = defaultTypeNames(for: context.semanticClass, isMetric: isMetric)
        }

        return deduplicated(
            tier1: tier1,
            custom: customValues,
            tier2: tier2,
            tier3: tier3,
            industryTitle: industryTitle
        )
    }

    public static func propertyValuePicklist(
        psetName: String,
        property: IFCStandardPropertyRecord,
        context: IFCValueContext,
        customValues: [String] = []
    ) -> StandardizedPicklistGroups {
        let isMetric = context.unitSystem == .metric
        let industryTitle = isMetric ? "Industry Standard (Metric / EN)" : "Industry Standard (NA)"

        let tier1: [String] = context.activeTemplate?.propertyRules
            .filter { $0.propertySetName == psetName && $0.propertyName == property.propName }
            .flatMap(\.allowedValues) ?? []

        let tier2: [String] = if !property.allowedValues.isEmpty {
            property.allowedValues
        } else if property.dataType == .boolean {
            ["True", "False"]
        } else {
            []
        }

        let tier3: [String] = switch property.propName {
        case "FireRating": isMetric ? metricFireRatings : naFireRatings
        case "AcousticRating": isMetric ? metricAcousticRatings : naAcousticRatings
        case "Material": context.semanticClass == .wall ? wallMaterials : mepMaterials(for: context.semanticClass)
        case "FinishMaterial": isMetric ? metricSlabFinishes : naSlabFinishes
        case "SystemClassification": mepSystems(for: context.semanticClass)
        default: []
        }

        return deduplicated(
            tier1: tier1,
            custom: customValues,
            tier2: tier2,
            tier3: tier3,
            industryTitle: industryTitle
        )
    }

    private static func deduplicated(
        tier1: [String],
        custom: [String],
        tier2: [String],
        tier3: [String],
        industryTitle: String
    ) -> StandardizedPicklistGroups {
        var seen = Set<String>()
        func takeUnique(_ source: [String]) -> [String] {
            var out: [String] = []
            for raw in source {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let key = trimmed.lowercased()
                if seen.insert(key).inserted {
                    out.append(trimmed)
                }
            }
            return out
        }
        return StandardizedPicklistGroups(
            templateValues: takeUnique(tier1),
            customValues: takeUnique(custom),
            standardEnumValues: takeUnique(tier2),
            industryPresets: takeUnique(tier3),
            industrySectionTitle: industryTitle
        )
    }

    private static func templateAllowedValues(matching propName: String, in template: IFCSchemaTemplate?) -> [String] {
        guard let template else { return [] }
        return template.propertyRules
            .filter { $0.propertyName.caseInsensitiveCompare(propName) == .orderedSame }
            .flatMap(\.allowedValues)
    }

    // MARK: - Regional & Discipline Controlled Vocabularies

    private static let standardLevels = [
        "Basement", "Level 1", "Level 2", "Level 3", "Level 4", "Mezzanine", "Penthouse", "Roof",
    ]

    private static let standardZones = [
        "Mechanical Room", "Electrical Room", "Corridor", "Office", "Restroom",
        "Lobby", "Stairwell", "Plenum / Ceiling Space", "Exterior",
    ]

    private static let naFireRatings = [
        "Non-Rated", "30 min (UL)", "45 min (UL)", "1-Hr (UL)", "90 min (UL)", "2-Hr (UL)", "3-Hr (UL)", "4-Hr (UL)",
    ]

    private static let metricFireRatings = [
        "Non-Rated", "EI 30", "EI 45", "EI 60", "EI 90", "EI 120", "EI 180", "EI 240",
    ]

    private static let naAcousticRatings = [
        "Unrated", "STC 35", "STC 40", "STC 45", "STC 50", "STC 55", "STC 60", "STC 65",
    ]

    private static let metricAcousticRatings = [
        "Unrated", "Rw 35 dB", "Rw 40 dB", "Rw 45 dB", "Rw 50 dB", "Rw 55 dB", "Rw 60 dB",
    ]

    private static let wallMaterials = [
        "Concrete Masonry Unit (CMU)",
        "Metal Stud / Gypsum Board",
        "Wood Stud / Gypsum Board",
        "Shaftliner Gypsum / C-H Stud",
        "Cast-in-Place Concrete",
        "Precast Concrete",
        "Brick Masonry",
        "Brick Veneer / Metal Stud",
        "EIFS / Metal Stud",
        "Curtain Wall Glazing",
        "Insulated Metal Panel (IMP)",
        "Acoustic Partition",
    ]

    private static let naSlabFinishes = [
        "Cast-in-Place Concrete", "Troweled Concrete", "Post-Tensioned Concrete Slab",
        "Composite Metal Deck + Concrete", "2'×4' ACT Grid", "2'×2' ACT Grid",
        "Gypsum Board Ceiling", "Epoxy Flooring", "Sealed Concrete", "VCT / LVT Tile",
        "Ceramic / Porcelain Tile", "Raised Access Floor (24\"×24\")", "Exposed Structure / Deck",
    ]

    private static let metricSlabFinishes = [
        "Cast-in-Place Concrete", "Troweled Concrete", "Post-Tensioned Concrete Slab",
        "Composite Metal Deck + Concrete", "600×1200 mm ACT Grid", "600×600 mm ACT Grid",
        "Gypsum Board Ceiling", "Epoxy Flooring", "Sealed Concrete", "LVT / Vinyl Tile",
        "Ceramic / Porcelain Tile", "Raised Access Floor (600×600 mm)", "Exposed Structure / Deck",
    ]

    private static let openingHardwarePresets = [
        "Hollow Metal Frame / Closer / Panic",
        "Hollow Metal / Mortise Lockset",
        "Wood Solid Core / Lever Latch",
        "Aluminum Storefront / Double Glazed Low-E",
        "Curtain Wall / Tempered IGU",
        "Fire-Rated Self-Closing Assembly",
        "Access Panel / Keyed Latch",
    ]

    private static let penetrationFirestopPresets = [
        "UL Classified Intumescent Sealant",
        "Galvanized Steel Sleeve + Mineral Wool",
        "Cast-In Firestop Collar (PVC/CPVC)",
        "Firestop Pillow / Modular Block",
        "Conduit Firestop Pathway (EZ-Path)",
        "Acoustic Sealant Only (Non-Rated)",
    ]

    private static func mepSystems(for semanticClass: SemanticClass) -> [String] {
        switch semanticClass {
        case .pipe, .pipeFitting:
            [
                "Domestic Cold Water", "Domestic Hot Water", "Domestic Hot Water Recirc",
                "Sanitary Waste", "Sanitary Vent", "Storm Drain",
                "Chilled Water Supply", "Chilled Water Return",
                "Heating Hot Water Supply", "Heating Hot Water Return",
                "Fire Protection Wet", "Fire Protection Dry",
                "Natural Gas", "Compressed Air", "Condensate Drain",
            ]
        case .duct, .ductFitting:
            [
                "Supply Air", "Return Air", "Exhaust Air", "Outside Air",
                "Transfer Air", "Relief Air", "Smoke Exhaust",
            ]
        case .conduit, .distributionControl:
            [
                "Power 120/208V", "Power 277/480V", "Emergency Power",
                "Fire Alarm", "Low-Voltage / Data", "Lighting Control", "BAS / Controls",
            ]
        default:
            [
                "Domestic Cold Water", "Chilled Water Supply", "Supply Air",
                "Return Air", "Power 120/208V", "Fire Alarm",
            ]
        }
    }

    private static func mepMaterials(for semanticClass: SemanticClass) -> [String] {
        switch semanticClass {
        case .pipe, .pipeFitting:
            [
                "Copper Type L", "Copper Type K", "Copper Type M",
                "Carbon Steel Sch 40", "Carbon Steel Sch 80",
                "Stainless Steel 304", "Stainless Steel 316",
                "PVC Sch 40", "CPVC", "Cast Iron No-Hub", "PEX-A", "Ductile Iron",
            ]
        case .duct, .ductFitting:
            [
                "Galvanized Sheet Metal", "Spiral Galvanized", "Aluminum Sheet Metal",
                "Stainless Steel Duct", "Fiberglass Duct Board", "Flexible Insulated Duct",
            ]
        case .conduit, .distributionControl:
            [
                "EMT", "IMC", "RMC / Rigid Galvanized Steel",
                "PVC Sch 40 Conduit", "FMC / Liquidtight Flex", "Aluminum Cable Tray",
            ]
        default:
            ["Copper Type L", "Carbon Steel Sch 40", "Galvanized Sheet Metal", "EMT", "PVC Sch 40"]
        }
    }

    private static func mepSchedules(for semanticClass: SemanticClass, isMetric: Bool) -> [String] {
        switch semanticClass {
        case .pipe, .pipeFitting:
            ["Schedule 40", "Schedule 80", "Type L Copper", "Type K Copper", "SDR 35", "Class 52 Ductile Iron"]
        case .duct, .ductFitting:
            isMetric
                ? ["500 Pa Low Pressure", "1000 Pa Medium Pressure", "1500 Pa High Pressure", "Double-Wall Acoustic"]
                : ["2\" WG Low Pressure", "4\" WG Medium Pressure", "6\" WG High Pressure", "Double-Wall Acoustic"]
        case .conduit, .distributionControl:
            ["Standard EMT", "Set-Screw EMT", "Compression Rain-Tight", "Rigid Threaded", "Liquid-Tight"]
        default:
            ["Schedule 40", "Type L Copper", "Standard EMT"]
        }
    }

    private static func defaultObjectTypes(for semanticClass: SemanticClass, isMetric: Bool) -> [String] {
        switch semanticClass {
        case .wall:
            RevitWallAssemblyPreset.allCases.map { "Basic Wall:\($0.rawValue)" }
        case .floor:
            isMetric
                ? ["Floor:Concrete 150 mm", "Floor:Concrete 200 mm", "Floor:Composite Metal Deck 140 mm", "Floor:Epoxy Coated Slab", "Floor:Raised Access Floor 600 mm"]
                : ["Floor:Generic 6\" Concrete", "Floor:Generic 8\" Concrete", "Floor:Composite Metal Deck 5 1/2\"", "Floor:Epoxy Coated Slab", "Floor:Raised Access Floor 24\""]
        case .ceiling:
            isMetric
                ? ["Compound Ceiling:600×1200 mm ACT System", "Compound Ceiling:600×600 mm ACT System", "Compound Ceiling:16 mm GWB on Metal Stud", "Basic Ceiling:Exposed Structure"]
                : ["Compound Ceiling:2'×4' ACT System", "Compound Ceiling:2'×2' ACT System", "Compound Ceiling:5/8\" GWB on Metal Stud", "Basic Ceiling:Exposed Structure"]
        case .door:
            isMetric
                ? ["Single-Flush:900 × 2100 mm HM", "Double-Flush:1800 × 2100 mm HM", "Single-Wood:900 × 2100 mm Solid Core", "Overhead Rolling:3000 × 3000 mm"]
                : ["Single-Flush:36\" × 84\" Hollow Metal", "Double-Flush:72\" × 84\" Hollow Metal", "Single-Wood:36\" × 84\" Solid Core", "Overhead Rolling:10' × 10'"]
        case .window:
            isMetric
                ? ["Fixed Window:1200 × 1500 mm Storefront Low-E", "Fixed Window:900 × 1200 mm Aluminum", "Curtain Panel:Tempered IGU"]
                : ["Fixed Window:Storefront Low-E", "Fixed Window:Aluminum 48\" × 60\"", "Curtain Panel:Tempered IGU"]
        case .surface:
            ["Casework:Base Cabinet 24\" D", "Countertop:Solid Surface / Laminate", "Worktable:Stainless Steel Utility"]
        case .object:
            ["Equipment:Generic Skid / Unit", "Casework:Tall Storage Cabinet", "Furniture:Workstation / Desk"]
        case .trim:
            ["Molding:4\" Rubber Cove Base", "Trim:Aluminum Corner Guard", "Flashing:Sheet Metal Coping"]
        case .pipe:
            ["Pipe Types:Copper Type L", "Pipe Types:Carbon Steel Sch 40", "Pipe Types:Stainless Steel 304", "Pipe Types:PVC Sch 40", "Pipe Types:Cast Iron No-Hub"]
        case .conduit:
            ["Conduit without Fittings:EMT", "Conduit with Fittings:RMC Rigid Steel", "Conduit:PVC Sch 40", "Cable Tray:Ladder 12\" W"]
        case .duct:
            ["Rectangular Duct:Radius Elbows / Galvanized", "Round Duct:Spiral Galvanized", "Double-Wall Acoustic Duct"]
        case .penetration:
            ["Wall Opening:Firestop Sleeve", "Floor Opening:Cast-in Collar", "Shaft Opening:Rated Chase"]
        case .column:
            isMetric
                ? ["Steel Column:W250×49 (UC)", "Steel Column:HSS 200×200×10", "Concrete Column:450×450 mm CIP", "Concrete Column:Ø400 mm Round"]
                : ["Steel Column:W10×49", "Steel Column:W12×65", "Steel Column:HSS 8×8×3/8", "Concrete Column:18\"×18\" CIP", "Concrete Column:16\" Round"]
        case .beam:
            isMetric
                ? ["Steel Beam:W410×54 (UB)", "Steel Beam:HSS 250×150×10", "Concrete Beam:300×600 mm CIP", "Open-Web Joist:K-Series"]
                : ["Steel Beam:W16×36", "Steel Beam:W18×50", "Steel Beam:W21×62", "Concrete Beam:12\"×24\" CIP", "Open-Web Joist:18K5"]
        case .footing:
            isMetric
                ? ["Spread Footing:1800×1800×450 mm", "Strip Footing:600×300 mm", "Equipment Pad:150 mm Housekeeping"]
                : ["Spread Footing:72\"×72\"×18\"", "Strip Footing:24\"×12\"", "Equipment Pad:6\" Housekeeping"]
        case .stair:
            ["Assembled Stair:Steel Pan Concrete Fill", "Cast-in-Place Stair:Monolithic Concrete", "Industrial Stair:Open Metal Grating"]
        case .ramp:
            ["Concrete Ramp:ADA 1:12 Slope", "Steel Ramp:Diamond Plate Utility"]
        case .railing:
            ["Railing:1.5\" Pipe Guardrail 42\"", "Railing:Aluminum Glass Balustrade", "Handrail:Wall-Mounted ADA"]
        case .roof:
            isMetric
                ? ["Basic Roof:TPO Membrane / Rigid Insul 150 mm", "Basic Roof:Standing Seam Metal", "Basic Roof:Built-Up Tar & Gravel"]
                : ["Basic Roof:TPO Membrane / Rigid Insul 6\"", "Basic Roof:Standing Seam Metal", "Basic Roof:Built-Up Gravel"]
        case .curtainWall:
            ["Curtain Wall:Exterior Glazing 2.5\"×6\" Mullion", "Curtain Wall:Storefront 2\"×4.5\" Framing", "Curtain Wall:Unitized High-Rise"]
        case .flowTerminal:
            ["Air Terminal:Supply Diffuser 24\"×24\"", "Air Terminal:Return Grille 24\"×24\"", "Plumbing Fixture:Lavatory / Sink", "Plumbing Fixture:Floor Drain"]
        case .distributionControl:
            ["Electrical Panel:200A 120/208V MCB", "Electrical Panel:400A 277/480V", "Control Panel:BAS / DDC Cabinet", "Disconnect Switch:60A NEMA 3R"]
        case .pipeFitting:
            ["Pipe Fitting:90° Long Radius Elbow", "Pipe Fitting:Tee / Reducing Tee", "Pipe Fitting:Ball / Gate Valve"]
        case .ductFitting:
            ["Duct Fitting:90° Radius Elbow", "Duct Fitting:Concentric Transition", "Duct Fitting:Volume Control Damper"]
        case .space:
            ["IfcSpace:Mechanical / Utility Room", "IfcSpace:Occupied Office Zone", "IfcSpace:Circulation / Corridor", "IfcSpace:Plenum / Ceiling Void"]
        case .unclassified:
            ["Proxy:Unclassified Assembly"]
        }
    }

    private static func defaultFamilies(for semanticClass: SemanticClass) -> [String] {
        switch semanticClass {
        case .wall: ["Basic Wall", "Curtain Wall", "Stacked Wall"]
        case .floor: ["Floor", "Structural Foundation Slab", "Composite Metal Deck"]
        case .ceiling: ["Compound Ceiling", "Basic Ceiling", "Specialty Baffle Ceiling"]
        case .door: ["Single-Flush", "Double-Flush", "Single-Glass", "Overhead Rolling", "Double-Fire Rated"]
        case .window: ["Fixed Window", "Casement", "Double-Hung", "Storefront Window"]
        case .surface: ["Casework", "Countertop", "Worktable"]
        case .object: ["Mechanical Equipment", "Casework", "Furniture", "Electrical Equipment"]
        case .trim: ["Wall Sweep", "Baseboard", "Corner Guard", "Flashing"]
        case .penetration: ["Wall Opening", "Pipe Sleeve", "Floor Opening", "Chase Opening"]
        case .pipe: ["Pipe Types"]
        case .duct: ["Rectangular Duct", "Round Duct", "Oval Duct"]
        case .conduit: ["Conduit without Fittings", "Conduit with Fittings", "Cable Tray"]
        case .column: ["Wide Flange Column", "HSS Structural Column", "Concrete Rectangular Column", "Concrete Round Column"]
        case .beam: ["Wide Flange Beam", "HSS Framing", "Concrete Rectangular Beam", "Open-Web Steel Joist"]
        case .footing: ["Isolated Footing", "Wall Foundation", "Housekeeping Pad"]
        case .stair: ["Assembled Stair", "Cast-in-Place Stair", "Precast Stair"]
        case .ramp: ["Concrete Ramp", "Steel Ramp"]
        case .railing: ["Pipe Railing", "Glass Railing", "Wall Handrail"]
        case .roof: ["Basic Roof", "Sloped Glazing", "Metal Deck Roof"]
        case .curtainWall: ["Curtain Wall", "Storefront System", "Unitized Facade"]
        case .flowTerminal: ["Air Terminal", "Plumbing Fixture", "Sprinkler Head", "Radiator / Diffuser"]
        case .distributionControl: ["Panelboard", "Switchgear", "Disconnect Switch", "Control Cabinet"]
        case .pipeFitting: ["Elbow", "Tee", "Reducer", "Flange", "Valve"]
        case .ductFitting: ["Duct Elbow", "Transition", "Tap / Takeoff", "Damper"]
        case .space: ["Room", "MEP Space", "Plenum Zone"]
        case .unclassified: ["Generic Model"]
        }
    }

    private static func defaultTypeNames(for semanticClass: SemanticClass, isMetric: Bool) -> [String] {
        switch semanticClass {
        case .wall:
            RevitWallAssemblyPreset.allCases.map(\.rawValue)
        case .floor:
            isMetric
                ? ["Concrete 100 mm", "Concrete 150 mm", "Concrete 200 mm", "Composite Deck 140 mm", "Raised Floor 600 mm"]
                : ["Generic 4\" Concrete", "Generic 6\" Concrete", "Generic 8\" Concrete", "Composite Deck 5 1/2\"", "Raised Floor 24\""]
        case .ceiling:
            isMetric
                ? ["600×1200 mm ACT", "600×600 mm ACT", "16 mm Gypsum Board", "Exposed Deck"]
                : ["2'×4' ACT System", "2'×2' ACT System", "5/8\" GWB", "Exposed Deck"]
        case .door:
            isMetric
                ? ["900 × 2100 mm HM", "1800 × 2100 mm HM", "900 × 2100 mm Wood", "3000 × 3000 mm Overhead"]
                : ["36\" × 84\" HM", "72\" × 84\" HM", "36\" × 84\" Wood", "10' × 10' Overhead"]
        case .window:
            isMetric
                ? ["1200 × 1500 mm Fixed", "900 × 1200 mm Fixed", "Storefront Low-E"]
                : ["48\" × 60\" Fixed", "36\" × 48\" Fixed", "Storefront Low-E"]
        case .pipe, .duct, .conduit:
            mepSchedules(for: semanticClass, isMetric: isMetric)
        case .column:
            isMetric ? ["W250×49", "HSS 200×200×10", "450×450 mm Concrete"] : ["W10×49", "W12×65", "HSS 8×8×3/8", "18\"×18\" Concrete"]
        case .beam:
            isMetric ? ["W410×54", "HSS 250×150×10", "300×600 mm Concrete"] : ["W16×36", "W18×50", "W21×62", "12\"×24\" Concrete"]
        case .footing:
            isMetric ? ["1800×1800×450 mm", "600×300 mm Strip", "150 mm Pad"] : ["72\"×72\"×18\"", "24\"×12\" Strip", "6\" Pad"]
        case .stair:
            ["Steel Pan Concrete", "Monolithic Concrete", "Open Metal Grating"]
        case .ramp:
            ["ADA 1:12 Concrete", "Steel Utility"]
        case .railing:
            ["42\" Pipe Guardrail", "42\" Glass Balustrade", "34\"–38\" Wall Handrail"]
        case .roof:
            isMetric ? ["TPO 150 mm Insul", "Standing Seam Metal", "Built-Up Gravel"] : ["TPO 6\" Insul", "Standing Seam Metal", "Built-Up Gravel"]
        case .curtainWall:
            ["2.5\"×6\" Exterior Glazing", "2\"×4.5\" Storefront", "Unitized Facade"]
        case .flowTerminal:
            ["24\"×24\" Supply Diffuser", "24\"×24\" Return Grille", "Wall Hung Sink", "Floor Drain"]
        case .distributionControl:
            ["200A 120/208V", "400A 277/480V", "BAS Control Cabinet", "60A Disconnect"]
        case .pipeFitting:
            ["90° LR Elbow", "Reducing Tee", "Ball Valve", "Slip-On Flange"]
        case .ductFitting:
            ["90° Radius Elbow", "Transition", "Branch Takeoff", "Volume Damper"]
        case .surface:
            ["24\" Deep Base Cabinet", "Solid Surface Counter", "Utility Table"]
        case .object:
            ["Equipment Skid", "Tall Storage Cabinet", "Standard Fixture"]
        case .trim:
            ["4\" Rubber Base", "Corner Guard", "Metal Coping"]
        case .penetration:
            ["Firestop Sleeve", "Cast-in Collar", "Rated Wall Opening"]
        case .space:
            ["Mechanical Room", "Office Zone", "Corridor", "Plenum"]
        case .unclassified:
            ["Generic"]
        }
    }
}
