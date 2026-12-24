//
//  AccountStore.swift
//  Lumi
//
//  The user's plan as the server last reported it. Every chat answer, every
//  purchase result and most errors carry a fresh plan; `apply(_:)` takes it.
//  Premium is never decided here, only displayed.
//

import Foundation
import Localize_Swift
import Observation
import SwiftUI
import OSLog

@Observable
final class AccountStore {

    private(set) var plan: PlanSnapshot?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cacheKey = "account.lastPlan"
    @ObservationIgnored private var lastRefresh: Date?

    #if DEBUG
    /// Debug builds only (LUMI_PREVIEW_PREMIUM): shows the Premium UI with a
    /// made-up plan that is never saved and ignores the server's plans.
    @ObservationIgnored private(set) var isPreviewingPremium = false
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: cacheKey) {
            plan = try? JSONDecoder().decode(PlanSnapshot.self, from: data)
        }
    }

    // MARK: - Derived

    /// Premium as the server last said, until the end date the server gave
    /// (so a subscription that ran out while offline stops counting). The next
    /// plan from the server (launch, foreground, any answer) has the last word.
    var isPremium: Bool {
        guard let plan, plan.premium else { return false }
        guard let end = plan.premiumEndDate else { return true }
        return end > .now
    }

    /// Free messages left, or nil when unknown or premium.
    var freeRemaining: Int? {
        guard let plan, !isPremium else { return nil }
        return plan.freeRemaining
    }

    var isOutOfFreeMessages: Bool { freeRemaining == 0 }

    /// "2 free messages left", "Premium", "No free messages left".
    var statusText: String {
        guard let plan else { return "plan.checking".localized() }
        if isPremium { return "plan.premium".localized() }
        switch plan.freeRemaining {
        case 0: return "plan.free_none".localized()
        case 1: return "plan.free_one".localized()
        default: return String(format: "plan.free_many".localized(), plan.freeRemaining)
        }
    }

    /// "Lifetime" or "Renews/ends on 4 Jan 2027".
    var premiumDetailText: String? {
        guard let plan, isPremium else { return nil }
        if plan.isLifetime { return "plan.lifetime".localized() }
        guard let end = plan.premiumEndDate else { return nil }
        let date = end.formatted(.dateTime.day().month(.abbreviated).year())
        return String(format: "plan.until".localized(), date)
    }

    // MARK: - Updates

    func apply(_ plan: ChatbotPlan) {
        apply(PlanSnapshot(plan))
    }

    func apply(_ snapshot: PlanSnapshot) {
        #if DEBUG
        if isPreviewingPremium { return }
        #endif
        guard snapshot != plan else { return }
        withAnimation(AppAnimation.snappy) { plan = snapshot }
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: cacheKey)
        }
    }

    #if DEBUG
    /// LUMI_PREVIEW_FREE: the free plan's UI, whatever the server says (never saved).
    func previewFreeForTesting() {
        isPreviewingPremium = true
        plan = PlanSnapshot(premium: false, premiumUntil: nil, freeLimit: 3, freeUsed: 0, freeRemaining: 3)
    }

    func previewPremiumForTesting() {
        isPreviewingPremium = true
        let month = Int(Date.now.addingTimeInterval(30 * 86_400).timeIntervalSince1970)
        plan = PlanSnapshot(premium: true, premiumUntil: month, freeLimit: 3, freeUsed: 0, freeRemaining: 3)
    }
    #endif

    /// Asks the server for the current plan (at most once every 30 s unless forced).
    func refresh(force: Bool = false) async {
        if !force, let lastRefresh, Date.now.timeIntervalSince(lastRefresh) < 30 { return }
        lastRefresh = .now
        do {
            let plan = try await ChatbotAPIClient.shared.plan()
            apply(plan)
        } catch {
            AppLog.chat.notice("Plan refresh failed: \(String(describing: type(of: error)), privacy: .public)")
        }
    }
}
