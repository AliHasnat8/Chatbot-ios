//
//  AIConsentView.swift
//  Nexa AI
//
//  "Before we chat": what is sent, to whom (the Google Gemini API), and that chats
//  are not kept on the server. Shown by `AIConsent` before the first message or
//  image goes out, and from Settings → Legal.
//

import Localize_Swift
import SwiftUI

struct AIConsentView: View {

    let reviewing: Bool
    let isGranted: Bool
    let onAnswer: (Bool) -> Void
    let onClose: () -> Void

    @Environment(\.openURL) private var openURL

    private struct Point: Identifiable {
        let id: String
        let symbol: String
        let tint: Color
    }

    private let points = [
        Point(id: "gemini", symbol: "sparkles", tint: AppColor.chipBlue),
        Point(id: "storage", symbol: "externaldrive.badge.xmark", tint: AppColor.chipGreen),
        Point(id: "identity", symbol: "person.crop.circle.badge.checkmark", tint: AppColor.chipPurple),
        Point(id: "rules", symbol: "hand.raised.fill", tint: AppColor.chipOrange),
    ]

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: AppSpacing.xl) {
                header
                VStack(spacing: AppSpacing.md) {
                    ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
                        row(point)
                            .entrance(.slideUp(distance: 16), delay: 0.12 + Double(index) * 0.07)
                    }
                }
                .padding(AppSpacing.md)
                .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))

                VStack(spacing: AppSpacing.xs) {
                    Button {
                        openURL(AppLinks.privacyPolicy)
                    } label: {
                        Label("consent.policy".localized(), systemImage: "lock.shield")
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textSecondary)
                            .underline()
                    }
                    Button {
                        openURL(AppLinks.terms)
                    } label: {
                        Text("consent.terms".localized())
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textTertiary)
                            .underline()
                            .multilineTextAlignment(.center)
                    }
                }
                .buttonStyle(PressableStyle(pressedScale: 0.97))
                .entrance(.fade, delay: 0.35)
                .id("consent.links")
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.top, AppSpacing.xxl)
            .padding(.bottom, AppSpacing.md)
            .frame(maxWidth: Responsive.size(560))
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .lumiDemoStep)) { note in
            guard note.object as? String == "consent.rules" else { return }
            withAnimation(.easeInOut(duration: 1.5)) { proxy.scrollTo("consent.links", anchor: .bottom) }
        }
        #endif
        }
        .safeAreaInset(edge: .bottom) { buttons }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        .onDisappear(perform: onClose)
    }

    // MARK: - Parts

    private var header: some View {
        VStack(spacing: AppSpacing.sm) {
            ZStack {
                Circle()
                    .fill(AppColor.lumiGlow.opacity(0.35))
                    .frame(width: Responsive.size(118), height: Responsive.size(118))
                    .blur(radius: Responsive.size(18))
                LumiAvatar(size: Responsive.size(96))
            }
            .entrance(.pop(from: 0.7))
            Text("consent.title".localized())
                .font(AppFont.title)
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.center)
                .entrance(.slideUp(distance: 12), delay: 0.05)
            Text("consent.subtitle".localized())
                .font(AppFont.callout)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .entrance(.slideUp(distance: 12), delay: 0.08)
        }
    }

    private func row(_ point: Point) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Image(systemName: point.symbol)
                .font(.system(size: Responsive.size(17), weight: .semibold))
                .foregroundStyle(point.tint)
                .frame(width: AppControlSize.rowIcon, height: AppControlSize.rowIcon)
                .background(point.tint.opacity(0.16), in: Circle())
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("consent.\(point.id).title".localized())
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Text("consent.\(point.id).body".localized())
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        VStack(spacing: AppSpacing.xs) {
            if reviewing && isGranted {
                PrimaryButton(title: "consent.keep".localized()) { onAnswer(true) }
                Button("consent.revoke".localized()) { onAnswer(false) }
                    .font(AppFont.bodyMedium)
                    .foregroundStyle(AppColor.danger)
                    .frame(minHeight: AppControlSize.minimumTapTarget)
            } else {
                PrimaryButton(title: "consent.agree".localized()) { onAnswer(true) }
                Button("consent.decline".localized()) { onAnswer(false) }
                    .font(AppFont.bodyMedium)
                    .foregroundStyle(AppColor.textSecondary)
                    .frame(minHeight: AppControlSize.minimumTapTarget)
            }
            Text("consent.footer".localized())
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textTertiary)
                .multilineTextAlignment(.center)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.97))
        .padding(.horizontal, AppSpacing.lg)
        .padding(.top, AppSpacing.sm)
        .padding(.bottom, AppSpacing.xs)
        .frame(maxWidth: Responsive.size(560))
        .frame(maxWidth: .infinity)
        .background(AppColor.backgroundGrouped)
    }
}
