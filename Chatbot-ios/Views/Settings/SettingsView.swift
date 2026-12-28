//
//  SettingsView.swift
//  Lumi
//
//  Everything the user can manage: plan, the assistant's name and voice,
//  appearance, language, haptics, purchases, data, support (Contact us, Rate,
//  Share) and legal (Privacy Policy, Terms of Use). Links come from `AppLinks`.
//

import Localize_Swift
import StoreKit
import SwiftUI
import UIKit

struct SettingsView: View {

    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(AccountStore.self) private var account
    @Environment(PurchaseManager.self) private var purchases
    @Environment(ChatController.self) private var chat
    @Environment(ConversationStore.self) private var conversations
    @Environment(GoalStore.self) private var goals
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.localization) private var localization
    @Environment(\.haptics) private var haptics
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var settings = settings
        @Bindable var haptics = haptics

        VStack(spacing: 0) {
            PushedScreenHeader(titleKey: "settings.title")

            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    PlanCardView()
                        .entrance(.pop(from: 0.92))

                    SettingsGroup(titleKey: "settings.section.assistant", index: 1) {
                        SettingsRow(symbol: "face.smiling", titleKey: "settings.personalize", value: settings.assistantName) {
                            router.push(.personalize)
                        }
                        SettingsDivider()
                        SettingsRow(symbol: "waveform", titleKey: "settings.voice") {
                            router.push(.voiceSettings)
                        }
                        SettingsDivider()
                        SettingsToggleRow(symbol: "speaker.wave.2", titleKey: "settings.auto_read", isOn: $settings.autoReadReplies)
                    }

                    SettingsGroup(titleKey: "settings.section.app", index: 2) {
                        AppearancePicker(selection: $settings.appearance)
                            .padding(AppSpacing.sm)
                        SettingsDivider()
                        SettingsRow(symbol: "square.grid.3x3.square", titleKey: "connect.title") {
                            router.push(.connectedApps)
                        }
                        SettingsDivider()
                        SettingsRow(symbol: "globe", titleKey: "settings.language", value: localization.language.endonym) {
                            router.push(.languageSelection)
                        }
                        SettingsDivider()
                        SettingsToggleRow(symbol: "hand.tap", titleKey: "settings.haptics", isOn: $haptics.isEnabled)
                    }

                    SettingsGroup(titleKey: "settings.section.purchases", index: 3) {
                        SettingsRow(symbol: "arrow.clockwise", titleKey: "paywall.restore", isLoading: purchases.isRestoring) {
                            Task {
                                let restored = await purchases.restore()
                                toasts.show(restored ? "toast.restored" : "purchase.restore.none",
                                            symbol: restored ? "crown.fill" : "info.circle.fill",
                                            style: restored ? .success : .info)
                            }
                        }
                        if account.isPremium, account.plan?.isLifetime == false {
                            SettingsDivider()
                            SettingsRow(symbol: "creditcard", titleKey: "settings.manage_subscription", isExternal: true) {
                                openURL(AppLinks.manageSubscriptions)
                            }
                        }
                    }

                    SettingsGroup(titleKey: "settings.section.data", index: 4) {
                        SettingsRow(symbol: "trash", titleKey: "settings.delete_chats", tint: AppColor.danger, showsChevron: false) {
                            router.present(.confirmDestructive(title: "settings.delete_chats.title", message: "settings.delete_chats.message") {
                                chat.deleteAllConversations()
                                toasts.show("toast.chats_deleted", symbol: "trash.fill", style: .info)
                            })
                        }
                        .disabled(conversations.conversations.isEmpty)
                        SettingsDivider()
                        SettingsRow(symbol: "checkmark.circle", titleKey: "goals.clear_done", tint: AppColor.danger, showsChevron: false) {
                            router.present(.confirmDestructive(title: "goals.clear_done.title", message: "goals.clear_done.message") {
                                goals.deleteCompleted()
                                toasts.show("toast.goals_cleared", symbol: "trash.fill", style: .info)
                            })
                        }
                        .disabled(goals.completed.isEmpty)
                    }

                    SettingsGroup(titleKey: "settings.section.support", index: 5) {
                        SettingsRow(symbol: "envelope", titleKey: "settings.contact", isExternal: true, action: contactSupport)
                        SettingsDivider()
                        SettingsRow(symbol: "star", titleKey: "settings.rate", isExternal: true) {
                            openURL(AppLinks.writeReview)
                        }
                        SettingsDivider()
                        ShareLink(item: AppLinks.appStore, message: Text("settings.share.message".localized())) {
                            SettingsRowLabel(symbol: "square.and.arrow.up", titleKey: "settings.share", showsChevron: false)
                        }
                        .buttonStyle(PressableStyle(pressedScale: 0.98))
                    }

                    SettingsGroup(titleKey: "settings.section.legal", index: 6) {
                        SettingsRow(symbol: "lock.shield", titleKey: "settings.ai_data",
                                    value: (AIConsent.shared.isGranted ? "settings.ai_data.on" : "settings.ai_data.off").localized()) {
                            AIConsent.shared.review()
                        }
                        SettingsDivider()
                        SettingsRow(symbol: "hand.raised", titleKey: "settings.privacy", isExternal: true) {
                            openURL(AppLinks.privacyPolicy)
                        }
                        SettingsDivider()
                        SettingsRow(symbol: "doc.text", titleKey: "settings.terms", isExternal: true) {
                            openURL(AppLinks.terms)
                        }
                    }

                    aboutFooter
                        .id("settings.bottom")
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.bottom, AppSpacing.xxl)
                .responsiveContentWidth(.reading)
            }
            .scrollIndicators(.hidden)
            #if DEBUG
            .onReceive(NotificationCenter.default.publisher(for: .lumiDemoStep)) { note in
                guard note.object as? String == "settings.bottom" else { return }
                withAnimation(.easeInOut(duration: 1.5)) { proxy.scrollTo("settings.bottom", anchor: .bottom) }
            }
            .task {
                // Debug builds: LUMI_SETTINGS_BOTTOM=1 scrolls to Support and Legal (screenshots).
                guard ProcessInfo.processInfo.environment["LUMI_SETTINGS_BOTTOM"] != nil else { return }
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation(AppAnimation.standard) { proxy.scrollTo("settings.bottom", anchor: .bottom) }
            }
            #endif
            }
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
    }

    private var aboutFooter: some View {
        VStack(spacing: AppSpacing.xs) {
            LumiCharacterView(mood: .idle, onPoke: { haptics.play(.poke) })
                .frame(width: Responsive.size(64), height: Responsive.size(64))
            Text("settings.about.private".localized())
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
            Text(String(format: "settings.version".localized(), AppLinks.appVersion))
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
        }
        .padding(.top, AppSpacing.sm)
    }

    /// A new email to support (subject and versions filled in). Without a mail
    /// app, the address is copied so the user can write from anywhere.
    private func contactSupport() {
        let footer = String(format: "support.mail.footer".localized(), AppLinks.appVersion, AppLinks.systemVersion)
        guard let mail = AppLinks.supportMail(subject: "support.mail.subject".localized(), footer: footer) else { return }
        openURL(mail) { accepted in
            guard !accepted else { return }
            UIPasteboard.general.string = AppLinks.supportEmail
            toasts.show("toast.email_copied", symbol: "envelope.fill", style: .info)
        }
    }
}

// MARK: - Plan card

private struct PlanCardView: View {

    @Environment(AccountStore.self) private var account
    @Environment(AIService.self) private var ai
    @Environment(AppRouter.self) private var router

    var body: some View {
        Button {
            if !account.isPremium { router.present(.paywall) }
        } label: {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: account.isPremium ? "crown.fill" : "sparkles")
                    .font(.system(size: Responsive.size(22), weight: .bold))
                    .foregroundStyle(AppColor.textOnPremium)
                    .frame(width: Responsive.size(50), height: Responsive.size(50))
                    .background(AppColor.premiumGradient, in: Circle())
                    .symbolEffect(.bounce, value: account.isPremium)
                VStack(alignment: .leading, spacing: 3) {
                    Text((account.isPremium ? "settings.plan.premium" : "settings.plan.free").localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(account.premiumDetailText ?? ai.allowanceText)
                        .font(AppFont.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .contentTransition(.numericText())
                    if let progress = ai.allowanceProgress {
                        ProgressBar(value: progress, fill: AnyShapeStyle(AppColor.premiumGradient))
                            .frame(height: 5)
                            .padding(.top, 4)
                            .tint(AppColor.premium)
                    }
                }
                Spacer(minLength: 0)
                if !account.isPremium {
                    Text("settings.plan.upgrade".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textOnPremium)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 7)
                        .background(AppColor.premiumGradient, in: Capsule())
                        .shimmer()
                }
            }
            .padding(AppSpacing.md)
            .background {
                RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous)
                    .fill(AppColor.premiumSoft)
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "sparkles")
                            .font(.system(size: Responsive.size(54), weight: .bold))
                            .foregroundStyle(AppColor.premium.opacity(0.12))
                            .rotationEffect(.degrees(12))
                            .offset(x: -10, y: 6)
                            .floating(amplitude: 3, duration: 2.2)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
            }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
    }
}

// MARK: - Appearance

struct AppearancePicker: View {

    @Binding var selection: AppAppearance
    @Namespace private var space
    @Environment(\.haptics) private var haptics

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppAppearance.allCases) { option in
                Button {
                    haptics.play(.selection)
                    withAnimation(AppAnimation.snappy) { selection = option }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: option.symbol)
                            .font(AppFont.headline)
                            .symbolEffect(.bounce, value: selection == option)
                        Text(option.titleKey.localized())
                            .font(AppFont.caption)
                    }
                    .foregroundStyle(selection == option ? AppColor.textOnBrand : AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppSpacing.xs + 2)
                    .background {
                        if selection == option {
                            RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous)
                                .fill(AppColor.brandGradient)
                                .matchedGeometryEffect(id: "appearance", in: space)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.95, pressHaptic: nil))
            }
        }
        .padding(4)
        .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
    }
}

// MARK: - Building blocks

struct SettingsGroup<Content: View>: View {

    let titleKey: String
    var index = 0
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            SectionLabel(key: titleKey)
            VStack(spacing: 0) { content }
                .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
                .appShadow(.subtle)
        }
        .entrance(.slideUp(distance: 18), index: index, step: 0.05)
        .scrollFade(scale: 0.97)
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(AppColor.separator)
            .frame(height: 0.5)
            .padding(.leading, Responsive.size(26) + AppSpacing.md * 2)
    }
}

struct SettingsRowLabel: View {

    let symbol: String
    let titleKey: String
    var value: String?
    var tint: Color = AppColor.brand
    var showsChevron = true
    var isExternal = false
    var isLoading = false

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Image(systemName: symbol)
                .font(.system(size: Responsive.size(17), weight: .regular))
                .foregroundStyle(tint == AppColor.danger ? AppColor.danger : (tint == AppColor.premium ? AppColor.premium : AppColor.textPrimary))
                .frame(width: Responsive.size(26))
            Text(titleKey.localized())
                .font(AppFont.body)
                .foregroundStyle(tint == AppColor.danger ? AppColor.danger : (tint == AppColor.premium ? AppColor.premium : AppColor.textPrimary))
            Spacer(minLength: AppSpacing.xs)
            if let value {
                Text(value)
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
            }
            if isLoading {
                ProgressView()
            } else if isExternal {
                Image(systemName: "arrow.up.right")
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textTertiary)
            } else if showsChevron {
                Image(systemName: "chevron.forward")
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textTertiary)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm)
        .opacity(isEnabled ? 1 : 0.4)
        .contentShape(Rectangle())
    }
}

struct SettingsRow: View {

    let symbol: String
    let titleKey: String
    var value: String?
    var tint: Color = AppColor.brand
    var showsChevron = true
    var isExternal = false
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRowLabel(symbol: symbol, titleKey: titleKey, value: value, tint: tint,
                             showsChevron: showsChevron, isExternal: isExternal, isLoading: isLoading)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
    }
}

struct SettingsToggleRow: View {

    let symbol: String
    let titleKey: String
    @Binding var isOn: Bool

    @Environment(\.haptics) private var haptics

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: symbol)
                    .font(.system(size: Responsive.size(17), weight: .regular))
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(width: Responsive.size(26))
                Text(titleKey.localized())
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
            }
        }
        .tint(AppColor.success)
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.xs + 2)
        .onChange(of: isOn) { _, value in haptics.play(value ? .toggleOn : .toggleOff) }
    }
}
