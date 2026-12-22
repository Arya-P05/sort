import Photos
import UIKit

final class ThumbnailStore {
    static let shared = ThumbnailStore()

    let manager = PHCachingImageManager()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 800
        manager.allowsCachingHighQualityImages = false
    }

    func cached(id: String, side: CGFloat) -> UIImage? {
        cache.object(forKey: cacheKey(id: id, side: side) as NSString)
    }

    func request(
        asset: PHAsset,
        side: CGFloat,
        completion: @escaping (UIImage?) -> Void
    ) -> PHImageRequestID {
        let key = cacheKey(id: asset.localIdentifier, side: side)
        if let hit = cache.object(forKey: key as NSString) {
            completion(hit)
            return PHInvalidImageRequestID
        }
        let scale = UIScreen.main.scale
        let target = CGSize(width: side * scale, height: side * scale)
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        return manager.requestImage(
            for: asset,
            targetSize: target,
            contentMode: .aspectFill,
            options: options
        ) { [weak self] image, _ in
            if let image {
                self?.cache.setObject(image, forKey: key as NSString)
            }
            DispatchQueue.main.async {
                completion(image)
            }
        }
    }

    func requestFull(
        asset: PHAsset,
        completion: @escaping (UIImage?) -> Void
    ) -> PHImageRequestID {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.version = .current
        let target = CGSize(
            width: CGFloat(max(asset.pixelWidth, 1)),
            height: CGFloat(max(asset.pixelHeight, 1))
        )
        return manager.requestImage(
            for: asset,
            targetSize: target,
            contentMode: .aspectFit,
            options: options
        ) { image, _ in
            DispatchQueue.main.async {
                completion(image)
            }
        }
    }

    func requestAnalysisImage(
        asset: PHAsset,
        completion: @escaping (UIImage?) -> Void
    ) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = true
        options.isSynchronous = true
        manager.requestImage(
            for: asset,
            targetSize: CGSize(width: 512, height: 512),
            contentMode: .aspectFit,
            options: options
        ) { image, _ in
            completion(image)
        }
    }

    func startCaching(assets: [PHAsset], side: CGFloat) {
        let scale = UIScreen.main.scale
        let target = CGSize(width: side * scale, height: side * scale)
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        manager.startCachingImages(
            for: assets,
            targetSize: target,
            contentMode: .aspectFill,
            options: options
        )
    }

    func stopCaching() {
        manager.stopCachingImagesForAllAssets()
    }

    func cancel(_ id: PHImageRequestID) {
        guard id != PHInvalidImageRequestID else { return }
        manager.cancelImageRequest(id)
    }

    private func cacheKey(id: String, side: CGFloat) -> String {
        "\(id)#\(Int(side))"
    }
}
