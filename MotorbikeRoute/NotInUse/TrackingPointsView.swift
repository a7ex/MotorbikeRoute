//
//  TrackingPointsView.swift
//  RouteTracker
//
//  Created by Alex da Franca on 23.07.23.
//

import SwiftUI
import SwiftData

struct TrackingPointsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var trackPoints: [TrackPoint]
    
    @State private var showImporter = false
    @State private var showAlert = false
    @State private var alertText = "An error occurred"
    
    var body: some View {
            List {
                ForEach(trackPoints) { item in
                    NavigationLink {
                        Text("Item at \(item.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))")
                    } label: {
                        Text(item.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))
                    }
                }
                .onDelete(perform: deleteItems)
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

    private func clearAll() {
        for trackpoint in trackPoints {
            modelContext.delete(trackpoint)
        }
    }
    
    private func exportTrackpoints() {
        var exportString = ""
        for trackpoint in trackPoints {
            exportString += "\(dateFmt.string(from: trackpoint.timestamp))\t\(trackpoint.latitude)\t\(trackpoint.longitude)\t\(trackpoint.altitude)\n"
        }
#if os(iOS)
        let avActivityViewController = UIActivityViewController(activityItems: [exportString], applicationActivities: nil)
        
        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
            scene.keyWindow?.rootViewController?.present(avActivityViewController, animated: true)
        }
#endif
    }
    
    private func importTrackpoints(from filepath: URL) {
        
        defer { filepath.stopAccessingSecurityScopedResource() }
        if filepath.startAccessingSecurityScopedResource() {
            do {
                let text = try String(contentsOf: filepath)
                let lines = text.components(separatedBy: "\n")
                for line in lines {
                    readRecordFrom(csvLine: line)
                }
            } catch {
                alertText = "Error opening text file: \(error.localizedDescription)"
                showAlert = true
            }
        } else {
            alertText = "Denied access"
            showAlert = true
        }
    }
    
    private let dateFmt: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSS ZZZZ"
        return dateFormatter
    }()
    
    private func readRecordFrom(csvLine: String) {
        let fields = csvLine.components(separatedBy: "\t")
        guard fields.count == 4 else { return }
        guard let date = dateFmt.date(from: fields[0]) else { return }
        guard let latitude = Double(fields[1]) else { return }
        guard let longitude = Double(fields[2]) else { return }
        guard let altitude = Double(fields[3]) else { return }
        let trackingPoint = TrackPoint(timestamp: date, latitude: latitude, longitude: longitude, altitude: altitude)
        modelContext.insert(trackingPoint)
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(trackPoints[index])
            }
        }
    }
}

//#Preview {
//    TrackingPointsView()
//        .modelContainer(for: TrackPoint.self, inMemory: true)
//}
