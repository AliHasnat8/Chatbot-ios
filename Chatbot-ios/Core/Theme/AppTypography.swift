//
//  AppTypography.swift
//  Lumi
//
//  Type scale. Views use a named role (`AppFont.headline`), never a raw size,
//  so the whole app's type can be retuned here. Sizes follow Dynamic Type.
//

import SwiftUI
import UIKit

enum AppFont {

    /// A system font at a design size, scaled for the device and for the
    /// user's Dynamic Type setting.
    static func system(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        relativeTo style: UIFont.TextStyle = .body
    ) -> Font {
        let scaled = UIFontMetrics(forTextStyle: style).scaledValue(for: Responsive.font(size))
        return .system(size: scaled, weight: weight, design: design)
    }

    static var hero: Font { system(40, weight: .bold, design: .rounded, relativeTo: .largeTitle) }
    static var largeTitle: Font { system(32, weight: .bold, relativeTo: .largeTitle) }
    static var title: Font { system(26, weight: .bold, relativeTo: .title1) }
    static var title2: Font { system(21, weight: .semibold, relativeTo: .title2) }
    static var headline: Font { system(17, weight: .semibold, relativeTo: .headline) }
    static var body: Font { system(17, relativeTo: .body) }
    static var bodyMedium: Font { system(17, weight: .medium, relativeTo: .body) }
    static var chat: Font { system(17, relativeTo: .body) }
    static var callout: Font { system(16, relativeTo: .callout) }
    static var subheadline: Font { system(15, relativeTo: .subheadline) }
    static var subheadlineMedium: Font { system(15, weight: .medium, relativeTo: .subheadline) }
    static var footnote: Font { system(13, relativeTo: .footnote) }
    static var footnoteMedium: Font { system(13, weight: .medium, relativeTo: .footnote) }
    static var caption: Font { system(12, weight: .medium, relativeTo: .caption1) }
    static var button: Font { system(17, weight: .semibold, relativeTo: .headline) }
    static var code: Font { system(14, design: .monospaced, relativeTo: .body) }
}
