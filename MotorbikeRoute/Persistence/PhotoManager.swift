//
//  PhotoManager.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 05.03.26.
//

import Photos

#if canImport(UIKit)
import UIKit
public typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
#endif

final class PhotoManager {
    func ensurePhotosAccess() async -> PHAuthorizationStatus {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .notDetermined {
            return await withCheckedContinuation { cont in
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                    cont.resume(returning: newStatus)
                }
            }
        }
        return status
    }


    func fetchAssets(from start: Date, to end: Date) -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()

        // creationDate is optional; predicate excludes nils by default
        options.predicate = NSPredicate(
            format: "creationDate >= %@ AND creationDate <= %@",
            start as NSDate, end as NSDate
        )

        // Sort if you want stable order (e.g., newest first)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]

        return PHAsset.fetchAssets(with: .image, options: options)
    }

}
