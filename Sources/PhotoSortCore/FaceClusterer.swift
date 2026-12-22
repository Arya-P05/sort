import Foundation

public struct FaceSample: Equatable, Sendable {
    public var id: String
    public var assetID: String
    public var vector: [Float]

    public init(id: String, assetID: String, vector: [Float]) {
        self.id = id
        self.assetID = assetID
        self.vector = vector
    }
}

public struct PersistedFaceCluster: Codable, Equatable, Sendable {
    public var id: String
    public var centroid: [Float]
    public var faceIDs: [String]
    public var representativeAssetID: String

    public init(id: String, centroid: [Float], faceIDs: [String], representativeAssetID: String) {
        self.id = id
        self.centroid = centroid
        self.faceIDs = faceIDs
        self.representativeAssetID = representativeAssetID
    }
}

public struct FaceClusterer: Sendable {
    public var threshold: Float
    private var centroids: [String: [Float]]
    private var members: [String: [String]]
    private var representativeAsset: [String: String]
    private var nextIndex: Int

    public init(threshold: Float = 0.55) {
        self.threshold = threshold
        self.centroids = [:]
        self.members = [:]
        self.representativeAsset = [:]
        self.nextIndex = 1
    }

    public init(threshold: Float = 0.55, persisted: [PersistedFaceCluster]) {
        self.threshold = threshold
        self.centroids = [:]
        self.members = [:]
        self.representativeAsset = [:]
        var maxIndex = 0
        for cluster in persisted {
            centroids[cluster.id] = cluster.centroid
            members[cluster.id] = cluster.faceIDs
            representativeAsset[cluster.id] = cluster.representativeAssetID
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
                representativeAssetID: asset
            )
        }
    }

    public var clusterIDs: [String] {
        centroids.keys.sorted()
    }

    public func summaries() -> [FaceClusterSummary] {
        clusterIDs.compactMap { id in
            guard let asset = representativeAsset[id] else { return nil }
            return FaceClusterSummary(
                id: id,
                representativeAssetID: asset,
                memberCount: members[id]?.count ?? 0
            )
        }
        .sorted { lhs, rhs in
            if lhs.memberCount == rhs.memberCount { return lhs.id < rhs.id }
            return lhs.memberCount > rhs.memberCount
        }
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
            centroids[match] = updatedCentroid(
                current: centroids[match] ?? sample.vector,
                adding: sample.vector,
                count: members[match]?.count ?? 1
            )
            return match
        }
        let id = "c\(nextIndex)"
        nextIndex += 1
        centroids[id] = sample.vector
        members[id] = [sample.id]
        representativeAsset[id] = sample.assetID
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

    public static func cluster(
        samples: [FaceSample],
        threshold: Float = 0.55
    ) -> FaceClusterer {
        var clusterer = FaceClusterer(threshold: threshold)
        for sample in samples {
            clusterer.assign(sample)
        }
        return clusterer
    }

    private func nearestCluster(to vector: [Float]) -> String? {
        var bestID: String?
        var bestDistance = Float.greatestFiniteMagnitude
        for (id, centroid) in centroids {
            let distance = Self.cosineDistance(vector, centroid)
            if distance < bestDistance {
                bestDistance = distance
                bestID = id
            }
        }
        guard let bestID, bestDistance <= threshold else { return nil }
        return bestID
    }

    private func updatedCentroid(current: [Float], adding: [Float], count: Int) -> [Float] {
        guard current.count == adding.count, count > 0 else { return adding }
        let n = Float(count)
        return zip(current, adding).map { (($0 * (n - 1)) + $1) / n }
    }
}
