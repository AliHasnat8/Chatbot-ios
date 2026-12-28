//
//  AppLinks.swift
//  Nexa
//
//  Every outbound link of the app, in one place (the owner's links,
//  2026-12-24). Settings, the paywall (`LegalLinks`) and Contact us read them
//  from here.
//

import Foundation
import UIKit

enum AppLinks {

    /// App Store Connect Apple ID of `sg.chatbot.ios`.
    static let appID = "6849458606"

    /// The address Contact us writes to.
    static let supportEmail = "tirazshah@icloud.com"

    static let privacyPolicy = URL(string: "https://sites.google.com/view/sg-privacypolicy/home")!
    static let terms = URL(string: "https://sites.google.com/view/sg-terms/home")!

    static let appStore = URL(string: "https://apps.apple.com/app/id\(appID)")!
    static let writeReview = URL(string: "https://apps.apple.com/app/id\(appID)?action=write-review")!
    static let manageSubscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!

    /// A new email to support, with a subject and the app / iOS version
    /// underneath (no personal data), so replies can help faster.
    static func supportMail(subject: String, footer: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: "\n\n\n" + footer)
        ]
        return components.url
    }

    /// A mail to support with a full body (reports).
    static func supportMail(subject: String, body: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        return components.url
    }

    /// "1.0 (1)".
    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    /// "iOS 27.3".
    static var systemVersion: String {
        "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }
}
