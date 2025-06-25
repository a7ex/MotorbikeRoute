//
//  TrackPoint.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 27.08.23.
//

import Foundation
import SwiftData

@Model
final class TrackPoint: Sendable {
    var timestamp: Date
    var latitude: Double
    var longitude: Double
    var altitude: Double
    
    init(
        timestamp: Date,
        latitude: Double,
        longitude: Double,
        altitude: Double
    ) {
        self.timestamp = timestamp
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
    }
}
