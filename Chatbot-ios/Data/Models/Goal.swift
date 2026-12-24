//
//  Goal.swift
//  Lumi
//
//  Personal goals with steps, kept on the device.
//

import Foundation
import SwiftUI

nonisolated enum GoalCategory: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case health
    case fitness
    case money
    case career
    case learning
    case relationships
    case home
    case travel

    var id: String { rawValue }

    var titleKey: String { "goal.category.\(rawValue)" }

    var symbol: String {
        switch self {
        case .health: "heart"
        case .fitness: "figure.run"
        case .money: "banknote"
        case .career: "briefcase"
        case .learning: "book"
        case .relationships: "person.2"
        case .home: "house"
        case .travel: "airplane"
        }
    }

    var emoji: String {
        switch self {
        case .health: "❤️"
        case .fitness: "👟"
        case .money: "💰"
        case .career: "💼"
        case .learning: "📚"
        case .relationships: "🫶"
        case .home: "🏡"
        case .travel: "✈️"
        }
    }
}

nonisolated struct GoalStep: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var title: String
    var isDone: Bool

    init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

nonisolated struct Goal: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var title: String
    var details: String
    var category: GoalCategory
    var targetDate: Date?
    var steps: [GoalStep]
    var isCompleted: Bool
    var createdAt: Date
    var completedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        category: GoalCategory,
        targetDate: Date? = nil,
        steps: [GoalStep] = []
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.category = category
        self.targetDate = targetDate
        self.steps = steps
        self.isCompleted = false
        self.createdAt = .now
        self.completedAt = nil
    }

    /// 0…1. A completed goal is always 1; otherwise the share of steps done.
    var progress: Double {
        if isCompleted { return 1 }
        guard !steps.isEmpty else { return 0 }
        return Double(steps.filter(\.isDone).count) / Double(steps.count)
    }
}
