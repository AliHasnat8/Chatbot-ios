//
//  AppLanguage.swift
//  Lumi
//
//  The set of interface languages the app knows about.
//
//  ── Adding a language is two steps ────────────────────────────────────────
//  1. Add a case here with its ISO 639-1 code as the raw value.
//  2. Add `Localization/<code>.lproj/Localizable.strings` with the same keys as
//     `en.lproj`, and add the code to the project's Localizations list.
//
//  Nothing else changes. `AppLanguage.installed` filters itself to the
//  languages that actually ship a `.lproj` in the bundle, so a case added
//  ahead of its translation simply will not appear in the picker.
//

import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable, Hashable, Sendable {

    case english = "en"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case japanese = "ja"
    case korean = "ko"
    case malay = "ms"
    case portuguese = "pt"
    case portuguesePortugal = "pt-PT"
    case portugueseBrazil = "pt-BR"
    case russian = "ru"
    case turkish = "tr"
    case arabic = "ar"
    case urdu = "ur"
    case chineseSimplified = "zh-Hans"
    case chineseTraditional = "zh-Hant"
    case thai = "th"
    case vietnamese = "vi"

    var id: String { rawValue }

    /// The language code used to locate `<code>.lproj` in the bundle.
    var code: String { rawValue }

    // MARK: - Fallbacks

    /// The development language. Always present, and the last resort for any
    /// key missing from another translation.
    static let fallback: AppLanguage = .english

    // MARK: - Naming

    /// The language's name written *in that language* — "Español", "العربية".
    ///
    /// A picker should always show endonyms: someone who cannot read the
    /// current interface language still needs to find their own.
    var endonym: String {
        let locale = Locale(identifier: rawValue)
        guard let name = locale.localizedString(forLanguageCode: rawValue) else {
            return englishName
        }
        // `capitalized(with:)` is a no-op for scripts without case, which is
        // exactly the behaviour wanted for Arabic and Urdu.
        return name.capitalized(with: locale)
    }

    /// The language's name in English, for logs and accessibility fallbacks.
    var englishName: String {
        Locale(identifier: "en").localizedString(forLanguageCode: rawValue)?.capitalized
            ?? rawValue.uppercased()
    }

    /// Decorative flag for the picker.
    ///
    /// Flags map to countries, not languages, so these are a deliberate
    /// simplification — the endonym is always the authoritative label.
    var flag: String {
        switch self {
        case .english: "🇺🇸"
        case .spanish: "🇪🇸"
        case .french: "🇫🇷"
        case .german: "🇩🇪"
        case .italian: "🇮🇹"
        case .japanese: "🇯🇵"
        case .korean: "🇰🇷"
        case .malay: "🇲🇾"
        case .portuguese, .portuguesePortugal: "🇵🇹"
        case .portugueseBrazil: "🇧🇷"
        case .russian: "🇷🇺"
        case .turkish: "🇹🇷"
        case .arabic: "🇸🇦"
        case .urdu: "🇵🇰"
        case .chineseSimplified: "🇨🇳"
        case .chineseTraditional: "🇹🇼"
        case .thai: "🇹🇭"
        case .vietnamese: "🇻🇳"
        }
    }

    // MARK: - Direction

    /// Whether the script runs right-to-left.
    var isRightToLeft: Bool {
        Locale.Language(identifier: rawValue).characterDirection == .rightToLeft
    }

    /// Layout direction to push into the SwiftUI environment.
    var layoutDirection: LayoutDirection {
        isRightToLeft ? .rightToLeft : .leftToRight
    }

    /// Locale used for date, number and plural formatting.
    var locale: Locale { Locale(identifier: rawValue) }

    // MARK: - Availability

    /// Languages that ship a translation in this build.
    ///
    /// Derived from the bundle rather than hard-coded, so the picker can never
    /// offer a language whose strings file was left out.
    static var installed: [AppLanguage] {
        let bundled = Set(Bundle.main.localizations)
        let available = allCases.filter { bundled.contains($0.code) }
        // `fallback` must always be selectable, even in a stripped build.
        return available.isEmpty ? [fallback] : available
    }

    // Note: there is deliberately no `systemPreferred` here. Localize-Swift's
    // `Localize.defaultLanguage()` already resolves the device's preferred
    // language against what the bundle ships, and having a second
    // implementation of that rule invites the two disagreeing.
}
