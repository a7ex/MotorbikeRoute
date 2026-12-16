import Foundation
import Testing
@testable import MotorbikeRoute

struct CSVImportTests {
    @Test
    func csvStringInitRejectsWithoutFractionalSeconds() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let csv = makeCSV(
            start: start,
            count: 12,
            dateFormat: Self.secondsFormat
        )

        let parsed = await [[ProcessedTrackPoint]](csvString: csv)

        #expect(parsed.isEmpty)
    }

    @Test
    func csvStringInitParsesWithFractionalSeconds() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let csv = makeCSV(
            start: start,
            count: 12,
            dateFormat: Self.fractionalFormat
        )

        let parsed = await [[ProcessedTrackPoint]](csvString: csv)

        #expect(parsed.count == 1)
        let firstSegment = try #require(parsed.first)
        #expect(firstSegment.count == 12)
        #expect(firstSegment.first?.trackPoint.timestamp == start)
    }

    @Test
    func csvRepresentationRoundTripPreservesTrackpointCount() async {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let input = makeTrackpoints(start: start, count: 12)
        let processed = await ProcessedTrackPoint.processedTrackpoints(from: input)

        let csv = processed.csvRepresentation
        let parsed = await [[ProcessedTrackPoint]](csvString: csv)

        #expect(processed.flatMap(\.self).count == parsed.flatMap(\.self).count)
        #expect(processed.flatMap(\.self).first?.trackPoint.timestamp == parsed.flatMap(\.self).first?.trackPoint.timestamp)
        #expect(processed.flatMap(\.self).last?.trackPoint.timestamp == parsed.flatMap(\.self).last?.trackPoint.timestamp)
    }

    @Test
    func csvStringInitSkipsMalformedLinesAndParsesValidRows() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let validCSV = makeCSV(
            start: start,
            count: 12,
            dateFormat: Self.fractionalFormat
        )
        let malformed = "this is not a csv row"
        let invalidNumber = "\(start.formatted(Self.fractionalFormat))\tnot-a-number\t8.0\t100.0"
        let csv = ([malformed] + validCSV.components(separatedBy: "\n") + [invalidNumber]).joined(separator: "\n")

        let parsed = await [[ProcessedTrackPoint]](csvString: csv)

        #expect(parsed.count == 1)
        let firstSegment = try #require(parsed.first)
        #expect(firstSegment.count == 12)
    }

    @Test
    func csvStringInitReturnsEmptyForCompletelyInvalidContent() async {
        let csv = """
        invalid
        still invalid
        2023-08-11 17:13:08 +0000\t1\t2\t3
        """

        let parsed = await [[ProcessedTrackPoint]](csvString: csv)

        #expect(parsed.isEmpty)
    }

    @Test
    func csvRepresentationUsesSubsecondTimestampFormat() async throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let input = makeTrackpoints(start: start, count: 12)
        let processed = await ProcessedTrackPoint.processedTrackpoints(from: input)
        let csv = processed.csvRepresentation
        let firstLine = try #require(csv.components(separatedBy: "\n").first)

        let pattern = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{4} [+-]\d{4}\t/

        #expect(firstLine.contains(pattern))
    }

    private func makeCSV(start: Date, count: Int, dateFormat: Date.VerbatimFormatStyle) -> String {
        var lines = [String]()
        for idx in 0..<count {
            let date = start.addingTimeInterval(Double(idx))
            let latitude = 50.0 + (Double(idx) * 0.001)
            let longitude = 8.0 + (Double(idx) * 0.001)
            let altitude = 100.0 + Double(idx)
            lines.append("\(date.formatted(dateFormat))\t\(latitude)\t\(longitude)\t\(altitude)")
        }
        return lines.joined(separator: "\n")
    }

    private func makeTrackpoints(start: Date, count: Int) -> [TrackPoint] {
        (0..<count).map { idx in
            TrackPoint(
                timestamp: start.addingTimeInterval(Double(idx)),
                latitude: 50.0 + (Double(idx) * 0.001),
                longitude: 8.0 + (Double(idx) * 0.001),
                altitude: 100.0 + Double(idx)
            )
        }
    }

    private static let secondsFormat = Date.VerbatimFormatStyle(
        format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits) \(timeZone: .iso8601(.short))",
        locale: Locale(identifier: "en_US_POSIX"),
        timeZone: TimeZone(secondsFromGMT: 0)!,
        calendar: .current
    )

    private static let fractionalFormat = Date.VerbatimFormatStyle(
        format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits).\(secondFraction: .fractional(4)) \(timeZone: .iso8601(.short))",
        locale: Locale(identifier: "en_US_POSIX"),
        timeZone: TimeZone(secondsFromGMT: 0)!,
        calendar: .current
    )
}
