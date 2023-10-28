//
//  TrackPoint+CSV.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 07.10.23.
//

import Foundation

extension Array where Element == ProcessedTrackPoint {
    var csvRepresentation: String {
        var exportString = ""
        for processedTrackpoint in self {
            let trackpoint = processedTrackpoint.trackPoint
            exportString += "\(trackpoint.timestamp)\t\(trackpoint.latitude)\t\(trackpoint.longitude)\t\(trackpoint.altitude)\n"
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
        let (points, _) = await ProcessedTrackPoint.processedTrackpoints(from: trackpoints, in: [Track]())

        let sortedDates = points.keys.sorted()
        var allTPs = [ProcessedTrackPoint]()
        for date in sortedDates {
            allTPs.append(contentsOf: points[date]!)
        }
        self = allTPs

//        self = points.reduce([ProcessedTrackPoint](), { partialResult, track in
//            return partialResult + track.value
//        })
    }

    private static let dateFmt: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss ZZZZ"
        return dateFormatter
    }()
    
    private static func readRecordFrom(csvLine: String) -> TrackPoint? {
        let fields = csvLine.components(separatedBy: "\t")
        guard fields.count == 4 else { return nil }
        guard let date = dateFmt.date(from: fields[0]) else { return nil }
        guard let latitude = Double(fields[1]) else { return nil }
        guard let longitude = Double(fields[2]) else { return nil }
        guard let altitude = Double(fields[3]) else { return nil }
        return TrackPoint(timestamp: date, latitude: latitude, longitude: longitude, altitude: altitude)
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
