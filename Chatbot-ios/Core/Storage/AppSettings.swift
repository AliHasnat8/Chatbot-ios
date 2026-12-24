//
//  AppSettings.swift
//  Lumi
//
//  Everything the user can change in Settings, persisted in UserDefaults and
//  observable, so a change shows up on every screen at once.
//  (Haptics on/off lives in `HapticManager`; the language lives in Localize-Swift.)
//

import Foundation
import Localize_Swift
import Observation
import SwiftUI

@Observable
final class AppSettings {

    static let shared = AppSettings()

    private enum Key {
        static let hasCompletedOnboarding = "settings.onboarding.completed"
        static let appearance = "settings.appearance"
        static let assistantName = "settings.assistant.name"
        static let autoReadReplies = "settings.voice.autoRead"
        static let voiceAutoListen = "settings.voice.autoListen"
        static let speechRate = "settings.voice.rate"
        static let voiceIdentifier = "settings.voice.identifier"
        static let useAppleIntelligence = "settings.ai.useAppleIntelligence"
    }

    @ObservationIgnored private let defaults: UserDefaults

    /// Set once the user finishes onboarding; later launches go straight to chat.
    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding) }
    }

    /// Light, dark or follow the system. Applied to the windows immediately.
    var appearance: AppAppearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Key.appearance)
            appearance.apply()
        }
    }

    /// What the user calls their assistant. Empty means the default name.
    var customAssistantName: String {
        didSet { defaults.set(customAssistantName, forKey: Key.assistantName) }
    }

    /// Read every new reply aloud in chat.
    var autoReadReplies: Bool {
        didSet { defaults.set(autoReadReplies, forKey: Key.autoReadReplies) }
    }

    /// In voice mode, start listening again after Lumi finishes speaking.
    var voiceAutoListen: Bool {
        didSet { defaults.set(voiceAutoListen, forKey: Key.voiceAutoListen) }
    }

    /// Speaking speed, 0 (slow) … 1 (fast); 0.5 is the system default.
    var speechRate: Double {
        didSet { defaults.set(speechRate, forKey: Key.speechRate) }
    }

    /// The chosen system voice, or nil for the best voice of the language.
    var voiceIdentifier: String? {
        didSet { defaults.set(voiceIdentifier, forKey: Key.voiceIdentifier) }
    }

    /// Answer with Apple Intelligence on the device when it is available.
    var useAppleIntelligence: Bool {
        didSet { defaults.set(useAppleIntelligence, forKey: Key.useAppleIntelligence) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        appearance = AppAppearance(rawValue: defaults.string(forKey: Key.appearance) ?? "") ?? .system
        // Renamed from "Lumi" to "Nexa" (2026-12-24): the old default name is not kept as a custom one.
        var savedName = defaults.string(forKey: Key.assistantName) ?? ""
        if savedName.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare("Lumi") == .orderedSame {
            savedName = ""
            defaults.removeObject(forKey: Key.assistantName)
        }
        customAssistantName = savedName
        autoReadReplies = defaults.object(forKey: Key.autoReadReplies) as? Bool ?? false
        voiceAutoListen = defaults.object(forKey: Key.voiceAutoListen) as? Bool ?? true
        speechRate = defaults.object(forKey: Key.speechRate) as? Double ?? 0.5
        voiceIdentifier = defaults.string(forKey: Key.voiceIdentifier)
        useAppleIntelligence = defaults.object(forKey: Key.useAppleIntelligence) as? Bool ?? true
    }

    /// The name shown in the header, greetings and voice mode.
    var assistantName: String {
        let trimmed = customAssistantName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "lumi.name".localized() : trimmed
    }
}
