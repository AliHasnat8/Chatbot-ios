//
//  Buttons.swift
//  Lumi
//
//  The app's buttons. Every tappable surface uses `PressableStyle`, so they
//  all press, scale and tick the same way.
//

import Localize_Swift
import SwiftUI

/// The main call to action: a solid capsule (black in light mode, white in dark).
struct PrimaryButton: View {

    let title: String
    var systemImage: String?
    var isLoading = false
    var shimmers = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.xs) {
                if isLoading {
                    ProgressView()
                        .tint(AppColor.textOnBrand)
                        .transition(.appPop)
                } else {
                    Text(title)
                        .transition(.opacity)
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(AppFont.headline)
                    }
                }
            }
            .font(AppFont.button)
            .foregroundStyle(AppColor.textOnBrand)
            .frame(maxWidth: .infinity)
            .frame(height: AppControlSize.primaryButtonHeight)
            .background(AppColor.brand, in: Capsule())
            .shimmer(isActive: shimmers && !isLoading)
            .opacity(isEnabled ? 1 : 0.35)
            .animation(AppAnimation.snappy, value: isLoading)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.97))
        .disabled(isLoading)
    }
}

/// A quiet capsule button for secondary actions.
struct SecondaryButton: View {

    let title: String
    var systemImage: String?
    var tint: Color = AppColor.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.xs) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(AppFont.button)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: AppControlSize.primaryButtonHeight)
            .background(AppColor.surfaceRaised, in: Capsule())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.97))
    }
}

/// A plain glyph in a top bar (no background), with a full tap target.
struct BarIconButton: View {

    var systemName: String?
    var accessibilityKey: String
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            BarIconLabel(systemName: systemName)
                .symbolEffect(.bounce, value: taps)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.85))
        .accessibilityLabel(accessibilityKey.localized())
    }
}

/// The look of `BarIconButton`, for `Menu` labels. No symbol draws the sidebar glyph.
struct BarIconLabel: View {

    var systemName: String?

    var body: some View {
        Group {
            if let systemName {
                Image(systemName: systemName)
                    .font(.system(size: Responsive.size(19), weight: .medium))
            } else {
                SidebarGlyph()
                    .frame(width: Responsive.size(22), height: Responsive.size(14))
            }
        }
        .foregroundStyle(AppColor.textPrimary)
        .frame(width: AppControlSize.minimumTapTarget, height: AppControlSize.minimumTapTarget)
        .contentShape(Rectangle())
    }
}

/// Two rounded lines, the second shorter: the sidebar button.
struct SidebarGlyph: View {
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            Path { path in
                path.move(to: CGPoint(x: 1, y: height * 0.2))
                path.addLine(to: CGPoint(x: width - 1, y: height * 0.2))
                path.move(to: CGPoint(x: 1, y: height * 0.8))
                path.addLine(to: CGPoint(x: width * 0.62, y: height * 0.8))
            }
            .stroke(AppColor.textPrimary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
}

/// A soft grey round button (close, back on full-screen pages, voice controls).
struct CircleIconButton: View {

    let systemName: String
    var size: CGFloat = AppControlSize.circleButton
    var accessibilityKey: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CircleIconLabel(systemName: systemName, size: size)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.88))
        .accessibilityLabel((accessibilityKey ?? systemName).localized())
    }
}

/// The look of `CircleIconButton`, for use as a `Menu` label.
struct CircleIconLabel: View {

    let systemName: String
    var size: CGFloat = AppControlSize.circleButton

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(AppColor.textPrimary)
            .frame(width: size, height: size)
            .background(AppColor.surfaceRaised, in: Circle())
            .contentShape(Circle())
    }
}

/// "Get Premium" in a soft purple capsule, for top bars.
struct GetPremiumPill: View {

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .symbolEffect(.pulse, options: .repeating)
                Text("topbar.get_premium".localized())
            }
            .font(AppFont.footnoteMedium)
            .foregroundStyle(AppColor.premium)
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, 7)
            .background(AppColor.premiumSoft, in: Capsule())
            .shimmer()
        }
        .buttonStyle(PressableStyle(pressedScale: 0.92))
    }
}

/// A small chip button (categories, suggestions).
struct ChipButton: View {

    let title: String
    var systemImage: String?
    var tint: Color = AppColor.textPrimary
    var isSelected = false
    var namespace: Namespace.ID?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(isSelected ? AppColor.textOnBrand : tint)
                }
                Text(title)
            }
            .font(AppFont.subheadlineMedium)
            .foregroundStyle(isSelected ? AppColor.textOnBrand : AppColor.textPrimary)
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.xs + 2)
            .background {
                if isSelected {
                    if let namespace {
                        Capsule().fill(AppColor.brand).matchedGeometryEffect(id: "chip", in: namespace)
                    } else {
                        Capsule().fill(AppColor.brand)
                    }
                } else {
                    Capsule().strokeBorder(AppColor.separator, lineWidth: 1)
                        .background(Capsule().fill(AppColor.background))
                }
            }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.93, pressHaptic: .selection))
    }
}
