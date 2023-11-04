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
//    @Environment(\.horizontalSizeClass) var sizeClass

    @State private var mapStyle = MapStyle.standard(elevation: .realistic)
    @State private var position: MapCameraPosition = .automatic
    @State private var mapType = MapType.standard

    @State private var inspectorIsShowing = true
    @State private var listIsShowing = false

    enum MapType {
        case standard, hybrid
    }

//    private var isRegular: Bool {
//        sizeClass == .regular
//    }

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
            HStack {
                Button {
                    position = .automatic
                } label: {
                    Image(systemName: "dot.arrowtriangles.up.right.down.left.circle")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(position == .automatic ? .white: Color.teal)
                        .background(Circle()
                            .fill(position == .automatic ? Color.teal: .clear)
                        )
                        .background(.thickMaterial)
                        .clipShape(Circle())
                        .padding(.top, 10)
                        .padding(.leading, 4)
                        .frame(maxWidth: 40, maxHeight: 40)
                }
                if UIDevice.current.userInterfaceIdiom == .phone {
                    Menu {
                        Button {
                            model.currentSubTrack = nil
                        } label: {
                            if model.currentSubTrack == nil {
                                Label("Entire track", systemImage: "checkmark")
                            } else {
                                Text("Entire track")
                            }
                        }
                        ForEach(model.subTracks) { subtrack in
                            Button {
                                model.currentSubTrack = subtrack
                            } label: {
                                if model.currentSubTrack?.title == subtrack.title {
                                    Label(subtrack.title, systemImage: "checkmark")
                                } else {
                                    Text(subtrack.title)
                                }
                            }
                        }
                    } label: {
                        Label(model.currentSubTrack?.title ?? "Entire track", systemImage: "calendar")
                    }
                    .padding(4)
                    .background(.thickMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .padding([.leading, .top], 6)
                }
            }
        }
#else
        .overlay(alignment: .topLeading) {
            Button {
                position = .automatic
            } label: {
                Image(systemName: "dot.arrowtriangles.up.right.down.left.circle")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundStyle(position == .automatic ? .white: Color.teal)
                    .background(Circle()
                        .fill(position == .automatic ? Color.teal: .clear)
                    )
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
        .inspector(isPresented: $inspectorIsShowing) {
            if listIsShowing {
                TrackpointListView(model: model, inspectorIsShowing: $inspectorIsShowing)
                    .inspectorColumnWidth(min: 200, ideal: 400, max: 600)
            } else {
                RouteStatisticsView(model: model, inspectorIsShowing: $inspectorIsShowing)
                    .inspectorColumnWidth(min: 200, ideal: 400, max: 600)
            }
        }
        .onAppear {
            if model.currentTrackpoints.isEmpty {
                inspectorIsShowing = false
            }
        }
        .toolbar {
            ToolbarItem {
                Button {
                    listIsShowing = false
                    inspectorIsShowing.toggle()
                } label: {
                    Label("Toggle Inspector", systemImage: "info.circle")
                }
                .disabled(model.currentTrackpoints.isEmpty)
            }
            ToolbarItem {
                Button {
                    listIsShowing = true
                    inspectorIsShowing.toggle()
                } label: {
                    Label("Toggle Inspector", systemImage: "list.bullet.clipboard")
                }
                .disabled(model.currentTrackpoints.isEmpty)
            }
        }

//        .toolbar {
//            ToolbarItem {
//                NavigationLink {
//                    Text("Chart")
//                } label: {
//                    Image(systemName: "chart.line.uptrend.xyaxis.circle")
//                }
//            }
//        }

        
//        .toolbar {
//            ToolbarItem {
//                Button {
//                    position = .automatic
//                } label: {
//                    Image(systemName: "dot.arrowtriangles.up.right.down.left.circle")
//                        .resizable()
//                        .aspectRatio(contentMode: .fit)
//                        .foregroundStyle(position == .automatic ? .white: Color("AccentColor"))
//                        .background(Circle()
//                            .fill(position == .automatic ? Color("AccentColor"): .clear)
//                        )
//                }
//            }
//        }
    }
}

#Preview {
    TrackedRouteMapView()
        .environmentObject(TrackedRouteModel())
}
