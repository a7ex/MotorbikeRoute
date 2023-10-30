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
        .commands {
            MenuCommands()
        }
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

struct MotorbikeRouteMigrationPlan: SchemaMigrationPlan {
    static var schemas: [VersionedSchema.Type] = [
        MotorbikeRouteVersionedSchema.self,
    ]

    static var stages: [MigrationStage] = [
        // Stages of migration between VersionedSchema, if required.
    ]
}

struct MotorbikeRouteVersionedSchema: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] = [
        TrackPoint.self
    ]
}
