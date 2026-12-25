//
//  PaywallView.swift
//  Lumi
//
//  Premium, on one screen that never scrolls (laid out like the Celebs app's
//  paywall): close on top, the mascot with the perks circling it, the title
//  rising word by word, the benefits card, the plans (Weekly, Monthly, Yearly
//  as three columns), the button, then Privacy Policy · Terms · Restore.
//  Motion is kept light so it never stutters: entrances play once; only the
//  mascot, the orbit and the button's shine keep moving. Everything sizes itself to the phone's height (compact / regular /
//  roomy), so it fits from the smallest iPhone to the largest.
//
//  Prices come from the App Store (shown at once from the last saved list);
//  the purchase is verified by the server, which then reports the plan.
//

import Localize_Swift
import StoreKit
import SwiftUI

struct PaywallView: View {

    @Environment(AppRouter.self) private var router
    @Environment(PurchaseManager.self) private var purchases
    @Environment(AccountStore.self) private var account
    @Environment(AppSettings.self) private var settings
    @Environment(\.haptics) private var haptics
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model = PaywallViewModel()
    @State private var confetti = 0
    @State private var showsClose = false
    @State private var lumiMood: LumiMood = .wave

    private let features: [(symbol: String, key: String, tint: Color)] = [
        ("infinity", "paywall.feature.unlimited", AppColor.premium),
        ("wand.and.stars", "paywall.feature.images", AppColor.accentPink),
        ("waveform", "paywall.feature.voice", AppColor.chipBlue),
        ("target", "paywall.feature.goals", AppColor.chipGreen)
    ]

    private var subscriptionPlans: [PlanInfo] { purchases.plans.filter { $0.product != nil } }
    private var isWorking: Bool { purchases.purchasingID != nil || purchases.isRestoring }

    var body: some View {
        GeometryReader { proxy in
            let density = PaywallDensity(height: proxy.size.height)

            ZStack {
                AuroraBackground(colors: [AppColor.premium, AppColor.orbMid, AppColor.accentPink], intensity: 0.3, moves: false)

                VStack(spacing: 0) {
                    topBar

                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        hero(density)
                        Spacer(minLength: density.gap)
                        featuresCard(density)
                        Spacer(minLength: density.gap)
                        Group {
                            if account.isPremium {
                                activePlan
                                    .transition(.blurReplace)
                            } else {
                                plansSection(density)
                                    .transition(.blurReplace)
                            }
                        }
                        Spacer(minLength: density.gap)
                        ctaSection(density)
                        Spacer(minLength: 4)
                        footer(density)
                    }
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.bottom, AppSpacing.xxs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .responsiveContentWidth(.reading)
                }

                if isWorking && model.celebration == nil {
                    ConnectingOverlay()
                        .transition(.opacity)
                        .zIndex(1)
                }

                if let celebration = model.celebration {
                    PremiumCelebration(textKey: celebration)
                        .transition(.opacity)
                        .zIndex(2)
                }

                ConfettiView(trigger: confetti)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .zIndex(3)
            }
        }
        #if DEBUG
        // LUMI_PAYWALL_SIZE=375x647 squeezes the paywall to a small iPhone's size (layout checks).
        .frame(width: Self.debugSize?.width, height: Self.debugSize?.height)
        .border(Self.debugSize == nil ? Color.clear : AppColor.danger, width: 1)
        #endif
        .animation(AppAnimation.standard, value: account.isPremium)
        .animation(AppAnimation.standard, value: isWorking)
        .animation(AppAnimation.bouncy, value: purchases.plans)
        .alert(
            model.notice?.title ?? "",
            isPresented: Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })
        ) {
            Button("common.ok".localized()) { model.notice = nil }
        } message: {
            Text(model.notice?.message ?? "")
        }
        .onChange(of: model.celebration) { _, value in
            guard value != nil else { return }
            lumiMood = .happy
            confetti += 1
            Task {
                try? await Task.sleep(for: .seconds(2.2))
                router.dismissFullScreen()
            }
        }
        .onChange(of: purchases.plans) { _, plans in model.syncDefaultSelection(plans) }
        .task {
            model.syncDefaultSelection(purchases.plans)
            await purchases.loadProducts()
            model.syncDefaultSelection(purchases.plans)
        }
        .task {
            try? await Task.sleep(for: .seconds(0.3))
            withAnimation(AppAnimation.bouncy) { showsClose = true }
            try? await Task.sleep(for: .seconds(1.9))
            lumiMood = .idle
        }
        #if DEBUG
        .task {
            // Debug builds: LUMI_DEMO_CELEBRATE=1 plays the purchase celebration (nothing is bought).
            guard ProcessInfo.processInfo.environment["LUMI_DEMO_CELEBRATE"] != nil else { return }
            try? await Task.sleep(for: .seconds(1.5))
            model.celebrate("toast.premium_welcome", haptics: haptics)
        }
        #endif
    }

    #if DEBUG
    private static let debugSize: CGSize? = {
        guard let spec = ProcessInfo.processInfo.environment["LUMI_PAYWALL_SIZE"] else { return nil }
        let parts = spec.split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? CGSize(width: parts[0], height: parts[1]) : nil
    }()
    #endif

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            CircleIconButton(systemName: "xmark", size: Responsive.size(36), accessibilityKey: "common.close") {
                router.dismissFullScreen()
            }
            .opacity(showsClose ? 1 : 0)
            .scaleEffect(showsClose ? 1 : 0.4)

            Spacer()
        }
        .padding(.horizontal, AppSpacing.md)
        .frame(height: Responsive.size(48))
    }

    // MARK: - Hero

    private func hero(_ density: PaywallDensity) -> some View {
        VStack(spacing: density == .compact ? 4 : AppSpacing.xs) {
            PerkOrbit(size: Responsive.size(density.lumi)) {
                LumiStage(mood: lumiMood, onPoke: { haptics.play(.poke) })
            }
            .entrance(.pop(from: 0.4))

            WordReveal(
                text: String(format: (account.isPremium ? "paywall.active.title" : "paywall.title").localized(), settings.assistantName),
                font: density.titleFont,
                highlightsLastWord: true
            )
            .id(account.isPremium)

            Text((account.isPremium ? "paywall.active.subtitle" : "paywall.subtitle").localized())
                .font(density == .compact ? AppFont.footnote : AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .contentTransition(.opacity)
                .entrance(.slideUp(distance: 12), delay: 0.4)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Benefits

    private func featuresCard(_ density: PaywallDensity) -> some View {
        VStack(spacing: 2) {
            ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                featureRow(index: index, feature: feature, density: density)
                    .entrance(.slideLeading(), delay: 0.2 + Double(index) * 0.07)
            }
        }
        .padding(density == .compact ? 6 : AppSpacing.xs)
        .background(AppColor.surface.opacity(0.88), in: RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous).strokeBorder(AppColor.shine.opacity(0.6), lineWidth: 1))
        .appShadow(.subtle)
    }

    private func featureRow(index: Int, feature: (symbol: String, key: String, tint: Color), density: PaywallDensity) -> some View {
        let iconSize = Responsive.size(density == .compact ? 26 : 32)
        return HStack(spacing: AppSpacing.sm) {
            Image(systemName: feature.symbol)
                .font(.system(size: iconSize * 0.45, weight: .bold))
                .foregroundStyle(AppColor.textOnPremium)
                .frame(width: iconSize, height: iconSize)
                .background(
                    LinearGradient(colors: [feature.tint, feature.tint.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Circle()
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(feature.key.localized())
                    .font(density == .compact ? AppFont.subheadlineMedium : AppFont.bodyMedium)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if density.showsSubtitles {
                    Text((feature.key + ".sub").localized())
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "checkmark")
                .font(.system(size: Responsive.size(12), weight: .heavy))
                .foregroundStyle(feature.tint)
                .entrance(.pop(from: 0.1), delay: 0.55 + Double(index) * 0.09)
        }
        .padding(.horizontal, AppSpacing.xs)
        .padding(.vertical, density.rowPadding)
    }

    // MARK: - Plans

    @ViewBuilder
    private func plansSection(_ density: PaywallDensity) -> some View {
        VStack(spacing: density == .compact ? 6 : AppSpacing.xs) {
            if purchases.plans.isEmpty {
                if purchases.loadState == .failed {
                    unavailableCard
                } else {
                    placeholders(density)
                }
            } else {
                HStack(spacing: AppSpacing.xs) {
                    ForEach(Array(subscriptionPlans.enumerated()), id: \.element.id) { index, plan in
                        if let id = plan.product {
                            PlanColumn(plan: plan, id: id, isSelected: model.selected == id, density: density) {
                                model.select(id, haptics: haptics)
                            }
                            .entrance(.slideUp(distance: 18), delay: 0.25 + Double(index) * 0.06)
                        }
                    }
                }
                .padding(.top, 9)
            }
        }
        .animation(AppAnimation.snappy, value: model.selected)
    }

    private func placeholders(_ density: PaywallDensity) -> some View {
        VStack(spacing: AppSpacing.xs) {
            HStack(spacing: AppSpacing.xs) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
                        .fill(AppColor.surface.opacity(0.9))
                        .frame(height: Responsive.size(density == .compact ? 112 : 136))
                        .shimmer()
                }
            }
            .padding(.top, 9)
        }
        .transition(.opacity)
    }

    private var unavailableCard: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: "wifi.exclamationmark")
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textTertiary)
                .symbolEffect(.variableColor.iterative.reversing, options: .repeating)
            Text("paywall.unavailable".localized())
                .font(AppFont.subheadline)
                .foregroundStyle(AppColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity)
        .background(AppColor.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
        .transition(.opacity)
    }

    // MARK: - Already Premium

    /// Shown instead of the plans when the server says this device is Premium.
    private var activePlan: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: "crown.fill")
                .font(.system(size: Responsive.size(18), weight: .bold))
                .foregroundStyle(AppColor.textOnPremium)
                .frame(width: Responsive.size(44), height: Responsive.size(44))
                .background(AppColor.premiumGradient, in: Circle())
                .symbolEffect(.bounce, value: account.isPremium)
            VStack(alignment: .leading, spacing: 2) {
                Text("plan.premium".localized())
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                if let detail = account.premiumDetailText {
                    Text(detail)
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
            if account.plan?.isLifetime == false {
                Button("settings.manage_subscription".localized()) { openURL(AppLinks.manageSubscriptions) }
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.premium)
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity)
        .background(AppColor.premiumSoft, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous).strokeBorder(AppColor.premiumGradient, lineWidth: 1.5))
    }

    // MARK: - Button

    private func ctaSection(_ density: PaywallDensity) -> some View {
        let ready = purchases.isReadyToBuy(model.selected)
        let needsRetry = purchases.loadState == .failed && !ready
        return VStack(spacing: 6) {
            if account.isPremium {
                PrimaryButton(title: "paywall.active.continue".localized(), systemImage: "arrow.forward") {
                    router.dismissFullScreen()
                }
            } else if needsRetry {
                PrimaryButton(title: "common.retry".localized(), systemImage: "arrow.clockwise") {
                    Task { await purchases.loadProducts() }
                }
            } else {
                PrimaryButton(
                    title: model.ctaTitle(in: purchases.plans),
                    systemImage: "arrow.forward",
                    isLoading: !ready,
                    shimmers: true
                ) {
                    Task { await model.buy(purchases: purchases, haptics: haptics) }
                }
                .background {
                    Capsule()
                        .fill(AppColor.premium.opacity(0.28))
                        .blur(radius: 16)
                        .offset(y: 4)
                }
                .disabled(!ready || isWorking)
            }

            links
        }
    }

    /// Right under the button: Privacy Policy · Terms · Restore (`LegalLinks`).
    private var links: some View {
        LegalLinks(showsRestore: !account.isPremium, isRestoring: purchases.isRestoring) {
            Task { await model.restore(purchases: purchases, haptics: haptics) }
        }
        .padding(.top, 4)
    }

    // MARK: - Footer

    private func footer(_ density: PaywallDensity) -> some View {
        VStack(spacing: 3) {
            if !account.isPremium {
                Text("paywall.disclosure.short".localized())
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Sizes

/// How much room the screen has, from the smallest iPhone to the largest and iPad.
private enum PaywallDensity {
    case compact, regular, roomy

    init(height: CGFloat) {
        self = height >= 790 ? .roomy : height >= 680 ? .regular : .compact
    }

    var lumi: CGFloat {
        switch self {
        case .compact: 72
        case .regular: 100
        case .roomy: 118
        }
    }

    var titleFont: Font {
        self == .compact ? AppFont.title2 : AppFont.title
    }

    var showsSubtitles: Bool { self == .roomy }

    var gap: CGFloat {
        switch self {
        case .compact: 6
        case .regular: 10
        case .roomy: 14
        }
    }

    var rowPadding: CGFloat {
        switch self {
        case .compact: 3
        case .regular: 6
        case .roomy: 7
        }
    }
}

// MARK: - Plan views

/// A subscription plan as a column: name, price, period and the weekly price.
/// The chosen one glows, grows and shows a check; Yearly wears "Best value".
private struct PlanColumn: View {

    let plan: PlanInfo
    let id: PremiumProduct
    let isSelected: Bool
    let density: PaywallDensity
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
        Button(action: action) {
            VStack(spacing: density == .compact ? 3 : 5) {
                Text(id.titleKey.localized())
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(isSelected ? AppColor.textPrimary : AppColor.textSecondary)
                Text(plan.displayPrice)
                    .font(density == .roomy ? AppFont.title : AppFont.title2)
                    .contentTransition(.numericText())
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(plan.periodText)
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textTertiary)
                    .lineLimit(1)
                Text(plan.weeklyPrice.map { String(format: "paywall.per_week_short".localized(), $0) } ?? " ")
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.premium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(plan.weeklyPrice == nil ? Color.clear : AppColor.premiumSoft, in: Capsule())
                Label(plan.trialText, systemImage: "gift.fill")
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.success)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .opacity(plan.offersTrial ? 1 : 0)
                    .accessibilityHidden(!plan.offersTrial)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, density == .compact ? 12 : 16)
            .padding(.horizontal, 4)
            .background(isSelected ? AppColor.premiumSoft : AppColor.surface.opacity(0.92), in: shape)
            .overlay(shape.strokeBorder(isSelected ? AnyShapeStyle(AppColor.premiumGradient) : AnyShapeStyle(AppColor.separator),
                                        lineWidth: isSelected ? 2 : 1))
            .overlay(alignment: .top) {
                if id == .yearly {
                    Text("paywall.best_value".localized())
                        .font(AppFont.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(AppColor.textOnPremium)
                        .padding(.horizontal, AppSpacing.xs)
                        .padding(.vertical, 3)
                        .background(AppColor.premiumGradient, in: Capsule())
                        // Clear of the checkmark in the corner; long words shrink instead.
                        .padding(.horizontal, Responsive.size(16))
                        .offset(y: -10)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: Responsive.size(16)))
                        .foregroundStyle(AppColor.premium)
                        .background(AppColor.surface, in: Circle())
                        .offset(x: 5, y: -5)
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                }
            }
            .scaleEffect(isSelected ? 1.04 : 1)
            .shadow(color: AppColor.premium.opacity(isSelected ? 0.25 : 0), radius: 12, y: 4)
            .zIndex(isSelected ? 1 : 0)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.95, pressHaptic: nil))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// "Connecting to the App Store…": a frosted card with a spinning rainbow ring.
private struct ConnectingOverlay: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: AppSpacing.md) {
                ZStack {
                    Circle()
                        .strokeBorder(AppColor.premiumSoft, lineWidth: 5)
                    TimelineView(.animation(paused: reduceMotion)) { context in
                        let degrees = (context.date.timeIntervalSinceReferenceDate * 300).truncatingRemainder(dividingBy: 360)
                        Circle()
                            .trim(from: 0, to: 0.32)
                            .stroke(
                                AngularGradient(colors: [AppColor.orbMid, AppColor.premium, AppColor.accentPink], center: .center),
                                style: StrokeStyle(lineWidth: 5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(degrees))
                    }
                    Image(systemName: "crown.fill")
                        .font(.system(size: Responsive.size(20), weight: .bold))
                        .foregroundStyle(AppColor.premium)
                        .symbolEffect(.pulse, options: .repeating)
                }
                .frame(width: Responsive.size(60), height: Responsive.size(60))

                Text("paywall.connecting".localized())
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .padding(AppSpacing.xl)
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
            .appShadow(.card)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A glossy purple badge with sparkles that twinkle, at the top of the paywall.
private struct PremiumSparkleBadge: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .fill(AppColor.premium.opacity(0.18))
                .frame(width: Responsive.size(104), height: Responsive.size(104))
                .phaseAnimator(reduceMotion ? [1.0] : [0.9, 1.12]) { content, scale in
                    content.scaleEffect(scale).opacity(2.1 - scale)
                } animation: { _ in .easeInOut(duration: 1.4) }

            Image(systemName: "sparkles")
                .font(.system(size: Responsive.size(34), weight: .semibold))
                .foregroundStyle(AppColor.textOnPremium)
                .symbolEffect(.pulse, options: .repeating)
                .frame(width: Responsive.size(76), height: Responsive.size(76))
                .background(AppColor.premiumGradient, in: Circle())
                .overlay(Circle().strokeBorder(AppColor.shine.opacity(0.4), lineWidth: 1))
                .shimmer()
                .shadow(color: AppColor.premium.opacity(0.4), radius: 18, y: 6)
        }
        .accessibilityHidden(true)
    }
}

/// Lumi with the Premium perks circling it on a tilted ring: the icons pass
/// behind Lumi, then come round in front, larger and brighter.
private struct PerkOrbit<Center: View>: View {

    let size: CGFloat
    @ViewBuilder var center: Center

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let symbols = ["crown.fill", "infinity", "wand.and.stars", "waveform", "target"]

    var body: some View {
        ZStack {
            ring(front: false)
            center.frame(width: size, height: size)
            ring(front: true)
        }
        .frame(width: size * 1.8, height: size * 1.12)
        .accessibilityElement(children: .contain)
    }

    private func ring(front: Bool) -> some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3_600)
            ZStack {
                ForEach(symbols.indices, id: \.self) { index in
                    let angle = time * 0.5 + Double(index) / Double(symbols.count) * 2 * .pi
                    let depth = sin(angle)
                    if (depth >= 0) == front {
                        chip(symbols[index], depth: depth)
                            .offset(x: cos(angle) * size * 0.8,
                                    y: depth * size * 0.2 - cos(angle) * size * 0.1 + size * 0.05)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func chip(_ symbol: String, depth: Double) -> some View {
        let nearness = (depth + 1) / 2
        return Image(systemName: symbol)
            .font(.system(size: Responsive.size(13), weight: .bold))
            .foregroundStyle(AppColor.textOnPremium)
            .frame(width: Responsive.size(32), height: Responsive.size(32))
            .background(AppColor.premiumGradient, in: Circle())
            .overlay(Circle().strokeBorder(AppColor.shine.opacity(0.5), lineWidth: 1))
            .scaleEffect(0.68 + 0.38 * nearness)
            .opacity(0.4 + 0.6 * nearness)
    }
}

/// "Welcome to Premium": the badge spins in with rippling rings over a frosted screen.
private struct PremiumCelebration: View {

    let textKey: String

    @State private var shown = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: AppSpacing.lg) {
                ZStack {
                    RingBurst(trigger: shown, color: AppColor.premium)
                        .frame(width: Responsive.size(200), height: Responsive.size(200))
                    PremiumSparkleBadge()
                        .scaleEffect(shown ? 1.2 : 0.2)
                        .rotationEffect(.degrees(shown ? 0 : -120))
                }
                .frame(height: Responsive.size(200))

                Text(textKey.localized())
                    .font(AppFont.title)
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : 18)
                    .blur(radius: shown ? 0 : 6)
            }
            .padding(AppSpacing.xl)
        }
        .onAppear {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.6)) { shown = true }
        }
        .accessibilityElement(children: .combine)
    }
}
