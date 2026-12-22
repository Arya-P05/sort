import XCTest
@testable import PhotoSortCore

final class VideoScrubTests: XCTestCase {
    func testProgressClampsToTrack() {
        XCTAssertEqual(VideoScrub.progress(locationX: -20, width: 200), 0)
        XCTAssertEqual(VideoScrub.progress(locationX: 50, width: 200), 0.25)
        XCTAssertEqual(VideoScrub.progress(locationX: 260, width: 200), 1)
        XCTAssertEqual(VideoScrub.progress(locationX: 10, width: 0), 0)
    }

    func testSeekTimeFollowsProgress() {
        XCTAssertEqual(VideoScrub.time(progress: 0, duration: 80), 0)
        XCTAssertEqual(VideoScrub.time(progress: 0.25, duration: 80), 20)
        XCTAssertEqual(VideoScrub.time(progress: 1.4, duration: 80), 80)
        XCTAssertEqual(VideoScrub.time(progress: 0.5, duration: -3), 0)
    }

    func testProgressFromPlaybackTime() {
        XCTAssertEqual(VideoScrub.progress(time: 15, duration: 60), 0.25)
        XCTAssertEqual(VideoScrub.progress(time: 90, duration: 60), 1)
        XCTAssertEqual(VideoScrub.progress(time: 10, duration: 0), 0)
    }

    func testClockAndCombinedLabel() {
        XCTAssertEqual(VideoScrub.clock(14), "0:14")
        XCTAssertEqual(VideoScrub.clock(64), "1:04")
        XCTAssertEqual(VideoScrub.clock(3661), "1:01:01")
        XCTAssertEqual(VideoScrub.label(current: 14, duration: 64), "0:14 / 1:04")
    }
}
