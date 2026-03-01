import Foundation
import Testing
@testable import MotorbikeRoute

struct RoutePlaybackCalculatorTests {
    @Test
    func nearestTrackIndexReturnsLowerBoundForDateBeforeStart() {
        let points = makeProcessedPoints(count: 5, start: Date(timeIntervalSince1970: 1_000))
        let target = Date(timeIntervalSince1970: 999)

        let index = RoutePlaybackCalculator.nearestTrackIndex(in: points, targetDate: target)

        #expect(index == 0)
    }

    @Test
    func nearestTrackIndexReturnsUpperBoundForDateAfterEnd() {
        let points = makeProcessedPoints(count: 5, start: Date(timeIntervalSince1970: 1_000))
        let target = Date(timeIntervalSince1970: 1_100)

        let index = RoutePlaybackCalculator.nearestTrackIndex(in: points, targetDate: target)

        #expect(index == 4)
    }

    @Test
    func nearestTrackIndexChoosesCloserNeighbor() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        let points = makeProcessedPoints(count: 5, start: start)
        let targetNearSecond = start.addingTimeInterval(1.2)
        let targetNearThird = start.addingTimeInterval(2.8)

        let lowerNeighbor = try #require(RoutePlaybackCalculator.nearestTrackIndex(in: points, targetDate: targetNearSecond))
        let upperNeighbor = try #require(RoutePlaybackCalculator.nearestTrackIndex(in: points, targetDate: targetNearThird))

        #expect(lowerNeighbor == 1)
        #expect(upperNeighbor == 3)
    }

    private func makeProcessedPoints(count: Int, start: Date) -> [ProcessedTrackPoint] {
        guard count > 0 else { return [] }
        let raw = (0..<count).map { idx in
            TrackPoint(
                timestamp: start.addingTimeInterval(Double(idx)),
                latitude: 50 + (Double(idx) * 0.001),
                longitude: 8 + (Double(idx) * 0.001),
                altitude: 100 + Double(idx)
            )
        }

        return raw.enumerated().map { index, trackPoint in
            let previous = index > 0 ? raw[index - 1] : nil
            let next = (index + 1) < raw.count ? raw[index + 1] : nil
            return ProcessedTrackPoint(trackPoint: trackPoint, previous: previous, next: next)
        }
    }
}
