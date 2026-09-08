//
//  TrackPoint+CSV.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 07.10.23.
//

import Foundation

extension Array where Element == [ProcessedTrackPoint] {
    var csvRepresentation: String {
        var exportString = ""
        for track in self {
            for processedTrackpoint in track {
                let trackpoint = processedTrackpoint.trackPoint
                exportString += "\(Self.dateFmt.string(from: trackpoint.timestamp))\t\(trackpoint.latitude)\t\(trackpoint.longitude)\t\(trackpoint.altitude)\n"
            }
        }
        return exportString
    }
    
    init(csvString data: String) async {
        self = await SegmentedRoute(csvString: data).subtracks
    }

    fileprivate static func trackpoints(fromCSV data: String) -> [TrackPoint] {
        data.components(separatedBy: "\n").compactMap(readRecordFrom)
    }

    private static let dateFmt: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSS Z"
        return dateFormatter
    }()

    fileprivate static func readRecordFrom(csvLine: String) -> TrackPoint? {
        let fields = csvLine.components(separatedBy: "\t")
        guard fields.count == 4 else { return nil }
        guard let date = dateFmt.date(from: fields[0]) else { return nil }
        guard let latitude = Double(fields[1]) else { return nil }
        guard let longitude = Double(fields[2]) else { return nil }
        guard let altitude = Double(fields[3]) else { return nil }
        return TrackPoint(timestamp: date, latitude: latitude, longitude: longitude, altitude: altitude)
    }
}

extension SegmentedRoute {
    /// Serializes the whole route, excluded points included, so that a route
    /// survives an import/export round trip unchanged. The column format is
    /// unchanged: the CSV is simply the complete point log, in recorded order.
    var csvRepresentation: String {
        [allPointsInTimeOrder].csvRepresentation
    }

    init(csvString data: String) async {
        let trackpoints = [[ProcessedTrackPoint]].trackpoints(fromCSV: data)
        self = await ProcessedTrackPoint.segmentedRoute(from: trackpoints)
    }
}

/// Errors raised while reading a route file, regardless of its format.
enum RouteFileError: LocalizedError {
    case readError(Error)
    case noTrackpointsFound

    var errorDescription: String {
        switch self {
        case .readError(let error):
            return "Error opening route file: \(error.localizedDescription)"
        case .noTrackpointsFound:
            return "No usable trackpoints were found in this file."
        }
    }
}
