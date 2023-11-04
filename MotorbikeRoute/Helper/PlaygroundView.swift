//
//  PlaygroundView.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 29.08.23.
//

import SwiftUI

struct PlaygroundView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .union(
                .rect
                    .inset(by: 20)
                    .rotation(Angle(degrees: 45))
                    .offset(CGSize(width: 20.0, height: 20.0))
            )
            .fill(.thickMaterial)
            .frame(width: 60, height: 60)
            .overlay {
                Text("12:45 Uhr\n160 km/h")
                    .font(.caption2)
            }
    }
}

#Preview {
    PlaygroundView()
}
