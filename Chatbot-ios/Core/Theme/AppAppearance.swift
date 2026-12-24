//
//  AppAppearance.swift
//  Lumi
//
//  The user's light / dark choice.
//
//  Applied to the windows themselves (`overrideUserInterfaceStyle`) rather than
//  with `.preferredColorScheme`: that way sheets, alerts, keyboards, SceneKit
//  and asset colors all switch together, and going back to "System" works.
//

import SwiftUI
import UIKit

enum AppAppearance: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .system: "appearance.system"
        case .light: "appearance.light"
        case .dark: "appearance.dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.stars.fill"
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    /// Applies the style to every window of the app, with a cross-fade.
    func apply(animated: Bool = true) {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        for window in windows where window.overrideUserInterfaceStyle != interfaceStyle {
            if animated {
                UIView.transition(with: window, duration: 0.35, options: .transitionCrossDissolve) {
                    window.overrideUserInterfaceStyle = interfaceStyle
                }
            } else {
                window.overrideUserInterfaceStyle = interfaceStyle
            }
        }
    }
}
