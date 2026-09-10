import Foundation
import Testing
@testable import MotorbikeRoute

struct GPXImportTests {

    // MARK: - Reading

    @Test
    func parsesGPX11TrackWithTimestamps() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let gpx = GPXFixtures.makeTrackGPX(namespace: GPXFixtures.namespace11, start: start, count: 12)

        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        #expect(parsed.count == 1)
        #expect(parsed.first?.count == 12)
        #expect(parsed.first?.first?.trackPoint.timestamp == start)
        #expect(parsed.first?.first?.trackPoint.altitude == 100)
    }

    @Test
    func parsesGPX10TrackWithTimestamps() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let gpx = GPXFixtures.makeTrackGPX(namespace: GPXFixtures.namespace10, start: start, count: 12)

        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        #expect(parsed.count == 1)
        #expect(parsed.first?.count == 12)
        #expect(parsed.first?.first?.trackPoint.timestamp == start)
    }

    @Test
    func parsesTimestampsWithoutFractionalSecondsAndWithUTCOffset() async {
        // 2023-11-14T22:13:20Z, written as a +02:00 local time.
        let expected = Date(timeIntervalSince1970: 1_700_000_000)
        let times = [
            "2023-11-15T00:13:20+02:00",
            "2023-11-14T22:13:21Z",
            "2023-11-14T22:13:22.500Z"
        ]
        let points = times.enumerated().map { index, time in
            """
                  <trkpt lat="\(50.0 + Double(index) * 0.001)" lon="\(8.0 + Double(index) * 0.001)">
                    <ele>100</ele><time>\(time)</time>
                  </trkpt>
            """
        }
        let gpx = GPXFixtures.wrapTrack(points: points.joined(separator: "\n"), namespace: GPXFixtures.namespace11)

        let segments = GPXDocumentParser().parse(data: Data(gpx.utf8))

        #expect(segments.count == 1)
        #expect(segments.first?.points.count == 3)
        #expect(segments.first?.points.first?.timestamp == expected)
        #expect(segments.first?.points.last?.timestamp == expected.addingTimeInterval(2.5))
    }

    @Test
    func ignoresMetadataTimeAndUnknownExtensions() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let body = """
              <trkpt lat="50.0" lon="8.0">
                <ele>100</ele>
                <time>\(GPXFixtures.iso(start))</time>
                <extensions>
                  <gpxtpx:TrackPointExtension xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">
                    <gpxtpx:hr>142</gpxtpx:hr>
                    <gpxtpx:atemp>21.0</gpxtpx:atemp>
                  </gpxtpx:TrackPointExtension>
                </extensions>
              </trkpt>
        """
        let gpx = GPXFixtures.wrapTrack(
            points: body,
            namespace: GPXFixtures.namespace11,
            metadataTime: "1999-01-01T00:00:00Z"
        )

        let segments = GPXDocumentParser().parse(data: Data(gpx.utf8))

        #expect(segments.first?.points.count == 1)
        #expect(segments.first?.points.first?.timestamp == start)
        #expect(segments.first?.points.first?.altitude == 100)
    }

    @Test
    func parsesPointsWithoutElevation() async {
        let gpx = GPXFixtures.wrapTrack(
            points: #"      <trkpt lat="50.0" lon="8.0"><time>2023-11-14T22:13:20Z</time></trkpt>"#,
            namespace: GPXFixtures.namespace11
        )

        let segments = GPXDocumentParser().parse(data: Data(gpx.utf8))

        #expect(segments.first?.points.first?.altitude == 0)
    }

    @Test
    func splitsTrackSegmentsIntoSeparateSubtracks() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        // Two segments, the second starting five minutes after the first ended.
        let first = GPXFixtures.trackPointElements(start: start, count: 12, latitudeOffset: 0)
        // The second segment resumes where the first ended, so the five minute
        // gap is a genuine pause rather than a jump across the map.
        let second = GPXFixtures.trackPointElements(
            start: start.addingTimeInterval(300),
            count: 12,
            latitudeOffset: 0.011,
            longitudeOffset: 0.011
        )
        let gpx = GPXFixtures.wrapTrack(
            points: [first, second].joined(separator: "\n    </trkseg>\n    <trkseg>\n"),
            namespace: GPXFixtures.namespace11
        )

        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        #expect(parsed.count == 2)
        #expect(parsed.first?.count == 12)
        #expect(parsed.last?.count == 12)
    }

    @Test
    func synthesizesTimestampsForRouteWithoutTimes() async {
        let gpx = GPXFixtures.makeRouteGPX(count: 12)

        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        #expect(parsed.count == 1)
        #expect(parsed.first?.count == 12)
        let timestamps = parsed.flatMap(\.self).map(\.trackPoint.timestamp)
        // Strictly increasing, so the route keeps the order of the file.
        #expect(zip(timestamps, timestamps.dropFirst()).allSatisfy { $0 < $1 })
        // No synthesized gap may exceed the subtrack split threshold.
        #expect(zip(timestamps, timestamps.dropFirst()).allSatisfy { $1.timeIntervalSince($0) <= 4 })
    }

    @Test
    func prefersTracksOverRoutesAndWaypoints() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let track = GPXFixtures.trackPointElements(start: start, count: 12, latitudeOffset: 0)
        let gpx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Test" xmlns="\(GPXFixtures.namespace11)">
          <wpt lat="10.0" lon="10.0"><name>Fuel stop</name></wpt>
          <rte>
            <rtept lat="20.0" lon="20.0"></rtept>
            <rtept lat="20.1" lon="20.1"></rtept>
          </rte>
          <trk>
            <trkseg>
        \(track)
            </trkseg>
          </trk>
        </gpx>
        """

        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        #expect(parsed.count == 1)
        #expect(parsed.first?.count == 12)
        // Neither the waypoint nor the route points leaked into the track.
        let latitudes = parsed.flatMap(\.self).map(\.trackPoint.latitude)
        #expect(latitudes.allSatisfy { $0 >= 50 && $0 < 51 })
    }

    @Test
    func fallsBackToWaypointsWhenNeitherTrackNorRouteExists() async {
        let waypoints = (0..<12).map { index in
            #"  <wpt lat="\#(50.0 + Double(index) * 0.001)" lon="\#(8.0 + Double(index) * 0.001)"><ele>100</ele></wpt>"#
        }
        let gpx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Test" xmlns="\(GPXFixtures.namespace11)">
        \(waypoints.joined(separator: "\n"))
        </gpx>
        """

        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        #expect(parsed.first?.count == 12)
    }

    @Test
    func returnsEmptyForMalformedXML() async {
        let parsed = await [[ProcessedTrackPoint]](gpxString: "<gpx><trk><trkseg>")

        #expect(parsed.isEmpty)
    }

    @Test
    func returnsEmptyForXMLWithoutGeoData() async {
        let parsed = await [[ProcessedTrackPoint]](gpxString: #"<?xml version="1.0"?><root><a>1</a></root>"#)

        #expect(parsed.isEmpty)
    }

    @Test
    func skipsPointsWithMissingOrInvalidCoordinates() async {
        let gpx = GPXFixtures.wrapTrack(
            points: """
                  <trkpt lat="50.0"><ele>100</ele></trkpt>
                  <trkpt lat="not-a-number" lon="8.0"><ele>100</ele></trkpt>
                  <trkpt lat="50.1" lon="8.1"><ele>100</ele></trkpt>
            """,
            namespace: GPXFixtures.namespace11
        )

        let segments = GPXDocumentParser().parse(data: Data(gpx.utf8))

        #expect(segments.first?.points.count == 1)
        #expect(segments.first?.points.first?.latitude == 50.1)
    }

    // MARK: - Writing

    @Test
    func gpxRepresentationRoundTripsTrackpoints() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let input = GPXFixtures.makeTrackpoints(start: start, count: 12)
        let processed = await ProcessedTrackPoint.processedTrackpoints(from: input)

        let gpx = processed.gpxRepresentation
        let parsed = await [[ProcessedTrackPoint]](gpxString: gpx)

        let original = processed.flatMap(\.self)
        let roundTripped = parsed.flatMap(\.self)
        #expect(original.count == roundTripped.count)
        for (lhs, rhs) in zip(original, roundTripped) {
            #expect(abs(lhs.trackPoint.latitude - rhs.trackPoint.latitude) < 0.0000001)
            #expect(abs(lhs.trackPoint.longitude - rhs.trackPoint.longitude) < 0.0000001)
            #expect(abs(lhs.trackPoint.altitude - rhs.trackPoint.altitude) < 0.01)
            // Written with millisecond resolution.
            #expect(abs(lhs.trackPoint.timestamp.timeIntervalSince(rhs.trackPoint.timestamp)) < 0.001)
        }
    }

    @Test
    func gpxRepresentationWritesOneSegmentPerSubtrack() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let firstTrack = GPXFixtures.makeTrackpoints(start: start, count: 12)
        // Standing still for ten minutes where the first track ended.
        let secondTrack = GPXFixtures.makeTrackpoints(
            start: start.addingTimeInterval(600),
            count: 12,
            latitudeOffset: 0.011,
            longitudeOffset: 0.011
        )
        let processed = await ProcessedTrackPoint.processedTrackpoints(from: firstTrack + secondTrack)
        #expect(processed.count == 2)

        let gpx = processed.gpxRepresentation

        #expect(gpx.components(separatedBy: "<trkseg>").count - 1 == 2)
        #expect(gpx.components(separatedBy: "</trkseg>").count - 1 == 2)
        #expect(gpx.components(separatedBy: "<trk>").count - 1 == 1)
    }

    @Test
    func gpxRepresentationIsWellFormedGPX11() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let processed = await ProcessedTrackPoint.processedTrackpoints(
            from: GPXFixtures.makeTrackpoints(start: start, count: 12)
        )

        let gpx = processed.gpxRepresentation

        #expect(gpx.hasPrefix(#"<?xml version="1.0" encoding="UTF-8"?>"#))
        #expect(gpx.contains(#"version="1.1""#))
        #expect(gpx.contains("http://www.topografix.com/GPX/1/1"))
        // The document parses back without error.
        #expect(XMLParser(data: Data(gpx.utf8)).parse())
    }

    @Test
    func gpxRepresentationUsesDotAsDecimalSeparator() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let processed = await ProcessedTrackPoint.processedTrackpoints(
            from: GPXFixtures.makeTrackpoints(start: start, count: 12)
        )

        let gpx = processed.gpxRepresentation

        #expect(gpx.contains(#"lat="50.0000000" lon="8.0000000""#))
        #expect(gpx.contains("<ele>100.00</ele>"))
        #expect(!gpx.contains(","))
    }

    // MARK: - Format detection

    @Test
    func routeFileFormatDefaultFilenames() {
        #expect(RouteFileFormat.csv.defaultFilename == "Route.csv")
        #expect(RouteFileFormat.gpx.defaultFilename == "Route.gpx")
    }

    @Test
    func routeFilePathReadsGPXAndCSVFromDisk() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let gpxURL = directory.appending(path: "Route.gpx")
        try Data(GPXFixtures.makeTrackGPX(namespace: GPXFixtures.namespace11, start: start, count: 12).utf8)
            .write(to: gpxURL)
        let fromGPX = try await SegmentedRoute(routeFilePath: gpxURL)
        #expect(fromGPX.subtracks.first?.count == 12)

        // A GPX document behind a misleading extension is detected by content.
        let disguisedURL = directory.appending(path: "Route.txt")
        try Data(GPXFixtures.makeTrackGPX(namespace: GPXFixtures.namespace11, start: start, count: 12).utf8)
            .write(to: disguisedURL)
        let fromDisguised = try await SegmentedRoute(routeFilePath: disguisedURL)
        #expect(fromDisguised.subtracks.first?.count == 12)

        let csvURL = directory.appending(path: "Route.csv")
        let processed = await ProcessedTrackPoint.processedTrackpoints(
            from: GPXFixtures.makeTrackpoints(start: start, count: 12)
        )
        try Data(processed.csvRepresentation.utf8).write(to: csvURL)
        let fromCSV = try await SegmentedRoute(routeFilePath: csvURL)
        #expect(fromCSV.subtracks.first?.count == 12)
    }
}

/// Builders for the GPX documents used by the tests.
private enum GPXFixtures {

    static let namespace10 = "http://www.topografix.com/GPX/1/0"
    static let namespace11 = "http://www.topografix.com/GPX/1/1"

    static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }

    static func trackPointElements(
        start: Date,
        count: Int,
        latitudeOffset: Double,
        longitudeOffset: Double = 0
    ) -> String {
        (0..<count).map { index in
            let latitude = 50.0 + latitudeOffset + (Double(index) * 0.001)
            let longitude = 8.0 + longitudeOffset + (Double(index) * 0.001)
            let altitude = 100.0 + Double(index)
            let time = iso(start.addingTimeInterval(Double(index)))
            return """
                  <trkpt lat="\(latitude)" lon="\(longitude)">
                    <ele>\(altitude)</ele>
                    <time>\(time)</time>
                  </trkpt>
            """
        }
        .joined(separator: "\n")
    }

    static func wrapTrack(points: String, namespace: String, metadataTime: String? = nil) -> String {
        let metadata = metadataTime.map { "  <metadata><time>\($0)</time></metadata>\n" } ?? ""
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Test" xmlns="\(namespace)">
        \(metadata)  <trk>
            <name>Test</name>
            <trkseg>
        \(points)
            </trkseg>
          </trk>
        </gpx>
        """
    }

    static func makeTrackGPX(namespace: String, start: Date, count: Int) -> String {
        wrapTrack(
            points: trackPointElements(start: start, count: count, latitudeOffset: 0),
            namespace: namespace
        )
    }

    static func makeRouteGPX(count: Int) -> String {
        let points = (0..<count).map { index in
            let latitude = 50.0 + (Double(index) * 0.001)
            let longitude = 8.0 + (Double(index) * 0.001)
            return #"    <rtept lat="\#(latitude)" lon="\#(longitude)"><name>Point \#(index)</name></rtept>"#
        }
        .joined(separator: "\n")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Test" xmlns="\(namespace11)">
          <rte>
            <name>Planned route</name>
        \(points)
          </rte>
        </gpx>
        """
    }

    static func makeTrackpoints(
        start: Date,
        count: Int,
        latitudeOffset: Double = 0,
        longitudeOffset: Double = 0
    ) -> [TrackPoint] {
        (0..<count).map { index in
            TrackPoint(
                timestamp: start.addingTimeInterval(Double(index)),
                latitude: 50.0 + latitudeOffset + (Double(index) * 0.001),
                longitude: 8.0 + longitudeOffset + (Double(index) * 0.001),
                altitude: 100.0 + Double(index)
            )
        }
    }
}
