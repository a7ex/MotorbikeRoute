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
//            List {
            ScrollViewReader { proxy in
                List(model.currentTrackpoints) { item in
                    //                ForEach(model.currentTrackpoints) { item in
                    //                    NavigationLink {
                    //                        Text("Item at \(item.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))")
                    //                    } label: {
                    Text(item.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))
//                        .id(scrollPosition(of: item, in: model.currentTrackpoints))
                    //                    }
                    //                }
                    //                .onDelete(perform: deleteItems)
                }
//                .onChange(of: model.currentTrackpoint) {
//                    if let trackPoint = model.currentTrackpoint {
//                        proxy.scrollTo(scrollPosition(of: trackPoint, in: model.currentTrackpoints))
//                    }
//                }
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

    private func scrollPosition(of trackPoint: TrackPoint, in trackpoints: [TrackPoint]) -> Int {
        return trackpoints.firstIndex(of: trackPoint) ?? 0
    }

    private func clearAll() {
        for trackpoint in model.trackpoints {
            modelContext.delete(trackpoint)
        }
    }
    
    private func exportTrackpoints() {
        let exportString = model.trackpoints.csvRepresentation
#if os(iOS)
        let avActivityViewController = UIActivityViewController(activityItems: [exportString], applicationActivities: nil)
        
        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
            scene.keyWindow?.rootViewController?.present(avActivityViewController, animated: true)
        }
#endif
    }
    
    private func importTrackpoints(from filepath: URL) {
        do {
            let points = try [TrackPoint](csvFilePath: filepath)
            for point in points {
                modelContext.insert(point)
            }
        } catch {
            alertText = error.localizedDescription
            showAlert = true
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(model.trackpoints[index])
            }
        }
    }
}
