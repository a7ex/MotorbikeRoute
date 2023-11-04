import SwiftUI

struct TrackpointListView: View {
    @ObservedObject var model: TrackedRouteModel
    @Binding var inspectorIsShowing: Bool
    
    var body: some View {
        VStack {
            Text("Trackpoints")
            if inspectorIsShowing {
                List { 
                    ForEach(model.currentTrackpoints) { point in
                        Text(Formatters.date.string(from: point.trackPoint.timestamp))
                    }
                }
            }
                    }
            }
}
