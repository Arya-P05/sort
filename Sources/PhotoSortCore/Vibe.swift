import Foundation

public enum Vibe: String, Codable, Sendable, Hashable, CaseIterable {
    case night
    case outdoor
    case city
    case beach
    case food
    case indoor
    case people
    case minimal

    public var symbolName: String {
        switch self {
        case .night: return "moon.stars"
        case .outdoor: return "leaf"
        case .city: return "building.2"
        case .beach: return "water.waves"
        case .food: return "fork.knife"
        case .indoor: return "house"
        case .people: return "person.2"
        case .minimal: return "square"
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
    private static let outdoorLabels: Set<String> = [
        "outdoor", "nature", "landscape", "mountain", "forest", "tree",
        "plant", "sky", "grass", "field", "park", "sunset", "sunrise", "flower"
    ]
    private static let cityLabels: Set<String> = [
        "city", "building", "street", "architecture", "skyscraper",
        "urban", "downtown", "road", "bridge", "tower"
    ]
    private static let beachLabels: Set<String> = [
        "beach", "ocean", "sea", "lake", "water", "coast", "swimming",
        "pool", "river", "waterfall", "surf"
    ]
    private static let foodLabels: Set<String> = [
        "food", "meal", "fruit", "dessert", "drink", "restaurant",
        "cuisine", "dish", "bread", "cake", "coffee"
    ]
    private static let indoorLabels: Set<String> = [
        "indoor", "room", "furniture", "interior", "kitchen", "bedroom",
        "office", "living_room", "table"
    ]
    private static let peopleLabels: Set<String> = [
        "person", "people", "crowd", "portrait", "face", "selfie", "child"
    ]

    public static func vibes(
        labels: [String],
        metrics: SceneMetrics,
        faceCount: Int
    ) -> Set<Vibe> {
        let normalized = Set(labels.map { $0.lowercased().replacingOccurrences(of: " ", with: "_") })
        var result: Set<Vibe> = []

        if !normalized.isDisjoint(with: nightLabels) || metrics.brightness < 0.18 {
            result.insert(.night)
        }
        if !normalized.isDisjoint(with: outdoorLabels) {
            result.insert(.outdoor)
        }
        if !normalized.isDisjoint(with: cityLabels) {
            result.insert(.city)
        }
        if !normalized.isDisjoint(with: beachLabels) {
            result.insert(.beach)
        }
        if !normalized.isDisjoint(with: foodLabels) {
            result.insert(.food)
        }
        if !normalized.isDisjoint(with: indoorLabels) {
            result.insert(.indoor)
        }
        if faceCount > 0 || !normalized.isDisjoint(with: peopleLabels) {
            result.insert(.people)
        }
        if metrics.saturation < 0.18 && metrics.contrast < 0.35 && faceCount == 0 {
            result.insert(.minimal)
        }
        if result.isEmpty {
            if metrics.brightness < 0.22 {
                result.insert(.night)
            } else if metrics.saturation < 0.2 {
                result.insert(.minimal)
            } else {
                result.insert(.outdoor)
            }
        }
        return result
    }
}
