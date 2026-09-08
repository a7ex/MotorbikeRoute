//
//  TrackPoint+GPX.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 08.09.25.
//

import Foundation
import CoreLocation

// MARK: - Import / Export of the GPS Exchange Format (GPX)
//
// GPX comes in two schema revisions, 1.0 and 1.1, which differ only in their
// XML namespace. Since we read the file by element name and ignore namespaces,
// both revisions are parsed by the same code. We always *write* GPX 1.1.
//
// A GPX file may contain three different kinds of geo data:
//
// - `<trk>`/`<trkseg>`/`<trkpt>`: a recorded track. Points normally carry a
//   `<time>`, which is what this app is built around.
// - `<rte>`/`<rtept>`: a planned route (Komoot, Basecamp, kurviger…). These
//   usually have no timestamps at all and far fewer points.
// - `<wpt>`: standalone waypoints (points of interest).
//
// Tracks are preferred, routes are used when no track is present, and
// waypoints only when neither of the other two exists — many track files carry
// unrelated waypoints which would distort the recorded track.

// MARK: - Formatting helpers

enum GPXFormat {
    static let creator = "Motorbike Route"
    static let trackName = "Motorbike Route"

    /// Coordinates and elevations must use a dot as decimal separator,
    /// independently of the user's locale, hence `en_US_POSIX`.
    private static let posix = Locale(identifier: "en_US_POSIX")

    static func coordinate(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(7)).grouping(.never).locale(posix))
    }

    static func elevation(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2)).grouping(.never).locale(posix))
    }

    static func timestamp(_ date: Date) -> String {
        writingFormatter.string(from: date)
    }

    /// GPX timestamps are `xsd:dateTime`. Trackers write them with and without
    /// fractional seconds and with either `Z` or a numeric UTC offset, so both
    /// variants are tried when reading.
    static func date(from text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return fractionalReadingFormatter.date(from: trimmed) ?? readingFormatter.date(from: trimmed)
    }

    private static let writingFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()

    private static let fractionalReadingFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let readingFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

// MARK: - Parsing

/// One `<trkseg>`, `<rte>`, or the collection of all `<wpt>` elements of a file.
struct GPXSegment {
    var points: [GPXPoint]
}

/// A geo point as found in the file, before timestamps have been filled in.
struct GPXPoint {
    var latitude: Double
    var longitude: Double
    var altitude: Double
    var timestamp: Date?
}

/// Reads `<trk>`, `<rte>`, and `<wpt>` elements from a GPX 1.0 or 1.1 document.
///
/// Element names are matched without their namespace prefix, and unknown
/// elements — such as the Garmin `TrackPointExtension` — are skipped, so
/// vendor specific files parse as well.
final class GPXDocumentParser: NSObject, XMLParserDelegate {

    private var trackSegments = [GPXSegment]()
    private var routeSegments = [GPXSegment]()
    private var waypoints = [GPXPoint]()

    /// The segment currently being filled, if we are inside a `<trkseg>` or `<rte>`.
    private var currentSegment: GPXSegment?
    /// The point currently being filled, if we are inside a point element.
    private var currentPoint: GPXPoint?
    /// Text content of the element currently being read.
    private var currentText = ""
    /// The kind of point element we are inside, to know where to file it on close.
    private var currentPointElement: PointElement?
    /// `<time>` inside `<metadata>` describes the file, not a point.
    private var isInsideMetadata = false

    private enum PointElement: String {
        case trkpt, rtept, wpt
    }

    func parse(data: Data) -> [GPXSegment] {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.shouldProcessNamespaces = true
        guard parser.parse() else { return [] }

        // Prefer recorded tracks, then planned routes, then loose waypoints.
        let segments = trackSegments.isEmpty ? routeSegments : trackSegments
        if !segments.isEmpty {
            return segments.filter { !$0.points.isEmpty }
        }
        return waypoints.isEmpty ? [] : [GPXSegment(points: waypoints)]
    }

    // MARK: XMLParserDelegate

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes attributeDict: [String: String]
    ) {
        currentText = ""
        switch elementName {
        case "metadata":
            isInsideMetadata = true
        case "trkseg", "rte":
            currentSegment = GPXSegment(points: [])
        case PointElement.trkpt.rawValue, PointElement.rtept.rawValue, PointElement.wpt.rawValue:
            guard let latitude = Self.double(attributeDict["lat"]),
                  let longitude = Self.double(attributeDict["lon"]) else {
                return
            }
            currentPointElement = PointElement(rawValue: elementName)
            currentPoint = GPXPoint(
                latitude: latitude,
                longitude: longitude,
                altitude: 0,
                timestamp: nil
            )
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?
    ) {
        defer { currentText = "" }
        if let pointElement = PointElement(rawValue: elementName) {
            finishCurrentPoint(closing: pointElement)
            return
        }
        switch elementName {
        case "metadata":
            isInsideMetadata = false
        case "ele":
            applyElevation()
        case "time":
            applyTimestamp()
        case "trkseg":
            closeCurrentSegment(into: &trackSegments)
        case "rte":
            closeCurrentSegment(into: &routeSegments)
        default:
            break
        }
    }

    // MARK: Element handling

    private func applyElevation() {
        guard currentPoint != nil,
              let elevation = Self.double(currentText) else { return }
        currentPoint?.altitude = elevation
    }

    private func applyTimestamp() {
        guard !isInsideMetadata, currentPoint != nil else { return }
        currentPoint?.timestamp = GPXFormat.date(from: currentText)
    }

    private func finishCurrentPoint(closing pointElement: PointElement) {
        defer {
            currentPoint = nil
            currentPointElement = nil
        }
        guard let point = currentPoint,
              pointElement == currentPointElement else {
            return
        }
        switch pointElement {
        case .trkpt, .rtept:
            // A `<trkpt>` outside a `<trkseg>` is malformed, but tolerated by
            // opening an implicit segment for it.
            if currentSegment == nil {
                currentSegment = GPXSegment(points: [])
            }
            currentSegment?.points.append(point)
        case .wpt:
            waypoints.append(point)
        }
    }

    private func closeCurrentSegment(into segments: inout [GPXSegment]) {
        if let segment = currentSegment {
            segments.append(segment)
        }
        currentSegment = nil
    }

    /// Numbers in GPX always use a dot as decimal separator.
    private static func double(_ text: String?) -> Double? {
        guard let text else { return nil }
        return Double(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

// MARK: - Timestamps

extension Array where Element == GPXSegment {

    /// Assumed riding speed used to space out points that carry no timestamp.
    private static var nominalSpeed: Double { 50.0 / 3.6 } // 50 km/h in m/s

    /// Shortest and longest interval synthesized between two untimed points.
    ///
    /// The upper bound is the threshold above which `ProcessedTrackPoint`
    /// starts treating consecutive points as a stop and drops them. A planned
    /// route contains no stops by definition, so synthesized intervals stay at
    /// or below it and a sparsely sampled route is never torn apart. Densely
    /// sampled routes — the common case — stay below the cap anyway and so keep
    /// the nominal speed.
    private static var minimumInterval: TimeInterval { 1 }
    private static var maximumInterval: TimeInterval { 4 }

    /// Gap inserted between two segments, large enough for the processing to
    /// recognise them as separate subtracks.
    private static var segmentGap: TimeInterval { 120 }

    /// Flattens the segments into trackpoints, filling in timestamps where the
    /// file has none.
    ///
    /// Planned routes (`<rte>`) and some exported tracks contain no `<time>` at
    /// all, while the whole processing pipeline of this app is driven by time.
    /// For those points an interval is derived from the distance to the
    /// previous point at a nominal riding speed, which keeps the shape of the
    /// route intact — but note that any resulting duration or speed is
    /// synthetic, not recorded.
    func timedTrackPoints() -> [TrackPoint] {
        let base = firstRecordedTimestamp ?? Date(timeIntervalSince1970: 0)
        var cursor = base
        var trackpoints = [TrackPoint]()

        for (index, segment) in enumerated() {
            if index > 0 {
                cursor = cursor.addingTimeInterval(Self.segmentGap)
            }
            var previous: GPXPoint?
            for point in segment.points {
                let timestamp: Date
                if let recorded = point.timestamp {
                    timestamp = recorded
                } else {
                    timestamp = cursor.addingTimeInterval(Self.interval(from: previous, to: point))
                }
                trackpoints.append(
                    TrackPoint(
                        timestamp: timestamp,
                        latitude: point.latitude,
                        longitude: point.longitude,
                        altitude: point.altitude
                    )
                )
                cursor = timestamp
                previous = point
            }
        }
        return trackpoints
    }

    /// The earliest timestamp actually present in the file, used as the start
    /// for synthesized timestamps so that a partially timed file stays ordered.
    private var firstRecordedTimestamp: Date? {
        flatMap(\.points)
            .compactMap(\.timestamp)
            .min()
    }

    private static func interval(from previous: GPXPoint?, to point: GPXPoint) -> TimeInterval {
        guard let previous else { return minimumInterval }
        let distance = previous.distance(to: point)
        return Swift.min(Swift.max(distance / nominalSpeed, minimumInterval), maximumInterval)
    }
}

private extension GPXPoint {
    /// Distance in meters.
    func distance(to other: GPXPoint) -> Double {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}
