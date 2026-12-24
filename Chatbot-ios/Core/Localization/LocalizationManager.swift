//
//  LocalizationManager.swift
//  Lumi
//
//  SwiftUI bridge over Localize-Swift.
//
//  ── Division of responsibility ────────────────────────────────────────────
//  Localize-Swift owns string lookup and the stored language. Call sites use
//  its `"key".localized()` directly; nothing here wraps or replaces that.
//
//  This type owns the three things Localize-Swift does not do, because it was
//  written for UIKit in 2015 and pre-dates SwiftUI:
//
//    1. Refresh. `"key".localized()` reads `Bundle.main` and touches no
//       observable, so SwiftUI has no dependency to invalidate. `language` here
//       is `@Observable`, and `RootView` keys the view tree off it — see
//       `remountOnLanguageChange`.
//    2. Direction. RTL languages need `layoutDirection` mirrored app-wide.
//    3. Formatting. `locale` drives dates, numbers and plurals.
//
//  It also mirrors Localize-Swift's `LCLLanguageChangeNotification`, so the
//  language staying correct does not depend on every caller going through this
//  type — a direct `Localize.setCurrentLanguage(_:)` anywhere still syncs.
//

import Foundation
import Localize_Swift
import Observation
import OSLog
import SwiftUI
import UIKit

@Observable
final class LocalizationManager {

    /// App-lifetime singleton. Never deallocated, so the notification observer
    /// registered in `init` deliberately has no matching removal.
    static let shared = LocalizationManager()

    // MARK: - State

    /// The active interface language.
    ///
    /// This is the observable SwiftUI keys off. It mirrors
    /// `Localize.currentLanguage()` rather than being a second source of truth.
    private(set) var language: AppLanguage

    // MARK: - Derived

    /// Languages offered in the picker — those that ship a `.lproj`.
    var availableLanguages: [AppLanguage] { AppLanguage.installed }

    /// Whether showing a language picker makes sense at all in this build.
    var isMultilingual: Bool { availableLanguages.count > 1 }

    var layoutDirection: LayoutDirection { language.layoutDirection }
    var locale: Locale { language.locale }
    var isRightToLeft: Bool { language.isRightToLeft }

    // MARK: - Init

    init() {
        // Localize-Swift already validates its stored value against the
        // languages actually present in the bundle and falls back to the
        // development language, so a translation dropped in a later release
        // cannot strand someone on a language that no longer ships.
        language = AppLanguage(rawValue: Localize.currentLanguage()) ?? .fallback
        observeExternalLanguageChanges()
    }

    // MARK: - Switching

    /// Changes the interface language.
    ///
    /// - Parameters:
    ///   - language: The language to switch to.
    ///   - animation: Curve for the cross-fade; pass `nil` to change instantly.
    func setLanguage(_ language: AppLanguage, animation: Animation? = AppAnimation.standard) {
        guard language != self.language else { return }

        // Localize-Swift is the source of truth: it persists the choice and
        // posts the change notification. We only reflect the result.
        UserDefaults.standard.set(language.code, forKey: "LCLCurrentLanguageKey")
        UserDefaults.standard.synchronize()
        Localize.setCurrentLanguage(language.code)

        let apply = { self.syncFromLocalizeSwift() }
        if let animation {
            withAnimation(animation, apply)
        } else {
            apply()
        }

        announceChange(to: language)
    }

    /// Changes the interface language using a language code string.
    func setLanguage(code: String, animation: Animation? = AppAnimation.standard) {
        UserDefaults.standard.set(code, forKey: "LCLCurrentLanguageKey")
        UserDefaults.standard.synchronize()
        Localize.setCurrentLanguage(code)

        let apply = { self.syncFromLocalizeSwift() }
        if let animation {
            withAnimation(animation, apply)
        } else {
            apply()
        }

        if let appLang = AppLanguage(rawValue: code) {
            announceChange(to: appLang)
        }
    }

    /// Clears the stored choice and follows the device language again.
    func resetToSystemLanguage() {
        Localize.resetCurrentLanguageToDefault()
        withAnimation(AppAnimation.standard) { syncFromLocalizeSwift() }
        announceChange(to: language)
    }

    // MARK: - Mirroring

    /// Pulls the current value out of Localize-Swift into the observable.
    private func syncFromLocalizeSwift() {
        let code = Localize.currentLanguage()
        let resolved = AppLanguage(rawValue: code) ??
                       AppLanguage(rawValue: String(code.prefix(2))) ??
                       .fallback
        guard resolved != language else { return }
        language = resolved
    }

    /// Keeps `language` correct even when something calls Localize-Swift
    /// directly instead of going through `setLanguage(_:)`.
    private func observeExternalLanguageChanges() {
        NotificationCenter.default.addObserver(
            forName: Notification.Name(LCLLanguageChangeNotification),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncFromLocalizeSwift()
            }
        }
    }

    // MARK: - Accessibility

    private func announceChange(to language: AppLanguage) {
        HapticManager.shared.play(.languageChanged)
        AppLog.localization.info(
            "Interface language changed to \(language.code, privacy: .public)"
        )
        // VoiceOver needs telling that the interface reloaded underneath it.
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        UIAccessibility.post(notification: .announcement, argument: language.endonym)
    }
}
