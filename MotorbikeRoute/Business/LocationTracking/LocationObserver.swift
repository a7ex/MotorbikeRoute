//
//  LocationObserver.swift
//  RouteTracker
//
//  Created by Alex da Franca on 23.07.23.
//

import Foundation
import SwiftData

@MainActor
@Observable
class LocationObserver {
    var isTracking = false
    private let locationTracker = LocationTracker()
    private var modelContext: ModelContext?

    func startTrackingLocations(into modelContext: ModelContext) {
        self.modelContext = modelContext
        locationTracker.onUpdateLocation { [weak self] trackPoint in
            Task { @MainActor in
                guard let self, let ctx = self.modelContext else { return }
                ctx.insert(trackPoint)
                try? ctx.save()
            }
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
