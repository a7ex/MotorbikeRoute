//
//  ThumbViewer.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 15.03.26.
//

import SwiftUI
import Photos

struct ThumbView: View {
    let asset: PHAsset
    let service: PhotoThumbnailService

    @State private var image: PlatformImage?

    var body: some View {
        ZStack {
            if let image {
                #if canImport(UIKit)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                #else
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                #endif
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .clipped()
        .task {
            // avoid reloading if view reappears
            if image == nil {
                image = await service.thumbnail(for: asset, config: .init(maxPixel: 256))
            }
        }
    }
}

//@State private var assets: [PHAsset] = []
//private let thumbService = PhotoThumbnailService()
//
//func load(from start: Date, to end: Date) async {
//    let status = await ensurePhotosAccess()
//    guard status == .authorized || status == .limited else { return }
//
//    assets = fetchImageAssets(from: start, to: end)
//}
