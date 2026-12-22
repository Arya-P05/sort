import Foundation

public struct FaceSample: Equatable, Sendable {
    public var id: String
    public var assetID: String
    public var vector: [Float]
    public var quality: Float

    public init(id: String, assetID: String, vector: [Float], quality: Float = 0.5) {
        self.id = id
        self.assetID = assetID
        self.vector = vector
        self.quality = quality
    }
}

public struct PersistedFaceCluster: Codable, Equatable, Sendable {
    public var id: String
    public var centroid: [Float]
    public var faceIDs: [String]
    public var representativeAssetID: String
    public var exemplars: [[Float]]
    public var assetIDs: [String]
    public var representativeQuality: Float

    public init(
        id: String,
        centroid: [Float],
        faceIDs: [String],
        representativeAssetID: String,
        exemplars: [[Float]] = [],
        assetIDs: [String] = [],
        representativeQuality: Float = 0
    ) {
        self.id = id
        self.centroid = centroid
        self.faceIDs = faceIDs
        self.representativeAssetID = representativeAssetID
        self.exemplars = exemplars
        self.assetIDs = assetIDs
        self.representativeQuality = representativeQuality
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        centroid = try container.decode([Float].self, forKey: .centroid)
        faceIDs = try container.decode([String].self, forKey: .faceIDs)
        representativeAssetID = try container.decode(String.self, forKey: .representativeAssetID)
        exemplars = try container.decodeIfPresent([[Float]].self, forKey: .exemplars) ?? []
        assetIDs = try container.decodeIfPresent([String].self, forKey: .assetIDs) ?? []
        representativeQuality = try container.decodeIfPresent(Float.self, forKey: .representativeQuality) ?? 0
    }
}

public struct FaceClusterer: Sendable {
    public var threshold: Float
    private var centroids: [String: [Float]]
    private var members: [String: [String]]
    private var memberAssets: [String: Set<String>]
    private var exemplars: [String: [[Float]]]
    private var representativeAsset: [String: String]
    private var representativeQuality: [String: Float]
    private var nextIndex: Int
    private let maxExemplars = 5

    public init(threshold: Float = 0.32) {
        self.threshold = threshold
        self.centroids = [:]
        self.members = [:]
        self.memberAssets = [:]
        self.exemplars = [:]
        self.representativeAsset = [:]
        self.representativeQuality = [:]
        self.nextIndex = 1
    }

    public init(threshold: Float = 0.32, persisted: [PersistedFaceCluster]) {
        self.threshold = threshold
        self.centroids = [:]
        self.members = [:]
        self.memberAssets = [:]
        self.exemplars = [:]
        self.representativeAsset = [:]
        self.representativeQuality = [:]
        var maxIndex = 0
        for cluster in persisted {
            centroids[cluster.id] = cluster.centroid
            members[cluster.id] = cluster.faceIDs
            let assets = cluster.assetIDs.isEmpty
                ? Set(cluster.faceIDs.map(Self.assetID(fromFaceID:)))
                : Set(cluster.assetIDs)
            memberAssets[cluster.id] = assets
            exemplars[cluster.id] = cluster.exemplars.isEmpty ? [cluster.centroid] : cluster.exemplars
            representativeAsset[cluster.id] = cluster.representativeAssetID
            representativeQuality[cluster.id] = cluster.representativeQuality
            if cluster.id.hasPrefix("c"), let value = Int(cluster.id.dropFirst()) {
                maxIndex = max(maxIndex, value)
            }
        }
        self.nextIndex = maxIndex + 1
    }

    public func persistedClusters() -> [PersistedFaceCluster] {
        clusterIDs.compactMap { id in
            guard let centroid = centroids[id],
                  let faces = members[id],
                  let asset = representativeAsset[id] else { return nil }
            return PersistedFaceCluster(
                id: id,
                centroid: centroid,
                faceIDs: faces,
                representativeAssetID: asset,
                exemplars: exemplars[id] ?? [centroid],
                assetIDs: Array(memberAssets[id] ?? []),
                representativeQuality: representativeQuality[id] ?? 0
            )
        }
    }

    public var clusterIDs: [String] {
        centroids.keys.sorted()
    }

    public func photoCount(for clusterID: String) -> Int {
        memberAssets[clusterID]?.count ?? 0
    }

    public func shouldReplaceRepresentative(clusterID: String, quality: Float) -> Bool {
        quality > (representativeQuality[clusterID] ?? -1)
    }

    public mutating func markRepresentative(clusterID: String, assetID: String, quality: Float) {
        guard shouldReplaceRepresentative(clusterID: clusterID, quality: quality) else { return }
        representativeAsset[clusterID] = assetID
        representativeQuality[clusterID] = quality
    }

    public func summaries(minimumPhotos: Int = 1) -> [FaceClusterSummary] {
        clusterIDs.compactMap { id in
            guard let asset = representativeAsset[id] else { return nil }
            let count = photoCount(for: id)
            guard count >= minimumPhotos else { return nil }
            return FaceClusterSummary(
                id: id,
                representativeAssetID: asset,
                memberCount: count
            )
        }
        .sorted { lhs, rhs in
            if lhs.memberCount == rhs.memberCount { return lhs.id < rhs.id }
            return lhs.memberCount > rhs.memberCount
        }
    }

    public func summaries(libraryPhotoCount: Int) -> [FaceClusterSummary] {
        let minimum = libraryPhotoCount >= 40 ? 2 : 1
        let filtered = summaries(minimumPhotos: minimum)
        if filtered.isEmpty {
            return summaries(minimumPhotos: 1)
        }
        return filtered
    }

    public func clusterID(containingFace faceID: String) -> String? {
        for (clusterID, faceIDs) in members where faceIDs.contains(faceID) {
            return clusterID
        }
        return nil
    }

    @discardableResult
    public mutating func assign(_ sample: FaceSample) -> String {
        if let existing = clusterID(containingFace: sample.id) {
            return existing
        }
        if let match = nearestCluster(to: sample.vector) {
            members[match, default: []].append(sample.id)
            memberAssets[match, default: []].insert(sample.assetID)
            centroids[match] = updatedCentroid(
                current: centroids[match] ?? sample.vector,
                adding: sample.vector,
                count: members[match]?.count ?? 1
            )
            rememberExemplar(sample.vector, in: match)
            if sample.quality > (representativeQuality[match] ?? -1) {
                representativeAsset[match] = sample.assetID
                representativeQuality[match] = sample.quality
            }
            return match
        }
        let id = "c\(nextIndex)"
        nextIndex += 1
        centroids[id] = sample.vector
        members[id] = [sample.id]
        memberAssets[id] = [sample.assetID]
        exemplars[id] = [sample.vector]
        representativeAsset[id] = sample.assetID
        representativeQuality[id] = sample.quality
        return id
    }

    public static func cosineDistance(_ a: [Float], _ b: [Float]) -> Float {
        guard !a.isEmpty, a.count == b.count else { return 1 }
        var dot: Float = 0
        var na: Float = 0
        var nb: Float = 0
        for i in 0..<a.count {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        let denom = sqrt(na) * sqrt(nb)
        if denom == 0 { return 1 }
        let similarity = max(-1, min(1, dot / denom))
        return 1 - similarity
    }

    public static func euclideanDistance(_ a: [Float], _ b: [Float]) -> Float {
        guard !a.isEmpty, a.count == b.count else { return .greatestFiniteMagnitude }
        var sum: Float = 0
        for i in 0..<a.count {
            let delta = a[i] - b[i]
            sum += delta * delta
        }
        return sqrt(sum)
    }

    public static func cluster(
        samples: [FaceSample],
        threshold: Float = 0.32
    ) -> FaceClusterer {
        var clusterer = FaceClusterer(threshold: threshold)
        for sample in samples {
            clusterer.assign(sample)
        }
        return clusterer
    }

    public static func assetID(fromFaceID faceID: String) -> String {
        if let index = faceID.lastIndex(of: "#") {
            return String(faceID[..<index])
        }
        return faceID
    }

    private func nearestCluster(to vector: [Float]) -> String? {
        var bestID: String?
        var bestDistance = Float.greatestFiniteMagnitude
        for id in centroids.keys {
            let distance = clusterDistance(vector, clusterID: id)
            if distance < bestDistance {
                bestDistance = distance
                bestID = id
            }
        }
        guard let bestID, bestDistance <= threshold else { return nil }
        return bestID
    }

    private func clusterDistance(_ vector: [Float], clusterID: String) -> Float {
        let samples = exemplars[clusterID] ?? centroids[clusterID].map { [$0] } ?? []
        guard !samples.isEmpty else { return 1 }
        let distances = samples.map { Self.cosineDistance(vector, $0) }.sorted()
        let top = Array(distances.prefix(min(3, distances.count)))
        let average = top.reduce(0, +) / Float(top.count)
        if let centroid = centroids[clusterID] {
            return min(average, Self.cosineDistance(vector, centroid))
        }
        return average
    }

    private mutating func rememberExemplar(_ vector: [Float], in clusterID: String) {
        var current = exemplars[clusterID] ?? []
        current.append(vector)
        if current.count > maxExemplars {
            current.removeFirst(current.count - maxExemplars)
        }
        exemplars[clusterID] = current
    }

    private func updatedCentroid(current: [Float], adding: [Float], count: Int) -> [Float] {
        guard current.count == adding.count, count > 0 else { return adding }
        let n = Float(count)
        return zip(current, adding).map { (($0 * (n - 1)) + $1) / n }
    }
}
