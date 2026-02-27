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
    
    init(csvFilePath filepath: URL) async throws {
        defer { filepath.stopAccessingSecurityScopedResource() }
        if filepath.startAccessingSecurityScopedResource() {
            do {
                let text = try String(contentsOf: filepath)
                await self.init(csvString: text)
            } catch {
                throw CSVParserError.readError(error)
            }
        } else {
            throw CSVParserError.accessDenied
        }
    }

    init(csvString data: String) async {
        let lines = data.components(separatedBy: "\n")
        let trackpoints = lines.compactMap(Self.readRecordFrom)
        self = await ProcessedTrackPoint.processedTrackpoints(from: trackpoints)
    }

    private static let dateFmt: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSS Z"
        return dateFormatter
    }()

    private static let fallBackDateFmt: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return dateFormatter
    }()

    private static func readRecordFrom(csvLine: String) -> TrackPoint? {
        let fields = csvLine.components(separatedBy: "\t")
        guard fields.count == 4 else { return nil }
        guard let date = getDate(from: fields[0]) else { return nil }
        guard let latitude = Double(fields[1]) else { return nil }
        guard let longitude = Double(fields[2]) else { return nil }
        guard let altitude = Double(fields[3]) else { return nil }
        return TrackPoint(timestamp: date, latitude: latitude, longitude: longitude, altitude: altitude)
    }

    private static func getDate(from dateString: String) -> Date? {
        return dateFmt.date(from: dateString) ?? fallBackDateFmt.date(from: dateString)
    }
}

enum CSVParserError: LocalizedError {
    case accessDenied
    case readError(Error)
    
    var errorDescription: String {
        switch self {
        case .accessDenied:
            return "Denied access"
        case .readError(let error):
            return "Error opening text file: \(error.localizedDescription)"
        }
    }
}
