//
//  CommonViews.swift
//  Lumi
//
//  Small building blocks shared by many screens.
//

import Localize_Swift
import SwiftUI

// MARK: - Header for pushed screens

/// Back chevron, centred title, optional trailing control. Pushed screens
/// hide the system bar and use this.
struct PushedScreenHeader<Trailing: View>: View {

    let titleKey: String
    @ViewBuilder var trailing: Trailing

    @Environment(AppRouter.self) private var router

    var body: some View {
        ZStack {
            Text(titleKey.localized())
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, AppControlSize.minimumTapTarget + AppSpacing.lg)
            HStack(spacing: 0) {
                BarIconButton(systemName: "chevron.backward", accessibilityKey: "common.back") {
                    router.pop()
                }
                Spacer()
                trailing
            }
        }
        .padding(.horizontal, AppSpacing.xs)
        .frame(height: Responsive.size(52))
    }
}

/// The bar at the top of Chat, Ideas and Goals: the sidebar button, a title
/// (often a menu) and trailing buttons.
struct TopBar<Title: View, Trailing: View>: View {

    @ViewBuilder var title: Title
    @ViewBuilder var trailing: Trailing

    @Environment(AppRouter.self) private var router

    var body: some View {
        HStack(spacing: 2) {
            BarIconButton(accessibilityKey: "sidebar.open") { router.toggleSidebar() }
            title
            Spacer(minLength: AppSpacing.xs)
            trailing
        }
        .padding(.horizontal, AppSpacing.xs)
        .frame(height: Responsive.size(52))
    }
}

/// A title with a small chevron, for top-bar menus.
struct TopBarTitle: View {
    let text: String
    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
            Image(systemName: "chevron.forward")
                .font(.system(size: Responsive.size(12), weight: .bold))
                .foregroundStyle(AppColor.textTertiary)
        }
        .contentShape(Rectangle())
    }
}

extension PushedScreenHeader where Trailing == EmptyView {
    init(titleKey: String) {
        self.titleKey = titleKey
        self.trailing = EmptyView()
    }
}

// MARK: - Search

struct SearchField: View {

    @Binding var text: String
    let promptKey: String
    var isFocused: FocusState<Bool>.Binding?

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppColor.textSecondary)
            field
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    withAnimation(AppAnimation.quick) { text = "" }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColor.textTertiary)
                }
                .buttonStyle(.plain)
                .transition(.appPop)
                .accessibilityLabel("common.clear".localized())
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .frame(height: Responsive.size(46))
        .background(AppColor.surfaceRaised, in: Capsule())
        .animation(AppAnimation.snappy, value: text.isEmpty)
    }

    @ViewBuilder
    private var field: some View {
        let base = TextField("", text: $text, prompt: Text(promptKey.localized()).foregroundStyle(AppColor.textTertiary))
        if let isFocused {
            base.focused(isFocused)
        } else {
            base
        }
    }
}

// MARK: - Labels & tiles

/// A small grey section caption ("Connected", "Available").
struct SectionLabel: View {
    let key: String
    var body: some View {
        Text(key.localized())
            .font(AppFont.footnoteMedium)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.xs)
    }
}

/// A rounded square holding an SF Symbol or an emoji.
struct IconTile: View {

    var symbol: String?
    var emoji: String?
    var tint: Color = AppColor.brand
    var background: Color = AppColor.brandSoft
    var size: CGFloat = AppControlSize.rowIcon

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(background)
            if let emoji {
                Text(emoji).font(.system(size: size * 0.55))
            } else if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Emoji with a soft 3D look: a glossy bubble behind it and a gentle float.
struct EmojiBadge: View {

    let emoji: String
    var size: CGFloat = Responsive.size(48)
    var floats = false

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.56))
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    LinearGradient(colors: [AppColor.surface, AppColor.surfaceMuted], startPoint: .top, endPoint: .bottom)
                )
            )
            .overlay(Circle().strokeBorder(AppColor.shine.opacity(0.7), lineWidth: 1))
            .appShadow(.card)
            .modifier(OptionalFloat(isOn: floats))
    }
}

private struct OptionalFloat: ViewModifier {
    let isOn: Bool
    func body(content: Content) -> some View {
        if isOn { content.floating(amplitude: 5, duration: 2.0) } else { content }
    }
}

// MARK: - Empty state

struct EmptyStateView: View {

    let emoji: String
    let titleKey: String
    let messageKey: String
    var actionKey: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            EmojiBadge(emoji: emoji, size: Responsive.size(76), floats: true)
                .entrance(.pop())
            Text(titleKey.localized())
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
                .entrance(.slideUp(), delay: 0.08)
            Text(messageKey.localized())
                .font(AppFont.subheadline)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .entrance(.slideUp(), delay: 0.14)
            if let actionKey, let action {
                PrimaryButton(title: actionKey.localized(), systemImage: "plus", action: action)
                    .frame(maxWidth: 260)
                    .padding(.top, AppSpacing.xs)
                    .entrance(.slideUp(), delay: 0.2)
            }
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Premium badge

struct PremiumBadge: View {
    var compact = false
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "crown.fill")
            if !compact { Text("plan.premium".localized()) }
        }
        .font(AppFont.caption)
        .foregroundStyle(AppColor.textOnPremium)
        .padding(.horizontal, compact ? 6 : 9)
        .padding(.vertical, 4)
        .background(AppColor.premiumGradient, in: Capsule())
    }
}

// MARK: - Background

/// The sky gradient with two soft drifting glows, behind hero screens.
struct HeroBackground: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        // The glows sit in an overlay so they never widen the screen's layout.
        AppColor.heroGradient
            .overlay {
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [AppColor.orbMid.opacity(0.18), AppColor.orbMid.opacity(0)], center: .center, startRadius: 0, endRadius: 220))
                        .frame(width: 440, height: 440)
                        .offset(x: drift ? 90 : -70, y: drift ? -180 : -120)
                    Circle()
                        .fill(RadialGradient(colors: [AppColor.premium.opacity(0.12), AppColor.premium.opacity(0)], center: .center, startRadius: 0, endRadius: 210))
                        .frame(width: 420, height: 420)
                        .offset(x: drift ? -100 : 80, y: drift ? 220 : 160)
                }
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) { drift = true }
        }
    }
}
