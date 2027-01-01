import Foundation

public struct STEPHeaderInfo: Sendable {
    public let description: [String]
    public let fileName: String
    public let author: String
    public let organization: String
    public let preprocessor: String
    public let originatingSystem: String
    public let schema: String

    public init(
        description: [String],
        fileName: String,
        author: String = "Field Reality Capture",
        organization: String = "AEC Field Reality Capture",
        preprocessor: String = "PointCloudScanner Pure-Swift ISO 10303-21 Writer",
        originatingSystem: String = "Field Reality Capture 1.0 (iOS/iPadOS)",
        schema: String
    ) {
        self.description = description
        self.fileName = fileName
        self.author = author
        self.organization = organization
        self.preprocessor = preprocessor
        self.originatingSystem = originatingSystem
        self.schema = schema
    }
}

/// Shared pure-Swift ISO 10303-21 (STEP-File / SPF) serializer powering both IFC4 (`.ifc`) and STEP AP242 (`.stp`).
public final class STEPFileWriter {
    private var nextID = 1
    private var lines: [String] = []

    public init() {}

    @discardableResult
    public func add(_ entityText: String) -> Int {
        let id = nextID
        nextID += 1
        lines.append("#\(id)=\(entityText);")
        return id
    }

    public static func quote(_ string: String) -> String {
        let sanitized = string
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "'", with: "''")
        return "'\(sanitized)'"
    }

    /// Formats a `Double` as an ISO 10303-21 `REAL` (POSIX locale, always containing a decimal point).
    public static func real(_ value: Double) -> String {
        let clean = value.isFinite ? value : 0.0
        let absVal = abs(clean)
        if absVal == 0 || absVal < 1e-12 {
            return "0."
        }
        var text = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), clean)
        if text.contains(".") {
            while text.hasSuffix("0") {
                text.removeLast()
            }
        } else {
            text.append(".")
        }
        if text == "-0." {
            return "0."
        }
        return text
    }

    public static func ref(_ id: Int?) -> String {
        guard let id else { return "$" }
        return "#\(id)"
    }

    public static func refList(_ ids: [Int]) -> String {
        "(\(ids.map { "#\($0)" }.joined(separator: ",")))"
    }

    public static func bool(_ value: Bool) -> String {
        value ? ".T." : ".F."
    }

    public func buildData(header: STEPHeaderInfo) -> Data {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate, .withTime, .withDashSeparatorInDate, .withColonSeparatorInTime]
        let timestamp = formatter.string(from: Date())
        let descList = header.description.map(Self.quote).joined(separator: ",")

        var out: [String] = []
        out.reserveCapacity(lines.count + 16)
        out.append("ISO-10303-21;")
        out.append("HEADER;")
        out.append("FILE_DESCRIPTION((\(descList)),'2;1');")
        out.append(
            "FILE_NAME(\(Self.quote(header.fileName)),\(Self.quote(timestamp)),(\(Self.quote(header.author))),(\(Self.quote(header.organization))),\(Self.quote(header.preprocessor)),\(Self.quote(header.originatingSystem)),'');"
        )
        out.append("FILE_SCHEMA((\(Self.quote(header.schema))));")
        out.append("ENDSEC;")
        out.append("DATA;")
        out.append(contentsOf: lines)
        out.append("ENDSEC;")
        out.append("END-ISO-10303-21;")
        return Data((out.joined(separator: "\n") + "\n").utf8)
    }
}
