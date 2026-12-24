//
//  PurchaseManager.swift
//  Lumi
//
//  StoreKit 2 purchases, checked by the server.
//
//  The app never decides premium on its own. After a purchase it sends the
//  signed transaction to `verifyApplePurchase`; at launch and on "Restore" it
//  sends every entitlement with `syncAppleEntitlements()`; and it forwards
//  every `Transaction.updates` item, because the server cannot ask Apple about
//  renewals itself. Each answer carries the plan, which `AccountStore` shows.
//
//  Like the Celebs app's IAP manager, what the paywall shows for each plan
//  (price, period, trial) is saved after every load (`PlanInfo`), so the
//  plans appear at once next time, even before the App Store answers. Buying
//  still needs the live `Product`; premium is still only what the server says.
//

import Foundation
import Localize_Swift
import Observation
import StoreKit
import SwiftUI
import OSLog

/// The premium plans the app sells (the owner's choice, 2026-12-24: no lifetime).
/// The ids must match App Store Connect exactly.
enum PremiumProduct: String, CaseIterable, Identifiable, Sendable {
    case weekly = "sg.chatbot.ios.weekly"
    case monthly = "sg.chatbot.ios.monthly"
    case yearly = "sg.chatbot.ios.yearly"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .yearly: "paywall.plan.yearly"
        case .monthly: "paywall.plan.monthly"
        case .weekly: "paywall.plan.weekly"
        }
    }

    /// Display order on the paywall, left to right.
    static let displayOrder: [PremiumProduct] = [.weekly, .monthly, .yearly]
}

/// What the paywall shows for one plan, saved between launches.
nonisolated struct PlanInfo: Codable, Equatable, Identifiable, Sendable {

    enum Period: String, Codable, Sendable {
        case day, week, month, year
    }

    /// The product id.
    let id: String
    var displayPrice: String
    /// nil only for a one-time purchase (none is sold).
    var period: Period?
    /// The price spread over a week (yearly and monthly), e.g. "$0.77".
    var weeklyPrice: String?
    /// The free trial, if the product has one…
    var trialPeriod: Period?
    var trialLength: Int
    /// …and whether this Apple Account can still get it.
    var isEligibleForTrial: Bool

    var product: PremiumProduct? { PremiumProduct(rawValue: id) }
    var offersTrial: Bool { trialPeriod != nil && isEligibleForTrial }
}

@Observable
final class PurchaseManager {

    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed
    }

    enum Outcome: Equatable {
        case purchased
        case pending
        case cancelled
        case failed(String)
    }

    // MARK: - State

    private(set) var products: [PremiumProduct: Product] = [:]
    /// The plans to show: the last saved ones until the App Store answers.
    private(set) var plans: [PlanInfo] = []
    private(set) var loadState: LoadState = .idle
    /// The product being bought, for the button spinner.
    private(set) var purchasingID: PremiumProduct?
    private(set) var isRestoring = false

    // MARK: - Dependencies

    @ObservationIgnored private let account: AccountStore
    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private static let plansKey = "purchases.plans.v2"

    init(account: AccountStore, defaults: UserDefaults = .standard) {
        self.account = account
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.plansKey),
           let saved = try? JSONDecoder().decode([PlanInfo].self, from: data) {
            plans = saved.filter { $0.product != nil }
        }
    }

    /// The live product for a plan (needed to buy it).
    func isReadyToBuy(_ id: PremiumProduct) -> Bool {
        #if DEBUG
        if isShowingSamplePlans { return true }
        #endif
        return products[id] != nil
    }

    #if DEBUG
    /// Debug builds only (LUMI_DEMO_PLANS): made-up plans to check the paywall's
    /// layout before the products exist. Never saved; buying one just fails.
    @ObservationIgnored private(set) var isShowingSamplePlans = false

    func showSamplePlansForTesting() {
        isShowingSamplePlans = true
        loadState = .loaded
        plans = [
            PlanInfo(id: PremiumProduct.weekly.rawValue, displayPrice: "$4.99", period: .week, weeklyPrice: nil,
                     trialPeriod: nil, trialLength: 0, isEligibleForTrial: false),
            PlanInfo(id: PremiumProduct.monthly.rawValue, displayPrice: "$9.99", period: .month, weeklyPrice: "$2.31",
                     trialPeriod: nil, trialLength: 0, isEligibleForTrial: false),
            PlanInfo(id: PremiumProduct.yearly.rawValue, displayPrice: "$39.99", period: .year, weeklyPrice: "$0.77",
                     trialPeriod: .day, trialLength: 3, isEligibleForTrial: true)
        ]
    }
    #endif

    // MARK: - Launch

    /// Starts forwarding transactions that arrive outside a purchase flow
    /// (renewals, Ask to Buy approvals, purchases on another device).
    func startListening() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await update in StoreKit.Transaction.updates {
                await self?.forward(update)
            }
        }
    }

    /// Sends every current entitlement to the server, then refreshes the plan.
    func syncAtLaunch() async {
        if let plan = await ChatbotAPIClient.shared.syncAppleEntitlements() {
            account.apply(plan)
        } else {
            await account.refresh(force: true)
        }
    }

    // MARK: - Products

    func loadProducts() async {
        #if DEBUG
        if isShowingSamplePlans { return }
        #endif
        guard loadState != .loading else { return }
        loadState = .loading
        do {
            let loaded = try await Product.products(for: PremiumProduct.allCases.map(\.rawValue))
            var map: [PremiumProduct: Product] = [:]
            for product in loaded {
                if let id = PremiumProduct(rawValue: product.id) { map[id] = product }
            }
            products = map
            var infos: [PlanInfo] = []
            for id in PremiumProduct.displayOrder {
                if let product = map[id] { infos.append(await Self.planInfo(for: product)) }
            }
            if !infos.isEmpty {
                withAnimation(AppAnimation.standard) { plans = infos }
                if let data = try? JSONEncoder().encode(infos) { defaults.set(data, forKey: Self.plansKey) }
            }
            loadState = map.isEmpty ? .failed : .loaded
        } catch {
            AppLog.purchases.error("Products failed: \(error.localizedDescription, privacy: .public)")
            loadState = .failed
        }
    }

    private static func planInfo(for product: Product) async -> PlanInfo {
        var period: PlanInfo.Period?
        var trialPeriod: PlanInfo.Period?
        var trialLength = 0
        var eligible = false
        if let subscription = product.subscription {
            period = Self.period(subscription.subscriptionPeriod)
            if let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial {
                trialPeriod = Self.period(offer.period, normalisingWeeks: false)
                trialLength = offer.period.value
                eligible = await subscription.isEligibleForIntroOffer
            }
        }
        return PlanInfo(id: product.id, displayPrice: product.displayPrice, period: period,
                        weeklyPrice: product.weeklyPriceText, trialPeriod: trialPeriod,
                        trialLength: trialLength, isEligibleForTrial: eligible)
    }

    private static func period(_ period: Product.SubscriptionPeriod, normalisingWeeks: Bool = true) -> PlanInfo.Period {
        switch period.unit {
        case .day: (normalisingWeeks && period.value == 7) ? .week : .day
        case .week: .week
        case .month: .month
        case .year: .year
        @unknown default: .month
        }
    }

    var orderedProducts: [(PremiumProduct, Product)] {
        PremiumProduct.displayOrder.compactMap { id in products[id].map { (id, $0) } }
    }

    // MARK: - Buying

    func purchase(_ id: PremiumProduct) async -> Outcome {
        guard let product = products[id] else { return .failed("purchase.error.unavailable".localized()) }
        purchasingID = id
        defer { purchasingID = nil }

        do {
            let result = try await product.purchase()
            switch result {
            case let .success(verification):
                return await verify(verification)
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .cancelled
            }
        } catch {
            AppLog.purchases.error("Purchase failed: \(error.localizedDescription, privacy: .public)")
            return .failed("purchase.error.generic".localized())
        }
    }

    /// "Restore purchases": syncs with the App Store, then sends every entitlement.
    func restore() async -> Bool {
        isRestoring = true
        defer { isRestoring = false }
        try? await AppStore.sync()
        guard let plan = await ChatbotAPIClient.shared.syncAppleEntitlements() else {
            await account.refresh(force: true)
            return account.isPremium
        }
        account.apply(plan)
        return plan.premium
    }

    // MARK: - Server verification

    private func verify(_ verification: VerificationResult<StoreKit.Transaction>) async -> Outcome {
        do {
            let plan = try await ChatbotAPIClient.shared.verifyApplePurchase(signedTransaction: verification.jwsRepresentation)
            account.apply(plan)
            if case let .verified(transaction) = verification { await transaction.finish() }
            return plan.premium ? .purchased : .failed("purchase.error.not_premium".localized())
        } catch let ChatbotError.server(_, code, _, plan) {
            if let plan { account.apply(plan) }
            AppLog.purchases.notice("Verify refused: \(code, privacy: .public)")
            if code == "purchase_pending" { return .pending }
            // Finish only what can never succeed, so a temporary failure is retried later.
            if ["invalid_receipt", "product_not_premium", "purchase_refunded"].contains(code),
               case let .verified(transaction) = verification {
                await transaction.finish()
            }
            return .failed(Self.text(forCode: code))
        } catch {
            return .failed("purchase.error.network".localized())
        }
    }

    private func forward(_ update: VerificationResult<StoreKit.Transaction>) async {
        do {
            let plan = try await ChatbotAPIClient.shared.verifyApplePurchase(signedTransaction: update.jwsRepresentation)
            account.apply(plan)
            if case let .verified(transaction) = update { await transaction.finish() }
        } catch {
            AppLog.purchases.notice("Forwarding an update failed; it will be sent again at next launch")
        }
    }

    private static func text(forCode code: String) -> String {
        let key: String = switch code {
        case "invalid_receipt", "product_mismatch": "purchase.error.invalid"
        case "product_not_premium": "purchase.error.not_premium"
        case "purchase_expired": "purchase.error.expired"
        case "purchase_refunded": "purchase.error.refunded"
        case "store_unavailable", "store_not_configured": "purchase.error.store"
        default: "purchase.error.generic"
        }
        return key.localized()
    }
}

// MARK: - Display helpers

extension Product {

    /// "per week" style suffix for subscriptions; nil for one-time purchases.
    var periodText: String? {
        guard let period = subscription?.subscriptionPeriod else { return nil }
        switch period.unit {
        case .day: return period.value == 7 ? "paywall.per.week".localized() : "paywall.per.day".localized()
        case .week: return "paywall.per.week".localized()
        case .month: return "paywall.per.month".localized()
        case .year: return "paywall.per.year".localized()
        @unknown default: return nil
        }
    }

    /// The price spread over weeks, for the "just $0.96 a week" hint on yearly.
    var weeklyPriceText: String? {
        guard let period = subscription?.subscriptionPeriod else { return nil }
        let weeks: Decimal = switch period.unit {
        case .year: 52 * Decimal(period.value)
        case .month: Decimal(period.value) * 52 / 12
        default: 0
        }
        guard weeks > 0 else { return nil }
        let weekly = price / weeks
        return weekly.formatted(priceFormatStyle)
    }

    /// A free trial, if the product offers one to this user.
    var hasIntroductoryOffer: Bool { subscription?.introductoryOffer != nil }
}
