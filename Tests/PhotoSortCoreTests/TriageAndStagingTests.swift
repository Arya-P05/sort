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
