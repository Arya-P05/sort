import XCTest
@testable import PhotoSortCore

final class VibeMapperTests: XCTestCase {
    func testNightFromLowBrightness() {
        let metrics = SceneMetrics(brightness: 0.1, warmth: 0, saturation: 0.2, contrast: 0.2)
        let vibes = VibeMapper.vibes(labels: [], metrics: metrics, faceCount: 0)
        XCTAssertTrue(vibes.contains(.night))
    }

    func testLabelsMapToExpectedVibes() {
        let metrics = SceneMetrics(brightness: 0.6, warmth: 0.1, saturation: 0.4, contrast: 0.5)
        let vibes = VibeMapper.vibes(
            labels: ["beach", "ocean", "person"],
            metrics: metrics,
            faceCount: 1
        )
        XCTAssertTrue(vibes.contains(.beach))
        XCTAssertTrue(vibes.contains(.people))
    }

    func testFoodAndIndoorLabels() {
        let metrics = SceneMetrics(brightness: 0.5, warmth: 0.2, saturation: 0.4, contrast: 0.4)
        XCTAssertTrue(VibeMapper.vibes(labels: ["pizza", "food"], metrics: metrics, faceCount: 0).contains(.food))
        XCTAssertTrue(VibeMapper.vibes(labels: ["indoor", "kitchen"], metrics: metrics, faceCount: 0).contains(.indoor))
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

    func testEveryVibeHasASymbol() {
        for vibe in Vibe.allCases {
            XCTAssertFalse(vibe.symbolName.isEmpty)
        }
    }
}
