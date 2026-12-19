//
//  Chatbot_iosApp.swift
//  Chatbot-ios
//
//  Created by Ali Hasnat on 12/19/26.
//

import SwiftUI
import CoreData

@main
struct Chatbot_iosApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
