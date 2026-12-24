//
//  Localization+SwiftUI.swift
//  Lumi
//
//  Wires `LocalizationManager` into the SwiftUI environment.
//

import Localize_Swift
import SwiftUI

extension EnvironmentValues {
    /// The active localization manager. Injected once by `RootView`, and again
    /// by each modal, which presents in a detached environment.
    @Entry var localization: LocalizationManager = .shared
}

extension View {

    /// Applies the app's language to a view tree.
    ///
    /// Sets three things at once:
    /// • `\.locale` so dates, numbers and plurals format correctly,
    /// • `\.layoutDirection` so RTL languages mirror the entire layout,
    /// • the manager itself, so descendants can read and change the language.
    func localized(with manager: LocalizationManager) -> some View {
        environment(manager)
            .environment(\.localization, manager)
            .environment(\.locale, manager.locale)
            .environment(\.layoutDirection, manager.layoutDirection)
    }

    /// Rebuilds the subtree whenever the language changes.
    ///
    /// Required, not optional, with Localize-Swift: `"key".localized()` reads
    /// `Bundle.main` and registers no SwiftUI dependency, so without this a
    /// language switch would change the stored value and leave every visible
    /// string stale until the screen happened to redraw for some other reason.
    ///
    /// `RootView` applies this *below* the router, so `AppRouter` — and with it
    /// the current flow and navigation stack — lives outside the rebuilt tree
    /// and survives. The user stays exactly where they were; only view-local
    /// state such as scroll offset and entrance-animation flags resets.
    func remountOnLanguageChange(_ manager: LocalizationManager) -> some View {
        id(manager.language)
    }
}

// MARK: - Explicit Language String Localization

extension String {
    /// Resolves a localized string for a specific language code (e.g. "en", "ar"),
    /// falling back to the English translation bundle and then Localize-Swift.
    func localized(forLanguage code: String?) -> String {
        let targetCode = code?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let sentinel = "\u{FFFF}"
        if !targetCode.isEmpty {
            // 1. Direct match in bundle (e.g. "ar.lproj", "en.lproj")
            if let path = Bundle.main.path(forResource: targetCode, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                let str = bundle.localizedString(forKey: self, value: sentinel, table: nil)
                if str != sentinel {
                    return str
                }
            }
            // 2. Prefix match (e.g. "zh" -> "zh-Hans" or "en-US" -> "en")
            let prefix = String(targetCode.prefix(2))
            if prefix != targetCode,
               let path = Bundle.main.path(forResource: prefix, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                let str = bundle.localizedString(forKey: self, value: sentinel, table: nil)
                if str != sentinel {
                    return str
                }
            }
        }

        // 3. Fallback to English bundle if target was not English
        if targetCode != "en",
           let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
           let bundle = Bundle(path: path) {
            let str = bundle.localizedString(forKey: self, value: sentinel, table: nil)
            if str != sentinel {
                return str
            }
        }

        // 4. Default Localize-Swift lookup
        return self.localized()
    }
}
