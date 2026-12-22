import Foundation
import PhotoSortCore
import UIKit

struct PlaceRecord: Codable, Hashable, Sendable {
    var city: String
    var region: String?
}

struct PersistedIndex: Codable, Sendable {
    var analysis: [String: AnalysisSnapshot]
    var geocode: [String: PlaceRecord]
    var clusters: [PersistedFaceCluster]
    var analyzedIDs: [String]

    static let empty = PersistedIndex(
        analysis: [:],
        geocode: [:],
        clusters: [],
        analyzedIDs: []
    )
}

actor AnalysisStore {
    static let shared = AnalysisStore()

    private var index = PersistedIndex.empty
    private let fileURL: URL
    private let facesDirectory: URL
    private var loaded = false

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = base.appendingPathComponent("LibraryIndex", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("index.json")
        facesDirectory = folder.appendingPathComponent("faces", isDirectory: true)
        try? FileManager.default.createDirectory(at: facesDirectory, withIntermediateDirectories: true)
    }

    func load() -> PersistedIndex {
        if loaded { return index }
        loaded = true
        guard let data = try? Data(contentsOf: fileURL) else { return index }
        if let decoded = try? JSONDecoder().decode(PersistedIndex.self, from: data) {
            index = decoded
        }
        return index
    }

    func snapshot() -> PersistedIndex {
        load()
    }

    func analysisMap() -> [String: AnalysisSnapshot] {
        load()
        return index.analysis
    }

    func geocode(for key: String) -> PlaceRecord? {
        load()
        return index.geocode[key]
    }

    func saveGeocode(_ place: PlaceRecord, key: String) {
        load()
        index.geocode[key] = place
    }

    func saveAnalysis(_ snapshot: AnalysisSnapshot, for id: String) {
        load()
        index.analysis[id] = snapshot
        if !index.analyzedIDs.contains(id) {
            index.analyzedIDs.append(id)
        }
    }

    func saveClusters(_ clusters: [PersistedFaceCluster]) {
        load()
        index.clusters = clusters
    }

    func persist() {
        load()
        guard let data = try? JSONEncoder().encode(index) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func saveFaceCrop(_ image: UIImage, clusterID: String) {
        guard let data = image.jpegData(compressionQuality: 0.7) else { return }
        let url = facesDirectory.appendingPathComponent("\(clusterID).jpg")
        try? data.write(to: url, options: .atomic)
    }

    func faceCrop(clusterID: String) -> UIImage? {
        let url = facesDirectory.appendingPathComponent("\(clusterID).jpg")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func prune(keeping ids: Set<String>) {
        load()
        index.analysis = index.analysis.filter { ids.contains($0.key) }
        index.analyzedIDs = index.analyzedIDs.filter { ids.contains($0) }
        persist()
    }
}
