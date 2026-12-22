import Foundation

public enum ColorBucket: String, Codable, Sendable, Hashable, CaseIterable {
    case black
    case white
    case gray
    case red
    case orange
    case yellow
    case green
    case teal
    case blue
    case purple
    case pink
    case brown

    /// Representative swatch color in 0...1 RGB, used by the filter bar.
    public var swatch: RGBColor {
        switch self {
        case .black: return RGBColor(r8: 18, g8: 18, b8: 18)
        case .white: return RGBColor(r8: 245, g8: 245, b8: 245)
        case .gray: return RGBColor(r8: 142, g8: 142, b8: 147)
        case .red: return RGBColor(r8: 255, g8: 59, b8: 48)
        case .orange: return RGBColor(r8: 255, g8: 149, b8: 0)
        case .yellow: return RGBColor(r8: 255, g8: 204, b8: 0)
        case .green: return RGBColor(r8: 52, g8: 199, b8: 89)
        case .teal: return RGBColor(r8: 48, g8: 176, b8: 199)
        case .blue: return RGBColor(r8: 0, g8: 122, b8: 255)
        case .purple: return RGBColor(r8: 175, g8: 82, b8: 222)
        case .pink: return RGBColor(r8: 255, g8: 45, b8: 85)
        case .brown: return RGBColor(r8: 162, g8: 112, b8: 66)
        }
    }

    public static func bucket(for color: RGBColor) -> ColorBucket {
        let hsv = color.hsv
        if hsv.v < 0.14 {
            return .black
        }
        if hsv.s < 0.12 && hsv.v > 0.86 {
            return .white
        }
        if hsv.s < 0.16 {
            return .gray
        }
        if hsv.h >= 12 && hsv.h < 50 && hsv.v < 0.58 && hsv.s >= 0.22 {
            return .brown
        }
        switch hsv.h {
        case 0..<12, 345..<360:
            return .red
        case 12..<40:
            return .orange
        case 40..<70:
            return .yellow
        case 70..<160:
            return .green
        case 160..<195:
            return .teal
        case 195..<255:
            return .blue
        case 255..<290:
            return .purple
        default:
            return .pink
        }
    }

    /// Picks the most frequent per-pixel bucket. Empty input maps to gray.
    public static func dominant(in pixels: [RGBColor]) -> ColorBucket {
        guard !pixels.isEmpty else { return .gray }
        var counts: [ColorBucket: Int] = [:]
        counts.reserveCapacity(ColorBucket.allCases.count)
        for pixel in pixels {
            let bucket = bucket(for: pixel)
            counts[bucket, default: 0] += 1
        }
        return counts.max { lhs, rhs in
            if lhs.value == rhs.value {
                return lhs.key.rawValue > rhs.key.rawValue
            }
            return lhs.value < rhs.value
        }?.key ?? .gray
    }
}
