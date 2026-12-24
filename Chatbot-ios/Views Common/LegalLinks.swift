//
//  LegalLinks.swift
//  Nexa
//
//  "Privacy Policy · Terms of Use · Restore purchases": the small links shown
//  under a buy button. One component, so every screen shows them the same
//  way. The addresses live in `AppLinks`; Restore is optional and reports the
//  tap to the screen, which knows how to restore.
//

import Localize_Swift
import SwiftUI

struct LegalLinks: View {

    /// Shows "Restore purchases" (hidden for Premium users).
    var showsRestore = true
    /// Restoring right now: the link is disabled and a small spinner shows.
    var isRestoring = false
    var onRestore: () -> Void = {}

    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            Button("paywall.privacy".localized()) { openURL(AppLinks.privacyPolicy) }
            separator
            Button("paywall.terms".localized()) { openURL(AppLinks.terms) }
            if showsRestore {
                separator
                Button(action: onRestore) {
                    HStack(spacing: 4) {
                        if isRestoring {
                            ProgressView()
                                .controlSize(.mini)
                                .transition(.scale.combined(with: .opacity))
                        }
                        Text("paywall.restore".localized())
                    }
                }
                .disabled(isRestoring)
                .transition(.opacity)
            }
        }
        .font(AppFont.footnoteMedium)
        .foregroundStyle(AppColor.textSecondary)
        .buttonStyle(PressableStyle(pressedScale: 0.94, pressHaptic: nil))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .animation(AppAnimation.snappy, value: isRestoring)
        .animation(AppAnimation.standard, value: showsRestore)
    }

    private var separator: some View {
        Text("·")
            .foregroundStyle(AppColor.textTertiary)
            .accessibilityHidden(true)
    }
}
