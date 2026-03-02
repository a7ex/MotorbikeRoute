//
//  TrackedRoute.swift
//  RouteTracker
//
//  Created by Alex da Franca on 26.08.23.
//

import SwiftUI
import SwiftData

enum DirectionOnMap {
    case rightToLeft, leftToRight
}

struct TrackedRoute: View {
    @Environment(\.documentConfiguration) private var configuration: DocumentConfiguration?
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
        inspectorPresentation(for: rootContent)
#if os(iOS)
        .toolbar {
            iPadTopToolbar
        }
#endif
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.text]) { result in
            if case let .success(filepath) = result {
                importTrackpoints(from: filepath)
            }
        }
        .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .plainText, defaultFilename: "Route.csv") { result in
            if case let .failure(error) = result {
                alertText = error.localizedDescription
                showAlert = true
            }
        }
        .alert(isPresented: $showAlert) {
            Alert(title: Text(alertText))
        }
        .onAppear {
            if shouldPrepareRouteOnAppear {
                prepareRouteIfNeeded()
            }
        }
        .onChange(of: showEntireTrack) { _, newValue in
            if newValue {
                model.currentSubTrack = nil
            } else {
                model.currentSubTrack = selectedSubTrack
            }
        }
        .onChange(of: model.currentSubTrack) { _, newValue in
            selectedSubTrack = newValue
            showEntireTrack = (newValue == nil)
        }
        .focusedSceneValue(\.importAction) { url in
            importTrackpoints(from: url)
        }
    }

    @ViewBuilder
    private var rootContent: some View {
        Group {
#if os(iOS)
            if UIDevice.current.userInterfaceIdiom == .phone {
                iPhoneContent
            } else {
                splitNavigation
            }
#else
            splitNavigation
#endif
        }
    }

    private var documentTitle: String {
        configuration?.fileURL?.lastPathComponent ?? "Ohne Titel"
    }

    private var isPhone: Bool {
#if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone
#else
        false
#endif
    }

    private var isPad: Bool {
#if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
#else
        false
#endif
    }

    private var shouldPrepareRouteOnAppear: Bool {
#if os(iOS)
        UIDevice.current.userInterfaceIdiom != .phone
#else
        true
#endif
    }

    private func prepareRouteIfNeeded() {
        if model.numberOfTrackPoints != trackpoints.count {
            model.newRoute(with: trackpoints)
        }
    }

    @ViewBuilder
    private func inspectorPresentation<Content: View>(for content: Content) -> some View {
#if os(iOS)
        if isPhone {
            content
                .sheet(isPresented: $inspectorIsShowing) {
                    NavigationStack {
                        InspectorView(model: model, inspectorIsShowing: $inspectorIsShowing)
                            .navigationTitle("Info")
                            .navigationBarTitleDisplayMode(.inline)
                            .navigationBarBackButtonHidden(true)
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button {
                                        inspectorIsShowing = false
                                    } label: {
                                        Image(systemName: "xmark")
                                    }
                                }
                            }
                    }
                }
        } else {
            content
                .inspector(isPresented: $inspectorIsShowing) {
                    InspectorView(model: model, inspectorIsShowing: $inspectorIsShowing)
                }
        }
#else
        content
            .inspector(isPresented: $inspectorIsShowing) {
                InspectorView(model: model, inspectorIsShowing: $inspectorIsShowing)
            }
#endif
    }

    @ViewBuilder
    private var splitNavigation: some View {
        NavigationSplitView {
            sidebarContent
                .navigationTitle(documentTitle)
        } detail: {
            mapContent
        }
#if os(iOS)
        .toolbar(isPad ? .hidden : .visible, for: .navigationBar)
#endif
    }

    #if os(iOS)
    @ViewBuilder
    private var iPhoneContent: some View {
        VStack(spacing: 16) {
            NavigationLink {
                mapContent
            } label: {
                Label("Show on map", systemImage: "map")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button(action: toggleTracking) {
                Label(recordingButtonTitle, systemImage: recordingButtonIcon)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    #endif

    @ViewBuilder
    private var sidebarContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !model.subTracks.isEmpty {
                Toggle("Show entire track", isOn: $showEntireTrack)
                    .padding(.horizontal)
                List(model.subTracks) { subtrack in
                    Button {
                        selectSubTrack(subtrack)
                    } label: {
                        HStack {
                            Text(subtrack.title)
                            Spacer()
                            if selectedSubTrack?.id == subtrack.id {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .disabled(showEntireTrack)
            }

            #if os(iOS)
            if locationObserver.isTracking {
                Button("Stop tracking") {
                    locationObserver.stopTrackingLocations()
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, alignment: .center)
                Text("Number of recorded trackpoints: \(trackpoints.count)")
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                Button("Start tracking") {
                    locationObserver.startTrackingLocations(into: modelContext)
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, alignment: .center)
                if model.subTracks.isEmpty {
                    Button {
                        showImporter = true
                    } label: {
                        Label("Import from csv", systemImage: "square.and.arrow.down")
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            #endif
        }
    }

    @ViewBuilder
    private var mapContent: some View {
        let content = TrackedRouteMapView()
            .environmentObject(model)
            .focusedSceneValue(\.activeViewModel, model)
            .onAppear {
                prepareRouteIfNeeded()
            }
#if os(iOS)
        if isPad {
            content
        } else {
            content
                .toolbar {
                    routeToolbar
                }
        }
#else
        content
            .toolbar {
                routeToolbar
            }
#endif
    }

    @ToolbarContentBuilder
    private var routeToolbar: some ToolbarContent {
        ToolbarItem {
            Button {
                model.requestMapFitToVisibleTrack()
            } label: {
                Label("Fit route", systemImage: "viewfinder")
            }
            .disabled(model.currentTrackpoints.isEmpty)
        }
        ToolbarItem {
            Button {
                model.toggleMapMode()
            } label: {
                Label(
                    model.mapMode == .standard ? "Standard map" : "Hybrid map",
                    systemImage: model.mapMode == .standard ? "map" : "globe.americas.fill"
                )
            }
        }
        ToolbarItem {
            Button(action: exportTrackpoints) {
                Label("Export", systemImage: "square.and.arrow.up")
            }
        }
        ToolbarItem {
            Button {
                showImporter = true
            } label: {
                Label("Import", systemImage: "square.and.arrow.down")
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
    }

    @ToolbarContentBuilder
    private var iPadTopToolbar: some ToolbarContent {
        if isPad {
            routeToolbar
        }
    }

    private func selectSubTrack(_ subtrack: TrackedRouteModel.SubTrack) {
        selectedSubTrack = subtrack
        showEntireTrack = false
        model.currentSubTrack = subtrack
    }

    #if os(iOS)
    private var recordingButtonTitle: String {
        if locationObserver.isTracking {
            return "Pause recording"
        }
        return trackpoints.isEmpty ? "Start recording" : "Continue recording"
    }

    private var recordingButtonIcon: String {
        locationObserver.isTracking ? "pause.circle" : "record.circle"
    }

    private func toggleTracking() {
        if locationObserver.isTracking {
            locationObserver.stopTrackingLocations()
        } else {
            locationObserver.startTrackingLocations(into: modelContext)
        }
    }
    #endif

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
