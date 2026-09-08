import Foundation
import Testing
@testable import MotorbikeRoute

/// Covers how a route is split into subtracks, and the guarantee that splitting
/// never loses a point.
struct SegmentationTests {

    // MARK: - Thresholds

    @Test
    func oneHertzRecordingKeepsTheOriginalConstants() {
        let points = RouteFixtures.regularRecording(count: 200, interval: 1)

        let thresholds = SplitThresholds(trackpoints: points)

        #expect(thresholds.possibleStop == SplitThresholds.recordingPossibleStop)
        #expect(thresholds.newSubtrack == SplitThresholds.recordingNewSubtrack)
    }

    @Test
    func sparselySampledTrackScalesThresholdsUp() {
        let points = RouteFixtures.regularRecording(count: 200, interval: 30)

        let thresholds = SplitThresholds(trackpoints: points)

        #expect(thresholds.possibleStop == 60)
        #expect(thresholds.newSubtrack == 180)
    }

    @Test
    func thresholdsNeverDropBelowTheRecordingConstants() {
        // Sampled faster than 1 Hz: the constants must still win.
        let points = RouteFixtures.regularRecording(count: 200, interval: 0.2)

        let thresholds = SplitThresholds(trackpoints: points)

        #expect(thresholds.possibleStop == SplitThresholds.recordingPossibleStop)
        #expect(thresholds.newSubtrack == SplitThresholds.recordingNewSubtrack)
    }

    // MARK: - Segmenting

    @Test
    func irregularlySampledPlannedRouteIsNotTornApart() async {
        let points = RouteFixtures.plannedRoute()

        let route = await ProcessedTrackPoint.segmentedRoute(from: points)

        // Before the thresholds were made relative to the sampling rate, this
        // produced 20 subtracks and silently dropped 152 of the 400 points.
        #expect(route.subtracks.count == 1)
        #expect(route.subtracks.first?.count == points.count)
        #expect(route.excluded.isEmpty)
    }

    @Test
    func regularRecordingWithoutStopsStaysOneSubtrack() async {
        let points = RouteFixtures.regularRecording(count: 800, interval: 1)

        let route = await ProcessedTrackPoint.segmentedRoute(from: points)

        #expect(route.subtracks.count == 1)
        #expect(route.excluded.isEmpty)
    }

    @Test
    func longGapInARecordingStillStartsANewSubtrack() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let first = RouteFixtures.regularRecording(count: 40, interval: 1, start: start)
        let second = RouteFixtures.regularRecording(
            count: 40,
            interval: 1,
            start: start.addingTimeInterval(600),
            longitudeOffset: 1
        )

        let route = await ProcessedTrackPoint.segmentedRoute(from: first + second)

        #expect(route.subtracks.count == 2)
    }

    // MARK: - Nothing is lost

    @Test
    func segmentingKeepsEveryPointOfAPlannedRoute() async {
        let points = RouteFixtures.plannedRoute()

        let route = await ProcessedTrackPoint.segmentedRoute(from: points)

        #expect(route.allPointsInTimeOrder.count == points.count)
    }

    @Test
    func pointsRemovedAsAStopAreKeptAsExcluded() async {
        let points = RouteFixtures.recordingWithAStop()

        let route = await ProcessedTrackPoint.segmentedRoute(from: points)

        // The stop is taken out of the subtracks…
        let shown = route.subtracks.flatMap(\.self).count
        #expect(shown < points.count)
        // …but not out of the route.
        #expect(!route.excluded.isEmpty)
        #expect(route.allPointsInTimeOrder.count == points.count)
    }

    @Test
    func allPointsInTimeOrderIsSortedByTimestamp() async {
        let route = await ProcessedTrackPoint.segmentedRoute(from: RouteFixtures.recordingWithAStop())

        let timestamps = route.allPointsInTimeOrder.map(\.trackPoint.timestamp)

        #expect(zip(timestamps, timestamps.dropFirst()).allSatisfy { $0 <= $1 })
    }

    // MARK: - Round trips carry the excluded points

    @Test
    func csvRoundTripPreservesEveryPointIncludingStops() async {
        let points = RouteFixtures.recordingWithAStop()
        let route = await ProcessedTrackPoint.segmentedRoute(from: points)
        #expect(!route.excluded.isEmpty)

        let reread = await SegmentedRoute(csvString: route.csvRepresentation)

        #expect(reread.allPointsInTimeOrder.count == points.count)
        #expect(reread.subtracks.count == route.subtracks.count)
    }

    @Test
    func gpxRoundTripPreservesEveryPointIncludingStops() async {
        let points = RouteFixtures.recordingWithAStop()
        let route = await ProcessedTrackPoint.segmentedRoute(from: points)
        #expect(!route.excluded.isEmpty)

        let reread = await SegmentedRoute(gpxString: route.gpxRepresentation)

        #expect(reread.allPointsInTimeOrder.count == points.count)
        #expect(reread.subtracks.count == route.subtracks.count)
    }

    @Test
    func gpxExportWritesExcludedPointsInTheirOwnSegment() async {
        let route = await ProcessedTrackPoint.segmentedRoute(from: RouteFixtures.recordingWithAStop())

        let gpx = route.gpxRepresentation

        // Subtracks plus the stop between them, each its own <trkseg>.
        let segmentCount = gpx.components(separatedBy: "<trkseg>").count - 1
        #expect(segmentCount == route.segmentsInTimeOrder.count)
        #expect(segmentCount > route.subtracks.count)
    }

    @Test
    func emptyRouteSerializesToAValidDocument() {
        let route = SegmentedRoute.empty

        #expect(route.isEmpty)
        #expect(route.allPointsInTimeOrder.isEmpty)
        #expect(XMLParser(data: Data(route.gpxRepresentation.utf8)).parse())
        #expect(route.csvRepresentation.isEmpty)
    }
}

/// Trackpoint sequences standing in for the kinds of file the app has to cope with.
private enum RouteFixtures {

    /// A steadily sampled ride, the way the app records it.
    static func regularRecording(
        count: Int,
        interval: TimeInterval,
        start: Date = Date(timeIntervalSince1970: 1_700_000_000),
        longitudeOffset: Double = 0
    ) -> [TrackPoint] {
        var points = [TrackPoint]()
        var time = start
        var latitude = 52.5
        var longitude = 13.4 + longitudeOffset
        // Roughly 50 km/h, whatever the sampling interval.
        let step = 0.0002 * interval

        for _ in 0..<count {
            points.append(
                TrackPoint(timestamp: time, latitude: latitude, longitude: longitude, altitude: 100)
            )
            time = time.addingTimeInterval(interval)
            latitude -= step * 0.3
            longitude -= step
        }
        return points
    }

    /// A route exported from a planning app: no stops anywhere, but sampled
    /// irregularly — densely through towns, sparsely along motorways.
    static func plannedRoute() -> [TrackPoint] {
        var points = [TrackPoint]()
        var time = Date(timeIntervalSince1970: 1_757_330_000)
        var latitude = 52.5
        var longitude = 13.4

        for stretch in 0..<40 {
            let isDense = stretch.isMultiple(of: 2)
            let interval: TimeInterval = isDense ? 2 : 25
            let step = isDense ? 0.0004 : 0.005
            for _ in 0..<(isDense ? 12 : 8) {
                points.append(
                    TrackPoint(timestamp: time, latitude: latitude, longitude: longitude, altitude: 100)
                )
                time = time.addingTimeInterval(interval)
                latitude -= step * 0.3
                longitude -= step
            }
        }
        return points
    }

    /// A 1 Hz recording with a genuine stop in the middle: the bike stands
    /// still, so consecutive points barely move.
    static func recordingWithAStop() -> [TrackPoint] {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var points = regularRecording(count: 40, interval: 1, start: start)

        var time = start.addingTimeInterval(40)
        let latitude = 52.5 - (0.0002 * 0.3 * 40)
        let longitude = 13.4 - (0.0002 * 40)
        for index in 0..<20 {
            // A few centimetres of GPS jitter while standing.
            points.append(
                TrackPoint(
                    timestamp: time,
                    latitude: latitude + Double(index % 2) * 0.000_002,
                    longitude: longitude,
                    altitude: 100
                )
            )
            time = time.addingTimeInterval(1)
        }

        points += regularRecording(count: 40, interval: 1, start: time, longitudeOffset: -0.008)
        return points
    }
}
