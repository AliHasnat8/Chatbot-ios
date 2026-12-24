//
//  AppLog.swift
//  Lumi
//
//  Structured logging through the unified logging system.
//
//  Interpolated values default to `private` and redact in release builds.
//  Never log message text, tokens, signatures or keys: only codes and counts.
//

import Foundation
import OSLog

enum AppLog {

    private static let subsystem = Bundle.main.bundleIdentifier ?? "sg.chatbot.ios"

    static let localization = Logger(subsystem: subsystem, category: "Localization")
    static let haptics = Logger(subsystem: subsystem, category: "Haptics")
    static let storage = Logger(subsystem: subsystem, category: "Storage")
    static let chat = Logger(subsystem: subsystem, category: "Chat")
    static let purchases = Logger(subsystem: subsystem, category: "Purchases")
    static let speech = Logger(subsystem: subsystem, category: "Speech")
    static let character = Logger(subsystem: subsystem, category: "Character")
    static let navigation = Logger(subsystem: subsystem, category: "Navigation")
}
