import SwiftUI

struct TrackpointListView: View {
    @ObservedObject var model: TrackedRouteModel
    @Binding var inspectorIsShowing: Bool
    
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
                    Text("\(Formatters.time.string(from: item.trackPoint.timestamp)) \(item.speed) km/h")
                        .id(item.id)
//                        .onSubmit() {
//                            model.updateSliderPosition()
//                        }
//                        .onTapGesture(perform: {
//                            model.updateSliderPosition()
//                        })
                }
                .onChange(of: model.currentTrackpoint) {
                    if let trackPoint = model.currentTrackpoint {
                        proxy.scrollTo(trackPoint.id)
                    }
                }
            }
        }
//        .toolbar {
//            ToolbarItem { 
//                EditButton()
//            }
//        }
    }
}
