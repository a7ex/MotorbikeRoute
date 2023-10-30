//
//  TrackedRouteMapView.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.10.23.
//

import SwiftUI
import MapKit
import SwiftData

struct TrackedRouteMapView: View {
    @EnvironmentObject var model: TrackedRouteModel

    @State private var mapStyle = MapStyle.standard(elevation: .realistic)
    @State private var position: MapCameraPosition = .automatic
    @State private var mapType = MapType.standard

    enum MapType {
        case standard, hybrid
    }

    var body: some View {
        Map(position: $position) {
            if model.coords.count > 4 {
                MapPolyline(coordinates: model.coords)
                    .stroke(.blue, lineWidth: 6)

                if let currentCoordinate = model.currentCoordinate {
                    Marker(
                        model.markerText,
                        image: model.direction == .rightToLeft ? "motorbikeRTL": "motorbikeLTR",
                        coordinate: currentCoordinate
                    )
                }
                if model.currentSubTrack == nil {
                    ForEach(model.subTracks) { subTrack in
                        Marker(subTrack.title, coordinate: subTrack.startCoordinate)
                    }
                }
            }
        }
        .overlay(alignment: .bottomLeading) {
            Button {
                if mapType == .standard {
                    mapType = .hybrid
                    mapStyle = .hybrid(elevation: .realistic)
                } else {
                    mapType = .standard
                    mapStyle = .standard(elevation: .realistic)
                }
            } label: {
                Image(systemName: (mapType == .standard) ? "building.2": "map")
            }
            .padding(4)
            .background(.thickMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .padding([.leading, .bottom], 6)
        }
#if os(iOS)
        .overlay(alignment: .topLeading) {
            if UIDevice.current.userInterfaceIdiom == .phone {
                Menu {
                    Button("Entire track") {
                        model.currentSubTrack = nil
                        position = .automatic
                    }
                    ForEach(model.subTracks) { subtrack in
                        Button(subtrack.title) {
                            model.currentSubTrack = subtrack
                            position = .automatic
                        }
                    }
                } label: {
                    Label("Subtracks", systemImage: "calendar")
                }
                .padding(4)
                .background(.thickMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .padding([.leading, .top], 6)
            }
        }
#endif
        .mapStyle(mapStyle) // standard, hybrid or imagery
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                VStack {
                    Text(model.infoText)
                        .padding(.top, 4)
                    HStack {
                        Button(action: {
                            model.toggleAnimation()
                        }, label: {
                            Image(systemName: model.isPlayingAnimation ? "pause.fill": "play.fill")
                        })
                        .labelsHidden()
                        .padding([.leading, .bottom], 8)
                        Slider(value: $model.sliderValue)
                            .padding([.leading, .trailing, .bottom], 8)
                    }
                    .disabled(model.isCalculating)

                }
                Spacer()
            }
            .background(.thinMaterial)
        }
        .onMapCameraChange { context in
            model.recalculateRegion(for: context.region)
        }
        .mapControls {
            MapUserLocationButton()
            MapPitchToggle()
            MapCompass()
            MapScaleView()
        }
        .toolbar {
            ToolbarItem {
                Button("Frame") {
                    position = .automatic
                }
            }
        }
    }
}

#Preview {
    TrackedRouteMapView()
        .environmentObject(TrackedRouteModel())
}
