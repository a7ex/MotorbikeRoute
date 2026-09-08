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
    @State private var locationObserver = LocationObserver()
#endif

    @StateObject private var model = TrackedRouteModel()
    
    @State private var inspectorIsShowing = false

    @State private var selectedSubTrack: TrackedRouteModel.SubTrack?
    @State private var showEntireTrack = true

    @State private var showImporter = false
    @State private var showCSVExporter = false
    @State private var showGPXExporter = false
    @State private var csvExportDocument: CSVDocument?
    @State private var gpxExportDocument: GPXDocument?

    @State private var showAlert = false
    @State private var alertText = "An error occurred"

    private let inspectorMinWidth: CGFloat = 100
    private let inspectorIdealWidth: CGFloat = 200
    private let inspectorMaxWidth: CGFloat = 500

    var body: some View {
        inspectorPresentation(for: rootContent)
#if os(iOS)
        .toolbar {
            iPadTopToolbar
        }
#endif
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.text, .gpx]) { result in
            if case let .success(filepath) = result {
                importTrackpoints(from: filepath)
            }
        }
        .fileExporter(
            isPresented: $showCSVExporter,
            document: csvExportDocument,
            contentType: .plainText,
            defaultFilename: RouteFileFormat.csv.defaultFilename
        ) { result in
            handleExportResult(result)
        }
        .fileExporter(
            isPresented: $showGPXExporter,
            document: gpxExportDocument,
            contentType: .gpx,
            defaultFilename: RouteFileFormat.gpx.defaultFilename
        ) { result in
            handleExportResult(result)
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
        .focusedSceneValue(\.exportAction) { format in
            exportTrackpoints(as: format)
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
                        .inspectorColumnWidth(min: inspectorMinWidth, ideal: inspectorIdealWidth, max: inspectorMaxWidth)
                }
        }
#else
        content
            .inspector(isPresented: $inspectorIsShowing) {
                InspectorView(model: model, inspectorIsShowing: $inspectorIsShowing)
                    .inspectorColumnWidth(min: inspectorMinWidth, ideal: inspectorIdealWidth, max: inspectorMaxWidth)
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
        ZStack {
            iPhoneLandingBackground

            VStack(alignment: .leading, spacing: 0) {
                iPhoneLandingHeader

                Spacer()

                Button(action: toggleTracking) {
                    VStack(spacing: 6) {
                        Image(systemName: recordingButtonIcon)
                            .imageScale(.large)
                            .font(.title)
                        Text(recordingButtonTitle)
                            .font(.title2)
                            .bold()
                    }
                    .frame(maxWidth: .infinity, minHeight: 132)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .background(iPhoneRecordButtonBackground, in: .rect(cornerRadius: 28))
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                        Label("Import route file", systemImage: "square.and.arrow.down")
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
            Menu {
                Button("Export as CSV…") {
                    exportTrackpoints(as: .csv)
                }
                Button("Export as GPX…") {
                    exportTrackpoints(as: .gpx)
                }
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .disabled(model.trackpointsByTrack.isEmpty)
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
    @ViewBuilder
    private var iPhoneLandingBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.12, blue: 0.20),
                    Color(red: 0.10, green: 0.28, blue: 0.29),
                    Color(red: 0.06, green: 0.18, blue: 0.12)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(.white.opacity(0.16))
                .frame(width: 240)
                .blur(radius: 6)
                .offset(x: 100, y: -280)

            Circle()
                .fill(.white.opacity(0.1))
                .frame(width: 180)
                .blur(radius: 3)
                .offset(x: -120, y: -170)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var iPhoneLandingHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image("LandingBikeMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.white.opacity(0.78))
                    .frame(width: 48, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(appDisplayName)
                        .font(.headline)
                        .bold()
                    Text("Private by design")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ready for the Ride")
                        .font(.title)
                        .bold()
                    Text(locationObserver.isTracking ? "Recording active" : "Record first, review later on map.")
                        .font(.headline)
                }

                Spacer()

                ZStack {
                    Circle()
                        .fill(.white.opacity(0.2))
                        .frame(width: 54, height: 54)
                    Image(systemName: locationObserver.isTracking ? "dot.radiowaves.left.and.right" : "road.lanes")
                        .font(.title3)
                }
            }

            Text("\(trackpoints.count) points stored")
                .font(.caption)
                .foregroundStyle(.secondary)

            if locationObserver.isTracking == false {
                NavigationLink {
                    mapContent
                } label: {
                    Label("Show map", systemImage: "map")
                        .font(.headline)
                        .bold()
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .background(
                    LinearGradient(
                        colors: [ciGreenDark, ciGreenLight],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: .rect(cornerRadius: 14)
                )
            }
        }
        .padding(20)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.accentColor.opacity(0.16))
                .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private var appDisplayName: String {
        if let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
           displayName.isEmpty == false {
            return displayName
        }
        if let bundleName = Bundle.main.object(forInfoDictionaryKey: kCFBundleNameKey as String) as? String,
           bundleName.isEmpty == false {
            return bundleName
        }
        return "Motorbike Route"
    }

    private var iPhoneRecordButtonBackground: LinearGradient {
        let colors = locationObserver.isTracking
            ? [Color(red: 0.78, green: 0.24, blue: 0.14), Color(red: 0.93, green: 0.45, blue: 0.15)]
            : [Color(red: 0.70, green: 0.05, blue: 0.12), Color(red: 0.91, green: 0.18, blue: 0.17)]
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }

    private var ciGreenLight: Color {
        Color(red: 0.12, green: 0.63, blue: 0.36)
    }

    private var ciGreenDark: Color {
        Color(red: 0.07, green: 0.40, blue: 0.23)
    }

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

    private func exportTrackpoints(as format: RouteFileFormat) {
        // The whole route is written, stops included, so that exporting and
        // importing again reproduces the document rather than eroding it.
        let route = model.segmentedRoute
        switch format {
        case .csv:
            csvExportDocument = CSVDocument(initialText: route.csvRepresentation)
            showCSVExporter = true
        case .gpx:
            gpxExportDocument = GPXDocument(initialText: route.gpxRepresentation)
            showGPXExporter = true
        }
    }

    private func handleExportResult(_ result: Result<URL, Error>) {
        if case let .failure(error) = result {
            alertText = error.localizedDescription
            showAlert = true
        }
    }

    private func importTrackpoints(from filepath: URL) {
        Task {
            do {
                let route = try await SegmentedRoute(routeFilePath: filepath)
                // Leave the existing route untouched when a file yields nothing,
                // rather than silently replacing it with an empty track.
                guard !route.isEmpty else {
                    throw RouteFileError.noTrackpointsFound
                }
                clearAll()
                // Every parsed point is stored, including the ones the
                // segmentation kept out of the subtracks, so the document holds
                // the file as it was read.
                for point in route.allPointsInTimeOrder {
                    self.modelContext.insert(point.trackPoint)
                }
                try? self.modelContext.save()
                model.loadRoute(with: route)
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
        try? modelContext.save()
    }
}
