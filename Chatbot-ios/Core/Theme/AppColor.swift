//
//  AppColor.swift
//  Lumi
//
//  Every color in the app, by role.
//
//  ── The rule ──────────────────────────────────────────────────────────────
//  Colors live only in `Assets.xcassets/Colors` (each with a light and a dark
//  appearance). Code never writes a color value: no hex, no RGB, no
//  `.white` / `.black`. It asks for a role here, and the role reads the named
//  asset through the symbols Xcode generates (`Color(.brandPrimary)`), so a
//  missing or misspelled asset is a compile error, not a blank screen.
//
//  The palette is a calm, neutral "chat assistant" scheme: white and near-black
//  surfaces, black (light) or white (dark) primary buttons, grey user bubbles,
//  and colour only where it means something (Premium, status, suggestions, the
//  voice orb, Lumi).
//

import SwiftUI
import UIKit

enum AppColor {

    // MARK: - Backgrounds & surfaces

    /// The main screen background (chat, ideas, goals).
    static let background = Color(.backgroundPrimary)
    /// Background of grouped screens (settings).
    static let backgroundGrouped = Color(.backgroundGrouped)
    /// The sidebar.
    static let sidebar = Color(.surfaceSidebar)
    /// Cards and grouped rows.
    static let surface = Color(.surfaceCard)
    /// Chips, typing bubble, quiet fills.
    static let surfaceMuted = Color(.surfaceMuted)
    /// The composer, search fields, secondary buttons.
    static let surfaceRaised = Color(.surfaceRaised)
    /// The user's message bubbles.
    static let bubbleUser = Color(.bubbleUser)
    /// Code blocks inside answers.
    static let codeBackground = Color(.codeBackground)
    /// The "Ask anything" box.
    static let composer = Color(.composerBackground)
    /// The launch screen: plain white, or black in dark mode (matches the system launch screen).
    static let splash = Color(.splashBackground)

    // MARK: - Text

    static let textPrimary = Color(.textPrimary)
    static let textSecondary = Color(.textSecondary)
    static let textTertiary = Color(.textTertiary)
    /// Text and icons placed on the primary button colour.
    static let textOnBrand = Color(.textOnBrand)
    /// Text and icons on the purple Premium gradient (white in light and dark).
    static let textOnPremium = Color(.textOnPremium)

    // MARK: - Primary

    /// Primary buttons and strong accents: black in light mode, white in dark mode.
    static let brand = Color(.brandPrimary)
    static let brandSecondary = Color(.brandSecondary)
    /// Selected rows, hover fills.
    static let brandSoft = Color(.brandSoft)

    // MARK: - Status

    static let success = Color(.statusSuccess)
    static let successSoft = Color(.statusSuccessSoft)
    static let warning = Color(.statusWarning)
    static let warningSoft = Color(.statusWarningSoft)
    static let danger = Color(.statusDanger)
    static let dangerSoft = Color(.statusDangerSoft)

    // MARK: - Premium

    static let premium = Color(.premiumAccent)
    static let premiumSecondary = Color(.premiumAccentSecondary)
    static let premiumSoft = Color(.premiumAccentSoft)

    // MARK: - Structure

    static let separator = Color(.separatorLine)
    /// Tint for every shadow; opacity is applied where the shadow is drawn.
    static let shadow = Color(.shadowTint)
    /// Dims content behind the sidebar and pop-ups.
    static let scrim = Color(.scrim)
    /// Specular highlights: shimmer sweeps, glass edges.
    static let shine = Color(.shineHighlight)

    // MARK: - Hero backdrop

    static let heroTop = Color(.heroGradientTop)
    static let heroMiddle = Color(.heroGradientMiddle)
    static let heroBottom = Color(.heroGradientBottom)

    // MARK: - Lumi & voice

    static let lumiGlow = Color(.lumiGlow)
    static let orbLight = Color(.orbLight)
    static let orbMid = Color(.orbMid)
    static let orbDeep = Color(.orbDeep)

    // MARK: - Suggestion tints

    static let chipYellow = Color(.chipYellow)
    static let chipGreen = Color(.chipGreen)
    static let chipPurple = Color(.chipPurple)
    static let chipBlue = Color(.chipBlue)
    static let chipOrange = Color(.chipOrange)
    static let chipPink = Color(.chipPink)

    // MARK: - Accents (decoration only)

    static let accentPink = Color(.confettiPink)
    static let accentMint = Color(.confettiMint)

    // MARK: - Celebration

    static let confetti: [Color] = [
        premium, premiumSecondary, success, chipYellow, chipBlue, accentPink, accentMint
    ]

    // MARK: - Gradients

    /// Primary buttons: a barely-there sheen on the primary colour.
    static var brandGradient: LinearGradient {
        LinearGradient(colors: [brand, brandSecondary], startPoint: .top, endPoint: .bottom)
    }

    /// The near-plain backdrop of the splash, onboarding and paywall.
    static var heroGradient: LinearGradient {
        LinearGradient(colors: [heroTop, heroMiddle, heroBottom], startPoint: .top, endPoint: .bottom)
    }

    /// Premium badges and the upgrade pill.
    static var premiumGradient: LinearGradient {
        LinearGradient(colors: [premium, premiumSecondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// The voice orb's colours, light to deep.
    static var orbGradient: [Color] { [orbLight, orbMid, orbDeep] }
}

/// UIKit and SceneKit versions of the same assets.
enum AppUIColor {
    static let lumiBody = UIColor(resource: .lumiBody)
    static let lumiGlow = UIColor(resource: .lumiGlow)
    static let lumiEye = UIColor(resource: .lumiEye)
    static let lumiCheek = UIColor(resource: .lumiCheek)
    static let shine = UIColor(resource: .shineHighlight)
    static let shadow = UIColor(resource: .shadowTint)
    static let heroTop = UIColor(resource: .heroGradientTop)
    static let heroBottom = UIColor(resource: .heroGradientBottom)
    static let brand = UIColor(resource: .brandPrimary)
    static let orbLight = UIColor(resource: .orbLight)
    static let orbMid = UIColor(resource: .orbMid)
}
