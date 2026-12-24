//
//  AnimationModifiers.swift
//  Lumi
//
//  Reusable motion, expressed as view modifiers.
//
//  Each one is Reduce Motion aware: travel and scale collapse to a fade, and
//  looping effects stop looping. Views get accessible motion by default without
//  having to think about it.
//

import SwiftUI

// MARK: - Entrance

/// How an element arrives on screen.
enum EntranceStyle {
    case fade
    case slideUp(distance: CGFloat = 24)
    case slideDown(distance: CGFloat = 24)
    case slideLeading(distance: CGFloat = 24)
    case slideTrailing(distance: CGFloat = 24)
    case scale(from: CGFloat = 0.88)
    case pop(from: CGFloat = 0.6)

    /// Offset applied while the element is still "away".
    fileprivate var offset: CGSize {
        switch self {
        case .fade, .scale, .pop: .zero
        case let .slideUp(distance): CGSize(width: 0, height: distance)
        case let .slideDown(distance): CGSize(width: 0, height: -distance)
        case let .slideLeading(distance): CGSize(width: distance, height: 0)
        case let .slideTrailing(distance): CGSize(width: -distance, height: 0)
        }
    }

    /// Scale applied while the element is still "away".
    fileprivate var startScale: CGFloat {
        switch self {
        case let .scale(from): from
        case let .pop(from): from
        default: 1
        }
    }

    fileprivate var defaultAnimation: Animation {
        switch self {
        case .pop: AppAnimation.playful
        case .fade: AppAnimation.standard
        default: AppAnimation.bouncy
        }
    }
}

private struct EntranceModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false

    let style: EntranceStyle
    let delay: TimeInterval
    let animation: Animation?

    func body(content: Content) -> some View {
        // Under Reduce Motion the element still fades in, but never travels.
        let travels = !reduceMotion

        content
            .opacity(hasAppeared ? 1 : 0)
            .scaleEffect(hasAppeared || !travels ? 1 : style.startScale)
            .offset(
                x: hasAppeared || !travels ? 0 : style.offset.width,
                y: hasAppeared || !travels ? 0 : style.offset.height
            )
            .onAppear {
                guard !hasAppeared else { return }
                let resolved = animation ?? style.defaultAnimation
                withAnimation(AppAnimation.delayed(resolved, by: delay)) {
                    hasAppeared = true
                }
            }
    }
}

extension View {

    /// Animates the view in when it first appears.
    ///
    /// - Parameters:
    ///   - style: The arrival motion. Defaults to a gentle rise.
    ///   - delay: Seconds to wait before starting — use with `index` staggering.
    ///   - animation: Overrides the style's default curve.
    func entrance(
        _ style: EntranceStyle = .slideUp(),
        delay: TimeInterval = 0,
        animation: Animation? = nil
    ) -> some View {
        modifier(EntranceModifier(style: style, delay: delay, animation: animation))
    }

    /// Entrance with a delay derived from the element's position in a list.
    func entrance(
        _ style: EntranceStyle = .slideUp(),
        index: Int,
        step: TimeInterval = 0.06,
        maximumDelay: TimeInterval = 0.5
    ) -> some View {
        entrance(
            style,
            delay: min(TimeInterval(max(index, 0)) * step, maximumDelay)
        )
    }
}

// MARK: - Press feedback

/// A button style that scales and dims on press, with an optional haptic.
///
/// This is the single place press feedback is defined, so every tappable
/// surface in the app responds identically.
struct PressableStyle: ButtonStyle {
    @Environment(\.haptics) private var haptics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var pressedScale: CGFloat = 0.96
    var pressedOpacity: Double = 0.9
    var pressHaptic: HapticFeedback? = .buttonPress

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1)
            .opacity(configuration.isPressed ? pressedOpacity : 1)
            .animation(AppAnimation.quick, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, isPressed in
                guard isPressed, isEnabled, let pressHaptic else { return }
                haptics.play(pressHaptic)
            }
    }
}

extension View {
    /// Adds press-scale feedback to a non-`Button` view that handles its own taps.
    func pressable(
        scale: CGFloat = 0.96,
        haptic: HapticFeedback? = .buttonPress,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { self }
            .buttonStyle(PressableStyle(pressedScale: scale, pressHaptic: haptic))
    }
}

// MARK: - Shake

/// Horizontal oscillation used to reject invalid input, paired with `.rejected`.
private struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 8
    var shakes: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let translation = travel * sin(animatableData * .pi * shakes)
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

private struct ShakeModifier<T: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    let trigger: T
    let travel: CGFloat

    func body(content: Content) -> some View {
        content
            .modifier(ShakeEffect(travel: travel, animatableData: progress))
            .onChange(of: trigger) { _, _ in
                // Shaking is pure movement; there is no meaningful reduced
                // equivalent, so it is skipped entirely rather than faded.
                guard !reduceMotion else { return }
                progress = 0
                withAnimation(.easeInOut(duration: 0.4)) { progress = 1 }
            }
    }
}

extension View {
    /// Shakes the view each time `trigger` changes.
    func shake<T: Equatable>(on trigger: T, travel: CGFloat = 8) -> some View {
        modifier(ShakeModifier(trigger: trigger, travel: travel))
    }
}

// MARK: - Ambient loops

private struct FloatingModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFloating = false

    let amplitude: CGFloat
    let duration: TimeInterval

    func body(content: Content) -> some View {
        content
            .offset(y: isFloating ? -amplitude : amplitude)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
                    isFloating = true
                }
            }
    }
}

private struct PulseModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    let range: ClosedRange<CGFloat>
    let duration: TimeInterval
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsing ? range.upperBound : range.lowerBound)
            .onAppear { startIfNeeded() }
            .onChange(of: isActive) { _, _ in startIfNeeded() }
    }

    private func startIfNeeded() {
        guard isActive, !reduceMotion, !isPulsing else { return }
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            isPulsing = true
        }
    }
}

extension View {
    /// Gentle vertical drift. For decorative elements only — never for content
    /// the user has to read or hit.
    func floating(amplitude: CGFloat = 6, duration: TimeInterval = 2.4) -> some View {
        modifier(FloatingModifier(amplitude: amplitude, duration: duration))
    }

    /// Slow breathing scale, used to draw the eye to a primary call to action.
    func pulse(
        range: ClosedRange<CGFloat> = 1.0...1.04,
        duration: TimeInterval = 1.6,
        isActive: Bool = true
    ) -> some View {
        modifier(PulseModifier(range: range, duration: duration, isActive: isActive))
    }
}

// MARK: - Shimmer

private struct ShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive && !reduceMotion {
                    GeometryReader { proxy in
                        LinearGradient(
                            colors: [
                                AppColor.shine.opacity(0),
                                AppColor.shine.opacity(0.45),
                                AppColor.shine.opacity(0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: proxy.size.width * 0.6)
                        .offset(x: phase * proxy.size.width * 1.6)
                        .blendMode(.plusLighter)
                    }
                    .allowsHitTesting(false)
                }
            }
            .mask { content }
            .onAppear { startIfNeeded() }
            .onChange(of: isActive) { _, _ in startIfNeeded() }
    }

    private func startIfNeeded() {
        guard isActive, !reduceMotion else { return }
        phase = -1
        withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
            phase = 1
        }
    }
}

extension View {
    /// Sweeps a highlight across the view — used for loading placeholders.
    func shimmer(isActive: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }
}

// MARK: - Scroll fade

private struct ScrollFadeModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let scale: CGFloat

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.interactive, axis: .vertical) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.3)
                    .scaleEffect(phase.isIdentity ? 1 : scale)
                    .blur(radius: phase.isIdentity ? 0 : 2)
            }
        }
    }
}

extension View {
    /// Rows soften, shrink a little and blur as they scroll in and out at the
    /// edges of a scroll view. Off under Reduce Motion.
    func scrollFade(scale: CGFloat = 0.92) -> some View {
        modifier(ScrollFadeModifier(scale: scale))
    }
}

// MARK: - Fresh text fade

private struct FadingTailModifier: ViewModifier {
    let isActive: Bool
    let height: CGFloat

    func body(content: Content) -> some View {
        if isActive {
            content.mask {
                VStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [AppColor.textPrimary, AppColor.textPrimary.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: height)
                }
            }
        } else {
            content
        }
    }
}

extension View {
    /// While an answer is still appearing, its last line fades out at the
    /// bottom, so new words seem to flow in.
    func fadingTail(isActive: Bool, height: CGFloat = 26) -> some View {
        modifier(FadingTailModifier(isActive: isActive, height: height))
    }
}
