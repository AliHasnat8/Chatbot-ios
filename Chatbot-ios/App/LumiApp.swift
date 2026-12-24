//
//  LumiApp.swift
//  Lumi
//
//  Entry point. Deliberately thin: everything of substance (dependencies,
//  navigation, appearance, lifecycle) belongs to `RootView`.
//

import SwiftUI

@main
struct LumiApp: App {

    @State private var services = AppServices()

    var body: some Scene {
        WindowGroup {
            RootView(services: services)
        }
    }
}
