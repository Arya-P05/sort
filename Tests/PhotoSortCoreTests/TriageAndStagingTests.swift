import XCTest
@testable import PhotoSortCore

final class TriageAndStagingTests: XCTestCase {
    func testTriageSwipeFlowAndUndo() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c"])
        XCTAssertEqual(queue.currentID, "a")
        queue.apply(.delete)
        queue.apply(.keep)
        queue.apply(.group)
        XCTAssertTrue(queue.isFinished)
        XCTAssertEqual(queue.stagedDeleteIDs, ["a"])
        XCTAssertEqual(queue.keptIDs, ["b"])
        XCTAssertEqual(queue.groupedIDs, ["c"])

        queue.undo()
        XCTAssertEqual(queue.currentID, "c")
        XCTAssertTrue(queue.groupedIDs.isEmpty)
        queue.undo()
        XCTAssertEqual(queue.currentID, "b")
        XCTAssertTrue(queue.keptIDs.isEmpty)
    }

    func testTriageSkipsKeptAndDeletedItems() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c", "d", "e"])
        queue.apply(.keep)
        queue.apply(.delete)
        XCTAssertEqual(queue.currentID, "c")
        XCTAssertEqual(queue.keptIDs, ["a"])
        XCTAssertEqual(queue.stagedDeleteIDs, ["b"])

        queue.restoreDecisions(keptIDs: queue.keptIDs, stagedDeleteIDs: queue.stagedDeleteIDs)
        queue.seekToFirstUndecided()
        XCTAssertEqual(queue.currentID, "c")

        queue.seek(to: "d")
        XCTAssertEqual(queue.currentID, "d")
        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "e")
        XCTAssertTrue(queue.keptIDs.contains("d"))
    }

    func testTriageOpensTappedDecidedItemThenSkipsLaterDecisions() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c", "d"])
        queue.restoreDecisions(keptIDs: ["a", "c"], stagedDeleteIDs: ["b"])
        queue.seek(to: "a")
        XCTAssertEqual(queue.currentID, "a")

        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "d")
        XCTAssertEqual(Set(queue.keptIDs), Set(["a", "c"]))
        XCTAssertEqual(queue.stagedDeleteIDs, ["b"])
    }

    func testStartingNearEndWrapsToEarlierUndecidedItems() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c", "d", "e"])
        queue.seek(to: "d")
        XCTAssertEqual(queue.currentID, "d")
        XCTAssertEqual(queue.remainingCount, 5)

        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "e")
        XCTAssertFalse(queue.isFinished)

        queue.apply(.delete)
        XCTAssertEqual(queue.currentID, "a")
        XCTAssertFalse(queue.isFinished)
        XCTAssertEqual(queue.remainingCount, 3)
        XCTAssertEqual(queue.decidedCount, 2)

        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "b")
        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "c")
        XCTAssertFalse(queue.isFinished)

        queue.apply(.delete)
        XCTAssertTrue(queue.isFinished)
        XCTAssertNil(queue.currentID)
        XCTAssertEqual(queue.remainingCount, 0)
        XCTAssertEqual(queue.decidedCount, 5)
    }

    func testStartingOnLastItemWrapsInsteadOfFinishingEarly() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c"])
        queue.seek(to: "c")
        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "a")
        XCTAssertFalse(queue.isFinished)
        XCTAssertEqual(queue.remainingCount, 2)

        queue.undo()
        XCTAssertEqual(queue.currentID, "c")
        XCTAssertFalse(queue.isDecided("c"))
        XCTAssertEqual(queue.remainingCount, 3)
    }

    func testWrapSkipsAlreadyDecidedItemsBeforeFinishing() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c", "d"])
        queue.restoreDecisions(keptIDs: ["a"], stagedDeleteIDs: ["b"])
        queue.seek(to: "d")
        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "c")
        XCTAssertFalse(queue.isFinished)
        XCTAssertEqual(queue.remainingCount, 1)

        queue.apply(.delete)
        XCTAssertTrue(queue.isFinished)
        XCTAssertEqual(queue.remainingCount, 0)
    }

    func testUndoMakesSkippedItemUndecidedAgain() {
        var queue = TriageQueue(assetIDs: ["a", "b", "c"])
        queue.apply(.keep)
        XCTAssertEqual(queue.currentID, "b")
        XCTAssertTrue(queue.isDecided("a"))

        queue.undo()
        XCTAssertEqual(queue.currentID, "a")
        XCTAssertFalse(queue.isDecided("a"))
        XCTAssertTrue(queue.keptIDs.isEmpty)

        queue.seekToFirstUndecided()
        XCTAssertEqual(queue.currentID, "a")
    }

    func testDeleteStagingToggleAndCount() {
        var staging = DeleteStaging()
        staging.stage("a")
        staging.stage("a")
        staging.stage(contentsOf: ["b", "c"])
        XCTAssertEqual(staging.count, 3)
        staging.toggle("b")
        XCTAssertFalse(staging.contains("b"))
        staging.unstage("a")
        XCTAssertEqual(staging.ids, ["c"])
        staging.clear()
        XCTAssertTrue(staging.isEmpty)
    }

    func testGeoCacheKeyRoundsNearbyCoordinates() {
        let a = GeoRounding.cacheKey(latitude: 37.77491, longitude: -122.41942)
        let b = GeoRounding.cacheKey(latitude: 37.77488, longitude: -122.41939)
        XCTAssertEqual(a, b)
        let far = GeoRounding.cacheKey(latitude: 40.7128, longitude: -74.0060)
        XCTAssertNotEqual(a, far)
    }
}
