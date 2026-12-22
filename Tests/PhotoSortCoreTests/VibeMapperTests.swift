import XCTest
@testable import PhotoSortCore

final class VibeMapperTests: XCTestCase {
    func testNightFromLowBrightness() {
        let metrics = SceneMetrics(brightness: 0.1, warmth: 0, saturation: 0.2, contrast: 0.2)
        let vibes = VibeMapper.vibes(labels: [], metrics: metrics, faceCount: 0)
        XCTAssertTrue(vibes.contains(.night))
    }

    func testFilmAndMotionLabels() {
        let metrics = SceneMetrics(brightness: 0.6, warmth: 0.1, saturation: 0.4, contrast: 0.5)
        let vibes = VibeMapper.vibes(
            labels: ["cinema", "running"],
            metrics: metrics,
            faceCount: 0
        )
        XCTAssertTrue(vibes.contains(.film))
        XCTAssertTrue(vibes.contains(.motion))
    }

    func testWarmFromWarmthMetric() {
        let metrics = SceneMetrics(brightness: 0.5, warmth: 0.2, saturation: 0.4, contrast: 0.4)
        XCTAssertTrue(VibeMapper.vibes(labels: [], metrics: metrics, faceCount: 0).contains(.warm))
    }

    func testVideoMapsToMotion() {
        let metrics = SceneMetrics(brightness: 0.5, warmth: 0, saturation: 0.4, contrast: 0.4)
        XCTAssertTrue(VibeMapper.vibes(labels: [], metrics: metrics, faceCount: 0, isVideo: true).contains(.motion))
    }

    func testMinimalFromLowSaturationAndContrast() {
        let metrics = SceneMetrics(brightness: 0.7, warmth: 0, saturation: 0.05, contrast: 0.1)
        let vibes = VibeMapper.vibes(labels: [], metrics: metrics, faceCount: 0)
        XCTAssertTrue(vibes.contains(.minimal))
    }

    func testSceneMetricsFromPixels() {
        let metrics = SceneMetrics.from(pixels: [
            RGBColor(r8: 0, g8: 0, b8: 0),
            RGBColor(r8: 255, g8: 255, b8: 255)
        ])
        XCTAssertEqual(metrics.brightness, 0.5, accuracy: 0.02)
        XCTAssertGreaterThan(metrics.contrast, 0.9)
    }

    func testEveryVibeHasASymbolAndTitle() {
        XCTAssertEqual(Vibe.allCases.map(\.title), ["night", "film", "warm", "minimal", "motion"])
        for vibe in Vibe.allCases {
            XCTAssertFalse(vibe.symbolName.isEmpty)
        }
    }
}
