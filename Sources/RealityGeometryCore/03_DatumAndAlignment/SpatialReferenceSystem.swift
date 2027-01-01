import Foundation
import simd

/// Canonical OGC WKT2 (`ISO 19162:2019`) linear units.
public enum CRSLinearUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case metre
    case internationalFoot
    case usSurveyFoot

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .metre: "metre (m)"
        case .internationalFoot: "foot (ft)"
        case .usSurveyFoot: "US survey foot (ftUS)"
        }
    }

    public var symbol: String {
        switch self {
        case .metre: "m"
        case .internationalFoot: "ft"
        case .usSurveyFoot: "ftUS"
        }
    }

    public var metersPerUnit: Double {
        switch self {
        case .metre: 1.0
        case .internationalFoot: 0.3048
        case .usSurveyFoot: 1200.0 / 3937.0
        }
    }

    public var wkt2UnitClause: String {
        switch self {
        case .metre: #"LENGTHUNIT["metre",1]"#
        case .internationalFoot: #"LENGTHUNIT["foot",0.3048]"#
        case .usSurveyFoot: #"LENGTHUNIT["US survey foot",0.3048006096012192]"#
        }
    }
}

/// buildingSMART Level of Georeferencing (LoGeoRef10..50) matching IFC4/IFC4.3 workflows.
public enum LoGeoRefLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case loGeoRef10 = "LoGeoRef10 (Local Engineering)"
    case loGeoRef20 = "LoGeoRef20 (Approx. Site Anchor)"
    case loGeoRef30 = "LoGeoRef30 (Site Origin + North)"
    case loGeoRef40 = "LoGeoRef40 (IfcMapConversion)"
    case loGeoRef50 = "LoGeoRef50 (Control-Point Registered)"

    public var id: String { rawValue }

    public var shortCode: String {
        switch self {
        case .loGeoRef10: "LoGeoRef10"
        case .loGeoRef20: "LoGeoRef20"
        case .loGeoRef30: "LoGeoRef30"
        case .loGeoRef40: "LoGeoRef40"
        case .loGeoRef50: "LoGeoRef50"
        }
    }
}

/// Curated WKT2 (`ISO 19162:2019`) coordinate reference system presets for AEC, Civil 3D, Revit & Forma LMV.
public enum CRSPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case localEngineeringMeters
    case localEngineeringFeet
    case wgs84UTM10N
    case wgs84UTM11N
    case wgs84UTM14N
    case wgs84UTM18N
    case nad83CAZone3ftUS
    case nad83NYLongIslandftUS
    case nad83TXCentralftUS
    case nad83WANorthftUS
    case customWKT2

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .localEngineeringMeters: "Local Engineering Grid (m)"
        case .localEngineeringFeet: "Local Engineering Grid (ft)"
        case .wgs84UTM10N: "WGS 84 / UTM zone 10N (EPSG:32610)"
        case .wgs84UTM11N: "WGS 84 / UTM zone 11N (EPSG:32611)"
        case .wgs84UTM14N: "WGS 84 / UTM zone 14N (EPSG:32614)"
        case .wgs84UTM18N: "WGS 84 / UTM zone 18N (EPSG:32618)"
        case .nad83CAZone3ftUS: "NAD83 / California zone 3 ftUS (EPSG:2227)"
        case .nad83NYLongIslandftUS: "NAD83 / New York Long Island ftUS (EPSG:2263)"
        case .nad83TXCentralftUS: "NAD83 / Texas Central ftUS (EPSG:2277)"
        case .nad83WANorthftUS: "NAD83 / Washington North ftUS (EPSG:2285)"
        case .customWKT2: "Custom WKT2 (Paste)"
        }
    }

    public var shortBadge: String {
        switch self {
        case .localEngineeringMeters, .localEngineeringFeet: "ENGCRS"
        case .customWKT2: "WKT2"
        default: epsgCode ?? "PROJCRS"
        }
    }

    public var epsgCode: String? {
        switch self {
        case .wgs84UTM10N: "EPSG:32610"
        case .wgs84UTM11N: "EPSG:32611"
        case .wgs84UTM14N: "EPSG:32614"
        case .wgs84UTM18N: "EPSG:32618"
        case .nad83CAZone3ftUS: "EPSG:2227"
        case .nad83NYLongIslandftUS: "EPSG:2263"
        case .nad83TXCentralftUS: "EPSG:2277"
        case .nad83WANorthftUS: "EPSG:2285"
        case .localEngineeringMeters, .localEngineeringFeet, .customWKT2: nil
        }
    }

    public var verticalDatum: String {
        switch self {
        case .localEngineeringMeters, .localEngineeringFeet:
            "Local Datum (Z-Up)"
        case .wgs84UTM10N, .wgs84UTM11N, .wgs84UTM14N, .wgs84UTM18N:
            "EGM2008 / NAVD88"
        case .nad83CAZone3ftUS, .nad83NYLongIslandftUS, .nad83TXCentralftUS, .nad83WANorthftUS:
            "NAVD88"
        case .customWKT2:
            "Unspecified"
        }
    }

    public var linearUnit: CRSLinearUnit {
        switch self {
        case .localEngineeringMeters, .wgs84UTM10N, .wgs84UTM11N, .wgs84UTM14N, .wgs84UTM18N, .customWKT2:
            .metre
        case .localEngineeringFeet:
            .internationalFoot
        case .nad83CAZone3ftUS, .nad83NYLongIslandftUS, .nad83TXCentralftUS, .nad83WANorthftUS:
            .usSurveyFoot
        }
    }

    /// Generates an ISO 19162:2019 WKT2 string suitable for LAS 1.4 VLR 2112, Civil 3D, Revit & Forma LMV.
    public func buildWKT2(name: String? = nil) -> String {
        let resolvedName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? displayName
        switch self {
        case .localEngineeringMeters, .localEngineeringFeet:
            let unit = linearUnit.wkt2UnitClause
            return """
            ENGCRS["\(resolvedName)",EDATUM["Scan Anchor Origin"],CS[Cartesian,3],AXIS["easting (X)",east,ORDER[1],\(unit)],AXIS["northing (Y)",north,ORDER[2],\(unit)],AXIS["up (Z)",up,ORDER[3],\(unit)]]
            """
        case .wgs84UTM10N:
            return utmWKT2(name: "WGS 84 / UTM zone 10N", zone: 10, centralMeridian: -123, code: 32610)
        case .wgs84UTM11N:
            return utmWKT2(name: "WGS 84 / UTM zone 11N", zone: 11, centralMeridian: -117, code: 32611)
        case .wgs84UTM14N:
            return utmWKT2(name: "WGS 84 / UTM zone 14N", zone: 14, centralMeridian: -99, code: 32614)
        case .wgs84UTM18N:
            return utmWKT2(name: "WGS 84 / UTM zone 18N", zone: 18, centralMeridian: -75, code: 32618)
        case .nad83CAZone3ftUS:
            return """
            PROJCRS["NAD83 / California zone 3 (ftUS)",BASEGEOGCRS["NAD83",DATUM["North American Datum 1983",ELLIPSOID["GRS 1980",6378137,298.257222101,LENGTHUNIT["metre",1]]]],CONVERSION["SPCS83 California zone 3 (US survey feet)",METHOD["Lambert Conic Conformal (2SP)",ID["EPSG",9802]],PARAMETER["Latitude of false origin",36.5],PARAMETER["Longitude of false origin",-120.5],PARAMETER["Latitude of 1st standard parallel",38.4333333333333],PARAMETER["Latitude of 2nd standard parallel",37.0666666666667],PARAMETER["Easting at false origin",6561666.667],PARAMETER["Northing at false origin",1640416.667]],CS[Cartesian,2],AXIS["easting (X)",east,ORDER[1],LENGTHUNIT["US survey foot",0.3048006096012192]],AXIS["northing (Y)",north,ORDER[2],LENGTHUNIT["US survey foot",0.3048006096012192]],ID["EPSG",2227]]
            """
        case .nad83NYLongIslandftUS:
            return """
            PROJCRS["NAD83 / New York Long Island (ftUS)",BASEGEOGCRS["NAD83",DATUM["North American Datum 1983",ELLIPSOID["GRS 1980",6378137,298.257222101,LENGTHUNIT["metre",1]]]],CONVERSION["SPCS83 New York Long Island zone (US survey feet)",METHOD["Lambert Conic Conformal (2SP)",ID["EPSG",9802]],PARAMETER["Latitude of false origin",40.1666666666667],PARAMETER["Longitude of false origin",-74],PARAMETER["Latitude of 1st standard parallel",41.0333333333333],PARAMETER["Latitude of 2nd standard parallel",40.6666666666667],PARAMETER["Easting at false origin",984250],PARAMETER["Northing at false origin",0]],CS[Cartesian,2],AXIS["easting (X)",east,ORDER[1],LENGTHUNIT["US survey foot",0.3048006096012192]],AXIS["northing (Y)",north,ORDER[2],LENGTHUNIT["US survey foot",0.3048006096012192]],ID["EPSG",2263]]
            """
        case .nad83TXCentralftUS:
            return """
            PROJCRS["NAD83 / Texas Central (ftUS)",BASEGEOGCRS["NAD83",DATUM["North American Datum 1983",ELLIPSOID["GRS 1980",6378137,298.257222101,LENGTHUNIT["metre",1]]]],CONVERSION["SPCS83 Texas Central zone (US survey feet)",METHOD["Lambert Conic Conformal (2SP)",ID["EPSG",9802]],PARAMETER["Latitude of false origin",29.6666666666667],PARAMETER["Longitude of false origin",-100.333333333333],PARAMETER["Latitude of 1st standard parallel",31.8833333333333],PARAMETER["Latitude of 2nd standard parallel",30.1166666666667],PARAMETER["Easting at false origin",2296583.333],PARAMETER["Northing at false origin",9842500]],CS[Cartesian,2],AXIS["easting (X)",east,ORDER[1],LENGTHUNIT["US survey foot",0.3048006096012192]],AXIS["northing (Y)",north,ORDER[2],LENGTHUNIT["US survey foot",0.3048006096012192]],ID["EPSG",2277]]
            """
        case .nad83WANorthftUS:
            return """
            PROJCRS["NAD83 / Washington North (ftUS)",BASEGEOGCRS["NAD83",DATUM["North American Datum 1983",ELLIPSOID["GRS 1980",6378137,298.257222101,LENGTHUNIT["metre",1]]]],CONVERSION["SPCS83 Washington North zone (US survey feet)",METHOD["Lambert Conic Conformal (2SP)",ID["EPSG",9802]],PARAMETER["Latitude of false origin",47],PARAMETER["Longitude of false origin",-120.833333333333],PARAMETER["Latitude of 1st standard parallel",48.7333333333333],PARAMETER["Latitude of 2nd standard parallel",47.5],PARAMETER["Easting at false origin",1640416.667],PARAMETER["Northing at false origin",0]],CS[Cartesian,2],AXIS["easting (X)",east,ORDER[1],LENGTHUNIT["US survey foot",0.3048006096012192]],AXIS["northing (Y)",north,ORDER[2],LENGTHUNIT["US survey foot",0.3048006096012192]],ID["EPSG",2285]]
            """
        case .customWKT2:
            return CRSPreset.localEngineeringMeters.buildWKT2(name: resolvedName)
        }
    }

    private func utmWKT2(name: String, zone: Int, centralMeridian: Int, code: Int) -> String {
        """
        PROJCRS["\(name)",BASEGEOGCRS["WGS 84",DATUM["World Geodetic System 1984",ELLIPSOID["WGS 84",6378137,298.257223563,LENGTHUNIT["metre",1]]]],CONVERSION["UTM zone \(zone)N",METHOD["Transverse Mercator",ID["EPSG",9807]],PARAMETER["Latitude of natural origin",0],PARAMETER["Longitude of natural origin",\(centralMeridian)],PARAMETER["Scale factor at natural origin",0.9996],PARAMETER["False easting",500000],PARAMETER["False northing",0]],CS[Cartesian,2],AXIS["easting (X)",east,ORDER[1],LENGTHUNIT["metre",1]],AXIS["northing (Y)",north,ORDER[2],LENGTHUNIT["metre",1]],ID["EPSG",\(code)]]
        """
    }
}

/// ISO 16739-1 `IfcMapConversion` parameters stored in `Float64` (`Double`) for survey-grade precision.
public struct IFCMapConversion: Codable, Equatable, Hashable, Sendable {
    public var eastings: Double
    public var northings: Double
    public var orthogonalHeight: Double
    public var xAxisAbscissa: Double
    public var xAxisOrdinate: Double
    public var scale: Double

    public init(
        eastings: Double = 0.0,
        northings: Double = 0.0,
        orthogonalHeight: Double = 0.0,
        xAxisAbscissa: Double = 1.0,
        xAxisOrdinate: Double = 0.0,
        scale: Double = 1.0
    ) {
        self.eastings = eastings
        self.northings = northings
        self.orthogonalHeight = orthogonalHeight
        self.xAxisAbscissa = xAxisAbscissa
        self.xAxisOrdinate = xAxisOrdinate
        self.scale = scale
    }

    /// Angle to True North (degrees clockwise from True North to Project North), normalized to `[0, 360)`.
    public var trueNorthAzimuthDegrees: Double {
        get {
            let deg = atan2(-xAxisOrdinate, xAxisAbscissa) * 180.0 / .pi
            let norm = deg.truncatingRemainder(dividingBy: 360.0)
            return norm < 0 ? norm + 360.0 : norm
        }
        set {
            let rad = newValue * .pi / 180.0
            xAxisAbscissa = cos(rad)
            xAxisOrdinate = -sin(rad)
        }
    }
}

/// Pairs a picked point in local ARKit Y-Up meters with a known target survey coordinate `(E, N, Elev)`.
public struct SurveyControlPoint: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var label: String
    public var localARKitX: Float
    public var localARKitY: Float
    public var localARKitZ: Float
    public var targetEasting: Double
    public var targetNorthing: Double
    public var targetElevation: Double
    public var isEnabled: Bool
    public var residualMeters: Double?

    public init(
        id: UUID = UUID(),
        label: String,
        localARKit: SIMD3<Float>,
        targetEasting: Double,
        targetNorthing: Double,
        targetElevation: Double,
        isEnabled: Bool = true,
        residualMeters: Double? = nil
    ) {
        self.id = id
        self.label = label
        localARKitX = localARKit.x
        localARKitY = localARKit.y
        localARKitZ = localARKit.z
        self.targetEasting = targetEasting
        self.targetNorthing = targetNorthing
        self.targetElevation = targetElevation
        self.isEnabled = isEnabled
        self.residualMeters = residualMeters
    }

    public var localARKit: SIMD3<Float> {
        SIMD3<Float>(localARKitX, localARKitY, localARKitZ)
    }

    /// Equivalent local BIM/WKT2 Z-Up coordinate in meters: `(X, -Z, Y)`.
    public var localZUpMeters: SIMD3<Double> {
        SpatialReferenceSystem.arkitToLocalZUp(localARKit)
    }
}

public struct WKT2ValidationResult: Equatable, Sendable {
    public let isValid: Bool
    public let rootKeyword: String?
    public let message: String
}

/// Validates syntactic soundness of OGC WKT2 (`ISO 19162:2019`) and legacy WKT1 definitions.
public enum WKT2Validator {
    private static let supportedRoots: Set<String> = [
        "ENGCRS", "PROJCRS", "GEOGCRS", "COMPOUNDCRS", "BOUNDCRS",
        "DERIVEDPROJCRS", "VERTCRS", "PROJCS", "LOCAL_CS", "GEOCCS", "GEOGCS",
    ]

    public static func validate(_ rawWKT: String) -> WKT2ValidationResult {
        let trimmed = rawWKT.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return WKT2ValidationResult(isValid: false, rootKeyword: nil, message: "WKT2 definition is empty.")
        }
        guard let openIdx = trimmed.firstIndex(of: "[") else {
            return WKT2ValidationResult(isValid: false, rootKeyword: nil, message: "Missing '[' after CRS root keyword.")
        }
        let keyword = String(trimmed[..<openIdx]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard supportedRoots.contains(keyword) else {
            return WKT2ValidationResult(
                isValid: false,
                rootKeyword: keyword,
                message: "Unsupported CRS root '\(keyword)'. Expected ENGCRS, PROJCRS, COMPOUNDCRS, etc."
            )
        }
        var depth = 0
        for ch in trimmed {
            if ch == "[" { depth += 1 }
            if ch == "]" {
                depth -= 1
                if depth < 0 {
                    return WKT2ValidationResult(isValid: false, rootKeyword: keyword, message: "Unmatched closing bracket ']'.")
                }
            }
        }
        guard depth == 0 else {
            return WKT2ValidationResult(isValid: false, rootKeyword: keyword, message: "Unbalanced brackets (\(depth) unclosed '[').")
        }
        return WKT2ValidationResult(isValid: true, rootKeyword: keyword, message: "Valid WKT2 • \(keyword)")
    }
}

public enum RegistrationSolverError: Error, LocalizedError, Sendable {
    case noEnabledControlPoints
    case degenerateBaseline

    public var errorDescription: String? {
        switch self {
        case .noEnabledControlPoints:
            "Enable or pick at least 1 control point before solving alignment."
        case .degenerateBaseline:
            "Control points are too close together horizontally. Pick points spread across the scan."
        }
    }
}

public struct RegistrationSolveResult: Equatable, Sendable {
    public let conversion: IFCMapConversion
    public let horizontalRMSMeters: Double
    public let verticalRMSMeters: Double
    public let rms3DMeters: Double
    public let perPointResidualsMeters: [UUID: Double]
}

/// Closed-form 2D+Z rigid Helmert solver registering local ARKit Z-Up coordinates onto target CRS coordinates.
public enum ControlPointRegistrationSolver {
    public static func solve(
        controlPoints: [SurveyControlPoint],
        linearUnit: CRSLinearUnit,
        fallbackAzimuthDegrees: Double = 0.0
    ) throws -> RegistrationSolveResult {
        let active = controlPoints.filter(\.isEnabled)
        guard !active.isEmpty else {
            throw RegistrationSolverError.noEnabledControlPoints
        }

        let unitPerMeter = 1.0 / linearUnit.metersPerUnit
        let locals = active.map { $0.localZUpMeters * unitPerMeter }
        let targets = active.map { SIMD3<Double>($0.targetEasting, $0.targetNorthing, $0.targetElevation) }

        let count = Double(active.count)
        let meanLocal = locals.reduce(SIMD3<Double>.zero, +) / count
        let meanTarget = targets.reduce(SIMD3<Double>.zero, +) / count

        let c: Double
        let s: Double
        if active.count == 1 {
            let rad = fallbackAzimuthDegrees * .pi / 180.0
            c = cos(rad)
            s = -sin(rad)
        } else {
            var sumA = 0.0
            var sumB = 0.0
            for i in 0 ..< active.count {
                let lx = locals[i].x - meanLocal.x
                let ly = locals[i].y - meanLocal.y
                let tx = targets[i].x - meanTarget.x
                let ty = targets[i].y - meanTarget.y
                sumA += lx * tx + ly * ty
                sumB += lx * ty - ly * tx
            }
            let norm = hypot(sumA, sumB)
            guard norm > 1e-6 else {
                throw RegistrationSolverError.degenerateBaseline
            }
            c = sumA / norm
            s = sumB / norm
        }

        let eastings = meanTarget.x - (c * meanLocal.x - s * meanLocal.y)
        let northings = meanTarget.y - (s * meanLocal.x + c * meanLocal.y)
        let height = meanTarget.z - meanLocal.z
        let conversion = IFCMapConversion(
            eastings: eastings,
            northings: northings,
            orthogonalHeight: height,
            xAxisAbscissa: c,
            xAxisOrdinate: s,
            scale: 1.0
        )

        var sumHSq = 0.0
        var sumVSq = 0.0
        var perPoint: [UUID: Double] = [:]
        for i in 0 ..< active.count {
            let l = locals[i]
            let predE = eastings + c * l.x - s * l.y
            let predN = northings + s * l.x + c * l.y
            let predZ = height + l.z
            let dE = (predE - targets[i].x) * linearUnit.metersPerUnit
            let dN = (predN - targets[i].y) * linearUnit.metersPerUnit
            let dZ = (predZ - targets[i].z) * linearUnit.metersPerUnit
            let hSq = dE * dE + dN * dN
            let vSq = dZ * dZ
            sumHSq += hSq
            sumVSq += vSq
            perPoint[active[i].id] = sqrt(hSq + vSq)
        }

        let hRMS = sqrt(sumHSq / count)
        let vRMS = sqrt(sumVSq / count)
        let rms3D = sqrt((sumHSq + sumVSq) / count)
        return RegistrationSolveResult(
            conversion: conversion,
            horizontalRMSMeters: hRMS,
            verticalRMSMeters: vRMS,
            rms3DMeters: rms3D,
            perPointResidualsMeters: perPoint
        )
    }
}

/// First-class OGC WKT2 (`ISO 19162:2019`) + IFC4 `IfcMapConversion` + Autodesk Forma LMV spatial reference citizen.
public struct SpatialReferenceSystem: Codable, Equatable, Hashable, Sendable {
    public var preset: CRSPreset
    public var name: String
    public var epsgCode: String?
    public var verticalDatum: String
    public var linearUnit: CRSLinearUnit
    public var wkt2: String
    public var loGeoRefLevel: LoGeoRefLevel
    public var sourceAxisConvention: String
    public var bimAxisConvention: String
    public var mapConversion: IFCMapConversion
    public var controlPoints: [SurveyControlPoint]
    public var registrationRMSMeters: Double?
    public var notes: String

    public init(
        preset: CRSPreset = .localEngineeringMeters,
        name: String = "Local Site Grid",
        epsgCode: String? = nil,
        verticalDatum: String = "Local Datum (Z-Up)",
        linearUnit: CRSLinearUnit = .metre,
        wkt2: String? = nil,
        loGeoRefLevel: LoGeoRefLevel = .loGeoRef10,
        sourceAxisConvention: String = "ARKit-Y-Up-RightHanded-Meters",
        bimAxisConvention: String = "IFC-Z-Up-RightHanded",
        mapConversion: IFCMapConversion = IFCMapConversion(),
        controlPoints: [SurveyControlPoint] = [],
        registrationRMSMeters: Double? = nil,
        notes: String = ""
    ) {
        self.preset = preset
        self.name = name
        self.epsgCode = epsgCode
        self.verticalDatum = verticalDatum
        self.linearUnit = linearUnit
        self.wkt2 = wkt2 ?? preset.buildWKT2(name: name)
        self.loGeoRefLevel = loGeoRefLevel
        self.sourceAxisConvention = sourceAxisConvention
        self.bimAxisConvention = bimAxisConvention
        self.mapConversion = mapConversion
        self.controlPoints = controlPoints
        self.registrationRMSMeters = registrationRMSMeters
        self.notes = notes
    }

    public static func localEngineeringDefault(scanName: String = "FieldCapture Local Engineering Grid") -> SpatialReferenceSystem {
        SpatialReferenceSystem(
            preset: .localEngineeringMeters,
            name: scanName,
            epsgCode: nil,
            verticalDatum: "Local Datum (Z-Up)",
            linearUnit: .metre,
            wkt2: CRSPreset.localEngineeringMeters.buildWKT2(name: scanName),
            loGeoRefLevel: .loGeoRef10
        )
    }

    public var isAligned: Bool {
        loGeoRefLevel != .loGeoRef10
    }

    public var shortBadge: String {
        let base = epsgCode ?? preset.shortBadge
        return isAligned ? "\(base) • Aligned" : base
    }

    public mutating func applyPreset(_ newPreset: CRSPreset) {
        preset = newPreset
        guard newPreset != .customWKT2 else { return }
        name = newPreset.displayName
        epsgCode = newPreset.epsgCode
        verticalDatum = newPreset.verticalDatum
        linearUnit = newPreset.linearUnit
        wkt2 = newPreset.buildWKT2(name: name)
        if newPreset.epsgCode != nil, loGeoRefLevel == .loGeoRef10 {
            loGeoRefLevel = .loGeoRef40
        }
    }

    /// Converts ARKit Y-Up right-handed meters `(X, Y, Z)` into local BIM/WKT2 Z-Up meters `(X, -Z, Y)`.
    public static func arkitToLocalZUp(_ p: SIMD3<Float>) -> SIMD3<Double> {
        SIMD3<Double>(Double(p.x), Double(-p.z), Double(p.y))
    }

    /// Transforms a local Z-Up coordinate (in meters) into the target CRS coordinates (in `linearUnit`).
    public func transformLocalZUpToTarget(_ p: SIMD3<Double>) -> SIMD3<Double> {
        let u = (1.0 / linearUnit.metersPerUnit) * mapConversion.scale
        let lx = p.x * u
        let ly = p.y * u
        let lz = p.z * u
        let c = mapConversion.xAxisAbscissa
        let s = mapConversion.xAxisOrdinate
        return SIMD3<Double>(
            mapConversion.eastings + c * lx - s * ly,
            mapConversion.northings + s * lx + c * ly,
            mapConversion.orthogonalHeight + lz
        )
    }

    /// Transforms an ARKit Y-Up meter coordinate directly into the target CRS coordinates (in `linearUnit`).
    public func transformARKitToTarget(_ p: SIMD3<Float>) -> SIMD3<Double> {
        transformLocalZUpToTarget(Self.arkitToLocalZUp(p))
    }

    /// Column-major 4×4 `Float64` matrix mapping Local Z-Up meters → Target CRS (Forma LMV `refPointTransform`).
    public func zUpToTargetMatrix4x4() -> [Double] {
        let u = (1.0 / linearUnit.metersPerUnit) * mapConversion.scale
        let c = mapConversion.xAxisAbscissa * u
        let s = mapConversion.xAxisOrdinate * u
        return [
            c, s, 0.0, 0.0,
            -s, c, 0.0, 0.0,
            0.0, 0.0, u, 0.0,
            mapConversion.eastings, mapConversion.northings, mapConversion.orthogonalHeight, 1.0,
        ]
    }

    /// Column-major 4×4 `Float64` matrix mapping ARKit Y-Up meters directly → Target CRS.
    /// Applies basis swap `(x, y, z)_ARKit -> (x, -z, y)_ZUp` followed by `zUpToTargetMatrix4x4()`.
    public func arkitToTargetMatrix4x4() -> [Double] {
        let u = (1.0 / linearUnit.metersPerUnit) * mapConversion.scale
        let c = mapConversion.xAxisAbscissa * u
        let s = mapConversion.xAxisOrdinate * u
        // Col 0 (X_arkit = +X_zup): (c, s, 0, 0)
        // Col 1 (Y_arkit = +Z_zup): (0, 0, u, 0)
        // Col 2 (Z_arkit = -Y_zup): (s, -c, 0, 0)
        return [
            c, s, 0.0, 0.0,
            0.0, 0.0, u, 0.0,
            s, -c, 0.0, 0.0,
            mapConversion.eastings, mapConversion.northings, mapConversion.orthogonalHeight, 1.0,
        ]
    }
}
