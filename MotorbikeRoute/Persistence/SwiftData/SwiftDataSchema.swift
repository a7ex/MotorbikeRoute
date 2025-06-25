//
//  SwiftDataSchema.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 01.11.23.
//

import SwiftData

struct MotorbikeRouteMigrationPlan: SchemaMigrationPlan {
    static let schemas: [VersionedSchema.Type] = [
        MotorbikeRouteVersionedSchema.self,
    ]

    static let stages: [MigrationStage] = [
        // Stages of migration between VersionedSchema, if required.
    ]
}

struct MotorbikeRouteVersionedSchema: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static let models: [any PersistentModel.Type] = [
        TrackPoint.self
    ]
}
