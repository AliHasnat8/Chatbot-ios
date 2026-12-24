//
//  ToastCenter.swift
//  Lumi
//
//  Small confirmations ("Copied", "Chat deleted") that drop in from the top
//  and leave by themselves. Shown by `RootView`, above everything.
//

import Localize_Swift
import Observation
import SwiftUI

struct Toast: Identifiable, Equatable {
    enum Style: Equatable { case info, success, error }

    let id = UUID()
    var message: String
    var symbol: String
    var style: Style
}

@Observable
final class ToastCenter {

    static let shared = ToastCenter()

    private(set) var current: Toast?
    @ObservationIgnored private var dismissTask: Task<Void, Never>?

    /// Shows a toast. `key` is a localization key.
    func show(_ key: String, symbol: String = "checkmark.circle.fill", style: Toast.Style = .success) {
        dismissTask?.cancel()
        withAnimation(AppAnimation.bouncy) {
            current = Toast(message: key.localized(), symbol: symbol, style: style)
        }
        dismissTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    func dismiss() {
        withAnimation(AppAnimation.standard) { current = nil }
    }
}

struct ToastView: View {

    let toast: Toast

    private var tint: Color {
        switch toast.style {
        case .info: AppColor.brand
        case .success: AppColor.success
        case .error: AppColor.danger
        }
    }

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            Image(systemName: toast.symbol)
                .font(AppFont.headline)
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: toast.id)
            Text(toast.message)
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.sm)
        .background(AppColor.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AppColor.separator, lineWidth: 0.5))
        .appShadow(.floating)
        .accessibilityElement(children: .combine)
    }
}
