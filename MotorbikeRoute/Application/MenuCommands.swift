//
//  MenuCommands.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 22.10.23.
//

import SwiftUI

struct MenuCommands: Commands {
    @Environment(\.modelContext) private var modelContext
    @FocusedValue(\.activeViewModel) var activeViewModel
    @FocusedValue(\.importAction) var importAction

    var body: some Commands {
        CommandMenu("Routes") {
            Button("Map \(activeViewModel?.numberOfTrackPoints ?? 0)") { print("You pressed sub menu.") }
                .keyboardShortcut("M")
            Button("List") { print("You pressed sub menu.") }
                .keyboardShortcut("L")
            //                Menu("Untermenu") {
            //                    Button("Ein Untermenu") { print("You pressed untermenu.") }
            //                        .keyboardShortcut("T")
            //                }
        }
#if os(macOS)
        CommandGroup(after: .newItem) {
            Divider()
            Button("Import csv…") {
                let dialog = NSOpenPanel()
                dialog.title = "Choose a file"
                dialog.showsResizeIndicator = true
                dialog.showsHiddenFiles = false
                dialog.allowsMultipleSelection = false
                dialog.canChooseDirectories = false

                if dialog.runModal() ==  NSApplication.ModalResponse.OK {
                    if let url = dialog.url {
                        importAction?(url)
                    }
                }
            }
            .keyboardShortcut("I")
        }
#endif
    }

    private static let dateFmt: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSS ZZZZ"
        return dateFormatter
    }()

    private func readRecordFrom(csvLine: String) -> TrackPoint? {
        let fields = csvLine.components(separatedBy: "\t")
        guard fields.count == 4 else { return nil }
        guard let date = Self.dateFmt.date(from: fields[0]) else { return nil }
        guard let latitude = Double(fields[1]) else { return nil }
        guard let longitude = Double(fields[2]) else { return nil }
        guard let altitude = Double(fields[3]) else { return nil }
        return TrackPoint(timestamp: date, latitude: latitude, longitude: longitude, altitude: altitude)
    }
}
