//
//  TrackedPoints.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 30.08.23.
//

import SwiftUI
import SwiftData

struct TrackedPoints: View {
    let modelContext: ModelContext

    @Query(sort: [SortDescriptor(\TrackPoint.timestamp)])
    private var trackpoints: [TrackPoint]

    @ObservedObject var model: TrackedRouteModel

    @State private var showImporter = false
    @State private var showingExporter = false
    @State private var showAlert = false
    @State private var alertText = "An error occurred"
    @State private var exportDocument: CSVDocument?

    var body: some View {
        VStack {
            Text("Trackpoints: \(model.currentTrackpoints.count)")
            if let firstTimestamp = model.currentTrackpoints.first?.trackPoint.timestamp {
                Text("Start: \(firstTimestamp.formatted(date: .abbreviated, time: .standard))")
                    .font(.caption)
            }
            if let lastTimestamp = model.currentTrackpoints.last?.trackPoint.timestamp {
                Text("End: \(lastTimestamp.formatted(date: .abbreviated, time: .standard))")
                    .font(.caption)
            }
            ScrollViewReader { proxy in
                List(model.currentTrackpoints, id: \.self, selection: $model.currentTrackpoint) { item in
                    Text("\(item.trackPoint.timestamp.formatted(date: .omitted, time: .standard)) \(item.speed) km/h")
                        .id(item.id)
                    //                .onDelete(perform: deleteItems)
                }
                .onChange(of: model.currentTrackpoint) {
                    if let trackPoint = model.currentTrackpoint {
                        proxy.scrollTo(trackPoint.id)
                    }
                }
            }
        }
            .toolbar {
#if os(iOS)
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
#endif
                ToolbarItem {
                    Button(action: clearAll) {
                        Label("Clear all", systemImage: "minus.circle.fill")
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
                        Label("Import",
                              systemImage: "square.and.arrow.down")
                    }
                }
        }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.text]) { result in
                if case let .success(filepath) = result {
                    importTrackpoints(from: filepath)
                }
            }
            .fileExporter(isPresented: $showingExporter, document: exportDocument, contentType: .plainText) { result in
                switch result {
                case .success(let url):
                    print("Saved to \(url)")
                case .failure(let error):
                    print(error.localizedDescription)
                }
            }
            .alert(isPresented: $showAlert, content: {
                Alert(title: Text(alertText))
            })
    }

    private func scrollPosition(of trackPoint: ProcessedTrackPoint, in trackpoints: [ProcessedTrackPoint]) -> Int {
        return trackpoints.firstIndex(of: trackPoint) ?? 0
    }

    private func clearAll() {
        for trackpoint in trackpoints {
            modelContext.delete(trackpoint)
        }
    }
    
    private func exportTrackpoints() {
        let exportString = model.trackpointsByTrack.csvRepresentation
        exportDocument = CSVDocument(initialText: exportString)
        showingExporter = true
#if os(iOS)
//        let avActivityViewController = UIActivityViewController(activityItems: [exportString], applicationActivities: nil)
//        
//        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
//            scene.keyWindow?.rootViewController?.present(avActivityViewController, animated: true)
//        }
#endif
    }
    
    private func importTrackpoints(from filepath: URL) {
        Task {
            do {
                let tracks = try await [[ProcessedTrackPoint]](csvFilePath: filepath)
                for track in tracks {
                    for point in track {
                        self.modelContext.insert(point.trackPoint)
                    }
                }
            } catch {
                self.alertText = error.localizedDescription
                self.showAlert = true
            }
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(model.currentTrackpoints[index].trackPoint)
            }
        }
    }
}
