//
//  MotorbikeRouteApp.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 27.08.23.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

@main
struct MotorbikeRouteApp: App {
    var body: some Scene {
        DocumentGroup(editing: .itemDocument, migrationPlan: MotorbikeRouteMigrationPlan.self) {
             TrackedRoute()
        }
        #if os(macOS)
        .commands {
            MenuCommands()
        }
        #endif
    }
}

// key for active viewmodel
struct ActiveViewModelKey: FocusedValueKey {
    typealias Value = TrackedRouteModel
}

struct ImportActionKey: FocusedValueKey {
    typealias Value = (URL) -> Void
}

struct ExportActionKey: FocusedValueKey {
    typealias Value = (RouteFileFormat) -> Void
}

extension FocusedValues {
    var activeViewModel: TrackedRouteModel? {
        get {
            self[ActiveViewModelKey.self]
        }
        set {
            self[ActiveViewModelKey.self] = newValue
        }
    }
    var importAction: ((URL) -> Void)? {
        get {
            self[ImportActionKey.self]
        }
        set {
            self[ImportActionKey.self] = newValue
        }
    }
    var exportAction: ((RouteFileFormat) -> Void)? {
        get {
            self[ExportActionKey.self]
        }
        set {
            self[ExportActionKey.self] = newValue
        }
    }
}

extension UTType {
    static var itemDocument: UTType {
        UTType(importedAs: "com.farbflash.motorbikeroute")
    }

    /// The GPS Exchange Format. Apple declares no system type for it, so the
    /// app declares it as an imported type in its Info.plist. The
    /// `conformingTo:` fallback keeps this usable in contexts where the app is
    /// not registered with Launch Services, such as unit tests.
    static var gpx: UTType {
        UTType(importedAs: "com.topografix.gpx", conformingTo: .xml)
    }
}
