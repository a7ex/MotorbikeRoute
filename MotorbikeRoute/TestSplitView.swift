//
//  TestSplitView.swift
//  MotorbikeRoute
//
//  Created by Alex da Franca on 27.10.23.
//

import SwiftUI

class TestModel: ObservableObject {
    @Published var links = "Links"
    @Published var mitte = "Mitte"
    @Published var rechts = "Rechts"
}

struct TestSplitView: View {
    @State private var colVisibilty = NavigationSplitViewVisibility.all
    @State private var preferredCol = NavigationSplitViewColumn.content

    @StateObject private var model = TestModel()

    var body: some View {
        NavigationSplitView(columnVisibility: $colVisibilty, preferredCompactColumn: $preferredCol) {
                Text(model.links)
        } content: {
                VStack {
                    Text(model.mitte)
                    Button {
                        model.links = "Neu"
                    } label: {
                        Text("Switch Links")
                    }
                }
        } detail: {
            Text(model.rechts)
        }
    }
}

#Preview {
    TestSplitView()
}
