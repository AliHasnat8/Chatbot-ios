//
//  AppFlow.swift
//  Lumi
//
//  The app's top-level states (the "worlds" the user can be in), and the
//  spaces the sidebar switches between inside the main world.
//

import Foundation
import SwiftUI

enum AppFlow: Hashable, Sendable, CaseIterable {
    /// Launch screen. Owns bootstrap work and hands over when it completes.
    case splash
    /// First-run walkthrough.
    case onboarding
    /// Chat, Ideas and Goals with the sidebar.
    case main
}

/// A top-level screen of the main flow, chosen from the sidebar.
enum AppSpace: String, Hashable, Sendable, CaseIterable, Identifiable {
    case chat
    case ideas
    case goals
    case calendar
    case images

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .chat: "space.chat"
        case .ideas: "space.ideas"
        case .goals: "space.goals"
        case .calendar: "space.calendar"
        case .images: "space.images"
        }
    }

    var symbol: String {
        switch self {
        case .chat: "bubble.left.and.text.bubble.right.fill"
        case .ideas: "lightbulb.max.fill"
        case .goals: "target"
        case .calendar: "calendar"
        case .images: "photo.on.rectangle.angled"
        }
    }
}
