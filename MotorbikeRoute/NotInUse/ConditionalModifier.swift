//
//  ConditionalModifier.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 02.11.23.
//

import SwiftUI

extension View {
    /// Applies the given transform if the given condition evaluates to `true`.
    ///
    /// Example:
    /// ```
    /// .if(isRegular) { view in
    ///            view
    ///              .inspector {
    ///              }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - condition: The condition to evaluate.
    ///   - transform: The transform to apply to the source `View`.
    /// - Returns: Either the original `View` or the modified `View` if the condition is `true`.
    @ViewBuilder func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}
