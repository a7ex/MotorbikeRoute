//
//  TrackedRouteModel.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.08.23.
//

import Foundation
import Combine
import MapKit

struct ProcessedTrackPoint: Identifiable, Equatable, Hashable {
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

extension Date {
    var atMidnight: Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: self)
        comps.day = (comps.day ?? 0) + 1
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return Calendar.current.date(from: comps) ?? self.addingTimeInterval(10)
    }
}

extension ProcessedTrackPoint {
    init(trackPoint: TrackPoint, previous: TrackPoint?, next: TrackPoint?) {
        self.trackPoint = trackPoint
        coord = CLLocationCoordinate2D(latitude: trackPoint.latitude, longitude: trackPoint.longitude)
        distanceToPreviousPoint = previous?.distance(to: trackPoint) ?? 0
//        let speed = Int(Self.calculateSpeedFast(at: trackPoint, distance: distanceToPreviousPoint, previous: previous))
        let speed = Int(Self.calculateSpeed(at: trackPoint, previous: previous, next: next))
        let date = "\(trackPoint.timestamp.formatted(date: .omitted, time: .standard)) Uhr"
        markerText = "\(date) Uhr\n\(speed) km/h\nHöhe: \(Int(trackPoint.altitude))"
        self.speed = speed
    }

    // IMPORTANT: It is assumed, that trackpoints come in sorted by date
    //            sort them as a first step is if course possible but time consuming
    //            The caller shall care for that!
    static func processedTrackpoints(
        from trackpoints: [TrackPoint],
        in tracks: [Track],
        progressPublisher: PassthroughSubject<(Int, Int), Never>? = nil
    ) async -> ([Date: [ProcessedTrackPoint]], [Track]) {
        let cnt = trackpoints.count
        var processedData = [Date: [ProcessedTrackPoint]]()
        guard cnt > 1 else {
            progressPublisher?.send(completion: .finished)
            return (processedData, [Track]())
        }
        progressPublisher?.send((0, cnt))

        var sortedTracks = tracks.sorted { track1, track2 in
            return track1.begin < track2.begin
        }
        var processed = [ProcessedTrackPoint]()
        let first = ProcessedTrackPoint(trackPoint: trackpoints[0], previous: nil, next: trackpoints[1])

        var currentTrackIndex = 0
        if sortedTracks.count < 1 {
            sortedTracks.append(Track(begin: first.trackPoint.timestamp))
            sortedTracks.append(Track(begin: first.trackPoint.timestamp.atMidnight))
            currentTrackIndex = 1
        } else if first.trackPoint.timestamp < sortedTracks[0].begin {
            sortedTracks.insert(Track(begin: first.trackPoint.timestamp), at: 0)
            currentTrackIndex = 1
        } else {
            while first.trackPoint.timestamp >= sortedTracks[currentTrackIndex].begin {
                if currentTrackIndex > 0 {
                    processedData[sortedTracks[currentTrackIndex - 1].begin] = processed
                    processed = [ProcessedTrackPoint]()
                }
                currentTrackIndex = currentTrackIndex + 1
                if currentTrackIndex == sortedTracks.count {
                    sortedTracks.append(Track(begin: first.trackPoint.timestamp.atMidnight))
                    break
                }
            }
        }
        processed.append(first)
        progressPublisher?.send((1, cnt))

        for index in 1...(cnt - 2) {
            let tp = ProcessedTrackPoint(
                trackPoint: trackpoints[index],
                previous: trackpoints[index - 1],
                next: trackpoints[index + 1]
            )
            while tp.trackPoint.timestamp > sortedTracks[currentTrackIndex].begin {
                processedData[sortedTracks[currentTrackIndex - 1].begin] = processed
                processed = [ProcessedTrackPoint]()
                currentTrackIndex = currentTrackIndex + 1
                if currentTrackIndex == sortedTracks.count {
                    sortedTracks.append(Track(begin: tp.trackPoint.timestamp.atMidnight))
                    break
                }
            }
            processed.append(tp)
            progressPublisher?.send((index + 1, cnt))
        }

        let last = ProcessedTrackPoint(trackPoint: trackpoints[cnt - 1], previous: trackpoints[cnt - 2], next: nil)

        while last.trackPoint.timestamp > sortedTracks[currentTrackIndex].begin {
            processedData[sortedTracks[currentTrackIndex - 1].begin] = processed
            processed = [ProcessedTrackPoint]()
            currentTrackIndex = currentTrackIndex + 1
            if currentTrackIndex == sortedTracks.count {
                sortedTracks.append(Track(begin: last.trackPoint.timestamp.atMidnight))
                break
            }
        }
        processed.append(last)
        processedData[sortedTracks[currentTrackIndex - 1].begin] = processed
        sortedTracks.removeLast()

        progressPublisher?.send((cnt, cnt))
        progressPublisher?.send(completion: .finished)

        return (processedData, sortedTracks)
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

    private static func calculateSpeedFast(at trackPoint: TrackPoint, distance: Double, previous: TrackPoint?) -> Double {
        guard let previous = previous else {
            return 0
        }
        let interval = trackPoint.timestamp.timeIntervalSince(previous.timestamp)
        let speed = (distance / interval) * 3.6
        if speed == .infinity || speed == .nan {
            return 0
        }
        return speed
    }
}

class TrackedRouteModel: ObservableObject {

    // MARK: - Public interface

    /// The "input" for this model: An array of earlier recorded trackPoints.
    func newRoute(with trackpoints: [TrackPoint], tracks: [Track]) async -> [Track] {
        DispatchQueue.main.async {
            self.infoText = FileConstants.processingRoute
            self.isCalculating = true
        }

        importProgress
            .throttle(for: 0.5, scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] (current, total) in
                self?.infoText = "Importing \(current) from \(total)"
            }
            .store(in: &cancelables)

        let timer = FunctionTimer(withMessage: "")
        let (trackpointsByTrack, tracks) = await ProcessedTrackPoint.processedTrackpoints(
            from: trackpoints,
            in: tracks,
            progressPublisher: importProgress
        )
        print("processedTrackpoints " + timer.elapsedTimeMessage(resetStartTime: true))

        DispatchQueue.main.async {
            self.trackpointsByTrack = trackpointsByTrack
            print("assigned " + timer.elapsedTimeMessage(resetStartTime: true))
            self.showAllTracks()
            print("assigned 2 " + timer.elapsedTimeMessage(resetStartTime: true))
            self.isCalculating = false
        }

        print("nach dem thread wechsel " + timer.elapsedTimeMessage(resetStartTime: true))

        return tracks
    }

    func showAllTracks() {
        filteredTrackPoints = allTrackPoints
    }

    var allTrackPoints: [ProcessedTrackPoint] {
        let sortedDates = trackpointsByTrack.keys.sorted()
        var allTPs = [ProcessedTrackPoint]()
        for date in sortedDates {
            allTPs.append(contentsOf: trackpointsByTrack[date]!)
        }
        return allTPs
    }

    private var cancelables = Set([AnyCancellable]())
    private let importProgress = PassthroughSubject<(Int, Int), Never>()

    private var filteredTrackPoints = [ProcessedTrackPoint]() {
        didSet {
            coords = filteredTrackPoints.map { $0.coord }
        }
    }
    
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
            calculateCurrentCoordinate()
        }
    }
    
    /// To segment the route to single days, we provide valid days
    @Published var routeDays = [Date]()
    
    /// Which day to show
    @Published var currentDay: Date? {
        didSet {
            guard let day = currentDay else { return }
            filteredTrackPoints = filterTracksPoints(by: day)
        }
    }
    
    /// The current marker on the map. It depends on the value of the slider
    @Published var direction = DirectionOnMap.rightToLeft

    /// This method shall be called, whenever the visible region on the map is updated
    /// It will then filter the array of trackpoints to the visible trackPoints
    /// and calculate average speed, time, etc and update the infoText, which can be displayd at the bottom of the map.
    /// The calculation will be delayed, so that panning and scaling the map will not be interrupted by the costly calculations.
    /// Instead the calculations will only happen, if the panning and scaling action stops for 1.5 seconds
    /// Then the data of this model will be updated.
    ///
    /// - Parameter visibleRegion: current visible region on the map
    func recalculateRegion(for visibleRegion: MKCoordinateRegion) {
        infoText = FileConstants.busy
        isCalculating = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] timer in
            self?.calculateVisibleTrack(for: visibleRegion)
        }
    }

    var numberOfTrackPoints: Int {
        return trackpointsByTrack.reduce(0) { partialResult, track in
            return partialResult + track.value.count
        }
    }

    // MARK: - Private interface
    
    private enum FileConstants {
        static let busy = "Calculating…\n"
        static let noRoute = "Bring a route to view on the map!\n"
        static let processingRoute = "Processing route…\n"
    }
    
    // The subset of trackpoints, which depend on the currently visible region of the map
    @Published var currentTrackpoints = [ProcessedTrackPoint]()

    private var trackpointsByTrack = [Date: [ProcessedTrackPoint]]() {
        didSet {
            routeDays = Array(trackpointsByTrack.keys).sorted()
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
        }
    }
    
    // A timer to delay the calculation of the track in the currently visible region on the map
    private var timer: Timer?
    
//    private func createCoordinateList() -> [CLLocationCoordinate2D] {
//        return filteredTrackPoints
//            .map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)}
//    }
    
    private func filterTracksPoints(by day: Date) -> [ProcessedTrackPoint] {
        guard let filtered = trackpointsByTrack[day] else { return [ProcessedTrackPoint]() }
        return filtered
    }
    
//    private func splitIntoDays(processedTrackPoints: [ProcessedTrackPoint]) async -> [Date: [ProcessedTrackPoint]] {
//        let timer = FunctionTimer(withMessage: "")
//        var dayList = [Date: [ProcessedTrackPoint]]()
//        var days = Set<Date>()
//        for processedTrackPoint in processedTrackPoints {
//            days.insert(processedTrackPoint.trackPoint.dayDate)
//        }
//        for day in days {
//            dayList[day] = processedTrackPoints.filter { $0.trackPoint.dayDate == day }
//        }
//        print("wieso hier? " + timer.elapsedTimeMessage(resetStartTime: true))
//        return dayList
//    }
    
    private func calculateVisibleTrack(for visibleRegion: MKCoordinateRegion) {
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
        updateInfoText(from: fromDate, to: toDate, distance: distance, speed: speed)
        isCalculating = false
    }
    
    private func calculateCurrentTrackLength() -> Double {
        guard currentTrackpoints.count > 1 else {
            return 0
        }
        return currentTrackpoints.reduce(0.0) { partialResult, processedTrackPoint in
            return partialResult + processedTrackPoint.distanceToPreviousPoint
        }
    }
    
    private func calculateCurrentCoordinate() {
        let currentSilderValue = direction == .leftToRight ? sliderValue: 1 - sliderValue
        let cnt = currentTrackpoints.count
        let currentNum = Int(Double(cnt) * currentSilderValue)
        let index = max(0, min(currentNum, cnt - 1))
        let processedTrackPoint = currentTrackpoints[index]
        currentTrackpoint = processedTrackPoint
        markerText = processedTrackPoint.markerText
    }
    
    private func updateInfoText(from fromDate: Date, to toDate: Date, distance: Double, speed: Double) {
        let fromDateString = fromDate.formatted(date: .omitted, time: .standard)
        let endDateString = toDate.formatted(date: .omitted, time: .standard)
        let duration = (fromDate..<toDate).formatted(.timeDuration)
        let distanceString = (distance / 1000).formatted(.number.precision(.fractionLength(2)).rounded(rule: .up))
        let speedString = speed.formatted(.number.precision(.fractionLength(0)).rounded(rule: .up))
        infoText = "\(fromDateString) - \(endDateString) (\(duration))\n\(distanceString) km at \(speedString) km/h"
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
        
        let distance = earthRadius * c
        return distance
    }
    
    var dayDate: Date {
        return Calendar.current.date(
            from: Calendar.current.dateComponents(
                [.day, .month, .year],
                from: timestamp
            )
        ) ?? timestamp
    }
}

private extension Double {
    var degreesToRadians: Double {
        return self * .pi / 180
    }
}
