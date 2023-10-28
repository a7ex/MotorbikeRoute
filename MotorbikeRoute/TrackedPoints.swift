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
    @ObservedObject var model: TrackedRouteModel

    @State private var showImporter = false
    @State private var showAlert = false
    @State private var alertText = "An error occurred"
    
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
            .alert(isPresented: $showAlert, content: {
                Alert(title: Text(alertText))
            })
    }

    private func scrollPosition(of trackPoint: ProcessedTrackPoint, in trackpoints: [ProcessedTrackPoint]) -> Int {
        return trackpoints.firstIndex(of: trackPoint) ?? 0
    }

    private func clearAll() {
//        for trackpoint in model.processedTrackPoints {
//            modelContext.delete(trackpoint.trackPoint)
//        }
    }
    
    private func exportTrackpoints() {
//        let exportString = model.processedTrackPoints.csvRepresentation
#if os(iOS)
//        let avActivityViewController = UIActivityViewController(activityItems: [exportString], applicationActivities: nil)
//        
//        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
//            scene.keyWindow?.rootViewController?.present(avActivityViewController, animated: true)
//        }
#endif
    }
    
    private func importTrackpoints(from filepath: URL) {
//        DispatchQueue(label: "background", qos: .background).async {
        Task {
            do {
                let points = try await [ProcessedTrackPoint](csvFilePath: filepath)
                for point in points {
                    self.modelContext.insert(point.trackPoint)
                }
            } catch {
                self.alertText = error.localizedDescription
                self.showAlert = true
            }
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
//            for index in offsets {
//                modelContext.delete(model.trackpoints[index])
//            }
        }
    }
}
