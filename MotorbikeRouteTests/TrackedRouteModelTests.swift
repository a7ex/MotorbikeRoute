import Foundation
import MapKit
import Testing
@testable import MotorbikeRoute

@MainActor
struct TrackedRouteModelTests {
    @Test
    func initializationLoadsFixtureData() async throws {
        let sut = TrackedRouteModel()
        let testData = try await loadTestDataFromFile()

        sut.loadRoute(with: testData)

        #expect(sut.coords.count == 36285)
    }

    @Test
    func loadRoutePopulatesSubTracksAndNumberOfTrackPoints() async {
        let sut = TrackedRouteModel()
        let first = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        let second = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_500), count: 11)

        sut.loadRoute(with: [first, second])

        #expect(sut.subTracks.count == 2)
        #expect(sut.numberOfTrackPoints == 23)
        #expect(sut.coords.count == 23)
    }

    @Test
    func currentSubTrackFiltersCoordsAndShowAllTracksResets() async {
        let sut = TrackedRouteModel()
        let first = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        let second = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_500), count: 11)
        sut.loadRoute(with: [first, second])

        let secondSubtrack = sut.subTracks.dropFirst().first
        sut.currentSubTrack = secondSubtrack
        #expect(sut.coords.count == 11)

        sut.showAllTracks()
        #expect(sut.coords.count == 23)
    }

    @Test
    func sliderValueClampsNaNAndInfinityToZero() async {
        let sut = TrackedRouteModel()
        sut.currentTrackpoints = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.direction = .leftToRight

        sut.sliderValue = .nan
        #expect(sut.sliderValue == 0)

        sut.sliderValue = .infinity
        #expect(sut.sliderValue == 0)
    }

    @Test
    func sliderBoundsSelectFirstAndLastTrackpoint() async {
        let sut = TrackedRouteModel()
        let points = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.currentTrackpoints = points
        sut.direction = .leftToRight

        sut.sliderValue = 0
        #expect(sut.currentTrackpoint?.trackPoint.timestamp == points.first?.trackPoint.timestamp)

        sut.sliderValue = 1
        #expect(sut.currentTrackpoint?.trackPoint.timestamp == points.last?.trackPoint.timestamp)
    }

    @Test
    func currentTrackpointUpdatesCurrentCoordinateAndSliderPosition() async {
        let sut = TrackedRouteModel()
        let points = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.currentTrackpoints = points
        sut.direction = .leftToRight

        let selectedPoint = points.dropFirst(6).first
        sut.currentTrackpoint = selectedPoint

        #expect(sut.currentCoordinate?.latitude == selectedPoint?.coord.latitude)
        #expect(sut.currentCoordinate?.longitude == selectedPoint?.coord.longitude)
        #expect(sut.sliderValue > 0.5)
    }

    @Test
    func toggleAnimationWithEmptyTrackDoesNotStartPlaying() {
        let sut = TrackedRouteModel()

        sut.toggleAnimation()

        #expect(sut.isPlayingAnimation == false)
    }

    @Test
    func toggleAnimationStartsAndStopsForNonEmptyTrack() async throws {
        let sut = TrackedRouteModel()
        let points = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.currentTrackpoints = points
        sut.direction = .leftToRight
        sut.sliderValue = 0.1

        sut.toggleAnimation()
        #expect(sut.isPlayingAnimation == true)

        sut.toggleAnimation()
        #expect(sut.isPlayingAnimation == false)
    }

    @Test
    func recalculateRegionWithNoVisiblePointsSetsNoRouteText() async throws {
        let sut = TrackedRouteModel()
        let track = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.loadRoute(with: [track])

        let emptyRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
            span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
        )
        sut.recalculateRegion(for: emptyRegion)
        try await Task.sleep(for: .seconds(1.7))

        #expect(sut.currentTrackpoints.isEmpty)
        #expect(sut.infoText.contains("Bring a route"))
    }

    @Test
    func recalculateRegionWithSameRegionIsIgnored() async throws {
        let sut = TrackedRouteModel()
        let track = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.loadRoute(with: [track])
        let centerCoord = try #require(track.dropFirst(6).first?.coord)
        let region = MKCoordinateRegion(
            center: centerCoord,
            span: MKCoordinateSpan(latitudeDelta: 2, longitudeDelta: 2)
        )

        sut.recalculateRegion(for: region)
        try await Task.sleep(for: .seconds(1.7))
        let firstInfoText = sut.infoText
        let firstIsCalculating = sut.isCalculating

        sut.recalculateRegion(for: region)

        #expect(sut.infoText == firstInfoText)
        #expect(sut.isCalculating == firstIsCalculating)
    }

    private func loadTestDataFromFile() async throws -> [[ProcessedTrackPoint]] {
        let bundle = Bundle(for: BundleLocator.self)
        guard let url = bundle.url(forResource: "Route", withExtension: "csv") else {
            throw NSError(
                domain: "MotorbikeRouteTests",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unable to find resource 'Route.csv'"]
            )
        }
        let data = try String(contentsOf: url)
        return await [[ProcessedTrackPoint]](csvString: data)
    }

    private func makeProcessedSubtrack(start: Date, count: Int) async -> [ProcessedTrackPoint] {
        let raw = (0..<count).map { idx in
            TrackPoint(
                timestamp: start.addingTimeInterval(Double(idx)),
                latitude: 50.0 + (Double(idx) * 0.001),
                longitude: 8.0 + (Double(idx) * 0.001),
                altitude: 100.0 + Double(idx)
            )
        }
        let processed = await ProcessedTrackPoint.processedTrackpoints(from: raw)
        return processed.first ?? []
    }
}

private final class BundleLocator: NSObject {}
