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

    @State private var chartScrollDrivenModelUpdate = false
    @State private var suppressNextChartScrollChange = false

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
                    centerMarkerOverlay(chartProxy)
                        .allowsHitTesting(false)
                }
            }
        }
        .padding()
        .onChange(of: model.currentTrackpoints) { _, _ in
            guard let trackRegionData = model.currentTrackRegionData else {
                return
            }
            visibleLength = max(1, min(10 * 60, trackRegionData.duration))

            let centeredDate = model.currentTrackpoint?.trackPoint.timestamp ?? trackRegionData.startTime
            let leadingDate = leadingDate(
                forCenteredDate: centeredDate,
                startTime: trackRegionData.startTime,
                endTime: trackRegionData.endTime
            )
            suppressNextChartScrollChange = true
            chartScrollPosition = leadingDate
        }
        .onChange(of: chartScrollPosition, { _, newValue in
            guard suppressNextChartScrollChange == false else {
                suppressNextChartScrollChange = false
                return
            }
            guard let trackRegionData = model.currentTrackRegionData else {
                return
            }
            chartScrollDrivenModelUpdate = true
            let previousTrackpointID = model.currentTrackpoint?.id
            let centeredDate = centeredDate(
                forLeadingDate: newValue,
                startTime: trackRegionData.startTime,
                endTime: trackRegionData.endTime
            )
            model.displayRoute(at: centeredDate)
            if model.currentTrackpoint?.id == previousTrackpointID {
                chartScrollDrivenModelUpdate = false
            }
        })
        .onAppear {
            guard let trackRegionData = model.currentTrackRegionData else {
                return
            }
            let initial = model.currentTrackpoint?.trackPoint.timestamp ?? trackRegionData.startTime
            let leadingDate = leadingDate(
                forCenteredDate: initial,
                startTime: trackRegionData.startTime,
                endTime: trackRegionData.endTime
            )
            suppressNextChartScrollChange = true
            chartScrollPosition = leadingDate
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
                      let trackRegionData = model.currentTrackRegionData else {
                    return
                }

                let startTime = trackRegionData.startTime
                let endTime = trackRegionData.endTime

                if chartScrollDrivenModelUpdate {
                    chartScrollDrivenModelUpdate = false
                } else {
                    let leadingDate = leadingDate(
                        forCenteredDate: timeStamp,
                        startTime: startTime,
                        endTime: endTime
                    )
                    if leadingDate != chartScrollPosition {
                        suppressNextChartScrollChange = true
                        chartScrollPosition = leadingDate
                    }
                }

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

    private func centeredDate(forLeadingDate leadingDate: Date, startTime: Date, endTime: Date) -> Date {
        let centeredDate = leadingDate.addingTimeInterval(visibleLength / 2)
        if centeredDate < startTime {
            return startTime
        }
        if centeredDate > endTime {
            return endTime
        }
        return centeredDate
    }

    private func leadingDate(forCenteredDate centeredDate: Date, startTime: Date, endTime: Date) -> Date {
        let proposedLeadingDate = centeredDate.addingTimeInterval(visibleLength / -2)
        let maxLeadingDate = endTime.addingTimeInterval(-visibleLength)
        if maxLeadingDate <= startTime {
            return startTime
        }
        if proposedLeadingDate < startTime {
            return startTime
        }
        if proposedLeadingDate > maxLeadingDate {
            return maxLeadingDate
        }
        return proposedLeadingDate
    }
}

#Preview {
    RouteStatisticsView(model: TrackedRouteModel(), inspectorIsShowing: .constant(true))
}
