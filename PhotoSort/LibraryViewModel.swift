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

enum LibrarySourceTab {
    case photos
    case drive
}

@MainActor
@Observable
final class LibraryViewModel {
    var auth: AuthGate = .unknown
    var records: [MediaRecord] = []
    var assets: [String: PHAsset] = [:]
    var analysis: [String: AnalysisSnapshot] = [:]
    var criteria = FilterCriteria()
    var draftCriteria = FilterCriteria()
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
    var showFilterSheet = false
    var showAlbumPicker = false
    var pendingGroupIDs: [String] = []
    var lastAlbumID: String?
    var drive = DriveLibrarySource()
    var showDriveStub = false
    var confirmDelete = false
    var errorMessage: String?
    var sourceTab: LibrarySourceTab = .photos
    var gridColumns = 3
    var sortNewestFirst = true
    var stagedBytes: Int64 = 0
    var byteSizes: [String: Int64] = [:]
    var showAllFaces = false

    private let observer = LibraryChangeObserver()
    private let engine = AnalysisEngine()
    private var analysisTask: Task<Void, Never>?
    private var started = false

    var filtered: [MediaRecord] {
        LibrarySort.apply(
            FilterEngine.apply(records: records, analysis: analysis, criteria: criteria),
            newestFirst: sortNewestFirst
        )
    }

    var draftMatchCount: Int {
        FilterEngine.apply(records: records, analysis: analysis, criteria: draftCriteria).count
    }

    var analysisProgress: Double {
        guard analysisTotal > 0 else { return 1 }
        return min(1, Double(analyzedCount) / Double(analysisTotal))
    }

    var showProgress: Bool {
        analysisTotal > 0 && analyzedCount < analysisTotal
    }

    var filtersActive: Bool { !criteria.isEmpty }

    var stagedSizeLabel: String {
        ByteFormat.compact(stagedBytes)
    }

    var histogramBuckets: [HistogramBucket] {
        DateHistogram.monthBuckets(dates: records.compactMap(\.createdAt))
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
        let previousIDs = Set(records.map(\.id))
        let fetched = PhotoLibraryService.fetchAssets()
        records = fetched.records
        assets = fetched.assets
        let visible = Set(records.map(\.id))
        staging = DeleteStaging(ids: staging.ids.filter { visible.contains($0) })
        selectedIDs = selectedIDs.intersection(visible)
        rebuildTriage(preserveCurrent: mode == .triage)
        refreshStagedBytes()
        Task {
            await AnalysisStore.shared.prune(keeping: visible)
        }
        if started, previousIDs != visible, auth == .allowed || auth == .limited {
            startAnalysis()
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
        let limit = showAllFaces ? clusters.count : 12
        for cluster in clusters.prefix(limit) {
            if crops[cluster.id] == nil {
                crops[cluster.id] = await AnalysisStore.shared.faceCrop(clusterID: cluster.id)
            }
        }
        faceCrops = crops
    }

    func toggleFavorite(id: String) {
        guard let asset = assets[id],
              let index = records.firstIndex(where: { $0.id == id }) else { return }
        let newValue = !records[index].isFavorite
        records[index].isFavorite = newValue
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        Task {
            do {
                try await PhotoLibraryService.setFavorite(asset, isFavorite: newValue)
            } catch {
                if let current = records.firstIndex(where: { $0.id == id }) {
                    records[current].isFavorite = !newValue
                }
                errorMessage = "Could not update favorite."
            }
        }
    }

    func toggleSelectMode() {
        selecting.toggle()
        if !selecting {
            selectedIDs.removeAll()
        }
        mode = .grid
    }

    func exitSelectMode() {
        selecting = false
        selectedIDs.removeAll()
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
        refreshStagedBytes()
    }

    func stage(_ id: String) {
        staging.stage(id)
        refreshStagedBytes()
    }

    func unstage(_ id: String) {
        staging.unstage(id)
        refreshStagedBytes()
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

    func enterTriage(startingAt id: String? = nil) {
        selecting = false
        selectedIDs.removeAll()
        mode = .triage
        rebuildTriage(preserveCurrent: false)
        if let id {
            triage.seek(to: id)
        } else {
            triage.seekToFirstUndecided()
        }
    }

    func exitTriage() {
        mode = .grid
    }

    func rebuildTriage(preserveCurrent: Bool = true) {
        let current = triage.currentID
        let kept = triage.keptIDs
        let grouped = triage.groupedIDs
        triage = TriageQueue(assetIDs: filtered.map(\.id))
        triage.restoreDecisions(
            keptIDs: kept,
            stagedDeleteIDs: staging.ids,
            groupedIDs: grouped
        )
        if preserveCurrent, mode == .triage, let current {
            triage.seek(to: current)
            if triage.currentID != current {
                triage.seekToFirstUndecided()
            }
        } else if mode == .triage {
            triage.seekToFirstUndecided()
        }
    }

    func triageDecide(_ decision: TriageDecision) {
        guard let id = triage.currentID else { return }
        triage.apply(decision)
        switch decision {
        case .delete:
            staging.stage(id)
            refreshStagedBytes()
        case .keep:
            if staging.contains(id) {
                staging.unstage(id)
                refreshStagedBytes()
            }
        case .group:
            if let albumID = lastAlbumID {
                Task { await addSingle(id, to: albumID) }
            } else {
                beginGroup(ids: [id])
            }
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func undoTriage() {
        guard let action = triage.undo() else { return }
        if triage.stagedDeleteIDs.contains(action.assetID) {
            staging.stage(action.assetID)
        } else {
            staging.unstage(action.assetID)
        }
        refreshStagedBytes()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func openFilterSheet() {
        draftCriteria = criteria
        showFilterSheet = true
    }

    func applyDraftFilters() {
        criteria = draftCriteria
        showFilterSheet = false
        rebuildTriage()
    }

    func clearAndCloseFilters() {
        draftCriteria.reset()
        criteria.reset()
        showFilterSheet = false
        rebuildTriage()
    }

    func cycleGridDensity() {
        switch gridColumns {
        case 3: gridColumns = 4
        case 4: gridColumns = 2
        default: gridColumns = 3
        }
    }

    func toggleSort() {
        sortNewestFirst.toggle()
        rebuildTriage()
    }

    func selectSource(_ tab: LibrarySourceTab) {
        sourceTab = tab
        if tab == .drive {
            showDriveStub = true
        }
    }

    func openQueue() {
        mode = .queue
        selecting = false
    }

    func commitDeletes() async {
        let assets = staging.ids.compactMap { self.assets[$0] }
        guard !assets.isEmpty else { return }
        do {
            try await PhotoLibraryService.delete(assets: assets)
            staging.clear()
            stagedBytes = 0
            confirmDelete = false
            mode = .grid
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

    func refreshStagedBytes() {
        var total: Int64 = 0
        for id in staging.ids {
            if let cached = byteSizes[id] {
                total += cached
                continue
            }
            guard let asset = assets[id] else { continue }
            let size = PhotoLibraryService.byteSize(of: asset)
            byteSizes[id] = size
            total += size
        }
        stagedBytes = total
    }

    private func addSingle(_ id: String, to albumID: String) async {
        guard let asset = assets[id] else { return }
        try? await AlbumService.add(assets: [asset], toAlbumID: albumID)
        await refreshAlbums()
    }
}
