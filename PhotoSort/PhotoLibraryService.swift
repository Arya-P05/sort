import Foundation
import Photos
import PhotosUI
import PhotoSortCore
import UIKit

final class LibraryChangeObserver: NSObject, PHPhotoLibraryChangeObserver {
    var onChange: (() -> Void)?

    func photoLibraryDidChange(_ changeInstance: PHChange) {
        DispatchQueue.main.async { [weak self] in
            self?.onChange?()
        }
    }
}

enum PhotoLibraryService {
    static func currentStatus() -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    static func requestAccess() async -> PHAuthorizationStatus {
        let current = currentStatus()
        if current == .notDetermined {
            return await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        }
        return current
    }

    static func fetchAssets() -> (records: [MediaRecord], assets: [String: PHAsset]) {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        let result = PHAsset.fetchAssets(with: options)
        var records: [MediaRecord] = []
        var assets: [String: PHAsset] = [:]
        records.reserveCapacity(result.count)
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            let kind: MediaKind = asset.mediaType == .video ? .video : .photo
            let location = asset.location?.coordinate
            let record = MediaRecord(
                id: asset.localIdentifier,
                mediaKind: kind,
                pixelWidth: asset.pixelWidth,
                pixelHeight: asset.pixelHeight,
                createdAt: asset.creationDate,
                latitude: location?.latitude,
                longitude: location?.longitude,
                duration: asset.duration,
                isFavorite: asset.isFavorite,
                isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot)
            )
            records.append(record)
            assets[asset.localIdentifier] = asset
        }
        return (records, assets)
    }

    static func byteSize(of asset: PHAsset) -> Int64 {
        PHAssetResource.assetResources(for: asset).reduce(Int64(0)) { sum, resource in
            let value = resource.value(forKey: "fileSize")
            if let number = value as? NSNumber {
                return sum + number.int64Value
            }
            if let number = value as? Int64 {
                return sum + number
            }
            if let number = value as? Int {
                return sum + Int64(number)
            }
            return sum
        }
    }

    static func delete(assets: [PHAsset]) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
    }

    static func setFavorite(_ asset: PHAsset, isFavorite: Bool) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetChangeRequest(for: asset)
            request.isFavorite = isFavorite
        }
    }

    static func presentLimitedLibraryPicker() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
                ?? scene.windows.first?.rootViewController else {
            return
        }
        var presenter = root
        while let next = presenter.presentedViewController {
            presenter = next
        }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: presenter)
    }
}
