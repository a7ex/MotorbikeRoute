//
//  LocationTracker.swift
//  RouteTracker
//
//  Created by Alex da Franca on 23.07.23.
//

import Foundation
import CoreLocation

class LocationTracker: NSObject, CLLocationManagerDelegate {
    private let locationManager: CLLocationManager
    private var updateClosure: ((TrackPoint) -> Void)?
    private var autoStart = false
    
    override init() {
        locationManager = CLLocationManager()
        super.init()
        configureLocationManager()
        locationManager.delegate = self
    }
    
    func onUpdateLocation(updateClosure: @escaping (TrackPoint) -> Void) {
        self.updateClosure = updateClosure
    }
    
    func startTrackingLocations() {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.startUpdatingLocation()
        case .notDetermined:
            autoStart = true
            locationManager.requestWhenInUseAuthorization()
        case .denied:
            break
        case .restricted:
            break
        @unknown default:
            break
        }
    }
    
    func stopTrackingLocations() {
        locationManager.stopUpdatingLocation()
    }
    
    private func configureLocationManager() {
        locationManager.activityType = CLActivityType.automotiveNavigation
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 2 // meters
        locationManager.headingFilter = 3 // degrees (1 is default)
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.allowsBackgroundLocationUpdates = true
    }
}

// CLLocationManagerDelegate

extension LocationTracker {
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for location in locations {
            let newItem = TrackPoint(
                timestamp: location.timestamp,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                altitude: location.altitude
            )
            updateClosure?(newItem)
        }
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            if autoStart {
                autoStart = false
                locationManager.startUpdatingLocation()
            }
        case .notDetermined, .denied, .restricted:
            break
        @unknown default:
            break
        }
    }
}
