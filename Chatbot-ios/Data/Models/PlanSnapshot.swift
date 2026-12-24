//
//  PlanSnapshot.swift
//  Lumi
//
//  The last plan the server sent, kept so the UI can show "2 free messages
//  left" or "Premium" at launch before the network answers. The server stays
//  the only authority: this is display state, refreshed by every answer.
//

import Foundation

nonisolated struct PlanSnapshot: Codable, Equatable, Sendable {
    var premium: Bool
    /// Unix seconds when premium ends; nil with `premium` = lifetime.
    var premiumUntil: Int?
    var freeLimit: Int
    var freeUsed: Int
    var freeRemaining: Int

    init(_ plan: ChatbotPlan) {
        premium = plan.premium
        premiumUntil = plan.premiumUntil
        freeLimit = plan.freeLimit
        freeUsed = plan.freeUsed
        freeRemaining = plan.freeRemaining
    }

    init(premium: Bool, premiumUntil: Int?, freeLimit: Int, freeUsed: Int, freeRemaining: Int) {
        self.premium = premium
        self.premiumUntil = premiumUntil
        self.freeLimit = freeLimit
        self.freeUsed = freeUsed
        self.freeRemaining = freeRemaining
    }

    var isLifetime: Bool { premium && premiumUntil == nil }

    var premiumEndDate: Date? {
        premiumUntil.map { Date(timeIntervalSince1970: TimeInterval($0)) }
    }
}
