import Foundation

public struct DeleteStaging: Equatable, Sendable {
    public private(set) var ids: [String]

    public init(ids: [String] = []) {
        self.ids = ids
    }

    public var count: Int { ids.count }
    public var isEmpty: Bool { ids.isEmpty }

    public func contains(_ id: String) -> Bool {
        ids.contains(id)
    }

    public mutating func stage(_ id: String) {
        if !ids.contains(id) {
            ids.append(id)
        }
    }

    public mutating func stage(contentsOf newIDs: [String]) {
        for id in newIDs {
            stage(id)
        }
    }

    public mutating func unstage(_ id: String) {
        ids.removeAll { $0 == id }
    }

    public mutating func toggle(_ id: String) {
        if contains(id) {
            unstage(id)
        } else {
            stage(id)
        }
    }

    public mutating func clear() {
        ids.removeAll()
    }
}
