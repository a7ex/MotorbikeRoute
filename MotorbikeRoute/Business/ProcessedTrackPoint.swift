//
//  ProcessedTrackPoint.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 28.10.23.
//

import Foundation
import CoreLocation
import Combine

// A wrapper around TrackPoint, which stores precomputed values
// like the distance to the previous point
// the speed, calculated from the previous and the next point
// and the label, which will be displayed at this trackpoint on the map
//
struct ProcessedTrackPoint: Identifiable, Equatable, Hashable, Sendable {
    let id = UUID().uuidString
    let trackPoint: TrackPoint
    let coord: CLLocationCoordinate2D
    let distanceToPreviousPoint: Double
    let speed: Int
    let markerText: String

    func hash(into hasher: inout Hasher) {
        id.hash(into: &hasher)
    }
    static func == (lhs: ProcessedTrackPoint, rhs: ProcessedTrackPoint) -> Bool {
        return lhs.id == rhs.id
    }
}

extension ProcessedTrackPoint {
    static var dummy: ProcessedTrackPoint {
        return ProcessedTrackPoint(
            trackPoint: TrackPoint(
                timestamp: Date(),
                latitude: 0,
                longitude: 0,
                altitude: 0
            ),
            coord: CLLocationCoordinate2D(latitude: 0, longitude: 0),
            distanceToPreviousPoint: 0,
            speed: 0,
            markerText: ""
        )
    }
}

extension Array where Element == TrackPoint {
    func cleaningDuplicateDates() -> [TrackPoint] {
        var output = [TrackPoint]()
        if count < 1 { return output }
        output.append(self[0])
        for index in 1..<count {
            if self[index].timestamp == self[index - 1].timestamp {
//                output.append(TrackPoint(timestamp: self[index].timestamp.addingTimeInterval(0.5), latitude: self[index].latitude, longitude: self[index].longitude, altitude: self[index].altitude))
            } else {
                output.append(self[index])
            }
        }
        return output
    }
}
extension ProcessedTrackPoint {
    init(trackPoint: TrackPoint, previous: TrackPoint?, next: TrackPoint?) {
        self.trackPoint = trackPoint
        coord = CLLocationCoordinate2D(latitude: trackPoint.latitude, longitude: trackPoint.longitude)
        distanceToPreviousPoint = previous?.distance(to: trackPoint) ?? 0
        let speed = Int(Self.calculateSpeed(at: trackPoint, previous: previous, next: next))
        markerText = trackPoint.timestamp.formatted(date: .abbreviated, time: .standard)
        self.speed = speed
    }

    /// Convenience for callers that only need the subtracks.
    ///
    /// - Parameters:
    ///   - input: list of trackPoints from SwiftData (recorded coordinates with timestamp)
    ///   - progressPublisher: Publisher object to update the UI (progress bar or similar)
    /// - Returns: List of Lists with trackpoints subdivided in subTracks (split up at each stop/pause)
    static func processedTrackpoints(
        from input: [TrackPoint],
        progressPublisher: PassthroughSubject<(Int, Int), Never>? = nil
    ) async -> [[ProcessedTrackPoint]] {
        await segmentedRoute(from: input, progressPublisher: progressPublisher).subtracks
    }

    /// This is the "workhorse". It calculates all the precomputed values and may take several seconds
    /// for a large list of trackPoints. (4 seconds for 40K trackpoints), therefore it is async.
    ///
    /// - Parameters:
    ///   - input: list of trackPoints from SwiftData (recorded coordinates with timestamp)
    ///   - progressPublisher: Publisher object to update the UI (progress bar or similar)
    /// - Returns: The subtracks to display, plus every point that was left out of them.
    static func segmentedRoute(
        from input: [TrackPoint],
        progressPublisher: PassthroughSubject<(Int, Int), Never>? = nil
    ) async -> SegmentedRoute {

        // first sort the input by date
        // This step could be omitted, as we query the points sorted from SwiftData.
        // But you never know. And it is fairly fast...
        let trackpoints = input
            .cleaningDuplicateDates()
            .sorted { point1, point2 in
            return point1.timestamp < point2.timestamp
        }

        let cnt = trackpoints.count

        // the store for all points / all subTracks
        var processedData = [[ProcessedTrackPoint]]()

        // Points that end up in no subtrack at all. They are kept rather than
        // dropped, so that importing and exporting a route loses nothing.
        var excluded = [ProcessedTrackPoint]()

        // For tiny samples we skip processing entirely to avoid unstable split/smoothing logic.
        guard cnt >= 4 else {
            progressPublisher?.send(completion: .finished)
            return SegmentedRoute(subtracks: processedData, excluded: excluded)
        }

        // Thresholds measured against how densely this particular track was
        // sampled, instead of against constants that assume 1 Hz recording.
        let thresholds = SplitThresholds(trackpoints: trackpoints)

        // send update to the UI
        progressPublisher?.send((0, cnt))

        // The store for the current subTrack
        var processed = [ProcessedTrackPoint]()

        // process the first point (which hasn't a "previous" point)
        var currentPoint = trackpoints[0]
        var currentProcessed = ProcessedTrackPoint(trackPoint: currentPoint, previous: nil, next: trackpoints[1])

        // ...and append it to the list
        processed.append(currentProcessed)
        // ..and send update to the UI
        progressPublisher?.send((1, cnt))

        var possibleSplit = [Int]()

        for index in 1..<(cnt - 1) {
            // If the time distance between two consecutive points is long enough for this track,
            // and the rider actually stood still across it, we split into a subtrack
            if startsNewSubtrack(from: currentPoint, to: trackpoints[index], thresholds: thresholds) {
                // a subtrack with less than 10 points is just kept aside
                // if all points are within a certain area, we keep them aside as well
                if processed.count > 10,
                   !areAllInsideRadius(radius: 0.0002, points: processed) {
                    processedData.append(processed)
                } else {
                    excluded.append(contentsOf: processed)
                }
                // start a new subTrack
                processed = [ProcessedTrackPoint]()
            } else {
                // We gather adjacent points, which "look like" not moving.
                if trackpoints[index].timestamp.timeIntervalSince(currentPoint.timestamp) > thresholds.possibleStop ||
                    currentProcessed.speed < 3 ||
                    currentProcessed.distanceToPreviousPoint < 1 {
                    possibleSplit.append(processed.count)
                } else {
                    // If there are more than 5 consecutive points, which "look like" not moving...
                    if possibleSplit.count > 5 {
                        // we first set aside all of the points, which apparently are a stop
                        let stopPointCount = min(possibleSplit.count, processed.count)
                        excluded.append(contentsOf: processed.suffix(stopPointCount))
                        processed.removeLast(stopPointCount)

                        // again only subtracks with more than 10...
                        // ...and not all within a certain area
                        if processed.count > 10,
                           !areAllInsideRadius(radius: 0.0002, points: processed) {
                            processedData.append(processed)
                        } else {
                            excluded.append(contentsOf: processed)
                        }
                        // start a new subTrack
                        processed = [ProcessedTrackPoint]()
                    }
                    // reset the list of points, which "look like" not moving, because this is not one of them -> else
                    possibleSplit = [Int]()
                }
            }
            // calculate ProcessedTrackPoint from trackPoint
            currentProcessed = ProcessedTrackPoint(
                trackPoint: trackpoints[index],
                previous: trackpoints[index - 1],
                next: trackpoints[index + 1]
            )
            // ...and append it to the list
            processed.append(currentProcessed)
            // update current value
            currentPoint = trackpoints[index]
            // ..and send update to the UI
            progressPublisher?.send((index + 1, cnt))
        }

        // process the last point (which hasn't a "next" point)
        let last = ProcessedTrackPoint(trackPoint: trackpoints[cnt - 1], previous: trackpoints[cnt - 2], next: nil)
        processed.append(last)
        if processed.count > 10 {
            processedData.append(processed)
        } else {
            excluded.append(contentsOf: processed)
        }

        progressPublisher?.send((cnt, cnt))
        progressPublisher?.send(completion: .finished)

        return SegmentedRoute(subtracks: processedData, excluded: excluded)
    }

    /// Whether the gap between two consecutive points should begin a new subtrack.
    ///
    /// A long gap on its own does not mean the rider stopped — it only means no
    /// point was recorded in between. In a recording that is the same thing,
    /// because the app samples about once a second and only stops logging when
    /// it has nothing new to log. In a route exported from a planning app it is
    /// not: a straight motorway stretch needs no shape points at all, so a
    /// single gap can span several kilometres at full speed.
    ///
    /// Asking whether the rider actually moved across the gap separates the two
    /// cleanly. Measured on real files, every gap in a recorded track implies
    /// about 0.1 km/h, while every gap in a planned route implies 17 km/h or
    /// more, so this leaves a wide margin in both directions.
    static func startsNewSubtrack(
        from previous: TrackPoint,
        to next: TrackPoint,
        thresholds: SplitThresholds
    ) -> Bool {
        let gap = next.timestamp.timeIntervalSince(previous.timestamp)
        guard gap > thresholds.newSubtrack else { return false }
        let impliedSpeed = (previous.distance(to: next) / gap) * 3.6
        return impliedSpeed < SplitThresholds.stoppedSpeed
    }

    private static func areAllInsideRadius(radius: CGFloat, points: [ProcessedTrackPoint]) -> Bool {
        let longitudes = points.map { $0.trackPoint.longitude }
            .sorted()
        let latitudes = points.map { $0.trackPoint.latitude }
            .sorted()
        let extentLong = (longitudes.last ?? 0) - (longitudes.first ?? 0)
        let extentLat = (latitudes.last ?? 0) - (latitudes.first ?? 0)
        return (extentLat / 2) < radius && (extentLong / 2) < radius
    }

    private static func calculateSpeed(at trackPoint: TrackPoint, previous: TrackPoint?, next: TrackPoint?) -> Double {
        let trackPoints: [TrackPoint]
        if let previous = previous,
           let next = next {
            trackPoints = [previous, next]
        } else if let previous = previous {
            trackPoints = [previous, trackPoint]
        } else if let next = next {
            trackPoints = [trackPoint, next]
        } else {
            trackPoints = [trackPoint]
        }
        guard trackPoints.count > 1 else { return 0 }
        guard let start = trackPoints.first,
              let end = trackPoints.last else {
            return 0
        }
        let distance = start.distance(to: end)
        let interval = end.timestamp.timeIntervalSince(start.timestamp)
        let speed = (distance / interval) * 3.6
        if speed == .infinity || speed == .nan {
            return 0
        }
        return speed
    }
}

private extension Date {
    var atMidnight: Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: self)
        comps.day = (comps.day ?? 0) + 1
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return Calendar.current.date(from: comps) ?? self.addingTimeInterval(10)
    }
}

private extension TrackPoint {
    func distance(to otherPoint: TrackPoint) -> Double {
        let earthRadius: Double = 6371000 // Earth's radius in meters

        let lat1 = latitude.degreesToRadians
        let lon1 = longitude.degreesToRadians
        let lat2 = otherPoint.latitude.degreesToRadians
        let lon2 = otherPoint.longitude.degreesToRadians

        let dLat = lat2 - lat1
        let dLon = lon2 - lon1

        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(1 - a))

        return earthRadius * c
    }
}

private extension Double {
    var degreesToRadians: Double {
        return self * .pi / 180
    }
}
