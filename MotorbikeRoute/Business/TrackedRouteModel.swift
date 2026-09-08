//
//  TrackedRouteModel.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.08.23.
//

import Foundation
import Combine
import MapKit

enum RouteMapMode {
    case standard, hybrid
}

@MainActor
final class TrackedRouteModel: ObservableObject {
    
    struct TrackRegionData: Equatable {
        let startTime: Date
        let endTime: Date
        let duration: TimeInterval
        let distance: Double
        let averageSpeed: Double
        let pointCount: Int
    }

    struct SubTrack: Identifiable, Hashable {
        let id: Int
        let begin: Date
        let end: Date
        let title: String
        let startCoordinate: CLLocationCoordinate2D
        
        static func ==(lhs: SubTrack, rhs: SubTrack) -> Bool {
            return lhs.id == rhs.id
        }
        func hash(into hasher: inout Hasher) {
            id.hash(into: &hasher)
        }
    }
    
    struct AnimationData {
        let startDate: Date
        let firstTrackPoint: ProcessedTrackPoint
        let initialTimeOffset: TimeInterval
        
        static var dummy: AnimationData {
            return AnimationData(
                startDate: Date(),
                firstTrackPoint: ProcessedTrackPoint.dummy,
                initialTimeOffset: 0
            )
        }
    }
    
    // MARK: - Public interface
    
    /// The array of CLLocationCoordinate2D used for the MapPolyline to display the track on the map
    @Published var coords = [CLLocationCoordinate2D]()
    
    /// The current marker on the map. It depends on the value of the slider
    @Published var currentCoordinate: CLLocationCoordinate2D?
    
    /// The infotext which is displayed at the bottom of the map (Time range and average speed)
    @Published var infoText = FileConstants.noRoute
    
    /// Whether calculations are in progress (-> disable slider)
    @Published var isCalculating = true
    
    /// The text which is displayed at the marker showing the current position. (Time and speed)
    @Published var markerText = ""
    
    /// The slider manipulates the current position of the marker
    @Published var sliderValue = 0.0 {
        didSet {
            let sanitizedValue = RoutePlaybackCalculator.sanitizedSliderValue(sliderValue)
            if sanitizedValue != sliderValue {
                sliderValue = sanitizedValue // this will come back here into didSet and then call calculateCurrentCoordinate()
            } else {
                if !preventCurrentCoordinateCalculation {
                    calculateCurrentCoordinate()
                }
            }
        }
    }
    
    /// To segment the route to single days, we provide valid days
    @Published var subTracks = [SubTrack]()
    
    /// Which day to show
    @Published var currentSubTrack: SubTrack? {
        didSet {
            if let subTrack = currentSubTrack {
                filteredTrackPoints = filterTracksPoints(by: subTrack)
            } else {
                filteredTrackPoints = allTrackPoints
            }
        }
    }
    
    /// The current marker on the map. It depends on the value of the slider
    @Published var direction = DirectionOnMap.rightToLeft
    
    // The subset of trackpoints, which depend on the currently visible region of the map
    @Published var currentTrackpoints = [ProcessedTrackPoint]() {
        didSet {
            currentTrackpointIndex = nil
            currentTrackRegionData = Self.trackRegionData(for: currentTrackpoints)
        }
    }
    
    // The current trackPoint, where the marker will be shown on the map
    @Published var currentTrackpoint: ProcessedTrackPoint? {
        didSet {
            guard let currentTrackpoint else {
                currentCoordinate = nil
                return
            }
            currentCoordinate = currentTrackpoint.coord
            if !Self.dontUpdateSlider {
                updateSliderPosition()
            }
        }
    }
    
    private var preventCurrentCoordinateCalculation = false
    private var currentTrackpointIndex: Int?
    
    /// Is the animator emitting events
    @Published var isPlayingAnimation = false

    /// Current map display mode (standard/hybrid)
    @Published var mapMode: RouteMapMode = .standard

    /// Monotonic trigger to request a map fit-to-route action from the view layer
    @Published private(set) var mapFitRequestToken = 0

    /// Altitude range of the currently selected track section (entire track or subtrack)
    @Published private(set) var currentSectionAltitudeRange: ClosedRange<Double> = 0...1

    /// Precomputed metrics for the currently visible track section
    @Published private(set) var currentTrackRegionData: TrackRegionData?
    
    func loadRoute(with trackpoints: [[ProcessedTrackPoint]]) {
        loadRoute(with: SegmentedRoute(subtracks: trackpoints, excluded: []))
    }

    func loadRoute(with route: SegmentedRoute) {
        excludedTrackPoints = route.excluded
        trackpointsByTrack = route.subtracks
        showAllTracks()
    }

    /// The full route, including the points left out of the subtracks, for
    /// export and for writing back to the document.
    var segmentedRoute: SegmentedRoute {
        SegmentedRoute(subtracks: trackpointsByTrack, excluded: excludedTrackPoints)
    }
    
    func showAllTracks() {
        filteredTrackPoints = allTrackPoints
    }

    func toggleMapMode() {
        mapMode = (mapMode == .standard) ? .hybrid : .standard
    }

    func requestMapFitToVisibleTrack() {
        mapFitRequestToken &+= 1
    }

    func displayRoute(at date: Date) {
        guard let targetIndex = RoutePlaybackCalculator.nearestTrackIndex(
            in: currentTrackpoints,
            targetDate: date
        ) else {
            return
        }
        guard currentTrackpointIndex != targetIndex else { return }
        let point = currentTrackpoints[targetIndex]
        currentTrackpoint = point
        currentTrackpointIndex = targetIndex
        markerText = point.markerText
    }

    var numberOfTrackPoints: Int {
        return trackpointsByTrack.reduce(0) { partialResult, track in
            return partialResult + track.count
        }
    }
    
    // MARK: - Private interface
    
    private var animationData = AnimationData.dummy
    private var currentTrackLength = 0.0
    
    // iPad Hack
    private var lastVisibleRegion: MKCoordinateRegion?
    // end iPad Hack
    private let regionComparisonEpsilon = 0.000_001
    
    private var allTrackPoints = [ProcessedTrackPoint]()
    
    private enum FileConstants {
        static let busy = "Calculating…\n"
        static let noRoute = "Bring a route to view on the map!\n"
        static let processingRoute = "Processing route…\n"
    }
    
    private var cancelables = Set([AnyCancellable]())
    private let importProgress = PassthroughSubject<(Int, Int), Never>()
    private var importTask: Task<Void, Never>?
    private var animatorTimer: Timer?
    
    private var filteredTrackPoints = [ProcessedTrackPoint]() {
        didSet {
            coords = filteredTrackPoints.map { $0.coord }
            currentSectionAltitudeRange = Self.altitudeRange(for: filteredTrackPoints)
        }
    }
    
    // A timer to delay the calculation of the track in the currently visible region on the map
    private var timer: Timer?
    
    /// Points that are part of the route but of no subtrack, e.g. stops.
    private(set) var excludedTrackPoints = [ProcessedTrackPoint]()

    private(set) var trackpointsByTrack = [[ProcessedTrackPoint]]() {
        didSet {
            self.subTracks = computeSubTracks()
            self.allTrackPoints = trackpointsByTrack.flatMap { $0 }
        }
    }

    private func filterTracksPoints(by subTrack: SubTrack) -> [ProcessedTrackPoint] {
        return trackpointsByTrack[subTrack.id]
    }

    private static func altitudeRange(for points: [ProcessedTrackPoint]) -> ClosedRange<Double> {
        guard let firstAltitude = points.first?.trackPoint.altitude else {
            return 0...1
        }
        var minAltitude = firstAltitude
        var maxAltitude = firstAltitude
        for point in points.dropFirst() {
            minAltitude = min(minAltitude, point.trackPoint.altitude)
            maxAltitude = max(maxAltitude, point.trackPoint.altitude)
        }
        if minAltitude == maxAltitude {
            return minAltitude...(minAltitude + 1)
        }
        return minAltitude...maxAltitude
    }

    private static func trackRegionData(for points: [ProcessedTrackPoint]) -> TrackRegionData? {
        guard let firstTime = points.first?.trackPoint.timestamp,
              let lastTime = points.last?.trackPoint.timestamp else {
            return nil
        }

        let startTime = min(firstTime, lastTime)
        let endTime = max(firstTime, lastTime)
        let duration = endTime.timeIntervalSince(startTime)
        let distance = RouteStatisticsCalculator.trackLength(for: points)
        let averageSpeed = duration > 0
            ? RouteStatisticsCalculator.averageSpeed(distance: distance, interval: duration)
            : 0

        return TrackRegionData(
            startTime: startTime,
            endTime: endTime,
            duration: duration,
            distance: distance,
            averageSpeed: averageSpeed,
            pointCount: points.count
        )
    }

    nonisolated(unsafe) private static var dontUpdateSlider = false
    private func computeSubTracks() -> [SubTrack] {
        var subTracks = [SubTrack]()
        for (index, subtrack) in trackpointsByTrack.enumerated() {
            let startDate = subtrack.first?.trackPoint.timestamp ?? Date()
            let startDateAsString = startDate.formatted(
                Date.FormatStyle()
                    .month(.abbreviated)
                    .day(.twoDigits)
                    .hour(.defaultDigits(amPM: .narrow))
                    .minute(.twoDigits)
                    .second(.twoDigits)
            )
            let endDate = subtrack.last?.trackPoint.timestamp ?? startDate
            let endDateAsString = endDate.formatted(
                Date.FormatStyle()
                    .hour(.defaultDigits(amPM: .narrow))
                    .minute(.twoDigits)
                    .second(.twoDigits)
            )
            subTracks.append(
                SubTrack(
                    id: index,
                    begin: startDate,
                    end: endDate,
                    title: "\(startDateAsString) - \(endDateAsString)",
                    startCoordinate: subtrack.first?.coord ?? CLLocationCoordinate2D(latitude: 0, longitude: 0)
                )
            )
        }
        return subTracks
    }
    
}

// MARK: - Animation

extension TrackedRouteModel {
    func toggleAnimation() {
        if !isPlayingAnimation {
            startAnimation()
        } else {
            stopAnimation()
        }
    }

    private func startAnimation() {
        stopAnimation()
        let animationTrackpoints = currentTrackpoints
        guard let start = animationTrackpoints.first,
              let end = animationTrackpoints.last else {
            return
        }
        let animationPointCount = animationTrackpoints.count
        isPlayingAnimation = true
        let timeSpan = end.trackPoint.timestamp.timeIntervalSince(start.trackPoint.timestamp)
        let normalizedSliderValue = direction == .leftToRight ? sliderValue : 1 - sliderValue
        let currentSliderValue = max(0, min(1, normalizedSliderValue))
        let initialTimeOffset = timeSpan * currentSliderValue
        animationData = AnimationData(
            startDate: Date(),
            firstTrackPoint: start,
            initialTimeOffset: initialTimeOffset
        )
        animatorTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            guard let self else { return }
            let date = Date()
            let speedFactor = max(self.currentTrackLength, 0.01)
            let elapsed = date.timeIntervalSince(self.animationData.startDate)
            let current = self.animationData.initialTimeOffset + (elapsed * speedFactor)
            let targetDate = self.animationData.firstTrackPoint.trackPoint.timestamp.addingTimeInterval(current)
            if targetDate >= end.trackPoint.timestamp {
                self.sliderValue = self.direction == .leftToRight ? 1 : 0
                self.stopAnimation()
                return
            }

            guard let targetIndex = RoutePlaybackCalculator.nearestTrackIndex(
                in: animationTrackpoints,
                targetDate: targetDate
            ) else {
                return
            }
            if targetIndex >= animationPointCount - 1 {
                self.sliderValue = self.direction == .leftToRight ? 1 : 0
                self.stopAnimation()
                return
            }
            let ratio = Double(targetIndex) / Double(max(1, animationPointCount - 1))
            self.sliderValue = self.direction == .leftToRight ? ratio : 1 - ratio
        }
    }

    private func stopAnimation() {
        isPlayingAnimation = false
        animatorTimer?.invalidate()
        animatorTimer = nil
    }

}

// MARK: - Slider And Marker Sync

extension TrackedRouteModel {
    func updateSliderPosition() {
        guard let currentTrackRegionData,
              let currenttime = currentTrackpoint?.trackPoint.timestamp else {
            return
        }
        guard let ratio = RoutePlaybackCalculator.sliderRatio(
            start: currentTrackRegionData.startTime,
            end: currentTrackRegionData.endTime,
            current: currenttime,
            direction: direction
        ) else {
            return
        }
        preventCurrentCoordinateCalculation = true
        sliderValue = ratio
        preventCurrentCoordinateCalculation = false
    }

    private func calculateCurrentCoordinate() {
        guard currentTrackpoints.first?.trackPoint.timestamp != nil,
              currentTrackpoints.last?.trackPoint.timestamp != nil else {
            return
        }
        guard let index = RoutePlaybackCalculator.currentTrackIndex(
            sliderValue: sliderValue,
            direction: direction,
            pointCount: currentTrackpoints.count
        ) else {
            return
        }
        if currentTrackpointIndex == index {
            return
        }
        let processedTrackPoint = currentTrackpoints[index]
        Self.dontUpdateSlider = true
        currentTrackpoint = processedTrackPoint
        Self.dontUpdateSlider = false
        markerText = processedTrackPoint.markerText
        currentTrackpointIndex = index
    }
}

// MARK: - Region And Statistics

extension TrackedRouteModel {
    /// This method shall be called, whenever the visible region on the map is updated
    /// It will then filter the array of trackpoints to the visible trackPoints
    /// and calculate average speed, time, etc and update the infoText, which can be displayd at the bottom of the map.
    /// The calculation will be delayed, so that panning and scaling the map will not be interrupted by the costly calculations.
    /// Instead the calculations will only happen, if the panning and scaling action stops for 1.5 seconds
    /// Then the data of this model will be updated.
    ///
    /// - Parameter visibleRegion: current visible region on the map
    func recalculateRegion(for visibleRegion: MKCoordinateRegion) {
        // On iPad this can be called repeatedly without region changes.
        if isEffectivelySameRegion(lhs: visibleRegion, rhs: lastVisibleRegion) {
            return
        }
        lastVisibleRegion = visibleRegion
        // end iPad Hack

        infoText = FileConstants.busy
        isCalculating = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
            self?.calculateVisibleTrack(for: visibleRegion)
        }
    }

    private func isEffectivelySameRegion(lhs: MKCoordinateRegion, rhs: MKCoordinateRegion?) -> Bool {
        guard let rhs else { return false }
        let epsilon = regionComparisonEpsilon
        return abs(lhs.center.latitude - rhs.center.latitude) < epsilon &&
        abs(lhs.center.longitude - rhs.center.longitude) < epsilon &&
        abs(lhs.span.latitudeDelta - rhs.span.latitudeDelta) < epsilon &&
        abs(lhs.span.longitudeDelta - rhs.span.longitudeDelta) < epsilon
    }

    private func calculateVisibleTrack(for visibleRegion: MKCoordinateRegion) {
        if isPlayingAnimation {
            stopAnimation()
        }
        currentTrackpoints = RouteStatisticsCalculator.filterVisibleTrackpoints(
            from: filteredTrackPoints,
            in: visibleRegion
        )

        guard let start = currentTrackpoints.first?.trackPoint,
              let end = currentTrackpoints.last?.trackPoint else {
            infoText = FileConstants.noRoute
            isCalculating = true
            currentTrackLength = 0
            return
        }

        direction = RouteStatisticsCalculator.direction(forStart: start, end: end)

        calculateSpeedAndUpdateInfoText()

        guard let currentTrackpoint else {
            // No currentTrackPoint? Start at 0.
            sliderValue = direction == .leftToRight ? 1 : 0
            return
        }
        sliderValue = RoutePlaybackCalculator.sliderRatioForVisibleBounds(
            start: start.timestamp,
            end: end.timestamp,
            current: currentTrackpoint.trackPoint.timestamp,
            direction: direction
        )
    }

    private func calculateSpeedAndUpdateInfoText() {
        guard let currentTrackRegionData else {
            infoText = FileConstants.noRoute
            isCalculating = true
            currentTrackLength = 0
            return
        }
        currentTrackLength = currentTrackRegionData.distance / 1000.0
        updateInfoText(for: currentTrackRegionData)
        isCalculating = false
    }

    private func updateInfoText(for trackRegionData: TrackRegionData) {
        let fromDateString = trackRegionData.startTime.formatted(date: .omitted, time: .standard)
        let endDateString = trackRegionData.endTime.formatted(date: .omitted, time: .standard)
        let duration = (trackRegionData.startTime..<trackRegionData.endTime).formatted(.timeDuration)
        let distanceString = (trackRegionData.distance / 1000).formatted(
            .number.precision(.fractionLength(2)).rounded(rule: .up)
        )
        let speedString = trackRegionData.averageSpeed.formatted(
            .number.precision(.fractionLength(0)).rounded(rule: .up)
        )
        infoText = "\(fromDateString) - \(endDateString) (\(duration))\n" +
        "\(distanceString) km at \(speedString) km/h (\(trackRegionData.pointCount) Points)"
    }
}

// MARK: - Route Loading

extension TrackedRouteModel {
    func newRoute(with trackpoints: [TrackPoint]) {
        infoText = FileConstants.processingRoute
        isCalculating = true

        timer?.invalidate()
        timer = nil

        importTask?.cancel()
        importTask = nil

        cancelables.removeAll()
        importProgress
            .throttle(for: 0.5, scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] (current, total) in
                self?.infoText = "Importing \(current) from \(total)"
            }
            .store(in: &cancelables)

        importTask = Task { [weak self] in
            guard let self else { return }
            let route = await ProcessedTrackPoint.segmentedRoute(
                from: trackpoints,
                progressPublisher: importProgress
            )
            guard !Task.isCancelled else { return }

            self.excludedTrackPoints = route.excluded
            self.trackpointsByTrack = route.subtracks
            self.showAllTracks()
            self.isCalculating = false
            self.importTask = nil
        }
    }
}
