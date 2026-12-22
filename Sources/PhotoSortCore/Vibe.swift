import Foundation

public enum Vibe: String, Codable, Sendable, Hashable, CaseIterable {
    case night
    case film
    case warm
    case minimal
    case motion

    public var title: String { rawValue }

    public var symbolName: String {
        switch self {
        case .night: return "moon.stars"
        case .film: return "film"
        case .warm: return "sun.max"
        case .minimal: return "square"
        case .motion: return "figure.run"
        }
    }
}

public struct SceneMetrics: Equatable, Sendable {
    public var brightness: Double
    public var warmth: Double
    public var saturation: Double
    public var contrast: Double

    public init(brightness: Double, warmth: Double, saturation: Double, contrast: Double) {
        self.brightness = brightness
        self.warmth = warmth
        self.saturation = saturation
        self.contrast = contrast
    }

    public static func from(pixels: [RGBColor]) -> SceneMetrics {
        guard !pixels.isEmpty else {
            return SceneMetrics(brightness: 0, warmth: 0, saturation: 0, contrast: 0)
        }
        var brightness = 0.0
        var warmth = 0.0
        var saturation = 0.0
        var minB = 1.0
        var maxB = 0.0
        for pixel in pixels {
            let b = 0.2126 * pixel.r + 0.7152 * pixel.g + 0.0722 * pixel.b
            brightness += b
            warmth += pixel.r - pixel.b
            saturation += pixel.hsv.s
            minB = min(minB, b)
            maxB = max(maxB, b)
        }
        let n = Double(pixels.count)
        return SceneMetrics(
            brightness: brightness / n,
            warmth: warmth / n,
            saturation: saturation / n,
            contrast: maxB - minB
        )
    }
}

public enum VibeMapper {
    private static let nightLabels: Set<String> = [
        "night", "nightlife", "moon", "moonlight", "dark", "stars"
    ]
    private static let filmLabels: Set<String> = [
        "film", "cinema", "movie", "theater", "theatre", "screen"
    ]
    private static let motionLabels: Set<String> = [
        "sport", "sports", "running", "dance", "action", "skate", "surf", "bicycle"
    ]

    public static func vibes(
        labels: [String],
        metrics: SceneMetrics,
        faceCount: Int,
        isVideo: Bool = false
    ) -> Set<Vibe> {
        let normalized = Set(labels.map { $0.lowercased().replacingOccurrences(of: " ", with: "_") })
        var result: Set<Vibe> = []

        if !normalized.isDisjoint(with: nightLabels) || metrics.brightness < 0.18 {
            result.insert(.night)
        }
        if !normalized.isDisjoint(with: filmLabels) || (metrics.contrast > 0.55 && metrics.saturation < 0.45) {
            result.insert(.film)
        }
        if metrics.warmth > 0.12 {
            result.insert(.warm)
        }
        if metrics.saturation < 0.18 && metrics.contrast < 0.35 && faceCount == 0 {
            result.insert(.minimal)
        }
        if isVideo || !normalized.isDisjoint(with: motionLabels) {
            result.insert(.motion)
        }
        if result.isEmpty {
            if metrics.brightness < 0.22 {
                result.insert(.night)
            } else if metrics.saturation < 0.2 {
                result.insert(.minimal)
            } else if metrics.warmth > 0.04 {
                result.insert(.warm)
            } else {
                result.insert(.film)
            }
        }
        return result
    }
}
