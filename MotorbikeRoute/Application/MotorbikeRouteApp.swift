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
}

extension UTType {
    static var itemDocument: UTType {
        UTType(importedAs: "com.farbflash.motorbikeroute")
    }
}
