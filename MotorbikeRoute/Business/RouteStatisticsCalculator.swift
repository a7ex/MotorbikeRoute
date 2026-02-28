import Foundation
import MapKit

struct RouteStatisticsCalculator {
    static func filterVisibleTrackpoints(
        from points: [ProcessedTrackPoint],
        in region: MKCoordinateRegion
    ) -> [ProcessedTrackPoint] {
        let long = region.center.longitude
        let lat = region.center.latitude
        let longDelta = region.span.longitudeDelta / 2
        let latDelta = region.span.latitudeDelta / 2

        let minX = lat - latDelta
        let maxX = lat + latDelta
        let minY = long - longDelta
        let maxY = long + longDelta

        return points.filter { processedTrackPoint in
            return processedTrackPoint.trackPoint.latitude > minX &&
            processedTrackPoint.trackPoint.latitude < maxX &&
            processedTrackPoint.trackPoint.longitude > minY &&
            processedTrackPoint.trackPoint.longitude < maxY
        }
    }

    static func direction(forStart start: TrackPoint, end: TrackPoint) -> DirectionOnMap {
        return (start.longitude - end.longitude) > 0 ? .rightToLeft : .leftToRight
    }

    static func trackLength(for points: [ProcessedTrackPoint]) -> Double {
        guard points.count > 1 else {
            return 0
        }
        return points
            .dropFirst()
            .reduce(0.0) { partialResult, processedTrackPoint in
                return partialResult + processedTrackPoint.distanceToPreviousPoint
            }
    }

    static func averageSpeed(distance: Double, interval: TimeInterval) -> Double {
        return (distance / interval) * 3.6
    }
}
