//
//  HapticFeedback.swift
//  Lumi
//
//  The vocabulary of vibration.
//
//  Call sites describe *intent* (`.replyArrived`), never a waveform. That keeps
//  haptic design centralised: if "correct answer" should feel different next
//  sprint, it changes here and every screen follows.
//

import CoreHaptics
import UIKit

// MARK: - Semantic feedback

enum HapticFeedback: Hashable, Sendable {

    // Raw physical impacts — prefer a semantic case below where one fits.
    case light
    case medium
    case heavy
    case soft
    case rigid

    /// A value changed in a discrete set (picker row, segmented control).
    case selection

    // System notification patterns.
    case success
    case warning
    case error

    // MARK: Semantic, app-level intent

    /// The moment a finger presses a control down.
    case buttonPress
    /// The moment a press completes and the action fires.
    case buttonRelease
    /// A destructive or high-consequence confirmation.
    case destructive

    case toggleOn
    case toggleOff

    case navigationPush
    case navigationPop
    case modalPresent
    case modalDismiss

    /// Long-press recognised, drag handle engaged.
    case longPress
    /// A gesture was rejected — e.g. a disabled button was tapped.
    case rejected

    // MARK: Assistant moments

    /// A message leaves the composer.
    case messageSent
    /// Lumi's answer lands.
    case replyArrived
    /// Someone taps Lumi.
    case poke
    /// Escalating ramp for big wins: a purchase, a finished goal.
    case celebrate
    /// Light tick when a checkbox is ticked.
    case check

    /// Played when the interface language changes, confirming the swap.
    case languageChanged

    /// App finished launching and the first screen is ready.
    case appReady
}

// MARK: - Playback recipe

/// How a `HapticFeedback` is actually produced.
///
/// UIKit generators are used wherever a system pattern already matches — they
/// are cheaper, and they stay consistent with the rest of iOS. Core Haptics is
/// reserved for the composite patterns UIKit cannot express.
enum HapticRecipe {
    case impact(style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat)
    case selection
    case notification(UINotificationFeedbackGenerator.FeedbackType)
    case pattern([HapticPatternEvent])
}

/// One event inside a Core Haptics pattern.
///
/// `duration == nil` produces a transient (a tap); a non-nil duration produces
/// a continuous vibration that can ramp.
struct HapticPatternEvent {
    var relativeTime: TimeInterval
    var intensity: Float
    var sharpness: Float
    var duration: TimeInterval?

    static func tap(
        at relativeTime: TimeInterval,
        intensity: Float = 0.8,
        sharpness: Float = 0.5
    ) -> HapticPatternEvent {
        HapticPatternEvent(
            relativeTime: relativeTime,
            intensity: intensity,
            sharpness: sharpness,
            duration: nil
        )
    }

    static func hold(
        at relativeTime: TimeInterval,
        duration: TimeInterval,
        intensity: Float = 0.6,
        sharpness: Float = 0.3
    ) -> HapticPatternEvent {
        HapticPatternEvent(
            relativeTime: relativeTime,
            intensity: intensity,
            sharpness: sharpness,
            duration: duration
        )
    }
}

extension HapticFeedback {

    /// Maps intent onto a concrete recipe.
    var recipe: HapticRecipe {
        switch self {

        // Raw impacts
        case .light: .impact(style: .light, intensity: 1.0)
        case .medium: .impact(style: .medium, intensity: 1.0)
        case .heavy: .impact(style: .heavy, intensity: 1.0)
        case .soft: .impact(style: .soft, intensity: 1.0)
        case .rigid: .impact(style: .rigid, intensity: 1.0)

        case .selection: .selection

        case .success: .notification(.success)
        case .warning: .notification(.warning)
        case .error: .notification(.error)

        // Controls — deliberately understated so frequent taps never nag.
        case .buttonPress: .impact(style: .light, intensity: 0.55)
        case .buttonRelease: .impact(style: .medium, intensity: 0.75)
        case .destructive: .impact(style: .heavy, intensity: 0.9)

        case .toggleOn: .impact(style: .rigid, intensity: 0.7)
        case .toggleOff: .impact(style: .soft, intensity: 0.6)

        case .navigationPush: .impact(style: .light, intensity: 0.5)
        case .navigationPop: .impact(style: .soft, intensity: 0.45)
        case .modalPresent: .impact(style: .soft, intensity: 0.7)
        case .modalDismiss: .impact(style: .soft, intensity: 0.5)

        case .longPress: .impact(style: .medium, intensity: 0.85)
        case .rejected: .impact(style: .rigid, intensity: 0.5)

        // Assistant moments — custom patterns carry the emotional weight.
        case .messageSent: .impact(style: .medium, intensity: 0.7)

        case .replyArrived:
            .pattern([
                .tap(at: 0, intensity: 0.5, sharpness: 0.35),
                .tap(at: 0.08, intensity: 0.8, sharpness: 0.5)
            ])

        case .poke:
            .pattern([
                .tap(at: 0, intensity: 0.6, sharpness: 0.2),
                .tap(at: 0.12, intensity: 0.9, sharpness: 0.3)
            ])

        case .celebrate:
            .pattern([
                .tap(at: 0.00, intensity: 0.5, sharpness: 0.3),
                .tap(at: 0.10, intensity: 0.7, sharpness: 0.45),
                .tap(at: 0.20, intensity: 0.9, sharpness: 0.6),
                .hold(at: 0.30, duration: 0.28, intensity: 1.0, sharpness: 0.75)
            ])

        case .check: .impact(style: .rigid, intensity: 0.6)

        case .languageChanged:
            .pattern([
                .tap(at: 0, intensity: 0.6, sharpness: 0.35),
                .tap(at: 0.07, intensity: 0.85, sharpness: 0.55)
            ])

        case .appReady:
            .pattern([
                .tap(at: 0, intensity: 0.45, sharpness: 0.25),
                .hold(at: 0.05, duration: 0.18, intensity: 0.55, sharpness: 0.2)
            ])
        }
    }

    /// Core Haptics patterns cost more to start than a UIKit generator, so the
    /// manager only warms the engine for feedback that actually needs it.
    var requiresHapticEngine: Bool {
        if case .pattern = recipe { true } else { false }
    }
}
