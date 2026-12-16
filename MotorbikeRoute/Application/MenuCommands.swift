//
//  MenuCommands.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 22.10.23.
//

import SwiftUI
import UniformTypeIdentifiers

struct MenuCommands: Commands {
    @FocusedValue(\.importAction) var importAction
    @FocusedValue(\.exportAction) var exportAction

    var body: some Commands {
#if os(macOS)
        CommandGroup(after: .newItem) {
            Divider()
            Button("Import route…") {
                let dialog = NSOpenPanel()
                dialog.title = "Choose a CSV or GPX file"
                dialog.showsResizeIndicator = true
                dialog.showsHiddenFiles = false
                dialog.allowsMultipleSelection = false
                dialog.canChooseDirectories = false
                dialog.allowedContentTypes = [.text, .gpx]

                if dialog.runModal() ==  NSApplication.ModalResponse.OK {
                    if let url = dialog.url {
                        importAction?(url)
                    }
                }
            }
            .keyboardShortcut("I")
            .disabled(importAction == nil)

            Button("Export as CSV…") {
                exportAction?(.csv)
            }
            .disabled(exportAction == nil)

            Button("Export as GPX…") {
                exportAction?(.gpx)
            }
            .disabled(exportAction == nil)
        }
#endif
    }
}
