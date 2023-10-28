//
//  TrackedRoute.swift
//  RouteTracker
//
//  Created by Alex da Franca on 26.08.23.
//

import SwiftUI
import SwiftData
import MapKit
import Combine

enum DirectionOnMap {
    case rightToLeft, leftToRight
}

struct TrackedRoute: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\TrackPoint.timestamp)])
    private var trackpoints: [TrackPoint]

    @Query(sort: [SortDescriptor(\Track.begin)])
    private var tracks: [Track]

#if os(iOS)
    @StateObject private var locationObserver = LocationObserver()
#endif

    @StateObject private var model = TrackedRouteModel()

    @State private var mapType = MapType.standard
    @State private var mapStyle = MapStyle.standard(elevation: .realistic)
    @State private var position: MapCameraPosition = .automatic

    @State private var preferredColumn = NavigationSplitViewColumn.content

    @State private var daySelection: Date?

    enum MapType {
        case standard, hybrid
    }

    var body: some View {
        NavigationSplitView() {
//#if os(macOS)
//                List {
//                    Text((model.routeDays.first ?? Date()).formatted(.dateTime.day().month().year()))
//                }

//            Text(model.infoText)

            List {
                ForEach(model.routeDays, id: \.self) { date in
                    Button(date.formatted(.dateTime.day().month().year())) {
                        model.currentDay = date
                        position = .automatic
                    }
                }
            }
//#endif
        } content: {
            //            HSplitView {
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
                Menu {
                    ForEach(model.routeDays, id: \.self) { date in
                        Button(date.formatted(.dateTime.day().month().year())) {
                            model.currentDay = date
                            position = .automatic
                        }
                    }
                } label: {
                    Label("By Day", systemImage: "calendar")
                }
                .padding(4)
                .background(.thickMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .padding([.leading, .top], 6)
            }
#endif
            .mapStyle(mapStyle) // standard, hybrid or imagery
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Spacer()
                    VStack {
                        Text(model.infoText)
                            .padding(.top, 4)
                        Slider(value: $model.sliderValue)
                            .padding([.leading, .trailing, .bottom], 8)
                            .disabled(model.isCalculating)

                    }
                    Spacer()
                }
                .background(.thinMaterial)
            }
            .focusedSceneValue(\.activeViewModel, model)
            .onAppear {
                if model.numberOfTrackPoints != trackpoints.count {
                    Task {
                        let newTracks = await model.newRoute(with: trackpoints, tracks: tracks)
                        for track in newTracks {
                            modelContext.insert(track)
                        }
                    }
                }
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
#if os(iOS)
                ToolbarItem {
                    if locationObserver.isTracking {
                        Button("Stop") {
                            locationObserver.stopTrackingLocations()
                        }
                    } else {
                        Button("Track") {
                            locationObserver.startTrackingLocations(into: modelContext)
                        }
                    }
                }
//                ToolbarItem {
//                    NavigationLink {
//                        TrackedPoints(modelContext: modelContext, model: model)
//                    } label: {
//                        Label("List", systemImage: "list.bullet.circle")
//                    }
//                }
#endif
            }
        } detail: {
            //            .layoutPriority(1)
//#if os(macOS)
            TrackedPoints(modelContext: modelContext, model: model)
            //                .frame(maxWidth:300)
//#endif
        }

        //            }
    }
}
