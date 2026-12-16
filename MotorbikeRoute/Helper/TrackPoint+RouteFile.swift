//
//  TrackPoint+RouteFile.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 08.09.25.
//

import Foundation

/// The file formats the app can read and write.
enum RouteFileFormat: CaseIterable {
    case csv, gpx

    var fileExtension: String {
        switch self {
        case .csv: return "csv"
        case .gpx: return "gpx"
        }
    }

    var defaultFilename: String {
        "Route.\(fileExtension)"
    }
}

extension SegmentedRoute {

    /// Reads a route from disk, picking the parser by file extension and
    /// falling back to sniffing the content for a GPX root element.
    ///
    /// - Parameter filepath: A security scoped URL, as delivered by
    /// `fileImporter` or an `NSOpenPanel`.
    init(routeFilePath filepath: URL) async throws {
        // A URL that is not security scoped — a plain file URL, or the one an
        // NSOpenPanel hands back — answers `false` here, while still being
        // perfectly readable. Only balance the call when it actually succeeded
        // and let the read itself report a genuine lack of access.
        let isSecurityScoped = filepath.startAccessingSecurityScopedResource()
        defer {
            if isSecurityScoped {
                filepath.stopAccessingSecurityScopedResource()
            }
        }
        let data: Data
        do {
            data = try Data(contentsOf: filepath)
        } catch {
            throw RouteFileError.readError(error)
        }
        switch Self.format(of: data, at: filepath) {
        case .gpx:
            self = await SegmentedRoute(gpxData: data)
        case .csv:
            self = await SegmentedRoute(csvString: String(decoding: data, as: UTF8.self))
        }
    }

    private static func format(of data: Data, at filepath: URL) -> RouteFileFormat {
        if filepath.pathExtension.lowercased() == RouteFileFormat.gpx.fileExtension {
            return .gpx
        }
        // Only the beginning of the file is inspected: it holds the XML prolog
        // and the root element, and the file itself may be very large. The
        // search runs on the bytes, so a multi-byte character cut in half at
        // the end of the window cannot break the detection.
        return data.prefix(1024).range(of: Data("<gpx".utf8)) == nil ? .csv : .gpx
    }
}
