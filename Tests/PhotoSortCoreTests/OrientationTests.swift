import XCTest
@testable import PhotoSortCore

final class OrientationTests: XCTestCase {
    func testPortraitWhenHeightExceedsWidth() {
        XCTAssertEqual(MediaOrientation.from(pixelWidth: 1080, pixelHeight: 1920), .portrait)
        XCTAssertTrue(MediaOrientation.from(pixelWidth: 1080, pixelHeight: 1920).isVertical)
    }

    func testLandscapeWhenWidthExceedsHeight() {
        XCTAssertEqual(MediaOrientation.from(pixelWidth: 1920, pixelHeight: 1080), .landscape)
        XCTAssertTrue(MediaOrientation.from(pixelWidth: 1920, pixelHeight: 1080).isHorizontal)
    }

    func testSquareWhenDimensionsMatch() {
        XCTAssertEqual(MediaOrientation.from(pixelWidth: 1000, pixelHeight: 1000), .square)
        XCTAssertFalse(MediaOrientation.square.isVertical)
        XCTAssertFalse(MediaOrientation.square.isHorizontal)
    }

    func testInvalidDimensionsFallBackToSquare() {
        XCTAssertEqual(MediaOrientation.from(pixelWidth: 0, pixelHeight: 100), .square)
        XCTAssertEqual(MediaOrientation.from(pixelWidth: -4, pixelHeight: 10), .square)
    }

    func testRecordOrientationUsesPixelSize() {
        let record = MediaRecord(
            id: "a",
            mediaKind: .photo,
            pixelWidth: 800,
            pixelHeight: 1200
        )
        XCTAssertEqual(record.orientation, .portrait)
    }
}
