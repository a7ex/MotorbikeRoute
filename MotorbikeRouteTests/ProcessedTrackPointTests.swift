import Foundation
import Testing
@testable import MotorbikeRoute

struct ProcessedTrackPointTests {
    @Test
    func cleaningDuplicateDatesRemovesAdjacentDuplicateTimestamps() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let input = [
            makeTrackPoint(at: start, latitude: 50.0, longitude: 8.0),
            makeTrackPoint(at: start, latitude: 50.0, longitude: 8.1),
            makeTrackPoint(at: start.addingTimeInterval(1), latitude: 50.0, longitude: 8.2),
        ]

        let cleaned = input.cleaningDuplicateDates()

        #expect(cleaned.count == 2)
        let first = try #require(cleaned.first)
        let second = try #require(cleaned.dropFirst().first)
        #expect(first.timestamp == start)
        #expect(second.timestamp == start.addingTimeInterval(1))
    }

    @Test
    func processedTrackpointsReturnsEmptyForSinglePoint() async {
        let input = [makeTrackPoint(at: Date(timeIntervalSince1970: 1_700_000_000), latitude: 50.0, longitude: 8.0)]

        let output = await ProcessedTrackPoint.processedTrackpoints(from: input)

        #expect(output.isEmpty)
    }

    @Test
    func processedTrackpointsReturnsEmptyForFewerThanFourPoints() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let twoPoints = makeLinearTrack(
            start: start,
            count: 2,
            interval: 1,
            startLatitude: 50.0,
            startLongitude: 8.0
        )
        let threePoints = makeLinearTrack(
            start: start,
            count: 3,
            interval: 1,
            startLatitude: 50.0,
            startLongitude: 8.0
        )

        let twoPointOutput = await ProcessedTrackPoint.processedTrackpoints(from: twoPoints)
        let threePointOutput = await ProcessedTrackPoint.processedTrackpoints(from: threePoints)

        #expect(twoPointOutput.isEmpty)
        #expect(threePointOutput.isEmpty)
    }

    @Test
    func processedTrackpointsSortsInputByTimestamp() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var input = makeLinearTrack(start: start, count: 12, interval: 1, startLatitude: 50.0, startLongitude: 8.0)
        input.reverse()

        let output = await ProcessedTrackPoint.processedTrackpoints(from: input)

        #expect(output.count == 1)
        let firstSegment = try #require(output.first)
        #expect(firstSegment.count == 12)
        #expect(firstSegment.first?.trackPoint.timestamp == start)
    }

    @Test
    func processedTrackpointsSplitsTrackOnLargeTimeGap() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let firstSegment = makeLinearTrack(start: start, count: 12, interval: 1, startLatitude: 50.0, startLongitude: 8.0)
        let secondSegmentStart = start.addingTimeInterval(300)
        // Resumes where the first stretch ended: the bike stood still through
        // the gap. A gap crossed at speed is not a pause and no longer splits,
        // see SegmentationTests.aGapCoveredAtSpeedDoesNotStartANewSubtrack.
        let secondSegment = makeLinearTrack(start: secondSegmentStart, count: 12, interval: 1, startLatitude: 50.011, startLongitude: 8.011)

        let output = await ProcessedTrackPoint.processedTrackpoints(from: firstSegment + secondSegment)

        #expect(output.count == 2)
        let firstOutSegment = try #require(output.first)
        let secondOutSegment = try #require(output.dropFirst().first)
        #expect(firstOutSegment.count == 12)
        #expect(secondOutSegment.count == 12)
    }

    @Test
    func processedTrackpointsDropsTracksWithTenOrFewerPoints() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let input = makeLinearTrack(start: start, count: 10, interval: 1, startLatitude: 50.0, startLongitude: 8.0)

        let output = await ProcessedTrackPoint.processedTrackpoints(from: input)

        #expect(output.isEmpty)
    }

    @Test
    func processedTrackpointsRemovesDuplicateTimestampsDuringProcessing() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var input = makeLinearTrack(start: start, count: 12, interval: 1, startLatitude: 50.0, startLongitude: 8.0)
        input.insert(
            makeTrackPoint(
                at: start.addingTimeInterval(5),
                latitude: 55.0,
                longitude: 9.0
            ),
            at: 6
        )

        let output = await ProcessedTrackPoint.processedTrackpoints(from: input)

        #expect(output.count == 1)
        let firstSegment = try #require(output.first)
        #expect(firstSegment.count == 12)
    }

    @Test
    func processedTrackpointsSplitsTrackAfterLongStopCluster() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let firstMoving = makeLinearTrack(start: start, count: 12, interval: 1, startLatitude: 50.0, startLongitude: 8.0)

        let stopStart = start.addingTimeInterval(12)
        let stopCoordinate = (latitude: 50.012, longitude: 8.012)
        // Use larger time deltas and enough consecutive stop-like points to deterministically
        // cross the model's split threshold (> 5 accumulated possible split markers).
        let stopCluster = (0..<8).map { idx in
            makeTrackPoint(
                at: stopStart.addingTimeInterval(Double(idx) * 5),
                latitude: stopCoordinate.latitude,
                longitude: stopCoordinate.longitude
            )
        }

        let secondMovingStart = stopStart.addingTimeInterval(41)
        let secondMoving = makeLinearTrack(
            start: secondMovingStart,
            count: 12,
            interval: 1,
            startLatitude: 50.2,
            startLongitude: 8.2
        )

        let output = await ProcessedTrackPoint.processedTrackpoints(from: firstMoving + stopCluster + secondMoving)

        #expect(output.count == 2)
        let firstOutSegment = try #require(output.first)
        let secondOutSegment = try #require(output.dropFirst().first)
        #expect(firstOutSegment.count >= 11)
        #expect(secondOutSegment.count >= 11)
        #expect(firstOutSegment.count + secondOutSegment.count < (firstMoving.count + stopCluster.count + secondMoving.count))

        let firstEnd = try #require(firstOutSegment.last?.trackPoint.timestamp)
        let secondStart = try #require(secondOutSegment.first?.trackPoint.timestamp)
        #expect(firstEnd < secondStart)
    }

    private func makeLinearTrack(
        start: Date,
        count: Int,
        interval: TimeInterval,
        startLatitude: Double,
        startLongitude: Double
    ) -> [TrackPoint] {
        (0..<count).map { idx in
            makeTrackPoint(
                at: start.addingTimeInterval(Double(idx) * interval),
                latitude: startLatitude + (Double(idx) * 0.001),
                longitude: startLongitude + (Double(idx) * 0.001)
            )
        }
    }

    private func makeTrackPoint(at date: Date, latitude: Double, longitude: Double, altitude: Double = 100) -> TrackPoint {
        TrackPoint(timestamp: date, latitude: latitude, longitude: longitude, altitude: altitude)
    }
}
