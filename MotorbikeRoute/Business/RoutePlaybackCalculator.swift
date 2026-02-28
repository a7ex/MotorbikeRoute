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
}
