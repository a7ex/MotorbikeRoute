//
//  LocationObserver.swift
//  RouteTracker
//
//  Created by Alex da Franca on 23.07.23.
//

import Foundation
import SwiftData

class LocationObserver: ObservableObject {
    @Published var isTracking = false
    private let locationTracker = LocationTracker()
    private var modelContext: ModelContext?
    
    func startTrackingLocations(into modelContext: ModelContext) {
        self.modelContext = modelContext
        locationTracker.onUpdateLocation { trackPoint in
            print ("inserting location into modelcontext")
            modelContext.insert(trackPoint)
        }
        locationTracker.startTrackingLocations()
        isTracking = true
    }
    
    func stopTrackingLocations() {
        locationTracker.stopTrackingLocations()
        self.modelContext = nil
        isTracking = false
    }
}
