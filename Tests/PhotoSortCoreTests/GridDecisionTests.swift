import XCTest
@testable import PhotoSortCore

final class GridDecisionTests: XCTestCase {
    func testKeptItemsUseCheckBadge() {
        XCTAssertEqual(
            GridDecision.badge(id: "a", keptIDs: ["a", "c"], stagedIDs: ["b"]),
            .kept
        )
    }

    func testStagedItemsUseDeleteBadge() {
        XCTAssertEqual(
            GridDecision.badge(id: "b", keptIDs: ["a"], stagedIDs: ["b"]),
            .deleted
        )
    }

    func testDeleteBadgeWinsIfItemIsAlsoKept() {
        XCTAssertEqual(
            GridDecision.badge(id: "a", keptIDs: ["a"], stagedIDs: ["a"]),
            .deleted
        )
    }

    func testUndecidedItemsHaveNoBadge() {
        XCTAssertEqual(
            GridDecision.badge(id: "z", keptIDs: ["a"], stagedIDs: ["b"]),
            .none
        )
    }

    func testUndoClearsKeptBadgeState() {
        var queue = TriageQueue(assetIDs: ["a", "b"])
        queue.apply(.keep)
        XCTAssertEqual(
            GridDecision.badge(id: "a", keptIDs: queue.keptIDs, stagedIDs: queue.stagedDeleteIDs),
            .kept
        )
        queue.undo()
        XCTAssertEqual(
            GridDecision.badge(id: "a", keptIDs: queue.keptIDs, stagedIDs: queue.stagedDeleteIDs),
            .none
        )
    }
}
