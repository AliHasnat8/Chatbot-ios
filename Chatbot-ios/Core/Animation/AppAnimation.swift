//
//  AppAnimation.swift
//  Lumi
//
//  Motion tokens.
//
//  Two rules make animation in this app consistent and accessible:
//
//  1. Views animate with a *named* token (`AppAnimation.bouncy`), never an
//     ad-hoc `.spring(response: 0.31, dampingFraction: 0.62)`. Retuning the
//     app's feel then happens here, once.
//  2. Every token routes through `respectingMotionPreference(_:)`, which
//     collapses springs and travel into a short cross-fade when the user has
//     Reduce Motion enabled. Accessibility is opt-out, not opt-in.
//

import SwiftUI
import UIKit

enum AppAnimation {

    // MARK: - Accessibility

    /// Live read of the system Reduce Motion switch.
    ///
    /// Read at animation time rather than cached, so a mid-session change in
    /// Settings takes effect without relaunching.
    static var prefersReducedMotion: Bool {
        UIAccessibility.isReduceMotionEnabled
    }

    /// Downgrades an animation to a plain fade when Reduce Motion is on.
    ///
    /// Note this keeps *an* animation rather than returning `nil`: an abrupt
    /// state snap reads as a glitch, whereas a short fade reads as intentional.
    static func respectingMotionPreference(_ animation: Animation) -> Animation {
        prefersReducedMotion ? .easeInOut(duration: Duration.fast) : animation
    }

    // MARK: - Durations

    /// Shared timings, also usable for `Task.sleep` when sequencing motion.
    enum Duration {
        static let instant: TimeInterval = 0.12
        static let fast: TimeInterval = 0.2
        static let standard: TimeInterval = 0.32
        static let slow: TimeInterval = 0.5
        static let deliberate: TimeInterval = 0.8
    }

    // MARK: - Core tokens

    /// Near-instant feedback: highlight states, opacity toggles.
    static var quick: Animation {
        respectingMotionPreference(.easeOut(duration: Duration.instant))
    }

    /// The default for most state changes. Calm, no overshoot.
    static var standard: Animation {
        respectingMotionPreference(.smooth(duration: Duration.standard))
    }

    /// Slower and softer — good for large surfaces and background changes.
    static var gentle: Animation {
        respectingMotionPreference(.easeInOut(duration: Duration.slow))
    }

    /// Crisp spring with a hint of overshoot. Buttons, chips, selections.
    static var snappy: Animation {
        respectingMotionPreference(.snappy(duration: Duration.standard, extraBounce: 0.08))
    }

    /// Lively spring for elements that should feel physical — cards, badges.
    static var bouncy: Animation {
        respectingMotionPreference(.bouncy(duration: 0.45, extraBounce: 0.18))
    }

    /// Maximum personality. Reserved for reward moments: a purchase, a finished goal,
    /// Lumi being poked. Overuse makes the app feel chaotic.
    static var playful: Animation {
        respectingMotionPreference(.spring(response: 0.42, dampingFraction: 0.52))
    }

    /// Screen-to-screen and flow-to-flow transitions.
    static var transition: Animation {
        respectingMotionPreference(.spring(response: 0.5, dampingFraction: 0.86))
    }

    /// Continuous ambient motion — floating logos, drifting decorations.
    /// Returns a non-repeating fade under Reduce Motion so nothing loops forever.
    static var ambient: Animation {
        prefersReducedMotion
            ? .easeInOut(duration: Duration.fast)
            : .easeInOut(duration: 2.4).repeatForever(autoreverses: true)
    }

    // MARK: - Composition helpers

    /// Staggers a list/grid entrance so items cascade instead of popping as a block.
    ///
    /// - Parameters:
    ///   - index: Position of the item in its container.
    ///   - step: Delay added per index.
    ///   - maximumDelay: Ceiling so long lists don't take seconds to settle.
    static func stagger(
        index: Int,
        step: TimeInterval = 0.06,
        maximumDelay: TimeInterval = 0.5,
        base: Animation? = nil
    ) -> Animation {
        let delay = min(TimeInterval(max(index, 0)) * step, maximumDelay)
        return (base ?? bouncy).delay(prefersReducedMotion ? 0 : delay)
    }

    /// A token with an explicit delay applied, ignored under Reduce Motion.
    static func delayed(_ animation: Animation, by delay: TimeInterval) -> Animation {
        animation.delay(prefersReducedMotion ? 0 : delay)
    }
}

// MARK: - Transitions

extension AnyTransition {

    /// Slide-and-fade used when pushing content within a flow.
    static var appPush: AnyTransition {
        AppAnimation.prefersReducedMotion
            ? .opacity
            : .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            )
    }

    /// Rise-and-fade used for content appearing from below (sheets, toasts).
    static var appRise: AnyTransition {
        AppAnimation.prefersReducedMotion
            ? .opacity
            : .move(edge: .bottom).combined(with: .opacity)
    }

    /// Scale-and-fade used for the root flow swap (splash → main).
    static var appFlow: AnyTransition {
        AppAnimation.prefersReducedMotion
            ? .opacity
            : .asymmetric(
                insertion: .scale(scale: 1.04).combined(with: .opacity),
                removal: .scale(scale: 0.96).combined(with: .opacity)
            )
    }

    /// Pop-in used for badges and celebratory elements.
    static var appPop: AnyTransition {
        AppAnimation.prefersReducedMotion
            ? .opacity
            : .scale(scale: 0.7, anchor: .center).combined(with: .opacity)
    }
}
