import Foundation

public enum GridDecisionBadge: String, Equatable, Sendable {
    case none
    case kept
    case deleted
}

public enum GridDecision {
    public static func badge(
        id: String,
        keptIDs: [String],
        stagedIDs: [String]
    ) -> GridDecisionBadge {
        if stagedIDs.contains(id) {
            return .deleted
        }
        if keptIDs.contains(id) {
            return .kept
        }
        return .none
    }
}
