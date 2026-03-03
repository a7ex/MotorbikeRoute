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
    func showAllTracksRestoresFlattenedTrackOrder() async {
        let sut = TrackedRouteModel()
        let first = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        let second = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_500), count: 11)
        sut.loadRoute(with: [first, second])
        let flattened = first + second
        let expectedCoords = flattened.map { $0.coord }

        sut.currentSubTrack = sut.subTracks.first
        #expect(sut.coords.count == first.count)

        sut.showAllTracks()
        #expect(sut.coords.count == expectedCoords.count)
        let areSameOrder = zip(sut.coords, expectedCoords).allSatisfy { lhs, rhs in
            lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
        }
        #expect(areSameOrder)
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
    func currentTrackpointsPrecomputeTrackRegionData() async throws {
        let sut = TrackedRouteModel()
        let points = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 12)
        sut.currentTrackpoints = points

        let regionData = try #require(sut.currentTrackRegionData)
        let startTime = try #require(points.first?.trackPoint.timestamp)
        let endTime = try #require(points.last?.trackPoint.timestamp)
        let expectedDistance = RouteStatisticsCalculator.trackLength(for: points)

        #expect(regionData.startTime == startTime)
        #expect(regionData.endTime == endTime)
        #expect(regionData.duration == endTime.timeIntervalSince(startTime))
        #expect(abs(regionData.distance - expectedDistance) < 0.000_001)
        #expect(regionData.pointCount == points.count)
    }

    @Test
    func emptyCurrentTrackpointsClearTrackRegionData() {
        let sut = TrackedRouteModel()
        sut.currentTrackpoints = []

        #expect(sut.currentTrackRegionData == nil)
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
    func animationFromTrackStartDoesNotStopImmediately() async throws {
        let sut = TrackedRouteModel()
        let points = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 120)
        sut.currentTrackpoints = points
        sut.direction = .leftToRight
        sut.sliderValue = 0

        sut.toggleAnimation()
        try await Task.sleep(for: .milliseconds(120))

        #expect(sut.isPlayingAnimation == true)

        sut.toggleAnimation()
        #expect(sut.isPlayingAnimation == false)
    }

    @Test
    func newRouteSecondInvocationCancelsFirstAndAppliesLatestData() async throws {
        let sut = TrackedRouteModel()
        let firstRaw = makeRawTrackPoints(start: Date(timeIntervalSince1970: 1_700_000_000), count: 6_000)
        let secondRaw = makeRawTrackPoints(start: Date(timeIntervalSince1970: 1_800_000_000), count: 10)
        let expectedSecond = await ProcessedTrackPoint.processedTrackpoints(from: secondRaw).flatMap { $0 }

        sut.newRoute(with: firstRaw)
        sut.newRoute(with: secondRaw)

        try await waitUntil(timeoutSeconds: 5) {
            sut.isCalculating == false
        }

        #expect(sut.numberOfTrackPoints == expectedSecond.count)
        #expect(sut.coords.count == expectedSecond.count)
    }

    @Test
    func recalculateRegionStopsAnimationBeforeVisibleTrackUpdate() async throws {
        let sut = TrackedRouteModel()
        let points = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 100)
        sut.currentTrackpoints = points
        sut.direction = .leftToRight
        sut.sliderValue = 0.2
        sut.toggleAnimation()
        #expect(sut.isPlayingAnimation == true)

        let emptyRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
            span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
        )
        sut.recalculateRegion(for: emptyRegion)
        try await Task.sleep(for: .seconds(1.7))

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

    @Test
    func recalculateRegionWithTinyJitterIsIgnored() async throws {
        let sut = TrackedRouteModel()
        let track = await makeProcessedSubtrack(start: Date(timeIntervalSince1970: 1_700_000_000), count: 20)
        sut.loadRoute(with: [track])
        let centerCoord = try #require(track.dropFirst(8).first?.coord)
        let baseRegion = MKCoordinateRegion(
            center: centerCoord,
            span: MKCoordinateSpan(latitudeDelta: 2, longitudeDelta: 2)
        )

        sut.recalculateRegion(for: baseRegion)
        try await Task.sleep(for: .seconds(1.7))
        let infoAfterFirstCalc = sut.infoText
        let calcStateAfterFirstCalc = sut.isCalculating

        let jitteredRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: centerCoord.latitude + 0.000_000_1,
                longitude: centerCoord.longitude - 0.000_000_1
            ),
            span: MKCoordinateSpan(
                latitudeDelta: 2.000_000_1,
                longitudeDelta: 1.999_999_9
            )
        )

        sut.recalculateRegion(for: jitteredRegion)

        #expect(sut.infoText == infoAfterFirstCalc)
        #expect(sut.isCalculating == calcStateAfterFirstCalc)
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
        let raw = makeRawTrackPoints(start: start, count: count)
        let processed = await ProcessedTrackPoint.processedTrackpoints(from: raw)
        return processed.first ?? []
    }

    private func makeRawTrackPoints(start: Date, count: Int) -> [TrackPoint] {
        (0..<count).map { idx in
            TrackPoint(
                timestamp: start.addingTimeInterval(Double(idx)),
                latitude: 50.0 + (Double(idx) * 0.001),
                longitude: 8.0 + (Double(idx) * 0.001),
                altitude: 100.0 + Double(idx)
            )
        }
    }

    private func waitUntil(
        timeoutSeconds: Double,
        pollIntervalNanos: UInt64 = 50_000_000,
        condition: @escaping @MainActor () -> Bool
    ) async throws {
        let timeoutDate = Date().addingTimeInterval(timeoutSeconds)
        while Date() < timeoutDate {
            if condition() {
                return
            }
            try await Task.sleep(nanoseconds: pollIntervalNanos)
        }
        Issue.record("Timed out waiting for condition after \(timeoutSeconds) seconds")
    }
}

private final class BundleLocator: NSObject {}
