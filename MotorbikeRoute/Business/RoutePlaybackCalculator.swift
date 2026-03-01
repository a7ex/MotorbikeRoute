import Foundation

struct RoutePlaybackCalculator {
    static func sanitizedSliderValue(_ value: Double) -> Double {
        guard value != .infinity, !value.isNaN else {
            return 0
        }
        return value
    }

    static func sliderRatio(
        start: Date,
        end: Date,
        current: Date,
        direction: DirectionOnMap
    ) -> Double? {
        let entireDuration = end.timeIntervalSince(start)
        guard entireDuration > 0 else {
            return nil
        }
        let partialDuration = current.timeIntervalSince(start)
        let ratio = partialDuration / entireDuration
        return direction == .rightToLeft ? 1 - ratio : ratio
    }

    static func currentTrackIndex(
        sliderValue: Double,
        direction: DirectionOnMap,
        pointCount: Int
    ) -> Int? {
        guard pointCount > 0 else { return nil }
        let normalizedSlider = direction == .leftToRight ? sliderValue : 1 - sliderValue
        let currentNum = Int(Double(pointCount) * normalizedSlider)
        return max(0, min(currentNum, pointCount - 1))
    }

    static func sliderRatioForVisibleBounds(
        start: Date,
        end: Date,
        current: Date,
        direction: DirectionOnMap
    ) -> Double {
        if current < start {
            return direction == .leftToRight ? 1 : 0
        }
        if current > end {
            return direction == .leftToRight ? 0 : 1
        }
        guard let ratio = sliderRatio(start: start, end: end, current: current, direction: direction) else {
            return 0
        }
        return ratio
    }

    static func nearestTrackIndex(
        in points: [ProcessedTrackPoint],
        targetDate: Date
    ) -> Int? {
        guard let first = points.first?.trackPoint.timestamp,
              let last = points.last?.trackPoint.timestamp else {
            return nil
        }
        if targetDate <= first { return 0 }
        if targetDate >= last { return points.count - 1 }

        var low = 0
        var high = points.count - 1

        while low < high {
            let mid = (low + high) / 2
            let midDate = points[mid].trackPoint.timestamp
            if midDate < targetDate {
                low = mid + 1
            } else {
                high = mid
            }
        }

        let upperIndex = low
        let lowerIndex = max(0, upperIndex - 1)
        let upperDate = points[upperIndex].trackPoint.timestamp
        let lowerDate = points[lowerIndex].trackPoint.timestamp
        let upperDistance = upperDate.timeIntervalSince(targetDate)
        let lowerDistance = targetDate.timeIntervalSince(lowerDate)

        return upperDistance < lowerDistance ? upperIndex : lowerIndex
    }
}
