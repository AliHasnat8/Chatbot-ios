//
//  Responsive.swift
//  Lumi
//
//  One place that knows which kind of device we are on and how much to scale.
//
//  Designs are drawn for a regular iPhone (390–440pt wide). Every size is
//  written as that design value and passed through here: small iPhones shrink
//  a little, iPads grow. On iPad, screens use the full width: lists and grids
//  spread out (more columns), and chat keeps a wide but readable column.
//

import SwiftUI
import UIKit

enum DeviceClass: Sendable {
    /// iPhone SE class — screen height under 800pt.
    case smallPhone
    case phone
    case pad
}

enum Responsive {

    static var screenLongEdge: CGFloat {
        let bounds = currentScreenBounds
        return max(bounds.width, bounds.height)
    }

    static var device: DeviceClass {
        if UIDevice.current.userInterfaceIdiom == .pad { return .pad }
        return screenLongEdge < 800 ? .smallPhone : .phone
    }

    static var isPad: Bool { device == .pad }
    static var isSmallPhone: Bool { device == .smallPhone }

    private static var currentScreenBounds: CGRect {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return scene?.screen.bounds ?? CGRect(x: 0, y: 0, width: 393, height: 852)
    }

    /// 0 on the smallest iPad (iPad mini, 744pt short edge) … 1 on the 13-inch iPads (1024pt+).
    private static var padSize: CGFloat {
        let bounds = currentScreenBounds
        let shortEdge = min(bounds.width, bounds.height)
        return min(max((shortEdge - 744) / 280, 0), 1)
    }

    /// Text grows with the screen: about 1.2× on iPad mini up to 1.36× on a 13-inch iPad.
    static var fontScale: CGFloat {
        switch device {
        case .smallPhone: 0.93
        case .phone: 1.0
        case .pad: 1.2 + 0.16 * padSize
        }
    }

    /// Buttons, icons, spacing and corners grow a bit more than text: 1.25× … 1.42×.
    static var sizeScale: CGFloat {
        switch device {
        case .smallPhone: 0.88
        case .phone: 1.0
        case .pad: 1.25 + 0.17 * padSize
        }
    }

    /// Scales a design font size for the current device.
    static func font(_ size: CGFloat) -> CGFloat { (size * fontScale).rounded() }

    /// Scales a design dimension (padding, height, icon size…) for the current device.
    static func size(_ value: CGFloat) -> CGFloat { (value * sizeScale).rounded() }

    /// Picks an explicit value per device class. Missing values fall back to `phone`.
    static func value<T>(_ phone: T, small: T? = nil, pad: T? = nil) -> T {
        switch device {
        case .smallPhone: small ?? phone
        case .phone: phone
        case .pad: pad ?? phone
        }
    }

    /// How wide a screen's content may get on iPad (iPhone: always the full width).
    enum ContentWidth {
        /// Chat, forms and one-column pages: nearly the whole iPad in portrait, still easy to read.
        case reading
        /// Lists, grids and dashboards: the full width (capped only on the largest landscape iPads).
        case wide
    }

    static func maxWidth(_ role: ContentWidth) -> CGFloat {
        guard isPad else { return .infinity }
        return role == .reading ? 980 : 1320
    }

    /// Widest that text blocks and primary buttons are allowed to get.
    static var contentMaxWidth: CGFloat { maxWidth(.reading) }

    /// Grid columns: `phone` on iPhone, `pad` on iPad.
    static func gridColumns(phone: Int = 1, pad: Int, spacing: CGFloat = 0) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: isPad ? pad : phone)
    }
}

extension View {
    /// Centres the view and caps it for the iPad (`.wide` by default; iPhone is never capped).
    func responsiveContentWidth(_ role: Responsive.ContentWidth = .wide) -> some View {
        frame(maxWidth: Responsive.maxWidth(role)).frame(maxWidth: .infinity)
    }
}
