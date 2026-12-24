//
//  Idea.swift
//  Lumi
//
//  Ready-made things to ask Lumi. Tapping one opens a new chat with the prompt
//  in the composer, so the user can finish the sentence before sending.
//  All text is in the strings file under `idea.<id>.title/.subtitle/.prompt`.
//

import Foundation

nonisolated enum IdeaCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case all
    case productivity
    case writing
    case learning
    case health
    case money
    case travel
    case fun

    var id: String { rawValue }
    var titleKey: String { "idea.category.\(rawValue)" }
}

nonisolated struct Idea: Identifiable, Hashable, Sendable {
    let id: String
    let emoji: String
    let category: IdeaCategory

    var titleKey: String { "idea.\(id).title" }
    var subtitleKey: String { "idea.\(id).subtitle" }
    var promptKey: String { "idea.\(id).prompt" }
}

enum IdeasCatalog {

    static let all: [Idea] = [
        Idea(id: "plan_day", emoji: "🗓️", category: .productivity),
        Idea(id: "follow_up", emoji: "✉️", category: .productivity),
        Idea(id: "summarize", emoji: "📝", category: .productivity),
        Idea(id: "birthday", emoji: "🎂", category: .writing),
        Idea(id: "caption", emoji: "📸", category: .writing),
        Idea(id: "rewrite", emoji: "✨", category: .writing),
        Idea(id: "explain", emoji: "💡", category: .learning),
        Idea(id: "language", emoji: "🗣️", category: .learning),
        Idea(id: "quiz", emoji: "🧠", category: .learning),
        Idea(id: "workout", emoji: "👟", category: .health),
        Idea(id: "meals", emoji: "🥗", category: .health),
        Idea(id: "sleep", emoji: "🛏️", category: .health),
        Idea(id: "budget", emoji: "💰", category: .money),
        Idea(id: "savings", emoji: "🐷", category: .money),
        Idea(id: "subscriptions", emoji: "🔍", category: .money),
        Idea(id: "trip", emoji: "🧳", category: .travel),
        Idea(id: "packing", emoji: "✅", category: .travel),
        Idea(id: "dinner", emoji: "🍝", category: .fun),
        Idea(id: "gift", emoji: "🎁", category: .fun),
        Idea(id: "date_night", emoji: "🌙", category: .fun)
    ]

    static func ideas(in category: IdeaCategory) -> [Idea] {
        category == .all ? all : all.filter { $0.category == category }
    }

    /// The four shown on the empty chat screen.
    static let starters: [Idea] = ["plan_day", "explain", "workout", "trip"]
        .compactMap { id in all.first { $0.id == id } }
}
