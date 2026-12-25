//
//  PaywallViewModel.swift
//  Lumi
//
//  The paywall's state, after the Celebs app's PremiumViewModel: which plan
//  is chosen (the free-trial plan, else Yearly, until the user picks), the
//  button's title, buying and restoring, and the alert to show. Premium itself
//  is only what the server says (`PurchaseManager` verifies every purchase).
//

import Foundation
import Localize_Swift
import Observation
import SwiftUI

@Observable
final class PaywallViewModel {

    struct Notice: Equatable {
        let title: String
        let message: String
    }

    var selected: PremiumProduct = .yearly
    /// An alert to show (failed purchase, pending approval, nothing to restore).
    var notice: Notice?
    /// The "Welcome to Premium" moment, with its text key.
    var celebration: String?

    @ObservationIgnored private var userPicked = false

    // MARK: - Plans

    /// Chooses the default plan once plans are known, unless the user already picked one.
    func syncDefaultSelection(_ plans: [PlanInfo]) {
        guard !userPicked, !plans.isEmpty else { return }
        if let trial = plans.first(where: \.offersTrial)?.product {
            selected = trial
        } else if plans.contains(where: { $0.product == .yearly }) {
            selected = .yearly
        } else if let first = plans.first?.product {
            selected = first
        }
    }

    func select(_ id: PremiumProduct, haptics: HapticManager) {
        guard id != selected else { return }
        userPicked = true
        haptics.play(.selection)
        withAnimation(AppAnimation.bouncy) { selected = id }
    }

    func selectedPlan(in plans: [PlanInfo]) -> PlanInfo? {
        plans.first { $0.product == selected }
    }

    func ctaTitle(in plans: [PlanInfo]) -> String {
        if selectedPlan(in: plans)?.offersTrial == true { return "paywall.cta.trial".localized() }
        return "paywall.cta.continue".localized()
    }

    // MARK: - Buying

    func buy(purchases: PurchaseManager, haptics: HapticManager) async {
        let outcome = await purchases.purchase(selected)
        switch outcome {
        case .purchased:
            celebrate("toast.premium_welcome", haptics: haptics)
        case .pending:
            notice = Notice(title: "paywall.pending.title".localized(), message: "purchase.pending".localized())
        case .cancelled:
            break
        case let .failed(text):
            haptics.play(.error)
            notice = Notice(title: "paywall.error.title".localized(), message: text)
        }
    }

    func restore(purchases: PurchaseManager, haptics: HapticManager) async {
        if await purchases.restore() {
            celebrate("toast.restored", haptics: haptics)
        } else {
            haptics.play(.warning)
            notice = Notice(title: "paywall.restore".localized(), message: "purchase.restore.none".localized())
        }
    }

    func celebrate(_ key: String, haptics: HapticManager) {
        haptics.play(.celebrate)
        withAnimation(AppAnimation.standard) { celebration = key }
    }
}

// MARK: - Plan text

extension PlanInfo {

    /// "per year", "per month", "per week".
    var periodText: String {
        period.map { "paywall.per.\($0.rawValue)".localized() } ?? ""
    }

    /// "3 days free": the trial's length, which App Review wants shown next to the price.
    var trialText: String {
        guard let unit = trialPeriod else { return "paywall.trial.tag".localized() }
        let count = max(trialLength, 1)
        let key = "paywall.trial.\(unit.rawValue)" + (count == 1 ? ".one" : "")
        return String(format: key.localized(), count)
    }
}
