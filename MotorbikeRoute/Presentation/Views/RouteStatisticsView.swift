//
//  RouteStatisticsView.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 01.11.23.
//

import SwiftUI
import Charts

struct RouteStatisticsView: View {
    @ObservedObject var model: TrackedRouteModel
    @Binding var inspectorIsShowing: Bool
    @State var indicator: CGFloat = 0
//    @State private var currentplot: LineMark?

    var body: some View {
        //ScrollView(.horizontal, showsIndicators: true) {
            VStack(alignment: .leading) {
                Text("Speed:")
                    .font(.headline)
                if !model.isCalculating,
                   inspectorIsShowing {
                    Chart {
                        Plot() {
                            ForEach(model.currentTrackpoints) { point in
                                LineMark(x: .value("Period", point.trackPoint.timestamp), y: .value("Speed", point.speed))
                            }
                        }
                        .foregroundStyle(.green)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartScrollableAxes([.horizontal])
//                    .chartScrollPosition(x: $currentplot)
                    .chartYAxis(.visible)
                    .chartOverlay(alignment: .topLeading) { overlayView($0) }
                    //.frame(width: max(400, CGFloat(model.currentTrackpoints.count)))
                }
                Text("Height:")
                    .font(.headline)
                    .padding(.top, 20)
                if !model.isCalculating,
                   inspectorIsShowing {
                    Chart {
                        Plot {
                            ForEach(model.currentTrackpoints) { point in
                                LineMark(x: .value("Period", point.trackPoint.timestamp), y: .value("Height", point.trackPoint.altitude))
                            }
                        }
                        .foregroundStyle(.red)
                        .interpolationMethod(.catmullRom)
                    }
                     .chartScrollableAxes([.horizontal])
                    .chartYAxis(.visible)
                    .chartOverlay(alignment: .topLeading) { overlayView($0) }
                    //.frame(width: max(400, CGFloat(model.currentTrackpoints.count)))
                }
            }
            .padding()
       // }
    }

    @ViewBuilder func overlayView(_ chartProxy: ChartProxy) -> some View {
        ZStack(alignment: .topLeading) {
            let currentValue = model.direction == .leftToRight ? model.sliderValue : 1 - model.sliderValue
            let xPos = chartProxy.plotSize.width * currentValue
            Rectangle().fill(.gray).frame(width: 2)
                .offset(x: xPos)
        }
    }
}

#Preview {
    RouteStatisticsView(model: TrackedRouteModel(), inspectorIsShowing: .constant(true))
}
