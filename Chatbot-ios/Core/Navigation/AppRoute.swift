//
//  AppRoute.swift
//  Lumi
//
//  Every destination the app can navigate to, as data.
//
//  A plain `[AppRoute]` (rather than `NavigationPath`) keeps the stack
//  inspectable and `Equatable`, and makes deep links a pure function from URL
//  to array. Screens are *described* here and *built* in
//  `RouteDestinationView`, so feature views stay unaware of how they were reached.
//

import Foundation
import SwiftUI

// MARK: - Push destinations

/// A screen pushed onto the main `NavigationStack`.
enum AppRoute: Hashable, Codable, Identifiable, Sendable {
    case settings
    case languageSelection
    case personalize
    case voiceSettings
    case connectedApps
    case goalDetail(id: UUID)

    var id: Self { self }
}

// MARK: - Modal destinations

/// A screen presented modally, as a sheet or a full-screen cover.
enum AppSheet: Hashable, Identifiable, Sendable {
    /// Premium plans. Always full screen.
    case paywall
    /// Talk to Lumi. Always full screen.
    case voiceMode
    /// New goal (`goalID == nil`, optionally in a category) or edit an existing one.
    case goalEditor(goalID: UUID?, category: GoalCategory?)
    /// Rename a conversation.
    case renameConversation(id: UUID)
    /// The composer's "+" menu.
    case composerActions
    /// The system's new-event editor, filled in.
    case addEvent(EventDraft)
    /// New reminder.
    case addReminder(ReminderDraft)
    /// A created image, full screen.
    case imageViewer(id: UUID)
    /// Report an answer or an image (App Review 1.2).
    case report(ReportTarget)

    var id: Self { self }

    /// Whether this modal covers the whole screen.
    var isFullScreen: Bool {
        switch self {
        case .paywall, .voiceMode, .imageViewer: true
        case .goalEditor, .renameConversation, .composerActions, .addEvent, .addReminder, .report: false
        }
    }

    var detents: Set<PresentationDetent> {
        switch self {
        case .paywall, .voiceMode, .goalEditor, .addEvent, .imageViewer, .report: [.large]
        case .renameConversation: [.height(250)]
        case .composerActions: [.height(500), .large]
        case .addReminder: [.height(440), .large]
        }
    }

    var showsDragIndicator: Bool {
        switch self {
        case .renameConversation, .composerActions, .addReminder, .report: true
        case .paywall, .voiceMode, .goalEditor, .addEvent, .imageViewer: false
        }
    }
}

// MARK: - Drafts

/// What to pre-fill in the new-event editor.
nonisolated struct EventDraft: Hashable, Sendable {
    var title: String
    var start: Date?
    var notes: String?
}

/// What to pre-fill in the new-reminder sheet.
nonisolated struct ReminderDraft: Hashable, Sendable {
    var title: String
    var due: Date?
}

// MARK: - Alerts

/// A router-owned alert: modelled as data so any layer can request one and
/// `RootView` stays the only place alerts are attached. Titles and messages
/// are localization keys.
struct AppAlert: Identifiable {

    struct Action {
        var title: String
        var role: ButtonRole?
        var handler: () -> Void

        init(title: String, role: ButtonRole? = nil, handler: @escaping () -> Void = {}) {
            self.title = title
            self.role = role
            self.handler = handler
        }
    }

    let id = UUID()
    var title: String
    var message: String?
    var primary: Action
    var secondary: Action?

    /// A single-button informational alert.
    static func notice(title: String, message: String? = nil, onDismiss: @escaping () -> Void = {}) -> AppAlert {
        AppAlert(title: title, message: message, primary: Action(title: "common.ok", handler: onDismiss))
    }

    /// A destructive confirmation: "Delete" / "Cancel".
    static func confirmDestructive(
        title: String,
        message: String? = nil,
        confirmTitle: String = "common.delete",
        onConfirm: @escaping () -> Void
    ) -> AppAlert {
        AppAlert(
            title: title,
            message: message,
            primary: Action(title: confirmTitle, role: .destructive, handler: onConfirm),
            secondary: Action(title: "common.cancel", role: .cancel)
        )
    }
}

// MARK: - Deep links

/// A parsed inbound link: a flow, a space and a stack, applied atomically.
struct DeepLink: Equatable {
    var space: AppSpace = .chat
    var path: [AppRoute] = []
    var sheet: AppSheet?
    var opensSidebar = false

    /// Parses `lumi://chat`, `lumi://menu`, `lumi://ideas`, `lumi://goals`, `lumi://calendar`,
    /// `lumi://settings`, `lumi://connected-apps`, `lumi://voice`, `lumi://attach`, `lumi://premium`.
    /// (Register the `lumi` URL scheme in the target's URL Types to receive them.)
    static func parse(_ url: URL) -> DeepLink? {
        guard url.scheme?.lowercased() == "lumi" else { return nil }
        let segments = ([url.host] + url.pathComponents)
            .compactMap { $0 }
            .filter { $0 != "/" && !$0.isEmpty }
            .map { $0.lowercased() }

        switch segments {
        case ["chat"]: return DeepLink(space: .chat)
        case ["menu"]: return DeepLink(opensSidebar: true)
        case ["ideas"]: return DeepLink(space: .ideas)
        case ["goals"]: return DeepLink(space: .goals)
        case ["calendar"]: return DeepLink(space: .calendar)
        case ["images"]: return DeepLink(space: .images)
        case ["settings"]: return DeepLink(path: [.settings])
        case ["connected-apps"]: return DeepLink(path: [.settings, .connectedApps])
        case ["voice"]: return DeepLink(sheet: .voiceMode)
        case ["attach"]: return DeepLink(sheet: .composerActions)
        case ["premium"]: return DeepLink(sheet: .paywall)
        default: return nil
        }
    }
}
