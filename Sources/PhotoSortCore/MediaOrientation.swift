import Foundation

public enum MediaOrientation: String, Codable, Sendable, Hashable, CaseIterable {
    case portrait
    case landscape
    case square

    /// Vertical when height is greater than width, horizontal when width is greater.
    public static func from(pixelWidth: Int, pixelHeight: Int) -> MediaOrientation {
        if pixelWidth <= 0 || pixelHeight <= 0 {
            return .square
        }
        if pixelHeight > pixelWidth {
            return .portrait
        }
        if pixelWidth > pixelHeight {
            return .landscape
        }
        return .square
    }

    public var isVertical: Bool { self == .portrait }
    public var isHorizontal: Bool { self == .landscape }
}
