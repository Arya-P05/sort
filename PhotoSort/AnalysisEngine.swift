import CoreLocation
import Foundation
import Photos
import PhotoSortCore
import UIKit
import Vision

actor AnalysisEngine {
    private let store = AnalysisStore.shared
    private var clusterer = FaceClusterer(threshold: 0.32)
    private var running = false
    private var libraryPhotoCount = 0
    private let geocoder = CLGeocoder()

    func prepare() async {
        let persisted = await store.load()
        clusterer = FaceClusterer(threshold: 0.32, persisted: persisted.clusters)
    }

    func clusterSummaries() -> [FaceClusterSummary] {
        clusterer.summaries(libraryPhotoCount: libraryPhotoCount)
    }

    func analyze(
        records: [MediaRecord],
        assets: [String: PHAsset],
        onProgress: @escaping @Sendable (Int, Int, [String: AnalysisSnapshot], [FaceClusterSummary]) -> Void
    ) async {
        while running {
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: 40_000_000)
        }
        running = true
        defer { running = false }

        libraryPhotoCount = records.count
        await prepare()
        var analysis = await store.analysisMap()
        let pending = records.filter { analysis[$0.id] == nil }
        let total = records.count
        var done = total - pending.count
        onProgress(done, total, analysis, clusterSummaries())

        for record in pending {
            if Task.isCancelled { break }
            guard let asset = assets[record.id] else { continue }
            let snapshot = await analyzeOne(record: record, asset: asset)
            analysis[record.id] = snapshot
            await store.saveAnalysis(snapshot, for: record.id)
            await store.saveClusters(clusterer.persistedClusters())
            done += 1
            if done % 8 == 0 || done == total {
                await store.persist()
                onProgress(done, total, analysis, clusterSummaries())
            }
        }
        await store.persist()
        onProgress(done, total, analysis, clusterSummaries())
    }

    private func analyzeOne(record: MediaRecord, asset: PHAsset) async -> AnalysisSnapshot {
        let image = await requestImage(asset)
        var pixels: [RGBColor] = []
        var color: ColorBucket?
        var metrics = SceneMetrics(brightness: 0.5, warmth: 0, saturation: 0.3, contrast: 0.4)
        var labels: [String] = []
        var faceIDs: [String] = []

        if let image, let cgImage = PixelSampler.cgImage(from: image) {
            pixels = PixelSampler.pixels(from: image)
            color = ColorBucket.dominant(in: pixels)
            metrics = SceneMetrics.from(pixels: pixels)
            labels = classify(cgImage)
            if !record.isScreenshot {
                faceIDs = await detectAndClusterFaces(cgImage: cgImage, assetID: record.id)
            }
        }

        var city: String?
        var region: String?
        if let latitude = record.latitude, let longitude = record.longitude {
            let place = await resolvePlace(latitude: latitude, longitude: longitude)
            city = place?.city
            region = place?.region
        }

        let vibes = Array(
            VibeMapper.vibes(
                labels: labels,
                metrics: metrics,
                faceCount: faceIDs.count,
                isVideo: record.mediaKind == .video
            )
        ).sorted { $0.rawValue < $1.rawValue }

        return AnalysisSnapshot(
            color: color,
            vibes: vibes,
            faceClusterIDs: faceIDs,
            city: city,
            region: region
        )
    }

    private func requestImage(_ asset: PHAsset) async -> UIImage? {
        await withCheckedContinuation { continuation in
            ThumbnailStore.shared.requestAnalysisImage(asset: asset) { image in
                continuation.resume(returning: image)
            }
        }
    }

    private func classify(_ image: CGImage) -> [String] {
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        return (request.results ?? [])
            .filter { $0.confidence >= 0.12 }
            .prefix(10)
            .map(\.identifier)
    }

    private func detectAndClusterFaces(cgImage: CGImage, assetID: String) async -> [String] {
        let detect = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([detect])
        } catch {
            return []
        }
        let detected = (detect.results ?? []).filter { face in
            face.confidence >= 0.55 && min(face.boundingBox.width, face.boundingBox.height) >= 0.08
        }
        guard !detected.isEmpty else { return [] }

        let qualityRequest = VNDetectFaceCaptureQualityRequest()
        qualityRequest.inputFaceObservations = detected
        try? handler.perform([qualityRequest])
        let faces = qualityRequest.results ?? detected

        var clusterIDs: [String] = []
        for (offset, face) in faces.enumerated() {
            let captureQuality = face.faceCaptureQuality ?? face.confidence
            if captureQuality < 0.35 { continue }
            guard let crop = PixelSampler.cropFace(from: cgImage, boundingBox: face.boundingBox) else {
                continue
            }
            guard let vector = featurePrint(for: crop) else { continue }
            let quality = PixelSampler.faceQuality(
                boundingBox: face.boundingBox,
                confidence: face.confidence,
                captureQuality: face.faceCaptureQuality
            )
            let sample = FaceSample(
                id: "\(assetID)#\(offset)",
                assetID: assetID,
                vector: vector,
                quality: quality
            )
            let clusterID = clusterer.assign(sample)
            if !clusterIDs.contains(clusterID) {
                clusterIDs.append(clusterID)
            }
            if clusterer.shouldReplaceRepresentative(clusterID: clusterID, quality: quality)
                || clusterer.summaries().first(where: { $0.id == clusterID })?.representativeAssetID == assetID {
                clusterer.markRepresentative(clusterID: clusterID, assetID: assetID, quality: quality)
                await store.saveFaceCrop(UIImage(cgImage: crop), clusterID: clusterID)
            }
        }
        return clusterIDs
    }

    private func featurePrint(for image: CGImage) -> [Float]? {
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        guard let observation = request.results?.first as? VNFeaturePrintObservation else {
            return nil
        }
        return PixelSampler.floats(from: observation.data, count: observation.elementCount)
    }

    private func resolvePlace(latitude: Double, longitude: Double) async -> PlaceRecord? {
        let key = GeoRounding.cacheKey(latitude: latitude, longitude: longitude)
        if let cached = await store.geocode(for: key) {
            return cached
        }
        let location = CLLocation(latitude: latitude, longitude: longitude)
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            guard let mark = placemarks.first else { return nil }
            let city = mark.locality ?? mark.subAdministrativeArea ?? mark.administrativeArea
            guard let city, !city.isEmpty else { return nil }
            let place = PlaceRecord(city: city, region: mark.administrativeArea)
            await store.saveGeocode(place, key: key)
            return place
        } catch {
            return nil
        }
    }
}
