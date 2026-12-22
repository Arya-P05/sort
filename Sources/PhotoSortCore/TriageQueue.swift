import Foundation

public enum TriageDecision: String, Codable, Sendable {
    case keep
    case delete
    case group
}

public struct TriageAction: Equatable, Sendable {
    public var assetID: String
    public var decision: TriageDecision
    public var previousIndex: Int

    public init(assetID: String, decision: TriageDecision, previousIndex: Int) {
        self.assetID = assetID
        self.decision = decision
        self.previousIndex = previousIndex
    }
}

public struct TriageQueue: Equatable, Sendable {
    public private(set) var assetIDs: [String]
    public private(set) var index: Int
    public private(set) var stagedDeleteIDs: [String]
    public private(set) var keptIDs: [String]
    public private(set) var groupedIDs: [String]
    public private(set) var history: [TriageAction]

    public init(assetIDs: [String]) {
        self.assetIDs = assetIDs
        self.index = 0
        self.stagedDeleteIDs = []
        self.keptIDs = []
        self.groupedIDs = []
        self.history = []
    }

    public var currentID: String? {
        guard index >= 0, index < assetIDs.count else { return nil }
        return assetIDs[index]
    }

    public var remainingCount: Int {
        assetIDs.reduce(0) { count, id in
            count + (isDecided(id) ? 0 : 1)
        }
    }

    public var decidedCount: Int {
        max(0, assetIDs.count - remainingCount)
    }

    public var isFinished: Bool {
        remainingCount == 0
    }

    public var decidedIDs: Set<String> {
        Set(keptIDs).union(stagedDeleteIDs).union(groupedIDs)
    }

    public func isDecided(_ assetID: String) -> Bool {
        decidedIDs.contains(assetID)
    }

    public mutating func apply(_ decision: TriageDecision) {
        guard let id = currentID else { return }
        history.append(TriageAction(assetID: id, decision: decision, previousIndex: index))
        keptIDs.removeAll { $0 == id }
        stagedDeleteIDs.removeAll { $0 == id }
        switch decision {
        case .keep:
            keptIDs.append(id)
        case .delete:
            stagedDeleteIDs.append(id)
        case .group:
            if !groupedIDs.contains(id) {
                groupedIDs.append(id)
            }
        }
        index += 1
        advanceToNextUndecided()
    }

    @discardableResult
    public mutating func undo() -> TriageAction? {
        guard let last = history.popLast() else { return nil }
        index = last.previousIndex
        switch last.decision {
        case .keep:
            keptIDs.removeAll { $0 == last.assetID }
        case .delete:
            stagedDeleteIDs.removeAll { $0 == last.assetID }
        case .group:
            groupedIDs.removeAll { $0 == last.assetID }
        }
        return last
    }

    public mutating func replaceAssets(_ ids: [String]) {
        assetIDs = ids
        index = 0
        history.removeAll()
        keptIDs.removeAll()
        groupedIDs.removeAll()
    }

    public mutating func restoreDecisions(keptIDs: [String], stagedDeleteIDs: [String], groupedIDs: [String] = []) {
        let visible = Set(assetIDs)
        self.keptIDs = keptIDs.filter { visible.contains($0) }
        self.stagedDeleteIDs = stagedDeleteIDs.filter { visible.contains($0) }
        self.groupedIDs = groupedIDs.filter { visible.contains($0) }
    }

    public mutating func seek(to assetID: String) {
        guard let next = assetIDs.firstIndex(of: assetID) else { return }
        index = next
        history.removeAll()
    }

    public mutating func seekToFirstUndecided() {
        index = 0
        history.removeAll()
        skipDecidedItems()
    }

    public mutating func skipDecidedItems() {
        while let id = currentID, isDecided(id) {
            index += 1
        }
    }

    public mutating func advanceToNextUndecided() {
        guard !assetIDs.isEmpty else {
            index = 0
            return
        }
        let start = min(max(index, 0), assetIDs.count)
        for offset in 0..<assetIDs.count {
            let candidate = (start + offset) % assetIDs.count
            if !isDecided(assetIDs[candidate]) {
                index = candidate
                return
            }
        }
        index = assetIDs.count
    }
}
