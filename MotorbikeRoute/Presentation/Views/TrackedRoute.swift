//
//  TrackedRoute.swift
//  RouteTracker
//
//  Created by Alex da Franca on 26.08.23.
//

import SwiftUI
import SwiftData
import Combine

enum DirectionOnMap {
    case rightToLeft, leftToRight
}

struct TrackedRoute: View {
    @Environment(\.documentConfiguration) private var configuration: DocumentConfiguration?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\TrackPoint.timestamp)])
    private var trackpoints: [TrackPoint]

#if os(iOS)
    @StateObject private var locationObserver = LocationObserver()
#endif

    @StateObject private var model = TrackedRouteModel()
    
    @State private var inspectorIsShowing = false

    @State private var selectedSubTrack: TrackedRouteModel.SubTrack?
    @State private var showEntireTrack = true

    @State private var showImporter = false
    @State private var showExporter = false
    @State private var exportDocument: CSVDocument?

    @State private var showAlert = false
    @State private var alertText = "An error occurred"

    var body: some View {
        NavigationSplitView() {
#if os(iOS)
            if UIDevice.current.userInterfaceIdiom == .phone {
                NavigationLink {
                    TrackedRouteMapView()
                        .environmentObject(model)
                        .focusedSceneValue(\.activeViewModel, model)
                        .toolbar {
                            ToolbarItem {
                                Button(action: exportTrackpoints) {
                                    Label("Export", systemImage: "square.and.arrow.up")
                                }
                            }
                            ToolbarItem {
                                Button {
                                    showImporter = true
                                } label: {
                                    Label("Import",
                                          systemImage: "square.and.arrow.down")
                                }
                            }
                        }
//                        .toolbar {
//                            ToolbarItem {
//                                NavigationLink {
//                                    Text("Chart")
//                                } label: {
//                                    Image(systemName: "chart.line.uptrend.xyaxis.circle")
//                                }
//                            }
//                        }
                } label: {
                    Text("Show map")
                }
                .padding(20)
                .navigationTitle("\(configuration?.fileURL?.lastPathComponent ?? "Ohne Titel")")
                .navigationBarTitleDisplayMode(.inline)
            }
#endif
            if !model.subTracks.isEmpty {
                Toggle("Show entire track", isOn: $showEntireTrack)
                    .padding()
                List(model.subTracks, selection: $selectedSubTrack) { subtrack in
                    NavigationLink(value: subtrack) {
                        Text(subtrack.title)
                    }
                }
                .disabled(showEntireTrack)
            }
#if os(iOS)
                if locationObserver.isTracking {
                    Button("Stop tracking") {
                        locationObserver.stopTrackingLocations()
                    }
                    .buttonStyle(.borderedProminent)
                    Text("Number of recorded trackpoints: \(trackpoints.count)")
                } else {
                    Button("Start tracking") {
                        locationObserver.startTrackingLocations(into: modelContext)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding()
                    if model.subTracks.isEmpty {
                        Button {
                            showImporter = true
                        } label: {
                            Label("Import from csv",
                                  systemImage: "square.and.arrow.down")
                        }
                    }
                }
#endif
        } detail: {
            NavigationStack {
                TrackedRouteMapView()
                    .environmentObject(model)
                    .focusedSceneValue(\.activeViewModel, model)
                    .toolbar {
                        ToolbarItem {
                            Button(action: exportTrackpoints) {
                                Label("Export", systemImage: "square.and.arrow.up")
                            }
                        }
                        ToolbarItem {
                            Button {
                                showImporter = true
                            } label: {
                                Label("Import",
                                      systemImage: "square.and.arrow.down")
                            }
                        }
                            ToolbarItem {
                                Button {
                                    inspectorIsShowing.toggle()
                                } label: {
                                    Label("Toggle Inspector", systemImage: "info.circle")
                                }
                                .disabled(model.currentTrackpoints.isEmpty)
                            }
//                        ToolbarItem {
//#if os(iOS) // only iPad
//                            NavigationLink {
//                                Text("Chart")
//                            } label: {
//                                Image(systemName: "chart.line.uptrend.xyaxis.circle")
//                            }
//#else // macOS
//                            Button {
////                                openWindow(id: "RouteStatistics", value: <#T##Decodable & Encodable & Hashable#>)
//                                openWindow(id: "RouteStatistics")
//                            } label: {
//                                Image(systemName: "chart.line.uptrend.xyaxis.circle")
//                            }
//#endif
//                        }
                    }
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.text]) { result in
            if case let .success(filepath) = result {
                importTrackpoints(from: filepath)
            }
        }
        .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .plainText, defaultFilename: "Route.csv") { result in
            switch result {
            case .success(let url):
                print("Saved to \(url)")
            case .failure(let error):
                print(error.localizedDescription)
            }
        }
        .alert(isPresented: $showAlert) {
            Alert(title: Text(alertText))
        }
        .inspector(isPresented: $inspectorIsShowing) {
            InspectorView(model: model, inspectorIsShowing: $inspectorIsShowing)
        }
        .onAppear {
            print("On appear trackpoints.count = \(trackpoints.count)")
            if model.numberOfTrackPoints != trackpoints.count {
                model.newRoute(with: trackpoints)
            }
        }
        .onChange(of: selectedSubTrack) { _, newValue in
            model.currentSubTrack = newValue
        }
        .onChange(of: showEntireTrack) { _, newValue in
            if newValue {
                model.currentSubTrack = nil
            } else {
                model.currentSubTrack = selectedSubTrack
            }
        }
        .focusedSceneValue(\.importAction) { url in
            importTrackpoints(from: url)
        }
    }

    private func exportTrackpoints() {
        let exportString = model.trackpointsByTrack.csvRepresentation
        exportDocument = CSVDocument(initialText: exportString)
        showExporter = true
    }

    private func importTrackpoints(from filepath: URL) {
        Task {
            do {
                let tracks = try await [[ProcessedTrackPoint]](csvFilePath: filepath)
                clearAll()
                for track in tracks {
                    for point in track {
                        self.modelContext.insert(point.trackPoint)
                    }
                }
                model.loadRoute(with: tracks)
            } catch {
                self.alertText = error.localizedDescription
                self.showAlert = true
            }
        }
    }

    private func clearAll() {
        for trackpoint in trackpoints {
            modelContext.delete(trackpoint)
        }
    }
}
