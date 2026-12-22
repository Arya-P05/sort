import Foundation
import Photos

struct AlbumItem: Identifiable, Hashable {
    var id: String
    var title: String
    var count: Int
    var coverAssetID: String?
}

enum AlbumService {
    static func fetchAlbums() -> [AlbumItem] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "localizedTitle", ascending: true)]
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: options
        )
        var items: [AlbumItem] = []
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            items.append(
                AlbumItem(
                    id: collection.localIdentifier,
                    title: collection.localizedTitle ?? "",
                    count: assets.count,
                    coverAssetID: assets.lastObject?.localIdentifier
                )
            )
        }
        return items
    }

    static func add(assets: [PHAsset], toAlbumID albumID: String) async throws {
        let collections = PHAssetCollection.fetchAssetCollections(
            withLocalIdentifiers: [albumID],
            options: nil
        )
        guard let collection = collections.firstObject else { return }
        try await PHPhotoLibrary.shared().performChanges {
            guard let request = PHAssetCollectionChangeRequest(for: collection) else { return }
            request.addAssets(assets as NSArray)
        }
    }

    static func createAlbum(title: String, assets: [PHAsset]) async throws -> String? {
        var placeholder: PHObjectPlaceholder?
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
            placeholder = request.placeholderForCreatedAssetCollection
            if !assets.isEmpty {
                request.addAssets(assets as NSArray)
            }
        }
        return placeholder?.localIdentifier
    }
}
