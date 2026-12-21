//
//  TrackedRouteMapView.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.10.23.
//

import SwiftUI
import MapKit

struct TrackedRouteMapView: View {
    @EnvironmentObject var model: TrackedRouteModel

    @State private var position: MapCameraPosition = .automatic
    @State private var photoProvider = PhotoTimelineProvider()

    private let speedScaleMax = 200.0
    private let metricLabelMinWidth: CGFloat = 110
    private let metricGaugeHeight: CGFloat = 8
    private let altitudeGaugeWidth: CGFloat = 8
    private let altitudeGaugeHeight: CGFloat = 92

    private var currentSpeed: Int {
        model.currentTrackpoint?.speed ?? 0
    }

    private var currentAltitude: Int {
        Int((model.currentTrackpoint?.trackPoint.altitude ?? 0).rounded())
    }

    private var currentSpeedRatio: CGFloat {
        let ratio = Double(currentSpeed) / speedScaleMax
        return CGFloat(min(max(ratio, 0), 1))
    }

    private var currentAltitudeRatio: CGFloat {
        let lower = model.currentSectionAltitudeRange.lowerBound
        let upper = model.currentSectionAltitudeRange.upperBound
        let span = upper - lower
        guard span > 0 else { return 0 }
        let ratio = (Double(currentAltitude) - lower) / span
        return CGFloat(min(max(ratio, 0), 1))
    }

    private var speedAndAltitudeLabel: String {
        "\(currentSpeed) km/h - \(currentAltitude) m"
    }

    private var iPhoneSectionMenuTitle: String {
        guard let currentSubTrack = model.currentSubTrack else {
            return "Entire track"
        }
        return currentSubTrack.begin.formatted(date: .numeric, time: .omitted)
    }

    private var mapStyle: MapStyle {
        switch model.mapMode {
        case .standard:
            return .standard(elevation: .realistic)
        case .hybrid:
            return .hybrid(elevation: .realistic)
        }
    }

    var body: some View {
        Map(position: $position) {
            if model.coords.count > 4 {
                MapPolyline(coordinates: model.coords)
                    .stroke(.blue, lineWidth: 6)

                if let currentCoordinate = model.currentCoordinate {
                    Marker(
                        model.markerText,
                        image: model.direction == .rightToLeft ? "motorbikeRTL": "motorbikeLTR",
                        coordinate: currentCoordinate
                    )
                }
                if model.currentSubTrack == nil {
                    ForEach(model.subTracks) { subTrack in
                        Marker(subTrack.title, coordinate: subTrack.startCoordinate)
                    }
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            VStack(alignment: .trailing, spacing: 8) {
                verticalValueBar(
                    ratio: currentAltitudeRatio,
                    colors: [.cyan, .blue, .indigo],
                    width: altitudeGaugeWidth,
                    height: altitudeGaugeHeight
                )

                horizontalValueBar(
                    ratio: currentSpeedRatio,
                    colors: [.red, .orange, .yellow, .green],
                    width: metricLabelMinWidth,
                    height: metricGaugeHeight,
                    fillFromTrailing: true
                )

                HStack(spacing: 8) {
#if os(iOS)
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Menu {
                            Button {
                                model.currentSubTrack = nil
                            } label: {
                                if model.currentSubTrack == nil {
                                    Label("Entire track", systemImage: "checkmark")
                                } else {
                                    Text("Entire track")
                                }
                            }
                            ForEach(model.subTracks) { subtrack in
                                Button {
                                    model.currentSubTrack = subtrack
                                } label: {
                                    if model.currentSubTrack?.title == subtrack.title {
                                        Label(subtrack.title, systemImage: "checkmark")
                                    } else {
                                        Text(subtrack.title)
                                    }
                                }
                            }
                        } label: {
                            Label(iPhoneSectionMenuTitle, systemImage: "calendar")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                    }
#endif
                    Text(speedAndAltitudeLabel)
                        .font(.footnote.monospacedDigit())
                        .frame(minWidth: metricLabelMinWidth, alignment: .trailing)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                }
            }
            .padding(.trailing, 8)
#if os(iOS)
            .padding(.bottom, UIDevice.current.userInterfaceIdiom == .phone ? 4 : 80)
#else
            .padding(.bottom, 80)
#endif
        }
        .overlay(alignment: .topLeading) {
            photoThumbnailOverlay
        }
        .mapStyle(mapStyle) // standard, hybrid or imagery
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                VStack {
                    Text(model.infoText)
                        .padding(.top, 4)
                    HStack {
                        Button(action: {
                            model.toggleAnimation()
                        }, label: {
                            Image(systemName: model.isPlayingAnimation ? "pause.fill": "play.fill")
                        })
                        .labelsHidden()
                        .padding([.leading, .bottom], 8)
                        Slider(value: $model.sliderValue)
                            .padding([.leading, .bottom], 8)
                            .padding(.trailing, 40)
                    }
                    .disabled(model.isCalculating)

                }
                Spacer()
            }
            .background(.thinMaterial)
        }
        .onMapCameraChange { context in
            model.recalculateRegion(for: context.region)
        }
        .onChange(of: model.currentSubTrack) { _, _ in
            position = .automatic
        }
        .onChange(of: model.mapFitRequestToken) { _, _ in
            position = .automatic
        }
        .mapControls {
            MapUserLocationButton()
            MapPitchToggle()
            MapCompass()
            MapScaleView()
        }
        .task {
            loadPhotosForCurrentSection()
        }
        .onChange(of: model.subTracks) { _, _ in
            loadPhotosForCurrentSection()
        }
        .onChange(of: model.currentSubTrack) { _, _ in
            loadPhotosForCurrentSection()
        }
        .onChange(of: model.currentTrackpoint) { _, newValue in
            photoProvider.updateForDate(newValue?.trackPoint.timestamp)
        }
    }

    private func loadPhotosForCurrentSection() {
        if let sub = model.currentSubTrack {
            photoProvider.loadAssets(from: sub.begin, to: sub.end)
        } else {
            guard let first = model.subTracks.first?.begin,
                  let last = model.subTracks.last?.end else { return }
            photoProvider.loadAssets(from: first, to: last)
        }
    }

    @ViewBuilder
    private var photoThumbnailOverlay: some View {
        if let thumbnail = photoProvider.currentThumbnail {
            platformImage(thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(.rect(cornerRadius: 8))
                .shadow(radius: 4)
                .padding()
        }
    }

    private func platformImage(_ image: PlatformImage) -> Image {
        #if canImport(UIKit)
        Image(uiImage: image)
        #else
        Image(nsImage: image)
        #endif
    }

    @ViewBuilder
    private func horizontalValueBar(
        ratio: CGFloat,
        colors: [Color],
        width: CGFloat,
        height: CGFloat,
        fillFromTrailing: Bool = false
    ) -> some View {
        ZStack(alignment: fillFromTrailing ? .trailing : .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(.black.opacity(0.22))
                .frame(width: width, height: height)

            LinearGradient(
                colors: colors,
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: width, height: height)
            .mask(
                HStack(spacing: 0) {
                    if fillFromTrailing {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 2)
                            .frame(
                                width: max(3, width * ratio),
                                height: height
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 2)
                            .frame(
                                width: max(3, width * ratio),
                                height: height
                            )
                        Spacer(minLength: 0)
                    }
                }
            )
        }
    }

    @ViewBuilder
    private func verticalValueBar(ratio: CGFloat, colors: [Color], width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 2)
                .fill(.black.opacity(0.22))
                .frame(width: width, height: height)

            LinearGradient(
                colors: colors,
                startPoint: .bottom,
                endPoint: .top
            )
            .frame(width: width, height: height)
            .mask(
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 2)
                        .frame(
                            width: width,
                            height: max(3, height * ratio)
                        )
                }
            )
        }
    }
}

#Preview {
    TrackedRouteMapView()
        .environmentObject(TrackedRouteModel())
}
