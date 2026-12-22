import Foundation

public enum GeoRounding {
    /// Round coordinates so nearby shots share one reverse-geocode cache key.
    public static func cacheKey(latitude: Double, longitude: Double, precision: Int = 3) -> String {
        let factor = pow(10.0, Double(precision))
        let lat = (latitude * factor).rounded() / factor
        let lon = (longitude * factor).rounded() / factor
        return String(format: "%.\(precision)f,%.\(precision)f", lat, lon)
    }
}
