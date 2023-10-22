//
//  TrackedRouteModel.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.08.23.
//

import Foundation
import MapKit

class TrackedRouteModel: ObservableObject {
    
    // MARK: - Public interface
    
    /// The "input" for this model: An array of earlier recorded trackPoints.
    var trackpoints = [TrackPoint]() {
        didSet {
            trackpointsByDay = splitIntoDays()
            filteredTrackPoints = trackpoints
        }
    }
    
    private var filteredTrackPoints = [TrackPoint]() {
        didSet {
            coords = createCoordinateList()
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
    
    // MARK: - Private interface
    
    private enum FileConstants {
        static let busy = "Calculating…\n"
        static let noRoute = "Bring a route to view on the map!\n"
    }
    
    // The subset of trackpoints, which depend on the currently visible region of the map
    @Published var currentTrackpoints = [TrackPoint]()
    
    // The subset of trackpoints, which depend on the currently visible region of the map
    private var trackpointsByDay = [Date: [TrackPoint]]() {
        didSet {
            routeDays = Array(trackpointsByDay.keys).sorted()
        }
    }
    
    // The current trackPoint, where the marker will be shown on the map
    @Published var currentTrackpoint: TrackPoint? {
        didSet {
            guard let currentTrackpoint else {
                currentCoordinate = nil
                return
            }
            currentCoordinate = CLLocationCoordinate2D(latitude: currentTrackpoint.latitude, longitude: currentTrackpoint.longitude)
        }
    }
    
    // A timer to delay the calculation of the track in the currently visible region on the map
    private var timer: Timer?
    
    private func createCoordinateList() -> [CLLocationCoordinate2D] {
        return filteredTrackPoints
            .map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)}
    }
    
    private func filterTracksPoints(by day: Date) -> [TrackPoint] {
        guard let filtered = trackpointsByDay[day] else { return [TrackPoint]() }
        return filtered
    }
    
    private func splitIntoDays() -> [Date: [TrackPoint]] {
        let timer = FunctionTimer()
        var dayList = [Date: [TrackPoint]]()
        var days = Set<Date>()
        for trackpoint in trackpoints {
            days.insert(trackpoint.dayDate)
        }
        for day in days {
            dayList[day] = trackpoints.filter { $0.dayDate == day }
        }
        print(timer.elapsedTimeMessage(resetStartTime: true))
        return dayList
    }
    
    private func calculateVisibleTrack(for visibleRegion: MKCoordinateRegion) {
        let long = visibleRegion.center.longitude
        let lat = visibleRegion.center.latitude
        let longDelta = visibleRegion.span.longitudeDelta / 2
        let latDelta = visibleRegion.span.latitudeDelta / 2
        
        let minX = lat - latDelta
        let maxX = lat + latDelta
        let minY = long - longDelta
        let maxY = long + longDelta
        
        currentTrackpoints = filteredTrackPoints.filter { trackPoint in
            return trackPoint.latitude > minX &&
            trackPoint.latitude < maxX &&
            trackPoint.longitude > minY &&
            trackPoint.longitude < maxY
        }
        
        guard let start = currentTrackpoints.first,
              let end = currentTrackpoints.last else {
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
        if currentTrackpoint.timestamp < start.timestamp {
            sliderValue = direction == .leftToRight ? 1: 0
        } else if currentTrackpoint.timestamp > end.timestamp {
            sliderValue = direction == .leftToRight ? 0: 1
        } else {
            let soFar = currentTrackpoint.timestamp.timeIntervalSince(start.timestamp)
            let span = end.timestamp.timeIntervalSince(start.timestamp)
            let ratio = soFar / span
            sliderValue = direction == .leftToRight ? ratio: 1 - ratio
        }
    }
    
    private func calculateSpeedAndUpdateInfoText() {
        guard let startPoint = currentTrackpoints.first,
              let endPoint = currentTrackpoints.last else {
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
        var distance = 0.0
        for index in 1..<currentTrackpoints.count {
            distance += currentTrackpoints[index - 1].distance(to: currentTrackpoints[index])
        }
        return distance
    }
    
    private func calculateCurrentCoordinate() {
        let currentSilderValue = direction == .leftToRight ? sliderValue: 1 - sliderValue
        let cnt = currentTrackpoints.count
        let currentNum = Int(Double(cnt) * currentSilderValue)
        let index = max(0, min(currentNum, cnt - 1))
        let trackPoint = currentTrackpoints[index]
        currentTrackpoint = trackPoint
        
        let before = max(0, index - 1)
        let after = min(index + 1, cnt - 1)
        let speed = calculateSpeed(at: currentTrackpoints[before...after])
        markerText = "\(trackPoint.timestamp.formatted(date: .omitted, time: .standard)) Uhr\n\(Int(speed)) km/h\nHöhe: \(Int(trackPoint.altitude))"
    }
    
    private func calculateSpeed(at trackPoints: ArraySlice<TrackPoint>) -> Double {
        guard trackPoints.count > 1 else { return 0 }
        guard let start = trackPoints.first,
              let end = trackPoints.last else {
            return 0
        }
        let distance = start.distance(to: end)
        let interval = end.timestamp.timeIntervalSince(start.timestamp)
        return (distance / interval) * 3.6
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
