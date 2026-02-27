//
//  TrackedRouteModel.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.08.23.
//

import Foundation
import Combine
import MapKit

@MainActor
final class TrackedRouteModel: ObservableObject {
    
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
        
        static var dummy: AnimationData {
            return AnimationData(
                startDate: Date(),
                firstTrackPoint: ProcessedTrackPoint.dummy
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
    
    /// Whether calculations are ion progress (-> disable slider)
    @Published var isCalculating = true
    
    /// The text which is displayed at the marker showing the current position. (Time and speed)
    @Published var markerText = ""
    
    /// The slider manipulates the current position of the marker
    @Published var sliderValue = 0.0 {
        didSet {
            if sliderValue == .infinity || sliderValue.isNaN {
                sliderValue = 0.0 // this will come back here into didSet and then call calculateCurrentCoordinate()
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
    @Published var currentTrackpoints = [ProcessedTrackPoint]()
    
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
    func updateSliderPosition() {
        guard let starttime = currentTrackpoints.first?.trackPoint.timestamp,
              let endtime = currentTrackpoints.last?.trackPoint.timestamp,
        let currenttime = currentTrackpoint?.trackPoint.timestamp else {
            return
        }
        let entireDuration = endtime.timeIntervalSince(starttime)
        guard entireDuration > 0 else {
            return
        }
        let partialDuration = currenttime.timeIntervalSince(starttime)
        var ratio = partialDuration / entireDuration
        if direction == .rightToLeft {
            ratio = 1 - ratio
        }
        preventCurrentCoordinateCalculation = true
        sliderValue = ratio
        preventCurrentCoordinateCalculation = false
    }
    
    /// Is the animator emitting events
    @Published var isPlayingAnimation = false
    
    func toggleAnimation() {
        if !isPlayingAnimation {
            startAnimation()
        } else {
            isPlayingAnimation = false
            animatorTimer?.invalidate()
            animatorTimer = nil
        }
    }
    
    func newRoute(with trackpoints: [TrackPoint]){
        infoText = FileConstants.processingRoute
        isCalculating = true
        
        importProgress
            .throttle(for: 0.5, scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] (current, total) in
                self?.infoText = "Importing \(current) from \(total)"
            }
            .store(in: &cancelables)
        
        Task {
            let timer = FunctionTimer(withMessage: "")
            let trackpointsByTrack = await ProcessedTrackPoint.processedTrackpoints(
                from: trackpoints,
                progressPublisher: importProgress
            )
            print("processedTrackpoints " + timer.elapsedTimeMessage(resetStartTime: true))
            
            DispatchQueue.main.async {
                self.trackpointsByTrack = trackpointsByTrack
                self.showAllTracks()
                self.isCalculating = false
            }
        }
    }
    
    func loadRoute(with trackpoints: [[ProcessedTrackPoint]]){
        trackpointsByTrack = trackpoints
        showAllTracks()
    }
    
    func showAllTracks() {
        filteredTrackPoints = allTrackPoints
    }
    
    /// This method shall be called, whenever the visible region on the map is updated
    /// It will then filter the array of trackpoints to the visible trackPoints
    /// and calculate average speed, time, etc and update the infoText, which can be displayd at the bottom of the map.
    /// The calculation will be delayed, so that panning and scaling the map will not be interrupted by the costly calculations.
    /// Instead the calculations will only happen, if the panning and scaling action stops for 1.5 seconds
    /// Then the data of this model will be updated.
    ///
    /// - Parameter visibleRegion: current visible region on the map
    func recalculateRegion(for visibleRegion: MKCoordinateRegion) {
        // on iPad this gets called repeatedly without any change of region. WTF?!
        if visibleRegion.center.latitude == lastVisibleRegion?.center.latitude,
           visibleRegion.center.longitude == lastVisibleRegion?.center.longitude,
           visibleRegion.span.longitudeDelta == lastVisibleRegion?.span.longitudeDelta,
           visibleRegion.span.latitudeDelta == lastVisibleRegion?.span.latitudeDelta {
            return
        }
        lastVisibleRegion = visibleRegion
        // end iPad Hack
        
        infoText = FileConstants.busy
        isCalculating = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] timer in
            self?.calculateVisibleTrack(for: visibleRegion)
        }
    }
    
    var numberOfTrackPoints: Int {
        return trackpointsByTrack.reduce(0) { partialResult, track in
            return partialResult + track.count
        }
    }
    
    // MARK: - Private interface
    
    private var animationData = AnimationData.dummy
    private var currentTracklength = 0.0
    
    // iPad Hack
    private var lastVisibleRegion: MKCoordinateRegion?
    // end iPad Hack
    
    private var allTrackPoints: [ProcessedTrackPoint] {
        return trackpointsByTrack.flatMap { return $0 }
    }
    
    private enum FileConstants {
        static let busy = "Calculating…\n"
        static let noRoute = "Bring a route to view on the map!\n"
        static let processingRoute = "Processing route…\n"
    }
    
    private var cancelables = Set([AnyCancellable]())
    private let importProgress = PassthroughSubject<(Int, Int), Never>()
    private var animatorTimer: Timer?
    
    private var filteredTrackPoints = [ProcessedTrackPoint]() {
        didSet {
            coords = filteredTrackPoints.map { $0.coord }
        }
    }
    
    // A timer to delay the calculation of the track in the currently visible region on the map
    private var timer: Timer?
    
    private(set) var trackpointsByTrack = [[ProcessedTrackPoint]]() {
        didSet {
            self.subTracks = computeSubTracks()
        }
    }
    
    private func filterTracksPoints(by subTrack: SubTrack) -> [ProcessedTrackPoint] {
        return trackpointsByTrack[subTrack.id]
    }
    
    private func calculateVisibleTrack(for visibleRegion: MKCoordinateRegion) {
        if isPlayingAnimation {
            toggleAnimation()
        }
        let long = visibleRegion.center.longitude
        let lat = visibleRegion.center.latitude
        let longDelta = visibleRegion.span.longitudeDelta / 2
        let latDelta = visibleRegion.span.latitudeDelta / 2
        
        let minX = lat - latDelta
        let maxX = lat + latDelta
        let minY = long - longDelta
        let maxY = long + longDelta
        
        currentTrackpoints = filteredTrackPoints.filter { processedTrackPoint in
            return processedTrackPoint.trackPoint.latitude > minX &&
            processedTrackPoint.trackPoint.latitude < maxX &&
            processedTrackPoint.trackPoint.longitude > minY &&
            processedTrackPoint.trackPoint.longitude < maxY
        }
        
        guard let start = currentTrackpoints.first?.trackPoint,
              let end = currentTrackpoints.last?.trackPoint else {
            infoText = FileConstants.noRoute
            isCalculating = true
            return
        }
        
        direction = (start.longitude - end.longitude) > 0 ? .rightToLeft: .leftToRight
        
        calculateSpeedAndUpdateInfoText()
        
        guard let currentTrackpoint else {
            // No currentTrackPoint? Start at 0.
            sliderValue = direction == .leftToRight ? 1: 0
            return
        }
        if currentTrackpoint.trackPoint.timestamp < start.timestamp {
            sliderValue = direction == .leftToRight ? 1: 0
        } else if currentTrackpoint.trackPoint.timestamp > end.timestamp {
            sliderValue = direction == .leftToRight ? 0: 1
        } else {
            let soFar = currentTrackpoint.trackPoint.timestamp.timeIntervalSince(start.timestamp)
            let span = end.timestamp.timeIntervalSince(start.timestamp)
            let ratio = soFar / span
            sliderValue = direction == .leftToRight ? ratio: 1 - ratio
        }
    }
    
    private func calculateSpeedAndUpdateInfoText() {
        guard let startPoint = currentTrackpoints.first?.trackPoint,
              let endPoint = currentTrackpoints.last?.trackPoint else {
            infoText = FileConstants.noRoute
            isCalculating = true
            return
        }
        let fromDate = startPoint.timestamp
        let toDate = endPoint.timestamp
        let interval = toDate.timeIntervalSince(fromDate)
        let distance = calculateCurrentTrackLength()
        let speed = (distance / interval) * 3.6
        currentTracklength = distance / 1000.0
        updateInfoText(from: fromDate, to: toDate, distance: distance, speed: speed)
        isCalculating = false
    }
    
    private func calculateCurrentTrackLength() -> Double {
        guard currentTrackpoints.count > 1 else {
            return 0
        }
        performAfterDelay(1) {
            print("Hallo")
        }
        return currentTrackpoints
            .dropFirst()
            .reduce(0.0) { partialResult, processedTrackPoint in
                return partialResult + processedTrackPoint.distanceToPreviousPoint
            }
    }
    nonisolated(unsafe) private static var dontUpdateSlider = false
    private func calculateCurrentCoordinate() {
        let currentSilderValue = direction == .leftToRight ? sliderValue: 1 - sliderValue
        
        guard currentTrackpoints.first?.trackPoint.timestamp != nil,
              currentTrackpoints.last?.trackPoint.timestamp != nil else {
            return
        }
        let cnt = currentTrackpoints.count
        let currentNum = Int(Double(cnt) * currentSilderValue)
        let index = max(0, min(currentNum, cnt - 1))
        let processedTrackPoint = currentTrackpoints[index]
        Self.dontUpdateSlider = true
        currentTrackpoint = processedTrackPoint
        Self.dontUpdateSlider = false
        markerText = processedTrackPoint.markerText
    }
 
    private func findIndexOfTrackPointByDate(in points: [ProcessedTrackPoint], targetDate: Date) -> Int? {
        guard let starttime = points.first?.trackPoint.timestamp,
              let endtime = points.last?.trackPoint.timestamp else {
            return nil
        }
        if targetDate < starttime {
            return 0
        }
        if targetDate > endtime {
            return points.count - 1
        }
        let entireDuration = endtime.timeIntervalSince(starttime)
        guard entireDuration > 0 else { return 0 }
        let currentDuration = targetDate.timeIntervalSince(starttime)
        let ratio = currentDuration / entireDuration
        let index = max(0, Int(Double(currentTrackpoints.count) * ratio) - 1)
        var targetIndex: Int?
        if index >= points.count - 1 {
            return points.count - 1
        } else {
            if points[index].trackPoint.timestamp < targetDate {
                for currentIndex in index...(points.count - 1) {
                    if points[currentIndex].trackPoint.timestamp > targetDate {
                        if points[currentIndex].trackPoint.timestamp.timeIntervalSince(targetDate) >
                            targetDate.timeIntervalSince(points[currentIndex - 1].trackPoint.timestamp) {
                            targetIndex = currentIndex - 1
                        } else {
                            targetIndex = currentIndex
                        }
                        break
                    }
                }
                if targetIndex == nil {
                 return (points.count - 1)
                }
            } else {
                for currentIndex in stride(from: index, through: 0, by: -1) {
                    if points[currentIndex].trackPoint.timestamp < targetDate {
                        if targetDate.timeIntervalSince(points[currentIndex].trackPoint.timestamp) >
                            points[currentIndex + 1].trackPoint.timestamp.timeIntervalSince(targetDate) {
                            targetIndex = currentIndex + 1
                        } else {
                            targetIndex = currentIndex
                        }
                        break
                    }
                }
                if targetIndex == nil {
                    return 0
                }
            }
        }
        
        return nil
    }
    
    private func updateInfoText(from fromDate: Date, to toDate: Date, distance: Double, speed: Double) {
        let fromDateString = fromDate.formatted(date: .omitted, time: .standard)
        let endDateString = toDate.formatted(date: .omitted, time: .standard)
        let duration = (fromDate..<toDate).formatted(.timeDuration)
        let distanceString = (distance / 1000).formatted(.number.precision(.fractionLength(2)).rounded(rule: .up))
        let speedString = speed.formatted(.number.precision(.fractionLength(0)).rounded(rule: .up))
        infoText = "\(fromDateString) - \(endDateString) (\(duration))\n" +
        "\(distanceString) km at \(speedString) km/h (\(currentTrackpoints.count) Points)"
    }
    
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
    
    private func startAnimation() {
    guard let start = currentTrackpoints.first,
              let end = currentTrackpoints.last else {
                  return
              }
    isPlayingAnimation = true
    let timeSpan = end.trackPoint.timestamp.timeIntervalSince(start.trackPoint.timestamp)
    let currentSliderValue = direction == .leftToRight ? sliderValue: 1 - sliderValue
    let startDate = Date().addingTimeInterval(timeSpan * currentSliderValue * -1)
    animationData = AnimationData(
        startDate: startDate,
        firstTrackPoint: start
    )
    animatorTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
        guard let self else { return }
        let date = Date()
        let speedFactor = currentTracklength
        let current = date.timeIntervalSince(self.animationData.startDate) * speedFactor
        let targetDate = animationData.firstTrackPoint.trackPoint.timestamp.addingTimeInterval(current)
        
        guard let targetIndex = findIndexOfTrackPointByDate(in: currentTrackpoints, targetDate: targetDate) else { return }
        if targetIndex == 0 || targetIndex > currentTrackpoints.count - 1 {
            self.isPlayingAnimation = false
            self.animatorTimer?.invalidate()
            self.animatorTimer = nil
        }
        let ratio = Double(targetIndex) / Double(currentTrackpoints.count)
        sliderValue = direction == .leftToRight ? ratio: 1 - ratio
        
//        let currentSliderValue = direction == .leftToRight ? sliderValue: 1 - sliderValue
//        let index = max(0, Int(Double(currentTrackpoints.count) * currentSliderValue) - 1)
//        var targetIndex: Int?
//        if index >= currentTrackpoints.count - 1 {
//            targetIndex = currentTrackpoints.count - 1
//            self.isPlayingAnimation = false
//            self.animatorTimer?.invalidate()
//            self.animatorTimer = nil
//        } else {
//            if currentTrackpoints[index].trackPoint.timestamp < targetDate {
//                for currentIndex in index...(currentTrackpoints.count - 1) {
//                    if currentTrackpoints[currentIndex].trackPoint.timestamp > targetDate {
//                        if currentTrackpoints[currentIndex].trackPoint.timestamp.timeIntervalSince(targetDate) >
//                            targetDate.timeIntervalSince(currentTrackpoints[currentIndex - 1].trackPoint.timestamp) {
//                            targetIndex = currentIndex - 1
//                        } else {
//                            targetIndex = currentIndex
//                        }
//                        break
//                    }
//                }
//                if targetIndex == nil {
//                    targetIndex = (currentTrackpoints.count - 1)
//                    self.isPlayingAnimation = false
//                    self.animatorTimer?.invalidate()
//                    self.animatorTimer = nil
//                }
//            } else {
//                for currentIndex in stride(from: index, through: 0, by: -1) {
//                    if currentTrackpoints[currentIndex].trackPoint.timestamp < targetDate {
//                        if targetDate.timeIntervalSince(currentTrackpoints[currentIndex].trackPoint.timestamp) >
//                            currentTrackpoints[currentIndex + 1].trackPoint.timestamp.timeIntervalSince(targetDate) {
//                            targetIndex = currentIndex + 1
//                        } else {
//                            targetIndex = currentIndex
//                        }
//                        break
//                    }
//                }
//                if targetIndex == nil {
//                    targetIndex = 0
//                    self.isPlayingAnimation = false
//                    self.animatorTimer?.invalidate()
//                    self.animatorTimer = nil
//                }
//            }
//        }
//        let ratio = Double(targetIndex!) / Double(currentTrackpoints.count)
//        sliderValue = direction == .leftToRight ? ratio: 1 - ratio
    }
}
}
