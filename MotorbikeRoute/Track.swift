//
//  Track.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 27.10.23.
//

import Foundation
import SwiftData

@Model
final class Track {
    @Attribute(.unique) var begin: Date
    var title: String

    init(
        begin: Date,
        title: String? = nil
    ) {
        self.begin = begin
        self.title = title ?? begin.formatted(date: .abbreviated, time: .shortened)
    }
}
