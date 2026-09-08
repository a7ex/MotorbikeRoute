//
//  GPXDocument.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 08.09.25.
//

import Foundation
import UniformTypeIdentifiers
import SwiftUI

/// Wrapper used by `fileExporter` to write a GPX document.
struct GPXDocument: FileDocument {

    static let readableContentTypes = [UTType.gpx]

    var text = ""

    init(initialText: String = "") {
        text = initialText
    }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents {
            text = String(decoding: data, as: UTF8.self)
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = Data(text.utf8)
        return FileWrapper(regularFileWithContents: data)
    }
}
