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
                id: "s1",
                mediaKind: .photo,
                pixelWidth: 1179,
                pixelHeight: 2556,
                createdAt: date(2026, 6, 2),
                isScreenshot: true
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
        XCTAssertEqual(result.map(\.id), ["p1", "s1", "v1", "p2"])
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
        XCTAssertEqual(result.map(\.id), ["p1", "s1"])
    }

    func testDateRangeFilter() {
        var criteria = FilterCriteria()
        criteria.dateRange = DateRange(start: date(2026, 1, 1), end: date(2026, 12, 31))
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(Set(result.map(\.id)), ["p1", "s1", "v1"])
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

    func testLocationClustersGroupByCityAndCoordinates() {
        var extraRecords = records
        extraRecords.append(
            MediaRecord(
                id: "p3",
                mediaKind: .photo,
                pixelWidth: 1200,
                pixelHeight: 1200,
                latitude: 37.78,
                longitude: -122.41
            )
        )
        extraRecords.append(
            MediaRecord(
                id: "p4",
                mediaKind: .photo,
                pixelWidth: 1200,
                pixelHeight: 1200,
                latitude: 34.05,
                longitude: -118.25
            )
        )
        var extraAnalysis = analysis
        extraAnalysis["p3"] = AnalysisSnapshot(city: "San Francisco", region: "CA")
        let clusters = FilterEngine.locationClusters(records: extraRecords, analysis: extraAnalysis)
        XCTAssertEqual(clusters.first?.city, "San Francisco")
        XCTAssertEqual(clusters.first?.count, 2)
        XCTAssertTrue(clusters.contains(where: { $0.city == "New York" && $0.count == 1 }))
        XCTAssertTrue(clusters.contains(where: { $0.city == nil && $0.count == 1 }))
    }

    func testLocationKeyFilterMatchesUngeocodedCluster() {
        let located = MediaRecord(
            id: "p4",
            mediaKind: .photo,
            pixelWidth: 800,
            pixelHeight: 800,
            latitude: 34.0522,
            longitude: -118.2437
        )
        var criteria = FilterCriteria()
        criteria.locationKeys = [GeoRounding.cacheKey(latitude: 34.0522, longitude: -118.2437)]
        let result = FilterEngine.apply(records: records + [located], analysis: analysis, criteria: criteria)
        XCTAssertEqual(result.map(\.id), ["p4"])
    }

    func testScreenshotFilterReturnsOnlyScreenshots() {
        var criteria = FilterCriteria()
        criteria.screenshotsOnly = true
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(result.map(\.id), ["s1"])
        XCTAssertTrue(result.allSatisfy(\.isScreenshot))
    }

    func testScreenshotFilterCombinesWithPhotoKind() {
        var criteria = FilterCriteria()
        criteria.kinds = [.photo]
        criteria.screenshotsOnly = true
        let result = FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
        XCTAssertEqual(result.map(\.id), ["s1"])
    }

    func testDatePresets() {
        let now = date(2026, 6, 15)
        XCTAssertTrue(DateRange.preset(.all, now: now, calendar: calendar).isUnbounded)
        let week = DateRange.preset(.week, now: now, calendar: calendar)
        XCTAssertTrue(week.contains(date(2026, 6, 10)))
        XCTAssertFalse(week.contains(date(2026, 5, 1)))
    }
}
