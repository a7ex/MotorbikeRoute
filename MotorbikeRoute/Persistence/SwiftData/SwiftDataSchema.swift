//
//  SwiftDataSchema.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 01.11.23.
//

import SwiftData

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
