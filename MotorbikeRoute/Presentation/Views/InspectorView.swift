import SwiftUI

struct InspectorView: View {
    @ObservedObject var model: TrackedRouteModel
    @Binding var inspectorIsShowing: Bool
    @State private var inspectorType = 0
    
    var body: some View {
        VStack {
            if inspectorIsShowing {
                Picker("Inspector type", selection: $inspectorType) {
                    Label("Points", systemImage: "list.bullet.clipboard")
                        .tag(0)
                    Label("Chart", systemImage: "chart.xyaxis.line")
                        .tag(1)
                }
                .pickerStyle(.segmented)
                switch inspectorType {
                case 1:
                    RouteStatisticsView(model: model, inspectorIsShowing: $inspectorIsShowing)
                default:
                    TrackpointListView(model: model)
                }
                
            }
        }
    }
}
