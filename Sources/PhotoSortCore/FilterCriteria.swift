import Foundation

public struct FilterCriteria: Equatable, Sendable, Hashable {
    public var kinds: Set<MediaKind>
    public var orientations: Set<MediaOrientation>
    public var dateRange: DateRange
    public var requireLocation: Bool
    public var cities: Set<String>
    public var colors: Set<ColorBucket>
    public var faceClusterIDs: Set<String>
    public var vibes: Set<Vibe>

    public init(
        kinds: Set<MediaKind> = [],
        orientations: Set<MediaOrientation> = [],
        dateRange: DateRange = DateRange(),
        requireLocation: Bool = false,
        cities: Set<String> = [],
        colors: Set<ColorBucket> = [],
        faceClusterIDs: Set<String> = [],
        vibes: Set<Vibe> = []
    ) {
        self.kinds = kinds
        self.orientations = orientations
        self.dateRange = dateRange
        self.requireLocation = requireLocation
        self.cities = cities
        self.colors = colors
        self.faceClusterIDs = faceClusterIDs
        self.vibes = vibes
    }

    public var isEmpty: Bool {
        kinds.isEmpty
            && orientations.isEmpty
            && dateRange.isUnbounded
            && !requireLocation
            && cities.isEmpty
            && colors.isEmpty
            && faceClusterIDs.isEmpty
            && vibes.isEmpty
    }

    public var needsAnalysis: Bool {
        !cities.isEmpty || !colors.isEmpty || !faceClusterIDs.isEmpty || !vibes.isEmpty
    }

    public mutating func toggleKind(_ kind: MediaKind) {
        if kinds.contains(kind) {
            kinds.remove(kind)
        } else {
            kinds.insert(kind)
        }
    }

    public mutating func toggleOrientation(_ orientation: MediaOrientation) {
        if orientations.contains(orientation) {
            orientations.remove(orientation)
        } else {
            orientations.insert(orientation)
        }
    }

    public mutating func toggleColor(_ color: ColorBucket) {
        if colors.contains(color) {
            colors.remove(color)
        } else {
            colors.insert(color)
        }
    }

    public mutating func toggleCity(_ city: String) {
        if cities.contains(city) {
            cities.remove(city)
        } else {
            cities.insert(city)
        }
    }

    public mutating func toggleFace(_ clusterID: String) {
        if faceClusterIDs.contains(clusterID) {
            faceClusterIDs.remove(clusterID)
        } else {
            faceClusterIDs.insert(clusterID)
        }
    }

    public mutating func toggleVibe(_ vibe: Vibe) {
        if vibes.contains(vibe) {
            vibes.remove(vibe)
        } else {
            vibes.insert(vibe)
        }
    }

    public mutating func reset() {
        self = FilterCriteria()
    }
}
