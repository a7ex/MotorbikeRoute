//
//  SegmentedRoute.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 08.09.25.
//

import Foundation

/// The result of splitting a list of trackpoints into subtracks.
struct SegmentedRoute: Sendable {

    /// The subtracks that are drawn on the map, split at stops and pauses.
    var subtracks: [[ProcessedTrackPoint]]

    /// Points that belong to no subtrack, because they were judged to be a stop
    /// or belonged to a stretch too short to be worth showing.
    ///
    /// The segmentation used to drop these outright, which made importing and
    /// re-exporting a route lose a noticeable share of it. They are kept here
    /// instead: they stay out of the map and the statistics, but remain part of
    /// the document and of anything written back to a file.
    var excluded: [ProcessedTrackPoint]

    static var empty: SegmentedRoute {
        SegmentedRoute(subtracks: [], excluded: [])
    }

    var isEmpty: Bool {
        subtracks.isEmpty
    }

    /// Every point of the route — shown and excluded alike — in recorded order.
    var allPointsInTimeOrder: [ProcessedTrackPoint] {
        (subtracks.flatMap(\.self) + excluded)
            .sorted { $0.trackPoint.timestamp < $1.trackPoint.timestamp }
    }
}

/// The time gaps at which the segmentation reacts, measured against how densely
/// a particular track was sampled.
///
/// The original constants — 4 seconds for "this point might be a stop" and
/// 90 seconds for "start a new subtrack" — encode the roughly 1 Hz sampling
/// this app records at. A route exported from a planning app is sampled far
/// more sparsely and, above all, irregularly: dense through towns and
/// junctions, sparse along motorways. Measured against a 1 Hz constant, every
/// sparse stretch looks like a stop, so the route is torn into many subtracks
/// and a large part of it is discarded on the way.
///
/// Scaling by the 90th percentile of the intervals a track actually has keeps a
/// 1 Hz recording on exactly the previous constants — the percentile is then
/// 1 second, and both `max` expressions pick the constant — while a sparse
/// track is judged against its own sampling rate.
struct SplitThresholds: Sendable {

    /// A gap above which a point is considered to possibly belong to a stop.
    let possibleStop: TimeInterval

    /// A gap above which a new subtrack is started unconditionally.
    let newSubtrack: TimeInterval

    /// The values calibrated for the app's own ~1 Hz recording.
    static let recordingPossibleStop: TimeInterval = 4
    static let recordingNewSubtrack: TimeInterval = 90

    /// Speed in km/h below which the rider counts as standing still. Used both
    /// for single points and for the average implied across a gap in the data.
    static let stoppedSpeed: Double = 3

    init(trackpoints: [TrackPoint]) {
        let sampled = Self.ninetiethPercentileInterval(of: trackpoints)
        possibleStop = max(Self.recordingPossibleStop, sampled * 2)
        newSubtrack = max(Self.recordingNewSubtrack, sampled * 6)
    }

    /// The 90th percentile is deliberate: a median would be dragged down by the
    /// dense stretches of an irregularly sampled route, leaving the sparse ones
    /// still looking like stops.
    private static func ninetiethPercentileInterval(of trackpoints: [TrackPoint]) -> TimeInterval {
        guard trackpoints.count > 1 else { return 0 }
        var intervals = [TimeInterval]()
        intervals.reserveCapacity(trackpoints.count - 1)
        for index in 1..<trackpoints.count {
            intervals.append(trackpoints[index].timestamp.timeIntervalSince(trackpoints[index - 1].timestamp))
        }
        intervals.sort()
        let position = Int((Double(intervals.count - 1) * 0.9).rounded())
        return intervals[position]
    }
}
