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

    @State private var chartScrollPosition: Date = .now
    @State private var centeredMarkerOverlayLeft = CGFloat(0)
    @State private var visibleLength: TimeInterval = 10 * 60

    var body: some View {
        VStack(alignment: .leading) {
            Text("Speed:")
                .font(.headline)
            if !model.isCalculating,
               inspectorIsShowing {
                Chart {
                    ForEach(model.currentTrackpoints) { point in
                        LineMark(x: .value("Period", point.trackPoint.timestamp), y: .value("Speed", point.speed))
                            .foregroundStyle(.green)
                            .interpolationMethod(.catmullRom)
                    }
                }
                .chartScrollableAxes(.horizontal)
                .chartXVisibleDomain(length: visibleLength)
                .chartScrollPosition(x: $chartScrollPosition)
                .chartYAxis(.visible)
                .chartOverlay(alignment: .topLeading) { chartProxy in
                    interactiveCenterOverlay(chartProxy)
                }
            }
            Text("Height:")
                .font(.headline)
                .padding(.top, 20)
            if !model.isCalculating,
               inspectorIsShowing {
                Chart {
                    ForEach(model.currentTrackpoints) { point in
                        LineMark(x: .value("Period", point.trackPoint.timestamp), y: .value("Height", point.trackPoint.altitude))
                            .foregroundStyle(.red)
                            .interpolationMethod(.catmullRom)
                    }
                }
                .chartScrollableAxes(.horizontal)
                .chartXVisibleDomain(length: visibleLength)
                .chartScrollPosition(x: $chartScrollPosition)
                .chartYAxis(.visible)
                .chartOverlay(alignment: .topLeading) { chartProxy in
                    interactiveCenterOverlay(chartProxy)
                        .allowsHitTesting(false)
                }
            }
        }
        .padding()
        .onChange(of: model.currentTrackpoints) { _, newTrackPoints in
            guard let firstItem = newTrackPoints.first?.trackPoint.timestamp,
                  let lastItem = newTrackPoints.last?.trackPoint.timestamp else {
                return
            }
            visibleLength = min(10 * 60, abs(firstItem.timeIntervalSince(lastItem)))
        }
        .onAppear {
            if let initial = model.currentTrackpoint?.trackPoint.timestamp ??
                model.currentTrackpoints.first?.trackPoint.timestamp {
                chartScrollPosition = initial
            }
        }
    }

    @ViewBuilder
    private func centerMarkerOverlay(_ chartProxy: ChartProxy) -> some View {
        Rectangle()
            .fill(.gray)
            .frame(width: 2, height: chartProxy.plotSize.height)
            .offset(x: centeredMarkerOverlayLeft)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func interactiveCenterOverlay(_ chartProxy: ChartProxy) -> some View {
        centerMarkerOverlay(chartProxy)
            .onChange(of: model.currentTrackpoint) { _, newTrackPoint in
                guard let timeStamp = newTrackPoint?.trackPoint.timestamp,
                      let firstItem = model.currentTrackpoints.first?.trackPoint.timestamp,
                      let lastItem = model.currentTrackpoints.last?.trackPoint.timestamp else {
                    return
                }
                chartScrollPosition = timeStamp.addingTimeInterval(visibleLength / -2)

                let startTime = min(firstItem, lastItem)
                let endTime = max(firstItem, lastItem)
                let centerH = chartProxy.position(forX: startTime.addingTimeInterval(visibleLength / 2)) ?? 0

                if timeStamp.timeIntervalSince(startTime) < visibleLength / 2 {
                    centeredMarkerOverlayLeft = chartProxy.position(forX: timeStamp) ?? 0
                } else if endTime.timeIntervalSince(timeStamp) < visibleLength / 2 {
                    let endH = chartProxy.position(forX: endTime) ?? 0
                    let rest = centerH - endH + (chartProxy.position(forX: timeStamp) ?? 0)
                    centeredMarkerOverlayLeft = centerH + rest
                } else {
                    centeredMarkerOverlayLeft = centerH
                }
            }
    }
}

#Preview {
    RouteStatisticsView(model: TrackedRouteModel(), inspectorIsShowing: .constant(true))
}
