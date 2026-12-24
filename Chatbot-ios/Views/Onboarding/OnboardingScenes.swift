//
//  OnboardingScenes.swift
//  Lumi
//
//  The little animated scene of each onboarding page. Each one arranges itself
//  around Lumi (drawn above it by `OnboardingView`) and loops for as long as
//  its page is on screen.
//

import Localize_Swift
import SwiftUI

/// Waits; false if the scene went away in the meantime.
private func pause(_ seconds: Double) async -> Bool {
    try? await Task.sleep(for: .seconds(seconds))
    return !Task.isCancelled
}

// MARK: - 1. Welcome

/// Lumi waves while emoji bubbles orbit it on a dashed ring and a speech bubble
/// types "Hi! I'm Lumi".
struct WelcomeScene: View {

    let layout: OnboardingSceneLayout

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsBubble = false
    @State private var typed = 0

    private let orbiters = ["👋", "✨", "💬", "💡", "❤️"]

    var body: some View {
        let center = layout.lumiCenter
        let radiusX = min(layout.lumiSize * 0.92, layout.size.width / 2 - Responsive.size(36))
        let radiusY = layout.lumiSize * 0.3
        let ringY = center.y + layout.lumiSize * 0.08
        let greeting = "onboarding.1.speech".localized()

        ZStack {
            TimelineView(.animation(paused: reduceMotion)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                ZStack {
                    Ellipse()
                        .stroke(AppColor.orbMid, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 8], dashPhase: CGFloat((time * 18).truncatingRemainder(dividingBy: 11))))
                        .frame(width: radiusX * 2, height: radiusY * 2)
                        .opacity(0.6)
                        .position(x: center.x, y: ringY)
                    Ellipse()
                        .stroke(AppColor.lumiGlow.opacity(0.35), lineWidth: 1)
                        .frame(width: radiusX * 2.3, height: radiusY * 2.6)
                        .rotationEffect(.degrees(-8))
                        .position(x: center.x, y: ringY)

                    ForEach(Array(orbiters.enumerated()), id: \.offset) { index, emoji in
                        let angle = time * 0.55 + Double(index) * 2 * .pi / Double(orbiters.count)
                        let depth = (sin(angle) + 1) / 2
                        OrbitBubble(emoji: emoji)
                            .scaleEffect(0.68 + 0.45 * depth)
                            .opacity(0.45 + 0.55 * depth)
                            .position(x: center.x + radiusX * cos(angle), y: ringY + radiusY * sin(angle))
                    }
                }
            }

            ZStack(alignment: .leading) {
                Text(greeting).opacity(0)
                Text(String(greeting.prefix(typed)))
            }
            .font(AppFont.subheadlineMedium)
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm - 2)
            .background(AppColor.surface, in: BubbleShape(isUser: false))
            .appShadow(.card)
            .fixedSize()
            .scaleEffect(showsBubble ? 1 : 0.2, anchor: .bottomLeading)
            .opacity(showsBubble ? 1 : 0)
            .position(x: center.x + layout.lumiSize * 0.46, y: center.y - layout.lumiSize * 0.52)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .task {
            guard await pause(0.6) else { return }
            withAnimation(AppAnimation.playful) { showsBubble = true }
            for count in 0...greeting.count {
                guard await pause(0.045) else { return }
                typed = count
            }
        }
    }
}

/// A light emoji bubble for the orbit (no shadow or blur: it moves every frame).
private struct OrbitBubble: View {
    let emoji: String
    var body: some View {
        Text(emoji)
            .font(.system(size: Responsive.size(22)))
            .frame(width: Responsive.size(42), height: Responsive.size(42))
            .background(Circle().fill(AppColor.surface))
            .overlay(Circle().strokeBorder(AppColor.lumiGlow.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - 2. Ask anything

/// A chat card under Lumi plays a conversation: the question flies in, Lumi
/// thinks, the answer appears line by line, then it starts again.
struct ChatDemoScene: View {

    let layout: OnboardingSceneLayout
    @Binding var mood: LumiMood?

    /// 0 empty, 1 question, 2 typing, 3 answer.
    @State private var phase = 0
    @State private var lines = 0

    var body: some View {
        let width = min(layout.size.width - Responsive.size(56), 380)
        let top = layout.lumiCenter.y + layout.lumiSize * 0.28
        let height = max(layout.size.height - top - AppSpacing.xs, 120)

        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(spacing: 6) {
                Spacer()
                Circle().fill(AppColor.success).frame(width: Responsive.size(7), height: Responsive.size(7))
                    .phaseAnimator([1.0, 0.4]) { content, value in content.opacity(value) } animation: { _ in .easeInOut(duration: 0.9) }
                Text("lumi.name".localized())
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textSecondary)
            }

            if phase >= 1 {
                HStack {
                    Spacer(minLength: AppSpacing.xxl)
                    Text("onboarding.2.demo.user".localized())
                        .font(AppFont.subheadline)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.sm + 2)
                        .padding(.vertical, AppSpacing.xs + 2)
                        .background(AppColor.bubbleUser, in: BubbleShape(isUser: true))
                }
                .transition(.scale(scale: 0.4, anchor: .bottomTrailing).combined(with: .opacity))
            }

            if phase == 2 {
                TypingIndicator()
                    .scaleEffect(0.85, anchor: .leading)
                    .transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
            }

            if phase >= 3 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("onboarding.2.demo.reply".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                    ForEach(0..<lines, id: \.self) { index in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(AppColor.success)
                                .symbolEffect(.bounce, value: lines)
                            Text("onboarding.2.demo.line\(index + 1)".localized())
                                .foregroundStyle(AppColor.textPrimary)
                        }
                        .font(AppFont.footnote)
                        .transition(.opacity.combined(with: .offset(x: -12)))
                    }
                }
                .padding(.horizontal, AppSpacing.sm + 2)
                .padding(.vertical, AppSpacing.xs + 2)
                .background(AppColor.surfaceMuted, in: BubbleShape(isUser: false))
                .clipShape(BubbleShape(isUser: false))
                .transition(.scale(scale: 0.4, anchor: .topLeading).combined(with: .opacity))
            }

            Spacer(minLength: 0)
        }
        .padding(AppSpacing.md)
        .frame(width: width, height: height, alignment: .top)
        .background(AppColor.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous).strokeBorder(AppColor.shine.opacity(0.3), lineWidth: 1))
        .appShadow(.floating)
        .position(x: layout.size.width / 2 + Responsive.size(6), y: top + height / 2)
        .task { await play() }
    }

    private func play() async {
        while !Task.isCancelled {
            withAnimation(AppAnimation.standard) { phase = 0; lines = 0 }
            guard await pause(0.6) else { return }
            withAnimation(AppAnimation.bouncy) { phase = 1 }
            guard await pause(0.9) else { return }
            withAnimation(AppAnimation.bouncy) { phase = 2 }
            mood = .thinking
            guard await pause(1.6) else { return }
            withAnimation(AppAnimation.bouncy) { phase = 3 }
            mood = .happy
            for count in 1...3 {
                guard await pause(0.45) else { return }
                withAnimation(AppAnimation.bouncy) { lines = count }
            }
            guard await pause(2.8) else { return }
            mood = nil
        }
    }
}

// MARK: - 3. Goals

/// A goal card: steps tick off one by one, the ring fills, and the goal is
/// celebrated with confetti before it starts over.
struct GoalDemoScene: View {

    let layout: OnboardingSceneLayout
    @Binding var mood: LumiMood?

    @State private var done = 0
    @State private var complete = false
    @State private var confetti = 0

    private let steps = 3

    var body: some View {
        let width = min(layout.size.width - Responsive.size(56), 380)
        let top = layout.lumiCenter.y + layout.lumiSize * 0.28
        let height = max(layout.size.height - top - AppSpacing.xs, 120)
        let progress = Double(done) / Double(steps)

        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(spacing: AppSpacing.sm) {
                ZStack {
                    Circle().stroke(AppColor.surfaceMuted, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(AppColor.brandGradient, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.numericText(value: progress))
                }
                .frame(width: Responsive.size(50), height: Responsive.size(50))

                VStack(alignment: .leading, spacing: 2) {
                    Text("onboarding.3.demo.goal".localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("🏃 " + "goal.category.fitness".localized())
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Spacer(minLength: width * 0.22)
            }

            ForEach(0..<steps, id: \.self) { index in
                let isDone = index < done
                HStack(spacing: AppSpacing.sm) {
                    ZStack {
                        Circle()
                            .strokeBorder(isDone ? AppColor.success : AppColor.textTertiary, lineWidth: 1.8)
                            .background(Circle().fill(isDone ? AppColor.success : Color.clear))
                        if isDone {
                            Image(systemName: "checkmark")
                                .font(.system(size: Responsive.size(11), weight: .heavy))
                                .foregroundStyle(AppColor.textOnBrand)
                                .transition(.scale(scale: 0.2).combined(with: .opacity))
                        }
                    }
                    .frame(width: Responsive.size(22), height: Responsive.size(22))
                    .scaleEffect(isDone ? 1 : 0.92)

                    Text("onboarding.3.demo.step\(index + 1)".localized())
                        .font(AppFont.subheadline)
                        .foregroundStyle(isDone ? AppColor.textTertiary : AppColor.textPrimary)
                        .strikethrough(isDone, color: AppColor.textTertiary)
                }
                .padding(.vertical, 2)
            }

            Spacer(minLength: 0)

            if complete {
                HStack(spacing: 6) {
                    Image(systemName: "party.popper.fill")
                    Text("onboarding.3.demo.done".localized())
                }
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.textOnPremium)
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.xs)
                .background(AppColor.premiumGradient, in: Capsule())
                .frame(maxWidth: .infinity)
                .transition(.scale(scale: 0.3).combined(with: .opacity))
            }
        }
        .padding(AppSpacing.md)
        .frame(width: width, height: height, alignment: .top)
        .background(AppColor.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous).strokeBorder(AppColor.shine.opacity(0.3), lineWidth: 1))
        .overlay { ConfettiView(trigger: confetti).allowsHitTesting(false) }
        .appShadow(.floating)
        .position(x: layout.size.width / 2 - Responsive.size(6), y: top + height / 2)
        .task { await play() }
    }

    private func play() async {
        while !Task.isCancelled {
            withAnimation(AppAnimation.standard) {
                done = 0
                complete = false
            }
            mood = nil
            guard await pause(0.9) else { return }
            for count in 1...steps {
                withAnimation(AppAnimation.playful) { done = count }
                guard await pause(0.85) else { return }
            }
            withAnimation(AppAnimation.playful) { complete = true }
            confetti += 1
            mood = .happy
            guard await pause(2.8) else { return }
        }
    }
}

// MARK: - 4. Voice

/// Ripples spread from Lumi, a waveform dances under it, and the question
/// appears word by word as if spoken.
struct VoiceDemoScene: View {

    let layout: OnboardingSceneLayout

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var words = 0

    var body: some View {
        let center = layout.lumiCenter
        let sentence = "onboarding.4.demo.heard".localized().split(separator: " ").map(String.init)
        let waveY = center.y + layout.lumiSize * 0.62
        let captionY = waveY + Responsive.size(58)

        ZStack {
            TimelineView(.animation(paused: reduceMotion)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        let progress = (time * 0.42 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(AppColor.lumiGlow.opacity(0.55 * (1 - progress)), lineWidth: 2)
                            .background(Circle().fill(AppColor.lumiGlow.opacity(0.06 * (1 - progress))))
                            .frame(width: layout.lumiSize, height: layout.lumiSize)
                            .scaleEffect(0.7 + progress * 0.95)
                            .position(center)
                    }

                    HStack(alignment: .center, spacing: 4) {
                        ForEach(0..<30, id: \.self) { index in
                            let envelope = sin(Double(index) / 29 * .pi)
                            let wave = abs(sin(time * 6 + Double(index) * 0.5)) * (0.6 + 0.4 * sin(time * 2.3 + Double(index)))
                            Capsule()
                                .fill(LinearGradient(colors: [AppColor.brand, AppColor.lumiGlow], startPoint: .bottom, endPoint: .top))
                                .frame(width: 4, height: 6 + 40 * envelope * max(wave, 0.1))
                        }
                    }
                    .frame(height: 50)
                    .position(x: center.x, y: waveY)
                }
            }

            HStack(spacing: AppSpacing.xs) {
                Image(systemName: "mic.fill")
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textOnBrand)
                    .frame(width: Responsive.size(28), height: Responsive.size(28))
                    .background(AppColor.brandGradient, in: Circle())
                    .symbolEffect(.pulse, options: .repeating)
                ZStack(alignment: .leading) {
                    Text(sentence.joined(separator: " ")).opacity(0)
                    Text(sentence.prefix(words).joined(separator: " "))
                        .contentTransition(.opacity)
                }
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.textPrimary)
            }
            .padding(.leading, 6)
            .padding(.trailing, AppSpacing.md)
            .padding(.vertical, 6)
            .background(AppColor.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(AppColor.shine.opacity(0.3), lineWidth: 1))
            .appShadow(.card)
            .fixedSize()
            .position(x: center.x, y: captionY)
            .entrance(.slideUp(), delay: 0.2)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .task {
            while !Task.isCancelled {
                withAnimation(AppAnimation.standard) { words = 0 }
                guard await pause(0.7) else { return }
                for count in 1...sentence.count {
                    withAnimation(AppAnimation.snappy) { words = count }
                    guard await pause(0.3) else { return }
                }
                guard await pause(2.2) else { return }
            }
        }
    }
}

// MARK: - 5. Privacy

/// A glowing shield beside Lumi and three promises sliding in from the sides.
struct PrivacyScene: View {

    let layout: OnboardingSceneLayout

    private let promises: [(symbol: String, key: String)] = [
        ("person.crop.circle.badge.xmark", "onboarding.5.chip1"),
        ("iphone", "onboarding.5.chip2"),
        ("lock.fill", "onboarding.5.chip3")
    ]

    var body: some View {
        let center = layout.lumiCenter
        let chipsTop = center.y + layout.lumiSize * 0.6

        ZStack(alignment: .topLeading) {
            ShieldBadge()
                .position(x: center.x + layout.lumiSize * 0.66, y: center.y + layout.lumiSize * 0.12)
                .entrance(.pop(from: 0.2), delay: 0.25)

            EmojiBadge(emoji: "🔑", size: Responsive.size(40), floats: true)
                .position(x: center.x - layout.lumiSize * 0.68, y: center.y - layout.lumiSize * 0.1)
                .entrance(.pop(from: 0.2), delay: 0.4)

            VStack(spacing: AppSpacing.xs + 2) {
                ForEach(Array(promises.enumerated()), id: \.offset) { index, promise in
                    HStack(spacing: AppSpacing.sm) {
                        IconTile(symbol: promise.symbol, tint: AppColor.textOnBrand, background: AppColor.brand, size: Responsive.size(30))
                        Text(promise.key.localized())
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textPrimary)
                        Spacer(minLength: 0)
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(AppColor.success)
                    }
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, Responsive.size(7))
                    .background(AppColor.surface.opacity(0.95), in: Capsule())
                    .overlay(Capsule().strokeBorder(AppColor.shine.opacity(0.3), lineWidth: 1))
                    .appShadow(.card)
                    .floating(amplitude: 2.5, duration: 1.8 + Double(index) * 0.3)
                    .entrance(index.isMultiple(of: 2) ? .slideTrailing(distance: 60) : .slideLeading(distance: 60), delay: 0.3 + Double(index) * 0.15)
                }
            }
            .frame(width: min(layout.size.width - AppSpacing.xxxl, 340))
            .position(x: layout.size.width / 2, y: chipsTop + Responsive.size(70))
        }
        .frame(width: layout.size.width, height: layout.size.height)
    }
}

/// A round gradient badge with a shield, a light sweeping across it and a
/// pulsing halo.
private struct ShieldBadge: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .fill(AppColor.brand.opacity(0.25))
                .frame(width: Responsive.size(84), height: Responsive.size(84))
                .phaseAnimator(reduceMotion ? [1.0] : [0.85, 1.15]) { content, scale in
                    content.scaleEffect(scale).opacity(2 - scale)
                } animation: { _ in .easeInOut(duration: 1.3) }

            Image(systemName: "lock.shield.fill")
                .font(.system(size: Responsive.size(28), weight: .semibold))
                .foregroundStyle(AppColor.textOnBrand)
                .frame(width: Responsive.size(64), height: Responsive.size(64))
                .background(AppColor.brandGradient, in: Circle())
                .overlay(Circle().strokeBorder(AppColor.shine.opacity(0.5), lineWidth: 1.5))
                .shimmer()
                .appShadow(.floating)
        }
        .floating(amplitude: 4, duration: 2.1)
    }
}
