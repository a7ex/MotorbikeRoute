//
//  MenuCommands.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 22.10.23.
//

import SwiftUI

struct MenuCommands: Commands {
    @FocusedValue(\.importAction) var importAction

    var body: some Commands {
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
}
