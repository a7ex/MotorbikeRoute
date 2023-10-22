//
//  MainView.swift
//  RouteTracker
//
//  Created by Alex da Franca on 23.07.23.
//

import SwiftUI

struct MainView: View {
    @Environment(\.modelContext) private var modelContext
#if os(iOS)
    @StateObject private var locationObserver = LocationObserver()
#endif
    
    var body: some View {
//        NavigationView {
            VStack {
#if os(iOS)
                Button("Start tracking") {
                    locationObserver.startTrackingLocations(into: modelContext)
                }
                .buttonStyle(.borderedProminent)
                .disabled(locationObserver.isTracking)
                Button("Stop tracking") {
                    locationObserver.stopTrackingLocations()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!locationObserver.isTracking)
#endif
                NavigationLink(
                    "Tracking Points",
                    destination: TrackingPointsView()
                )
                NavigationLink(
                    "View on map",
                    destination: TrackedRoute()
                )
            }
        }
//    }
}

#Preview {
    MainView()
}
