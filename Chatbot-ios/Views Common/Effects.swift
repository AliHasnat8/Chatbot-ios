//
//  Effects.swift
//  Lumi
//
//  Decorative motion: the typing dots, confetti, the animated gradient ring.
//

import Localize_Swift
import SwiftUI

// MARK: - Typing indicator

/// Three dots bouncing in a wave, in a Lumi-style bubble.
struct TypingIndicator: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    let phase = time * 5.2 - Double(index) * 0.7
                    let wave = (sin(phase) + 1) / 2
                    Circle()
                        .fill(AppColor.textSecondary)
                        .frame(width: Responsive.size(8), height: Responsive.size(8))
                        .offset(y: reduceMotion ? 0 : -5 * wave)
                        .opacity(0.4 + 0.6 * wave)
                }
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm + 2)
        .background(AppColor.surfaceMuted, in: RoundedRectangle(cornerRadius: AppRadius.bubble, style: .continuous))
        .accessibilityLabel("chat.thinking".localized())
    }
}

// MARK: - Confetti

/// A burst of confetti each time `trigger` changes. Off under Reduce Motion.
struct ConfettiView: View {

    let trigger: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var particles: [Particle] = []
    @State private var start = Date.distantPast

    private struct Particle {
        var x: Double
        var vx: Double
        var vy: Double
        var spin: Double
        var size: Double
        var color: Color
        var isCircle: Bool
    }

    private let lifetime = 2.6

    var body: some View {
        TimelineView(.animation(paused: particles.isEmpty)) { context in
            Canvas { canvas, size in
                let elapsed = context.date.timeIntervalSince(start)
                guard elapsed < lifetime else { return }
                for particle in particles {
                    let x = particle.x * size.width + particle.vx * elapsed
                    let y = size.height * 0.32 + particle.vy * elapsed + 420 * elapsed * elapsed
                    let opacity = max(0, 1 - elapsed / lifetime)
                    var item = canvas
                    item.opacity = opacity
                    item.translateBy(x: x, y: y)
                    item.rotate(by: .radians(particle.spin * elapsed))
                    let rect = CGRect(x: -particle.size / 2, y: -particle.size / 4, width: particle.size, height: particle.size / 2)
                    let shape = particle.isCircle ? Path(ellipseIn: rect.insetBy(dx: particle.size / 6, dy: 0)) : Path(roundedRect: rect, cornerRadius: 1.5)
                    item.fill(shape, with: .color(particle.color))
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in burst() }
    }

    private func burst() {
        guard !reduceMotion else { return }
        start = .now
        particles = (0..<90).map { _ in
            Particle(
                x: Double.random(in: 0.3...0.7),
                vx: Double.random(in: -260...260),
                vy: Double.random(in: -620 ... -260),
                spin: Double.random(in: -9...9),
                size: Double.random(in: 7...13),
                color: AppColor.confetti.randomElement() ?? AppColor.brand,
                isCircle: Bool.random()
            )
        }
        Task {
            try? await Task.sleep(for: .seconds(lifetime))
            particles = []
        }
    }
}

// MARK: - Rotating gradient ring

/// A slowly turning angular-gradient stroke (selected plan, mic button).
struct GlowRing: View {

    var lineWidth: CGFloat = 2.5
    var cornerRadius: CGFloat?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle = 0.0

    var body: some View {
        let gradient = AngularGradient(
            colors: [AppColor.brand, AppColor.lumiGlow, AppColor.brandSecondary, AppColor.brand],
            center: .center,
            angle: .degrees(angle)
        )
        Group {
            if let cornerRadius {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(gradient, lineWidth: lineWidth)
            } else {
                Circle().strokeBorder(gradient, lineWidth: lineWidth)
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) { angle = 360 }
        }
    }
}
