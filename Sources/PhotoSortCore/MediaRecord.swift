import Foundation

public struct MediaRecord: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var mediaKind: MediaKind
    public var pixelWidth: Int
    public var pixelHeight: Int
    public var createdAt: Date?
    public var latitude: Double?
    public var longitude: Double?
    public var duration: TimeInterval
    public var isFavorite: Bool

    public init(
        id: String,
        mediaKind: MediaKind,
        pixelWidth: Int,
        pixelHeight: Int,
        createdAt: Date? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        duration: TimeInterval = 0,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.mediaKind = mediaKind
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.createdAt = createdAt
        self.latitude = latitude
        self.longitude = longitude
        self.duration = duration
        self.isFavorite = isFavorite
    }

    public var orientation: MediaOrientation {
        MediaOrientation.from(pixelWidth: pixelWidth, pixelHeight: pixelHeight)
    }

    public var hasLocation: Bool {
        latitude != nil && longitude != nil
    }
}

public struct AnalysisSnapshot: Hashable, Sendable, Codable {
    public var color: ColorBucket?
    public var vibes: [Vibe]
    public var faceClusterIDs: [String]
    public var city: String?
    public var region: String?

    public init(
        color: ColorBucket? = nil,
        vibes: [Vibe] = [],
        faceClusterIDs: [String] = [],
        city: String? = nil,
        region: String? = nil
    ) {
        self.color = color
        self.vibes = vibes
        self.faceClusterIDs = faceClusterIDs
        self.city = city
        self.region = region
    }

    public var vibeSet: Set<Vibe> { Set(vibes) }
}

public struct FaceClusterSummary: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var representativeAssetID: String
    public var memberCount: Int

    public init(id: String, representativeAssetID: String, memberCount: Int) {
        self.id = id
        self.representativeAssetID = representativeAssetID
        self.memberCount = memberCount
    }
}

public struct PlaceSummary: Identifiable, Hashable, Sendable, Codable {
    public var id: String { city }
    public var city: String
    public var region: String?
    public var count: Int

    public init(city: String, region: String? = nil, count: Int) {
        self.city = city
        self.region = region
        self.count = count
    }
}
