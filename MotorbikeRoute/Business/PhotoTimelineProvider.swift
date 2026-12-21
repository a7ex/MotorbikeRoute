//
//  PhotoTimelineProvider.swift
//  MotorbikeRoute
//

import Photos

@MainActor
@Observable
final class PhotoTimelineProvider {
    private(set) var currentThumbnail: PlatformImage?

    private var fetchResult: PHFetchResult<PHAsset>?
    private var currentAssetIdentifier: String?
    private let photoManager = PhotoManager()
    private let thumbService = PhotoThumbnailService()
    private var loadTask: Task<Void, Never>?
    private var thumbnailTask: Task<Void, Never>?

    /// Fetches all image assets whose creation date falls within the given range.
    /// The fetch itself is lightweight (Photos database index query).
    func loadAssets(from start: Date, to end: Date) {
        loadTask?.cancel()
        thumbnailTask?.cancel()
        currentThumbnail = nil
        currentAssetIdentifier = nil

        loadTask = Task {
            let status = await photoManager.ensurePhotosAccess()
            guard status == .authorized || status == .limited else { return }
            guard !Task.isCancelled else { return }

            fetchResult = photoManager.fetchAssets(from: start, to: end)
        }
    }

    /// Finds the photo nearest to `date` via binary search on the fetch result.
    /// Only loads a new thumbnail when the nearest asset actually changes.
    func updateForDate(_ date: Date?) {
        guard let date,
              let fetchResult,
              fetchResult.count > 0 else {
            if currentThumbnail != nil {
                currentThumbnail = nil
                currentAssetIdentifier = nil
            }
            return
        }

        guard let nearest = nearestAsset(to: date, in: fetchResult) else { return }
        guard nearest.localIdentifier != currentAssetIdentifier else { return }

        currentAssetIdentifier = nearest.localIdentifier
        thumbnailTask?.cancel()
        thumbnailTask = Task {
            let image = await thumbService.thumbnail(
                for: nearest,
                config: .init(maxPixel: 80, allowNetwork: false)
            )
            guard !Task.isCancelled else { return }
            currentThumbnail = image
        }
    }

    func clear() {
        loadTask?.cancel()
        thumbnailTask?.cancel()
        fetchResult = nil
        currentThumbnail = nil
        currentAssetIdentifier = nil
    }

    // MARK: - Binary search

    private func nearestAsset(to date: Date, in result: PHFetchResult<PHAsset>) -> PHAsset? {
        let count = result.count
        guard count > 0 else { return nil }

        var low = 0
        var high = count - 1

        while low < high {
            let mid = (low + high) / 2
            let midDate = result.object(at: mid).creationDate ?? .distantPast
            if midDate < date {
                low = mid + 1
            } else {
                high = mid
            }
        }

        // Compare the candidate and its immediate neighbors to find the closest match.
        var bestAsset: PHAsset?
        var bestDistance: TimeInterval = .infinity

        let start = max(0, low - 1)
        let end = min(count - 1, low + 1)
        for i in start...end {
            let asset = result.object(at: i)
            guard let assetDate = asset.creationDate else { continue }
            let distance = abs(assetDate.timeIntervalSince(date))
            if distance < bestDistance {
                bestDistance = distance
                bestAsset = asset
            }
        }

        return bestAsset
    }
}
