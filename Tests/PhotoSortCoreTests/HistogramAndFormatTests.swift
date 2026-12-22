import XCTest
@testable import PhotoSortCore

final class HistogramAndFormatTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func testMonthBucketsCountItems() {
        let buckets = DateHistogram.monthBuckets(
            dates: [
                date(2024, 10, 2),
                date(2024, 10, 20),
                date(2024, 12, 1),
                date(2025, 1, 8)
            ],
            calendar: calendar
        )
        XCTAssertEqual(buckets.count, 4)
        XCTAssertEqual(buckets[0].count, 2)
        XCTAssertEqual(buckets[1].count, 0)
        XCTAssertEqual(buckets[2].count, 1)
        XCTAssertEqual(DateHistogram.monthLabel(date(2024, 10, 1), calendar: calendar), "Oct 2024")
    }

    func testRangeFromSliderIndexes() {
        let buckets = DateHistogram.monthBuckets(
            dates: [date(2024, 10, 2), date(2024, 12, 1), date(2025, 1, 8)],
            calendar: calendar
        )
        let range = DateHistogram.range(buckets: buckets, startIndex: 0, endIndex: 1)
        XCTAssertTrue(range.contains(date(2024, 10, 15)))
        XCTAssertTrue(range.contains(date(2024, 11, 2)))
        XCTAssertFalse(range.contains(date(2025, 1, 8)))
    }

    func testFullSpanIsUnbounded() {
        let buckets = DateHistogram.monthBuckets(
            dates: [date(2024, 10, 2), date(2025, 1, 8)],
            calendar: calendar
        )
        let range = DateHistogram.range(buckets: buckets, startIndex: 0, endIndex: buckets.count - 1)
        XCTAssertTrue(range.isUnbounded)
    }

    func testByteAndDurationFormatting() {
        XCTAssertEqual(ByteFormat.compact(412 * 1024 * 1024), "412 MB")
        XCTAssertEqual(ByteFormat.compact(Int64(1.4 * 1024 * 1024 * 1024)), "1.4 GB")
        XCTAssertEqual(DurationFormat.pill(14), "0:14")
        XCTAssertEqual(DurationFormat.pill(64), "1:04")
    }

    func testSortAndPlaceLabels() {
        let records = [
            MediaRecord(id: "a", mediaKind: .photo, pixelWidth: 10, pixelHeight: 10, createdAt: date(2024, 1, 1)),
            MediaRecord(id: "b", mediaKind: .photo, pixelWidth: 10, pixelHeight: 10, createdAt: date(2026, 1, 1))
        ]
        XCTAssertEqual(LibrarySort.apply(records, newestFirst: true).map(\.id), ["b", "a"])
        XCTAssertEqual(LibrarySort.apply(records, newestFirst: false).map(\.id), ["a", "b"])
        XCTAssertEqual(PlaceLabel.compact("San Francisco"), "SF")
        XCTAssertEqual(PlaceLabel.compact("New York"), "NYC")
        XCTAssertEqual(PlaceLabel.compact("Tokyo"), "Tokyo")
    }
}
