import XCTest
@testable import PhotoSortCore

final class ColorBucketTests: XCTestCase {
    func testBlackWhiteAndGray() {
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 8, g8: 8, b8: 8)), .black)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 250, g8: 250, b8: 250)), .white)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 128, g8: 128, b8: 128)), .gray)
    }

    func testPrimaryHues() {
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 220, g8: 30, b8: 30)), .red)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 240, g8: 140, b8: 20)), .orange)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 240, g8: 220, b8: 20)), .yellow)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 40, g8: 180, b8: 50)), .green)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 20, g8: 180, b8: 180)), .teal)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 30, g8: 80, b8: 220)), .blue)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 140, g8: 40, b8: 200)), .purple)
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 230, g8: 50, b8: 140)), .pink)
    }

    func testBrownIsDarkOrange() {
        XCTAssertEqual(ColorBucket.bucket(for: RGBColor(r8: 120, g8: 72, b8: 32)), .brown)
    }

    func testDominantBucketUsesMode() {
        let pixels = [
            RGBColor(r8: 220, g8: 30, b8: 30),
            RGBColor(r8: 210, g8: 20, b8: 25),
            RGBColor(r8: 30, g8: 80, b8: 220)
        ]
        XCTAssertEqual(ColorBucket.dominant(in: pixels), .red)
    }

    func testDominantEmptyIsGray() {
        XCTAssertEqual(ColorBucket.dominant(in: []), .gray)
    }

    func testAllBucketsHaveSwatches() {
        XCTAssertEqual(ColorBucket.allCases.count, 12)
        for bucket in ColorBucket.allCases {
            XCTAssertGreaterThanOrEqual(bucket.swatch.r, 0)
            XCTAssertLessThanOrEqual(bucket.swatch.r, 1)
        }
    }
}
