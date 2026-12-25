//
//  OnboardingView.swift
//  Lumi
//
//  Five animated pages. One Lumi stays on screen the whole time: it glides to
//  a new spot and changes mood on every page, while each page plays its own
//  little scene around it (orbiting bubbles, a live chat, goals ticking off,
//  a talking waveform, a privacy shield). The background glows shift colour
//  page by page (a flowing aurora), rings ripple out from Lumi on every page
//  change, and sparkles drift up. Swipe or tap to move on; the last tap
//  celebrates and the whole screen zooms softly into the app.
//

import Localize_Swift
import SwiftUI

// MARK: - Pages

struct OnboardingStep: Identifiable {
    let id: Int
    let mood: LumiMood
    let titleKey: String
    let subtitleKey: String
    /// Lumi's size, as a share of the scene's height.
    let lumiSize: CGFloat
    /// Where Lumi's centre sits, as a share of the scene's size from its centre.
    let lumiOffset: CGPoint
    /// The background glow colours of this page.
    let glow: [Color]

    static var all: [OnboardingStep] {
        [
            OnboardingStep(id: 0, mood: .wave, titleKey: "onboarding.1.title", subtitleKey: "onboarding.1.subtitle",
                           lumiSize: 0.58, lumiOffset: CGPoint(x: 0, y: 0.02),
                           glow: [AppColor.orbMid, AppColor.premium, AppColor.chipBlue]),
            OnboardingStep(id: 1, mood: .thinking, titleKey: "onboarding.2.title", subtitleKey: "onboarding.2.subtitle",
                           lumiSize: 0.34, lumiOffset: CGPoint(x: -0.29, y: -0.33),
                           glow: [AppColor.chipBlue, AppColor.premium, AppColor.accentPink]),
            OnboardingStep(id: 2, mood: .happy, titleKey: "onboarding.3.title", subtitleKey: "onboarding.3.subtitle",
                           lumiSize: 0.34, lumiOffset: CGPoint(x: 0.29, y: -0.33),
                           glow: [AppColor.chipGreen, AppColor.accentMint, AppColor.chipYellow]),
            OnboardingStep(id: 3, mood: .listening, titleKey: "onboarding.4.title", subtitleKey: "onboarding.4.subtitle",
                           lumiSize: 0.5, lumiOffset: CGPoint(x: 0, y: -0.12),
                           glow: [AppColor.orbMid, AppColor.premium, AppColor.accentPink]),
            OnboardingStep(id: 4, mood: .idle, titleKey: "onboarding.5.title", subtitleKey: "onboarding.5.subtitle",
                           lumiSize: 0.42, lumiOffset: CGPoint(x: 0, y: -0.2),
                           glow: [AppColor.chipBlue, AppColor.accentMint, AppColor.premium])
        ]
    }
}

/// Where things are inside a page's scene, so each scene can arrange itself around Lumi.
struct OnboardingSceneLayout {
    let size: CGSize
    let lumiCenter: CGPoint
    let lumiSize: CGFloat
}

// MARK: - Onboarding

struct OnboardingView: View {

    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(AccountStore.self) private var account
    @Environment(\.haptics) private var haptics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page = 0
    @State private var goingForward = true
    @State private var sceneMood: LumiMood?
    @State private var dragOffset: CGFloat = 0
    @State private var isFinishing = false
    @State private var confetti = 0
    @State private var ctaNudge = 0
    @State private var leaving = false

    private let steps = OnboardingStep.all
    private var step: OnboardingStep { steps[page] }
    private var isLastPage: Bool { page == steps.count - 1 }

    var body: some View {
        GeometryReader { proxy in
            let sceneHeight = proxy.size.height * (Responsive.isSmallPhone ? 0.47 : 0.5)
            let sceneWidth = min(proxy.size.width, Responsive.contentMaxWidth)

            ZStack {
                AuroraBackground(colors: step.glow, intensity: 0.34)
                SparkleField()

                VStack(spacing: 0) {
                    topBar

                    VStack(spacing: 0) {
                        scene(size: CGSize(width: sceneWidth, height: sceneHeight))
                            .frame(width: sceneWidth, height: sceneHeight)
                        textBlock
                            .padding(.horizontal, AppSpacing.xl)
                            .padding(.top, AppSpacing.sm)
                            .offset(x: dragOffset * 0.18)
                            .opacity(1 - min(abs(dragOffset) / 500, 0.45))
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .gesture(swipe)

                    Spacer(minLength: AppSpacing.sm)

                    OnboardingProgress(count: steps.count, current: page)
                        .padding(.bottom, AppSpacing.lg)

                    ctaButton
                        .padding(.horizontal, AppSpacing.xl)
                        .padding(.bottom, AppSpacing.md)
                        .responsiveContentWidth(.reading)
                }
                .scaleEffect(leaving ? 1.08 : 1)
                .blur(radius: leaving ? 14 : 0)
                .opacity(leaving ? 0 : 1)

                ConfettiView(trigger: confetti)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .onChange(of: page) { _, _ in haptics.play(.selection) }
        #if DEBUG
        .task {
            // Debug builds: LUMI_ONBOARDING_PAGE=3 opens a page, LUMI_AUTOPLAY=1 presses through to the end.
            let environment = ProcessInfo.processInfo.environment
            if let start = environment["LUMI_ONBOARDING_PAGE"].flatMap(Int.init), steps.indices.contains(start) {
                page = start
            }
            guard environment["LUMI_AUTOPLAY"] != nil else { return }
            while !isFinishing {
                try? await Task.sleep(for: .seconds(2.5))
                advance()
            }
        }
        #endif
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            if page > 0 {
                CircleIconButton(systemName: "chevron.backward", size: Responsive.size(40), accessibilityKey: "common.back") {
                    goBack()
                }
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
            Spacer()
            if !isLastPage {
                Button(action: finish) {
                    Text("common.skip".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.horizontal, AppSpacing.md)
                        .padding(.vertical, AppSpacing.xs)
                        .background(AppColor.surface.opacity(0.75), in: Capsule())
                        .overlay(Capsule().strokeBorder(AppColor.shine.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(PressableStyle(pressedScale: 0.92))
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .padding(.horizontal, AppSpacing.lg)
        .frame(height: Responsive.size(52))
        .animation(AppAnimation.snappy, value: page)
    }

    // MARK: - Scene

    private func scene(size: CGSize) -> some View {
        let lumiSize = size.height * step.lumiSize
        let center = CGPoint(
            x: size.width / 2 + step.lumiOffset.x * size.width,
            y: size.height / 2 + step.lumiOffset.y * size.height
        )
        let layout = OnboardingSceneLayout(size: size, lumiCenter: center, lumiSize: lumiSize)

        return ZStack {
            Group {
                switch page {
                case 0: WelcomeScene(layout: layout)
                case 1: ChatDemoScene(layout: layout, mood: moodBinding(for: 1))
                case 2: GoalDemoScene(layout: layout, mood: moodBinding(for: 2))
                case 3: VoiceDemoScene(layout: layout)
                default: PrivacyScene(layout: layout)
                }
            }
            .id(page)
            .transition(sceneTransition)

            RingBurst(trigger: page, color: step.glow.first ?? AppColor.brand)
                .frame(width: lumiSize * 1.05, height: lumiSize * 1.05)
                .position(center)
                .animation(AppAnimation.transition, value: page)

            LumiStage(mood: sceneMood ?? step.mood, onPoke: { haptics.play(.poke) })
                .frame(width: lumiSize, height: lumiSize)
                .position(center)
                .animation(AppAnimation.transition, value: page)
        }
        .offset(x: dragOffset * 0.35)
        .rotation3DEffect(.degrees(Double(dragOffset) / 40), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
    }

    /// Lets a scene set Lumi's mood, but only while its page is the current one
    /// (a scene keeps running for a moment while it slides away).
    private func moodBinding(for scenePage: Int) -> Binding<LumiMood?> {
        Binding(
            get: { sceneMood },
            set: { value in
                guard page == scenePage, !isFinishing else { return }
                sceneMood = value
            }
        )
    }

    private var sceneTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let enter: Edge = goingForward ? .trailing : .leading
        let leave: Edge = goingForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: enter).combined(with: .opacity).combined(with: .scale(scale: 0.85)),
            removal: .move(edge: leave).combined(with: .opacity).combined(with: .scale(scale: 0.85))
        )
    }

    // MARK: - Text

    private var textBlock: some View {
        VStack(spacing: AppSpacing.sm) {
            WordReveal(text: step.titleKey.localized(), font: AppFont.largeTitle, highlightsLastWord: true)
                .id("title-\(page)")

            Text(step.subtitleKey.localized())
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .id("subtitle-\(page)")
                .entrance(.slideUp(distance: 14), delay: 0.35)
        }
        .frame(maxWidth: 520)
        .frame(minHeight: Responsive.size(118), alignment: .top)
    }

    // MARK: - Button

    private var ctaButton: some View {
        Button(action: advance) {
            HStack(spacing: AppSpacing.xs) {
                Text((isLastPage ? "onboarding.start" : "common.continue").localized())
                    .contentTransition(.interpolate)
                if isLastPage {
                    Image(systemName: "sparkles")
                        .symbolEffect(.bounce, value: ctaNudge)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Image(systemName: "arrow.forward")
                        .phaseAnimator(reduceMotion ? [0.0] : [0.0, 5.0]) { content, x in
                            content.offset(x: x)
                        } animation: { _ in .easeInOut(duration: 0.55) }
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .font(AppFont.button)
            .foregroundStyle(AppColor.textOnBrand)
            .frame(maxWidth: .infinity)
            .frame(height: AppControlSize.primaryButtonHeight)
            .background(AppColor.brandGradient, in: Capsule())
            .overlay(Capsule().strokeBorder(AppColor.shine.opacity(0.35), lineWidth: 1))
            .shimmer(isActive: isLastPage)
            .auroraEdge(Capsule(), isActive: isLastPage)
            .background {
                if isLastPage {
                    Capsule()
                        .fill(AppColor.premium.opacity(0.35))
                        .blur(radius: 18)
                        .phaseAnimator(reduceMotion ? [1.0] : [0.85, 1.1]) { content, scale in
                            content.scaleEffect(scale)
                        } animation: { _ in .easeInOut(duration: 1.2) }
                        .transition(.opacity)
                }
            }
            .appShadow(.card)
            .keyframeAnimator(initialValue: 1.0, trigger: ctaNudge) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                SpringKeyframe(1.08, duration: 0.15)
                SpringKeyframe(0.97, duration: 0.15)
                SpringKeyframe(1.0, duration: 0.25)
            }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.96))
        .disabled(isFinishing)
        .animation(AppAnimation.snappy, value: isLastPage)
        .accessibilityLabel((isLastPage ? "onboarding.start" : "common.continue").localized())
    }

    // MARK: - Gestures

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let atEdge = (page == 0 && value.translation.width > 0) || (isLastPage && value.translation.width < 0)
                dragOffset = value.translation.width * (atEdge ? 0.25 : 1)
            }
            .onEnded { value in
                let distance = value.predictedEndTranslation.width
                withAnimation(AppAnimation.bouncy) { dragOffset = 0 }
                if distance < -90 {
                    if isLastPage {
                        // Nothing further to swipe to: point at the button instead.
                        haptics.play(.rejected)
                        ctaNudge += 1
                    } else {
                        advance()
                    }
                } else if distance > 90 {
                    goBack()
                }
            }
    }

    // MARK: - Actions

    private func advance() {
        guard !isFinishing else { return }
        if isLastPage {
            finish()
            return
        }
        goingForward = true
        withAnimation(AppAnimation.transition) {
            sceneMood = nil
            page += 1
        }
    }

    private func goBack() {
        guard page > 0, !isFinishing else { return }
        goingForward = false
        withAnimation(AppAnimation.transition) {
            sceneMood = nil
            page -= 1
        }
    }

    /// Celebrates, then opens the app. Runs once, whatever is tapped twice.
    private func finish() {
        guard !isFinishing else { return }
        isFinishing = true
        haptics.play(.celebrate)
        confetti += 1
        withAnimation(AppAnimation.snappy) { sceneMood = .happy }
        if !reduceMotion {
            withAnimation(.easeIn(duration: 0.4).delay(0.42)) { leaving = true }
        }

        let router = router
        let settings = settings
        let account = account
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            settings.hasCompletedOnboarding = true
            router.switchFlow(to: .main)
            try? await Task.sleep(for: .seconds(1.0))
            if !account.isPremium { router.present(.paywall) }
        }
    }
}

// MARK: - Title

/// A title whose words rise in one by one, unblurring; the highlighted word (the
/// one with "Premium" in it, else the last) wears the brand gradient. Right-to-left
/// languages get the whole title as one text, so mixed Arabic and Latin words keep
/// their reading order.
struct WordReveal: View {

    let text: String
    var font: Font
    var highlightsLastWord = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var shown = false

    var body: some View {
        let words = text.split(separator: " ").map(String.init)
        let highlighted = highlightsLastWord
            ? (words.lastIndex { $0.localizedCaseInsensitiveContains("Premium") } ?? words.count - 1)
            : nil
        Group {
            if layoutDirection == .rightToLeft {
                rightToLeftTitle(words, highlighted: highlighted)
            } else {
                wordByWordTitle(words, highlighted: highlighted)
            }
        }
        .onAppear { shown = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }

    private var highlightGradient: LinearGradient {
        LinearGradient(colors: [AppColor.orbDeep, AppColor.premium], startPoint: .leading, endPoint: .trailing)
    }

    /// One `Text`, so the system orders Arabic and Latin runs correctly.
    private func rightToLeftTitle(_ words: [String], highlighted: Int?) -> some View {
        words.enumerated().reduce(Text(verbatim: "")) { title, item in
            let space = item.offset == 0 ? Text(verbatim: "") : Text(verbatim: " ")
            let word = item.offset == highlighted
                ? Text(item.element).foregroundStyle(highlightGradient)
                : Text(item.element).foregroundStyle(AppColor.textPrimary)
            return title + space + word
        }
        .font(font)
        .multilineTextAlignment(.center)
        .opacity(shown ? 1 : 0)
        .offset(y: shown || reduceMotion ? 0 : 20)
        .blur(radius: shown || reduceMotion ? 0 : 8)
        .animation(.spring(response: 0.55, dampingFraction: 0.72).delay(0.05), value: shown)
    }

    private func wordByWordTitle(_ words: [String], highlighted: Int?) -> some View {
        CenteredFlowLayout(spacing: Responsive.size(9), lineSpacing: 0) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                wordView(word, isLast: index == highlighted)
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown || reduceMotion ? 0 : 20)
                    .blur(radius: shown || reduceMotion ? 0 : 8)
                    .scaleEffect(shown || reduceMotion ? 1 : 0.85)
                    .animation(
                        .spring(response: 0.55, dampingFraction: 0.72).delay(0.05 + Double(index) * 0.08),
                        value: shown
                    )
            }
        }
    }

    @ViewBuilder
    private func wordView(_ word: String, isLast: Bool) -> some View {
        // fixedSize: a word is measured once and must never be squeezed into "Wh…".
        if isLast {
            Text(word).font(font).fixedSize().foregroundStyle(highlightGradient)
        } else {
            Text(word).font(font).fixedSize().foregroundStyle(AppColor.textPrimary)
        }
    }
}

/// Lays views out in centred lines, wrapping when a line is full.
struct CenteredFlowLayout: Layout {

    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        // Never report an infinite width: offered unlimited space, take what the words need
        // (an infinite width became a NaN position in right-to-left layouts and crashed).
        let proposed = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: proposed ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(for: subviews, width: bounds.width)
        let available = bounds.width.isFinite ? bounds.width : (rows.map(\.width).max() ?? 0)
        let originX = bounds.minX.isFinite ? bounds.minX : (bounds.maxX.isFinite ? bounds.maxX - available : 0)
        var y = bounds.minY.isFinite ? bounds.minY : 0
        for row in rows {
            var x = originX + (available - row.width) / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > width, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - Progress

/// Capsules: done ones tinted, the current one long, glowing and shimmering.
struct OnboardingProgress: View {

    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(fill(for: index))
                    .frame(width: index == current ? 30 : 8, height: 8)
                    .shimmer(isActive: index == current)
                    .shadow(color: index == current ? AppColor.brand.opacity(0.45) : .clear, radius: 6)
            }
        }
        .animation(AppAnimation.bouncy, value: current)
        .accessibilityElement()
        .accessibilityValue("\(current + 1) / \(count)")
    }

    private func fill(for index: Int) -> AnyShapeStyle {
        if index == current { return AnyShapeStyle(AppColor.brandGradient) }
        if index < current { return AnyShapeStyle(AppColor.brand.opacity(0.45)) }
        return AnyShapeStyle(AppColor.textTertiary.opacity(0.35))
    }
}

// MARK: - Background

/// The sky gradient with three soft glows that drift slowly and take the
/// page's colours. Glows are radial gradients (no live blur), so they cost
/// almost nothing to draw.
struct OnboardingBackground: View {

    let colors: [Color]
    var fillsScreen = true
    var drifts = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                AppColor.heroGradient
                glow(0, diameter: size.width * 1.2)
                    .offset(x: size.width * (drift ? 0.3 : -0.25), y: size.height * (drift ? -0.12 : -0.28))
                glow(1, diameter: size.width * 1.05)
                    .offset(x: size.width * (drift ? -0.3 : 0.28), y: size.height * (drift ? 0.08 : -0.04))
                glow(2, diameter: size.width * 0.95)
                    .offset(x: size.width * (drift ? 0.22 : -0.2), y: size.height * (drift ? 0.3 : 0.18))
            }
            .frame(width: size.width, height: size.height)
        }
        .clipped()
        .ignoresSafeArea(.all, edges: fillsScreen ? .all : [])
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 0.9), value: colors)
        .onAppear {
            guard !reduceMotion, drifts else { return }
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func glow(_ index: Int, diameter: CGFloat) -> some View {
        let color = colors.indices.contains(index) ? colors[index] : AppColor.lumiGlow
        return Circle()
            .fill(RadialGradient(colors: [color.opacity(0.24), color.opacity(0)], center: .center, startRadius: 0, endRadius: diameter / 2))
            .frame(width: diameter, height: diameter)
    }
}

/// Tiny four-point stars drifting upwards and twinkling.
struct SparkleField: View {

    var fillsScreen = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Sparkle {
        let x: Double
        let speed: Double
        let size: Double
        let phase: Double
    }

    private let sparkles: [Sparkle] = (0..<22).map { index in
        let seed = Double(index)
        return Sparkle(
            x: (seed * 0.618).truncatingRemainder(dividingBy: 1),
            speed: 0.018 + (seed * 0.37).truncatingRemainder(dividingBy: 1) * 0.03,
            size: 5 + (seed * 0.53).truncatingRemainder(dividingBy: 1) * 7,
            phase: (seed * 0.29).truncatingRemainder(dividingBy: 1)
        )
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                for sparkle in sparkles {
                    let progress = (sparkle.phase + time * sparkle.speed).truncatingRemainder(dividingBy: 1)
                    let x = sparkle.x * size.width + 12 * sin(time * 0.6 + sparkle.phase * 6)
                    let y = size.height * (1.05 - progress * 1.1)
                    let twinkle = (sin(time * 2.5 + sparkle.phase * 10) + 1) / 2
                    var layer = canvas
                    layer.opacity = (0.25 + 0.6 * twinkle) * sin(progress * .pi)
                    layer.translateBy(x: x, y: y)
                    layer.fill(Self.star(size: sparkle.size * (0.7 + 0.3 * twinkle)), with: .color(AppColor.shine))
                    layer.fill(Self.star(size: sparkle.size * 0.45), with: .color(AppColor.lumiGlow))
                }
            }
        }
        .ignoresSafeArea(.all, edges: fillsScreen ? .all : [])
        .allowsHitTesting(false)
    }

    private static func star(size: Double) -> Path {
        var path = Path()
        let r = size / 2
        let inner = r * 0.28
        path.move(to: CGPoint(x: 0, y: -r))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: inner, y: -inner))
        path.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: inner, y: inner))
        path.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -inner, y: inner))
        path.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: -inner, y: -inner))
        return path
    }
}
