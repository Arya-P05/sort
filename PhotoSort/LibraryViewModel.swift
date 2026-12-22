import Foundation
import Observation
import Photos
import PhotoSortCore
import SwiftUI
import UIKit

enum LibraryMode: String {
    case grid
    case triage
    case queue
}

enum AuthGate {
    case unknown
    case allowed
    case limited
    case denied
}

@MainActor
@Observable
final class LibraryViewModel {
    var auth: AuthGate = .unknown
    var records: [MediaRecord] = []
    var assets: [String: PHAsset] = [:]
    var analysis: [String: AnalysisSnapshot] = [:]
    var criteria = FilterCriteria()
    var mode: LibraryMode = .grid
    var selecting = false
    var selectedIDs: Set<String> = []
    var staging = DeleteStaging()
    var triage = TriageQueue(assetIDs: [])
    var albums: [AlbumItem] = []
    var faceClusters: [FaceClusterSummary] = []
    var faceCrops: [String: UIImage] = [:]
    var places: [PlaceSummary] = []
    var analyzedCount = 0
    var analysisTotal = 0
    var viewerID: String?
    var showDatePicker = false
    var showPlaces = false
    var showAlbumPicker = false
    var pendingGroupIDs: [String] = []
    var lastAlbumID: String?
    var drive = DriveLibrarySource()
    var showDriveStub = false
    var confirmDelete = false
    var errorMessage: String?

    private let observer = LibraryChangeObserver()
    private let engine = AnalysisEngine()
    private var analysisTask: Task<Void, Never>?
    private var started = false

    var filtered: [MediaRecord] {
        FilterEngine.apply(records: records, analysis: analysis, criteria: criteria)
    }

    var analysisProgress: Double {
        guard analysisTotal > 0 else { return 1 }
        return min(1, Double(analyzedCount) / Double(analysisTotal))
    }

    var showProgress: Bool {
        analysisTotal > 0 && analyzedCount < analysisTotal
    }

    func start() async {
        guard !started else { return }
        started = true
        observer.onChange = { [weak self] in
            Task { @MainActor in
                self?.reloadLibrary()
            }
        }
        PHPhotoLibrary.shared().register(observer)
        let status = await PhotoLibraryService.requestAccess()
        apply(status: status)
        if auth == .allowed || auth == .limited {
            reloadLibrary()
            await refreshAlbums()
            startAnalysis()
        }
    }

    func apply(status: PHAuthorizationStatus) {
        switch status {
        case .authorized:
            auth = .allowed
        case .limited:
            auth = .limited
        case .denied, .restricted:
            auth = .denied
        default:
            auth = .unknown
        }
    }

    func reloadLibrary() {
        let fetched = PhotoLibraryService.fetchAssets()
        records = fetched.records
        assets = fetched.assets
        let visible = Set(records.map(\.id))
        staging = DeleteStaging(ids: staging.ids.filter { visible.contains($0) })
        selectedIDs = selectedIDs.intersection(visible)
        rebuildTriage()
        Task {
            await AnalysisStore.shared.prune(keeping: visible)
        }
    }

    func refreshAlbums() async {
        albums = AlbumService.fetchAlbums()
    }

    func startAnalysis() {
        analysisTask?.cancel()
        let records = self.records
        let assets = self.assets
        analysisTask = Task { [weak self] in
            guard let self else { return }
            let cached = await AnalysisStore.shared.analysisMap()
            await MainActor.run {
                self.analysis = cached
                self.places = FilterEngine.places(from: cached)
                self.analyzedCount = cached.count
                self.analysisTotal = records.count
            }
            await self.engine.analyze(records: records, assets: assets) { done, total, map, clusters in
                Task { @MainActor in
                    self.analyzedCount = done
                    self.analysisTotal = total
                    self.analysis = map
                    self.faceClusters = clusters
                    self.places = FilterEngine.places(from: map)
                    await self.loadFaceCrops(clusters)
                }
            }
        }
    }

    func loadFaceCrops(_ clusters: [FaceClusterSummary]) async {
        var crops: [String: UIImage] = faceCrops
        for cluster in clusters.prefix(24) {
            if crops[cluster.id] == nil {
                crops[cluster.id] = await AnalysisStore.shared.faceCrop(clusterID: cluster.id)
            }
        }
        faceCrops = crops
    }

    func toggleSelectMode() {
        selecting.toggle()
        if !selecting {
            selectedIDs.removeAll()
        }
    }

    func toggleSelection(_ id: String) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }

    func stageSelected() {
        staging.stage(contentsOf: Array(selectedIDs))
        selectedIDs.removeAll()
        selecting = false
    }

    func stage(_ id: String) {
        staging.stage(id)
    }

    func unstage(_ id: String) {
        staging.unstage(id)
    }

    func beginGroup(ids: [String]) {
        pendingGroupIDs = ids
        showAlbumPicker = true
    }

    func groupSelected() {
        beginGroup(ids: Array(selectedIDs))
    }

    func addPendingToAlbum(_ albumID: String) async {
        let assets = pendingGroupIDs.compactMap { self.assets[$0] }
        do {
            try await AlbumService.add(assets: assets, toAlbumID: albumID)
            lastAlbumID = albumID
            pendingGroupIDs.removeAll()
            selectedIDs.removeAll()
            selecting = false
            showAlbumPicker = false
            await refreshAlbums()
        } catch {
            errorMessage = "Could not update album."
        }
    }

    func createAlbumAndAdd(title: String) async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let assets = pendingGroupIDs.compactMap { self.assets[$0] }
        do {
            let id = try await AlbumService.createAlbum(title: trimmed, assets: assets)
            lastAlbumID = id
            pendingGroupIDs.removeAll()
            selectedIDs.removeAll()
            selecting = false
            showAlbumPicker = false
            await refreshAlbums()
        } catch {
            errorMessage = "Could not create album."
        }
    }

    func enterTriage() {
        mode = .triage
        rebuildTriage()
    }

    func rebuildTriage() {
        triage = TriageQueue(assetIDs: filtered.map(\.id))
    }

    func triageDecide(_ decision: TriageDecision) {
        guard let id = triage.currentID else { return }
        triage.apply(decision)
        switch decision {
        case .delete:
            staging.stage(id)
        case .keep:
            break
        case .group:
            if let albumID = lastAlbumID {
                Task { await addSingle(id, to: albumID) }
            } else {
                beginGroup(ids: [id])
            }
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func undoTriage() {
        guard let action = triage.undo() else { return }
        if action.decision == .delete {
            staging.unstage(action.assetID)
        }
    }

    func commitDeletes() async {
        let assets = staging.ids.compactMap { self.assets[$0] }
        guard !assets.isEmpty else { return }
        do {
            try await PhotoLibraryService.delete(assets: assets)
            staging.clear()
            confirmDelete = false
            reloadLibrary()
            startAnalysis()
        } catch {
            errorMessage = "Could not delete items."
        }
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func addSingle(_ id: String, to albumID: String) async {
        guard let asset = assets[id] else { return }
        try? await AlbumService.add(assets: [asset], toAlbumID: albumID)
        await refreshAlbums()
    }
}
