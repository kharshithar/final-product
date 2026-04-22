//
//  Final_productApp.swift
//  Final product
//
//  Created by K.Harshitha Reddy on 22/4/2026.
//

import SwiftUI

@main
struct Final_productApp: App {

    @StateObject private var appModel = AppModel()

    var body: some Scene {

        WindowGroup {
            ContentView()
                .environmentObject(appModel)
        }

        ImmersiveSpace(id: "ImmersiveSpace") {
            ImmersiveView()
                .environmentObject(appModel)
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
    }
}
