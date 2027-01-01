import Foundation

public enum BIMEditableElement: Identifiable, Sendable {
    case group(PointGroup)
    case opening(WallOpening3D)
    case mepRun(MEPRunPrimitive3D)
    case penetration(Penetration3D)

    public var id: String {
        switch self {
        case let .group(g): "group-\(g.id.uuidString)"
        case let .opening(o): "opening-\(o.id.uuidString)"
        case let .mepRun(r): "mep-\(r.id.uuidString)"
        case let .penetration(p): "pen-\(p.id.uuidString)"
        }
    }

    public var semanticClass: SemanticClass {
        switch self {
        case let .group(g): g.semanticClass
        case let .opening(o): o.openingClass
        case let .mepRun(r): r.semanticClass
        case .penetration: .penetration
        }
    }

    public var displayName: String {
        switch self {
        case let .group(g): g.name
        case let .opening(o): o.name
        case let .mepRun(r): r.name
        case let .penetration(p): "\(p.mepRunName) → \(p.hostPlaneName)"
        }
    }
}

public struct BulkEditableBIMItem: Identifiable, Sendable {
    public let target: SelectableBIMTarget
    public let element: BIMEditableElement
    public let profile: IFCBIMProfile

    public var id: SelectableBIMTarget { target }
    public var semanticClass: SemanticClass { element.semanticClass }

    public init(target: SelectableBIMTarget, element: BIMEditableElement, profile: IFCBIMProfile) {
        self.target = target
        self.element = element
        self.profile = profile
    }
}
