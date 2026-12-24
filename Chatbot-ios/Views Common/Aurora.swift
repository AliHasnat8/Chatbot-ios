//
//  Aurora.swift
//  Lumi
//
//  Showpiece effects for the onboarding and the paywall:
//  - `AuroraBackground`: soft colour clouds that flow slowly behind a screen
//    and melt into new colours when the page changes (a mesh gradient on
//    iOS 18, drifting glows on iOS 17).
//  - `.auroraEdge(_:)`: a glowing, rainbow-tinted edge that circles a shape.
//  - `RingBurst`: rings that ripple out once each time a value changes.
//  All of them hold still under Reduce Motion. Time-driven values are kept
//  bounded (see the performance note in CLAUDE.md).
//

import SwiftUI

// MARK: - Aurora background

struct AuroraBackground: View {

    /// Three colours; the clouds blend between them.
    let colors: [Color]
    /// How strong the clouds are, 0…1.
    var intensity: Double = 0.3
    /// False inside a card or tile: stays within its frame.
    var fillsScreen = true
    /// False: the same colours, standing still (nothing redrawn every frame).
    var moves = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if #available(iOS 18.0, *) {
            MeshAurora(colors: colors, intensity: intensity, paused: reduceMotion || !moves, fillsScreen: fillsScreen)
        } else {
            OnboardingBackground(colors: colors, fillsScreen: fillsScreen, drifts: moves)
        }
    }
}

@available(iOS 18.0, *)
private struct MeshAurora: View {

    let colors: [Color]
    let intensity: Double
    let paused: Bool
    let fillsScreen: Bool

    @State private var previous: [Color] = []
    @State private var changedAt = Date.distantPast

    private static let blendDuration = 1.1

    var body: some View {
        TimelineView(.animation(paused: paused)) { context in
            let now = context.date
            // Bounded, so the wave maths never works on huge numbers.
            let time = now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3_600)
            let blend = min(max(now.timeIntervalSince(changedAt) / Self.blendDuration, 0), 1)
            let palette = palette(blend: blend * blend * (3 - 2 * blend))

            MeshGradient(width: 3, height: 3, points: points(time), colors: meshColors(palette))
                .background(AppColor.heroGradient)
        }
        .ignoresSafeArea(.all, edges: fillsScreen ? .all : [])
        .allowsHitTesting(false)
        .onChange(of: colors) { old, _ in
            previous = old
            changedAt = .now
        }
    }

    private func palette(blend: Double) -> [Color] {
        (0..<3).map { index in
            let target = Self.color(colors, index)
            guard !previous.isEmpty, blend < 1 else { return target }
            return Self.color(previous, index).mix(with: target, by: blend)
        }
    }

    private static func color(_ list: [Color], _ index: Int) -> Color {
        list.isEmpty ? AppColor.lumiGlow : list[index % list.count]
    }

    private func meshColors(_ p: [Color]) -> [Color] {
        let i = intensity
        return [
            p[0].opacity(i), p[1].opacity(i * 0.55), p[2].opacity(i * 0.9),
            p[2].opacity(i * 0.45), p[0].opacity(i * 0.2), p[1].opacity(i * 0.6),
            p[1].opacity(i * 0.8), p[2].opacity(i * 0.35), p[0].opacity(i * 0.75)
        ]
    }

    private func points(_ t: Double) -> [SIMD2<Float>] {
        func wave(_ speed: Double, _ phase: Double, _ amount: Double) -> Float {
            Float(sin(t * speed + phase) * amount)
        }
        return [
            [0, 0], [0.5 + wave(0.33, 0, 0.22), 0], [1, 0],
            [0, 0.5 + wave(0.29, 1.3, 0.2)], [0.5 + wave(0.41, 2.1, 0.2), 0.5 + wave(0.37, 3.4, 0.17)], [1, 0.5 + wave(0.26, 4.2, 0.22)],
            [0, 1], [0.5 + wave(0.31, 5.1, 0.24), 1], [1, 1]
        ]
    }
}

// MARK: - Glowing edge

private struct AuroraEdgeModifier<S: InsettableShape>: ViewModifier {

    let shape: S
    let lineWidth: CGFloat
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var colors: [Color] {
        [AppColor.orbMid, AppColor.premium, AppColor.accentPink, AppColor.chipOrange, AppColor.accentMint, AppColor.orbMid]
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive {
                    TimelineView(.animation(paused: reduceMotion)) { context in
                        let degrees = (context.date.timeIntervalSinceReferenceDate * 110).truncatingRemainder(dividingBy: 360)
                        let gradient = AngularGradient(colors: Self.colors, center: .center, angle: .degrees(degrees))
                        ZStack {
                            shape.strokeBorder(gradient, lineWidth: lineWidth * 3).blur(radius: lineWidth * 3).opacity(0.75)
                            shape.strokeBorder(gradient, lineWidth: lineWidth)
                        }
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
    }
}

extension View {
    /// A rainbow-tinted edge that glows and slowly circles the shape.
    func auroraEdge<S: InsettableShape>(_ shape: S, lineWidth: CGFloat = 2, isActive: Bool = true) -> some View {
        modifier(AuroraEdgeModifier(shape: shape, lineWidth: lineWidth, isActive: isActive))
    }
}

// MARK: - Ring burst

/// Two rings that ripple outwards once whenever `trigger` changes.
struct RingBurst<Trigger: Equatable>: View {

    let trigger: Trigger
    var color: Color = AppColor.brand

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            Color.clear
        } else {
            ZStack {
                ring(delay: 0)
                ring(delay: 0.14)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func ring(delay: Double) -> some View {
        Circle()
            .strokeBorder(color, lineWidth: 2)
            .keyframeAnimator(initialValue: 1.0, trigger: trigger) { content, progress in
                content
                    .scaleEffect(0.55 + progress * 1.1)
                    .opacity(progress >= 1 ? 0 : (1 - progress) * 0.8)
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(0.0, duration: delay)
                CubicKeyframe(1.0, duration: 0.95)
            }
    }
}
