//
//  TrackPoint+GPXExport.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 08.09.25.
//

import Foundation

// MARK: - Writing the GPS Exchange Format
//
// Always GPX 1.1. See `TrackPoint+GPX.swift` for the reading side and for what
// the format's variations are.

extension SegmentedRoute {
    /// Serializes the whole route into a GPX 1.1 document.
    ///
    /// Points excluded from the subtracks are written too, so that a route
    /// survives an import/export round trip unchanged. They form `<trkseg>`
    /// elements of their own, because a segment break is exactly what a stop
    /// is in GPX terms.
    var gpxRepresentation: String {
        segmentsInTimeOrder.gpxRepresentation
    }

    /// The route as consecutive runs of points, cut wherever a point's
    /// membership changes between a subtrack and the excluded set.
    var segmentsInTimeOrder: [[ProcessedTrackPoint]] {
        let excludedIDs = Set(excluded.map(\.id))
        var segments = [[ProcessedTrackPoint]]()
        var current = [ProcessedTrackPoint]()
        var currentIsExcluded: Bool?

        for point in allPointsInTimeOrder {
            let isExcluded = excludedIDs.contains(point.id)
            if isExcluded != currentIsExcluded, !current.isEmpty {
                segments.append(current)
                current = []
            }
            currentIsExcluded = isExcluded
            current.append(point)
        }
        if !current.isEmpty {
            segments.append(current)
        }
        return segments
    }
}

extension Array where Element == [ProcessedTrackPoint] {

    /// Serializes the tracks into a GPX 1.1 document.
    ///
    /// Every subtrack becomes its own `<trkseg>` inside a single `<trk>`, which
    /// mirrors the way the app splits a recording at longer stops.
    var gpxRepresentation: String {
        let firstTimestamp = first?.first?.trackPoint.timestamp ?? Date()
        var gpx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="\(GPXFormat.creator)" \
        xmlns="http://www.topografix.com/GPX/1/1" \
        xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" \
        xsi:schemaLocation="http://www.topografix.com/GPX/1/1 http://www.topografix.com/GPX/1/1/gpx.xsd">
          <metadata>
            <name>\(GPXFormat.trackName)</name>
            <time>\(GPXFormat.timestamp(firstTimestamp))</time>
          </metadata>
          <trk>
            <name>\(GPXFormat.trackName)</name>

        """
        for track in self {
            gpx += "    <trkseg>\n"
            for processedTrackpoint in track {
                let trackpoint = processedTrackpoint.trackPoint
                let latitude = GPXFormat.coordinate(trackpoint.latitude)
                let longitude = GPXFormat.coordinate(trackpoint.longitude)
                gpx += "      <trkpt lat=\"\(latitude)\" lon=\"\(longitude)\">"
                gpx += "<ele>\(GPXFormat.elevation(trackpoint.altitude))</ele>"
                gpx += "<time>\(GPXFormat.timestamp(trackpoint.timestamp))</time>"
                gpx += "</trkpt>\n"
            }
            gpx += "    </trkseg>\n"
        }
        gpx += """
          </trk>
        </gpx>

        """
        return gpx
    }

    /// Parses GPX from raw file data.
    ///
    /// `Data` is preferred over `String` here, because `XMLParser` honours the
    /// encoding declared in the XML prolog, which need not be UTF-8.
    init(gpxData data: Data) async {
        self = await SegmentedRoute(gpxData: data).subtracks
    }

    init(gpxString string: String) async {
        await self.init(gpxData: Data(string.utf8))
    }
}

extension SegmentedRoute {
    /// Parses GPX from raw file data.
    ///
    /// `Data` is preferred over `String` here, because `XMLParser` honours the
    /// encoding declared in the XML prolog, which need not be UTF-8.
    init(gpxData data: Data) async {
        let segments = GPXDocumentParser().parse(data: data)
        let trackpoints = segments.timedTrackPoints()
        self = await ProcessedTrackPoint.segmentedRoute(from: trackpoints)
    }

    init(gpxString string: String) async {
        await self.init(gpxData: Data(string.utf8))
    }
}
