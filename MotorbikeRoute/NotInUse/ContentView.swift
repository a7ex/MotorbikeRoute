//
//  ContentView.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 27.08.23.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var trackPoints: [TrackPoint]

    var body: some View {
        NavigationSplitView {
            List {
                ForEach(trackPoints) { trackPoint in
                    NavigationLink {
                        Text("TrackPoint at \(trackPoint.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))")
                    } label: {
                        Text(trackPoint.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))
                    }
                }
                .onDelete(perform: deleteTrackpoints)
            }
            .toolbar {
#if os(iOS)
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
#endif
                ToolbarItem {
                    Button(action: addTrackpoint) {
                        Label("Add Trackpoint", systemImage: "plus")
                    }
                }
            }
        } detail: {
            Text("Select a trackpoint")
        }
    }

    private func addTrackpoint() {
        withAnimation {
            let newTrackPoint = TrackPoint(timestamp: Date(), latitude: 0, longitude: 0, altitude: 0)
            modelContext.insert(newTrackPoint)
        }
    }

    private func deleteTrackpoints(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(trackPoints[index])
            }
        }
    }
}

//#Preview {
//    ContentView()
//        .modelContainer(for: TrackPoint.self, inMemory: true)
//}
