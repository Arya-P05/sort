import XCTest
@testable import PhotoSortCore

final class FilterEngineTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private var records: [MediaRecord] {
        [
            MediaRecord(
                id: "p1",
                mediaKind: .photo,
                pixelWidth: 1000,
                pixelHeight: 1600,
                createdAt: date(2026, 6, 1),
                latitude: 37.77,
                longitude: -122.42
            ),
            MediaRecord(
                id: "v1",
                mediaKind: .video,
                pixelWidth: 1920,
                pixelHeight: 1080,
                createdAt: date(2026, 1, 15)
            ),
            MediaRecord(
                id: "p2",
                mediaKind: .photo,
                pixelWidth: 2000,
                pixelHeight: 1200,
                createdAt: date(2025, 12, 20),
                latitude: 40.71,
                longitude: -74.00
            )
        ]
    }

    private var analysis: [String: AnalysisSnapshot] {
        [
            "p1": AnalysisSnapshot(
                color: .blue,
                vibes: [.film, .warm],
                faceClusterIDs: ["c1"],
                city: "San Francisco",
                region: "CA"
            ),
            "v1": AnalysisSnapshot(
                color: .black,
                vibes: [.night, .motion],
                faceClusterIDs: [],
                city: nil,
                region: nil
            ),
            "p2": AnalysisSnapshot(
                color: .orange,
                vibes: [.warm, .film],
                faceClusterIDs: ["c2"],
                city: "New York",
                region: "NY"
            )
        ]
    }

    func testEmptyCriteriaReturnsAll() {
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: FilterCriteria())
        XCTAssertEqual(result.map(\.id), ["p1", "v1", "p2"])
    }

    func testFormatFilter() {
        var criteria = FilterCriteria()
        criteria.kinds = [.video]
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(result.map(\.id), ["v1"])
    }

    func testOrientationFilter() {
        var criteria = FilterCriteria()
        criteria.orientations = [.portrait]
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(result.map(\.id), ["p1"])
    }

    func testDateRangeFilter() {
        var criteria = FilterCriteria()
        criteria.dateRange = DateRange(start: date(2026, 1, 1), end: date(2026, 12, 31))
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(Set(result.map(\.id)), ["p1", "v1"])
    }

    func testLocationAvailabilityAndCity() {
        var located = FilterCriteria()
        located.requireLocation = true
        XCTAssertEqual(
            FilterEngine.apply(records: records, analysis: analysis, criteria: located).map(\.id),
            ["p1", "p2"]
        )

        var city = FilterCriteria()
        city.cities = ["San Francisco"]
        XCTAssertEqual(
            FilterEngine.apply(records: records, analysis: analysis, criteria: city).map(\.id),
            ["p1"]
        )
    }

    func testCombinableColorFaceAndVibe() {
        var criteria = FilterCriteria()
        criteria.kinds = [.photo]
        criteria.colors = [.orange]
        criteria.faceClusterIDs = ["c2"]
        criteria.vibes = [.warm]
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(result.map(\.id), ["p2"])
    }

    func testHeavyFiltersExcludeUnanalyzedItems() {
        var criteria = FilterCriteria()
        criteria.colors = [.blue]
        let result = FilterEngine.apply(records: records, analysis: [:], criteria: criteria)
        XCTAssertTrue(result.isEmpty)
    }

    func testPlacesAreSortedByCount() {
        var extra = analysis
        extra["p3"] = AnalysisSnapshot(city: "San Francisco", region: "CA")
        let places = FilterEngine.places(from: extra)
        XCTAssertEqual(places.first?.city, "San Francisco")
        XCTAssertEqual(places.first?.count, 2)
    }

    func testDatePresets() {
        let now = date(2026, 6, 15)
        XCTAssertTrue(DateRange.preset(.all, now: now, calendar: calendar).isUnbounded)
        let week = DateRange.preset(.week, now: now, calendar: calendar)
        XCTAssertTrue(week.contains(date(2026, 6, 10)))
        XCTAssertFalse(week.contains(date(2026, 5, 1)))
    }
}
