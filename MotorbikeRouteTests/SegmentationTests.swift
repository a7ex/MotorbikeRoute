import Foundation
import Testing
@testable import MotorbikeRoute

private final class SegmentationBundleLocator {}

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
        // Ten minutes standing where the first stretch ended: a real pause.
        let second = RouteFixtures.regularRecording(
            count: 40,
            interval: 1,
            start: start.addingTimeInterval(600),
            from: RouteFixtures.end(of: first)
        )

        let route = await ProcessedTrackPoint.segmentedRoute(from: first + second)

        #expect(route.subtracks.count == 2)
    }

    // MARK: - Recorded tracks must not change

    /// Locks the segmentation of the real recorded fixture. The stationary-gap
    /// guard must never alter how a track recorded by the app is split.
    @Test
    func realRecordingFixtureSegmentationIsUnchanged() async throws {
        let route = try await RouteFixtures.recordedFixture()

        #expect(route.subtracks.count == 17)
        #expect(route.subtracks.flatMap(\.self).count == 36_285)
        #expect(route.excluded.count == 750)
    }

    @Test
    func aStationaryGapStillStartsANewSubtrack() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        // 1 Hz, then a three minute pause standing in the same spot, then on.
        var points = RouteFixtures.regularRecording(count: 40, interval: 1, start: start)
        let resume = start.addingTimeInterval(40 + 180)
        points += RouteFixtures.regularRecording(
            count: 40,
            interval: 1,
            start: resume,
            from: RouteFixtures.end(of: points)
        )

        let route = await ProcessedTrackPoint.segmentedRoute(from: points)

        #expect(route.subtracks.count == 2)
    }

    @Test
    func aGapCoveredAtSpeedDoesNotStartANewSubtrack() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        // A planned route: no shape point for three minutes, but 5 km covered.
        var points = RouteFixtures.regularRecording(count: 40, interval: 5, start: start)
        let resume = RouteFixtures.end(of: points)
        let resumeTime = try #require(points.last).timestamp.addingTimeInterval(180)
        points += RouteFixtures.regularRecording(
            count: 40,
            interval: 5,
            start: resumeTime,
            // 5 km covered during the 3 minute gap: 100 km/h, not a pause.
            from: RouteFixtures.moved(resume, westBy: 5_000)
        )

        let route = await ProcessedTrackPoint.segmentedRoute(from: points)

        #expect(route.subtracks.count == 1)
    }

    @Test
    func startsNewSubtrackDistinguishesAPauseFromAFastStraight() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let thresholds = SplitThresholds(
            trackpoints: RouteFixtures.regularRecording(count: 100, interval: 1, start: start)
        )
        let origin = TrackPoint(timestamp: start, latitude: 52.5, longitude: 13.4, altitude: 0)

        // Three minutes later, two metres away: a pause.
        let pause = TrackPoint(
            timestamp: start.addingTimeInterval(180),
            latitude: 52.500018, longitude: 13.4, altitude: 0
        )
        #expect(ProcessedTrackPoint.startsNewSubtrack(from: origin, to: pause, thresholds: thresholds))

        // Three minutes later, five kilometres away: a straight at speed.
        let straight = TrackPoint(
            timestamp: start.addingTimeInterval(180),
            latitude: 52.5, longitude: 13.4733, altitude: 0
        )
        #expect(!ProcessedTrackPoint.startsNewSubtrack(from: origin, to: straight, thresholds: thresholds))

        // A gap under the threshold never splits, however slow.
        let short = TrackPoint(
            timestamp: start.addingTimeInterval(30),
            latitude: 52.500018, longitude: 13.4, altitude: 0
        )
        #expect(!ProcessedTrackPoint.startsNewSubtrack(from: origin, to: short, thresholds: thresholds))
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

    /// The real recorded track shipped with the tests.
    static func recordedFixture() async throws -> SegmentedRoute {
        let bundle = Bundle(for: SegmentationBundleLocator.self)
        let url = try #require(bundle.url(forResource: "Route", withExtension: "csv"))
        let text = try String(contentsOf: url, encoding: .utf8)
        return await SegmentedRoute(csvString: text)
    }

    static let origin = (latitude: 52.5, longitude: 13.4)

    /// A steadily sampled ride, the way the app records it.
    ///
    /// `from` matters: a resumed recording has to carry on from where the
    /// previous stretch ended, otherwise the fixture silently covers ground
    /// during the gap and stops representing a pause at all.
    static func regularRecording(
        count: Int,
        interval: TimeInterval,
        start: Date = Date(timeIntervalSince1970: 1_700_000_000),
        from coordinate: (latitude: Double, longitude: Double) = origin
    ) -> [TrackPoint] {
        var points = [TrackPoint]()
        var time = start
        var latitude = coordinate.latitude
        var longitude = coordinate.longitude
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

    /// Where a stretch ended, so the next one can continue from it.
    static func end(of points: [TrackPoint]) -> (latitude: Double, longitude: Double) {
        guard let last = points.last else { return origin }
        return (last.latitude, last.longitude)
    }

    /// Roughly `metres` further west, for building a gap crossed at speed.
    static func moved(
        _ coordinate: (latitude: Double, longitude: Double),
        westBy metres: Double
    ) -> (latitude: Double, longitude: Double) {
        let degreesPerMetre = 1 / (111_320 * cos(coordinate.latitude * .pi / 180))
        return (coordinate.latitude, coordinate.longitude - metres * degreesPerMetre)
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

        points += regularRecording(count: 40, interval: 1, start: time, from: (latitude, longitude))
        return points
    }
}
