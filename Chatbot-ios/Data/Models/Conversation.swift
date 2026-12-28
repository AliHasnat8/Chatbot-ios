//
//  Conversation.swift
//  Lumi
//
//  A chat with Lumi, kept only on this device (the server stores no
//  conversations). `nonisolated` so the stores can encode and decode off the
//  main actor.
//

import Foundation

nonisolated struct ChatMessage: Identifiable, Codable, Hashable, Sendable {

    enum Role: String, Codable, Sendable {
        case user
        case assistant
    }

    enum Status: String, Codable, Sendable {
        /// Delivered (user) or received (assistant).
        case sent
        /// A user message that got no answer; shown with "Tap to retry".
        case failed
    }

    let id: UUID
    var role: Role
    /// What the user typed (or Lumi's answer). Shown in the bubble.
    var text: String
    var createdAt: Date
    var status: Status
    /// Why a failed message failed, already localized for display.
    var errorText: String?
    /// The failure needs Premium (free messages used up).
    var needsPremium: Bool
    /// Files and photos sent with a user message (their text was read on the device).
    var attachments: [MessageAttachment]
    /// What was actually sent to Lumi when it differs from `text`: the typed
    /// text plus the text read from the attachments.
    var promptText: String?
    /// Something Lumi offers to do on the device (add an event, a reminder…),
    /// waiting for the user's approval. Such answers are made on the device,
    /// not by the AI, and are left out of the history sent to the API.
    var action: AssistantAction?
    /// An image Lumi created for this answer (in the image gallery).
    var imageID: UUID?
    /// The user reported this answer: it is hidden on this device.
    var isReported: Bool?
    /// The app's content filter stopped this request (nothing was sent), or this is the answer
    /// saying so. Left out of the history and never answered again.
    var isSafetyBlocked: Bool?

    /// The text to send to the API, now or as history.
    var apiText: String { promptText ?? text }

    init(
        id: UUID = UUID(),
        role: Role,
        text: String,
        createdAt: Date = .now,
        status: Status = .sent,
        errorText: String? = nil,
        needsPremium: Bool = false,
        attachments: [MessageAttachment] = [],
        promptText: String? = nil,
        action: AssistantAction? = nil,
        imageID: UUID? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
        self.status = status
        self.errorText = errorText
        self.needsPremium = needsPremium
        self.attachments = attachments
        self.promptText = promptText
        self.action = action
        self.imageID = imageID
    }

    // Older saved chats have no attachments: decode them with defaults.
    private enum CodingKeys: String, CodingKey {
        case id, role, text, createdAt, status, errorText, needsPremium, attachments, promptText, action, imageID
        case isReported, isSafetyBlocked
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        role = try container.decode(Role.self, forKey: .role)
        text = try container.decode(String.self, forKey: .text)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        status = try container.decode(Status.self, forKey: .status)
        errorText = try container.decodeIfPresent(String.self, forKey: .errorText)
        needsPremium = try container.decodeIfPresent(Bool.self, forKey: .needsPremium) ?? false
        attachments = try container.decodeIfPresent([MessageAttachment].self, forKey: .attachments) ?? []
        promptText = try container.decodeIfPresent(String.self, forKey: .promptText)
        action = try container.decodeIfPresent(AssistantAction.self, forKey: .action)
        imageID = try container.decodeIfPresent(UUID.self, forKey: .imageID)
        isReported = try container.decodeIfPresent(Bool.self, forKey: .isReported)
        isSafetyBlocked = try container.decodeIfPresent(Bool.self, forKey: .isSafetyBlocked)
    }
}

/// Something Lumi offers to do for the user, shown as a card in the chat with
/// Allow / Deny. Nothing happens until the user allows it.
nonisolated struct AssistantAction: Codable, Hashable, Sendable {

    enum Kind: String, Codable, Sendable {
        case addEvent
        case addReminder
        case addGoal
        case moveEvent
        case cancelEvent
        /// Shows the user's events for a day.
        case agenda
        /// Calendar access is needed first.
        case needsCalendarAccess
        /// An image Lumi creates (Premium).
        case createImage
    }

    enum State: String, Codable, Sendable {
        case pending
        case done
        case declined
        case failed
    }

    var kind: Kind
    var state: State = .pending
    var title: String
    var start: Date?
    var end: Date?
    var isAllDay = false
    /// The calendar event a move or cancel applies to.
    var eventID: String?
    /// A move's new start.
    var newStart: Date?
    /// The user's words, to try again once calendar access is given.
    var sourceText: String?
    /// Why it failed, already localized.
    var failure: String?
    /// An image card's style and shape (`ImageStyle` / `ImageAspect` raw values); nil = Auto, Square.
    var imageStyle: String?
    var imageAspect: String?
}

/// A file or photo the user attached. Only its text is ever sent: the API
/// takes text, so images are read with on-device text recognition and
/// documents are converted to plain text first.
nonisolated struct MessageAttachment: Identifiable, Codable, Hashable, Sendable {

    enum Kind: String, Codable, Sendable {
        case image
        case pdf
        case text
    }

    let id: UUID
    var kind: Kind
    var name: String
    /// How many characters of text were read from it.
    var characterCount: Int
    /// A small JPEG preview for photos.
    var thumbnail: Data?

    init(id: UUID = UUID(), kind: Kind, name: String, characterCount: Int, thumbnail: Data? = nil) {
        self.id = id
        self.kind = kind
        self.name = name
        self.characterCount = characterCount
        self.thumbnail = thumbnail
    }

    var symbol: String {
        switch kind {
        case .image: "photo"
        case .pdf: "doc.richtext"
        case .text: "doc.text"
        }
    }
}

nonisolated struct Conversation: Identifiable, Codable, Hashable, Sendable {

    let id: UUID
    var title: String
    var messages: [ChatMessage]
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    /// The user renamed it; stop deriving the title from the first message.
    var hasCustomTitle: Bool

    init(id: UUID = UUID(), title: String = "", messages: [ChatMessage] = []) {
        self.id = id
        self.title = title
        self.messages = messages
        self.createdAt = .now
        self.updatedAt = .now
        self.isPinned = false
        self.hasCustomTitle = false
    }

    /// The last thing said, for the sidebar preview.
    var preview: String {
        messages.last?.text.replacingOccurrences(of: "\n", with: " ") ?? ""
    }

    /// A short title made from the first user message.
    static func title(from text: String) -> String {
        let flat = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard flat.count > 42 else { return flat }
        let cut = flat.prefix(42)
        if let space = cut.lastIndex(of: " "), cut.distance(from: cut.startIndex, to: space) > 24 {
            return String(cut[..<space]) + "…"
        }
        return String(cut) + "…"
    }

    /// The conversation as plain text, for sharing.
    func transcript(userLabel: String, assistantLabel: String) -> String {
        messages.map { message in
            let speaker = message.role == .user ? userLabel : assistantLabel
            return "\(speaker): \(message.text)"
        }
        .joined(separator: "\n\n")
    }
}
