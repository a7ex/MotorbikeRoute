//
//  PhotoThumbLoader.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 15.03.26.
//

import Photos

final class PhotoThumbnailService {
    private let manager = PHCachingImageManager()

    struct Config {
        var maxPixel: CGFloat = 256          // adjust (e.g. 128/256/512)
        var contentMode: PHImageContentMode = .aspectFill
        var allowNetwork: Bool = true        // iCloud-backed assets
    }

    func thumbnail(for asset: PHAsset, config: Config = .init()) async -> PlatformImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = config.allowNetwork
        options.isSynchronous = false

        let targetSize = CGSize(width: config.maxPixel, height: config.maxPixel)

        return await withCheckedContinuation { cont in
            manager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: config.contentMode,
                options: options
            ) { image, info in
                // Ignore degraded results if you want only the final one:
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if isDegraded { return }

                cont.resume(returning: image as? PlatformImage)
            }
        }
    }
}
