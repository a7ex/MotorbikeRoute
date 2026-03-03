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
        .onChange(of: model.currentTrackpoints) { _, newTrackPoints in
            guard let firstItem = newTrackPoints.first?.trackPoint.timestamp,
                  let lastItem = newTrackPoints.last?.trackPoint.timestamp else {
                return
            }
            visibleLength = max(1, min(10 * 60, abs(firstItem.timeIntervalSince(lastItem))))

            let centeredDate = model.currentTrackpoint?.trackPoint.timestamp ?? firstItem
            let leadingDate = leadingDate(forCenteredDate: centeredDate, start: firstItem, end: lastItem)
            suppressNextChartScrollChange = true
            chartScrollPosition = leadingDate
        }
        .onChange(of: chartScrollPosition, { _, newValue in
            guard suppressNextChartScrollChange == false else {
                suppressNextChartScrollChange = false
                return
            }
            guard let firstItem = model.currentTrackpoints.first?.trackPoint.timestamp,
                  let lastItem = model.currentTrackpoints.last?.trackPoint.timestamp else {
                return
            }
            chartScrollDrivenModelUpdate = true
            let previousTrackpointID = model.currentTrackpoint?.id
            let centeredDate = centeredDate(forLeadingDate: newValue, start: firstItem, end: lastItem)
            model.displayRoute(at: centeredDate)
            if model.currentTrackpoint?.id == previousTrackpointID {
                chartScrollDrivenModelUpdate = false
            }
        })
        .onAppear {
            guard let firstItem = model.currentTrackpoints.first?.trackPoint.timestamp,
                  let lastItem = model.currentTrackpoints.last?.trackPoint.timestamp else {
                return
            }
            if let initial = model.currentTrackpoint?.trackPoint.timestamp ??
                model.currentTrackpoints.first?.trackPoint.timestamp {
                let leadingDate = leadingDate(forCenteredDate: initial, start: firstItem, end: lastItem)
                suppressNextChartScrollChange = true
                chartScrollPosition = leadingDate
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

                let startTime = min(firstItem, lastItem)
                let endTime = max(firstItem, lastItem)

                if chartScrollDrivenModelUpdate {
                    chartScrollDrivenModelUpdate = false
                } else {
                    let leadingDate = leadingDate(
                        forCenteredDate: timeStamp,
                        start: startTime,
                        end: endTime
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

    private func centeredDate(forLeadingDate leadingDate: Date, start: Date, end: Date) -> Date {
        let startTime = min(start, end)
        let endTime = max(start, end)
        let centeredDate = leadingDate.addingTimeInterval(visibleLength / 2)
        if centeredDate < startTime {
            return startTime
        }
        if centeredDate > endTime {
            return endTime
        }
        return centeredDate
    }

    private func leadingDate(forCenteredDate centeredDate: Date, start: Date, end: Date) -> Date {
        let startTime = min(start, end)
        let endTime = max(start, end)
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
