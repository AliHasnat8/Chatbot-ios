//
//  AppMetrics.swift
//  Lumi
//
//  Spacing, corner radii, control sizes and shadows.
//

import SwiftUI

enum AppSpacing {
    static var xxs: CGFloat { Responsive.size(4) }
    static var xs: CGFloat { Responsive.size(8) }
    static var sm: CGFloat { Responsive.size(12) }
    static var md: CGFloat { Responsive.size(16) }
    static var lg: CGFloat { Responsive.size(20) }
    static var xl: CGFloat { Responsive.size(24) }
    static var xxl: CGFloat { Responsive.size(32) }
    static var xxxl: CGFloat { Responsive.size(44) }
}

enum AppRadius {
    static var sm: CGFloat { Responsive.size(10) }
    static var md: CGFloat { Responsive.size(14) }
    static var lg: CGFloat { Responsive.size(20) }
    static var xl: CGFloat { Responsive.size(26) }
    static var bubble: CGFloat { Responsive.size(22) }
    static var sheet: CGFloat { Responsive.size(32) }
}

enum AppControlSize {
    static let minimumTapTarget: CGFloat = 44
    static var circleButton: CGFloat { Responsive.size(46) }
    static var primaryButtonHeight: CGFloat { Responsive.size(56) }
    static var composerMinHeight: CGFloat { Responsive.size(54) }
    static var rowIcon: CGFloat { Responsive.size(36) }
}

/// Named elevation levels.
enum AppShadow {
    /// Barely there: rows, chips.
    case subtle
    /// Cards, the composer, round buttons.
    case card
    /// Things that float above content: the sidebar edge, toasts, the paywall CTA.
    case floating

    var opacity: Double {
        switch self {
        case .subtle: 0.05
        case .card: 0.08
        case .floating: 0.16
        }
    }

    var radius: CGFloat {
        switch self {
        case .subtle: 4
        case .card: 14
        case .floating: 26
        }
    }

    var y: CGFloat {
        switch self {
        case .subtle: 1
        case .card: 5
        case .floating: 12
        }
    }
}

extension View {
    /// Applies a named elevation, tinted with the asset shadow color.
    func appShadow(_ level: AppShadow = .card) -> some View {
        shadow(color: AppColor.shadow.opacity(level.opacity), radius: level.radius, x: 0, y: level.y)
    }

    /// The standard card: surface fill, large rounded corners, soft shadow.
    func cardStyle(radius: CGFloat = AppRadius.lg, shadow: AppShadow? = .subtle) -> some View {
        background(AppColor.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .modifier(OptionalShadow(level: shadow))
    }
}

private struct OptionalShadow: ViewModifier {
    let level: AppShadow?
    func body(content: Content) -> some View {
        if let level { content.appShadow(level) } else { content }
    }
}
