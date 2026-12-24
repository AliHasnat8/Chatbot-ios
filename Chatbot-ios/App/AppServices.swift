//
//  AppServices.swift
//  Lumi
//
//  Every long-lived object, created once at launch and injected by `RootView`
//  (and again into each modal, which presents in a detached environment).
//

import SwiftUI

final class AppServices {

    let router = AppRouter()
    let settings = AppSettings.shared
    let localization = LocalizationManager.shared
    let haptics = HapticManager.shared
    let toasts = ToastCenter.shared
    let conversations = ConversationStore()
    let goals = GoalStore()
    let account = AccountStore()
    let speech = SpeechSynthesizer()
    let recognizer = SpeechRecognizer()
    let calendar = CalendarService()
    let imageStore = ImageStore()
    let ai: AIService
    let images: ImageService
    let chat: ChatController
    let purchases: PurchaseManager

    init() {
        ai = AIService(account: account)
        images = ImageService(account: account, store: imageStore)
        chat = ChatController(store: conversations, account: account, router: router, speech: speech,
                              calendar: calendar, goals: goals, ai: ai, images: images)
        purchases = PurchaseManager(account: account)
    }
}

extension View {
    /// Puts every service in the environment.
    func injecting(_ services: AppServices) -> some View {
        environment(services.router)
            .environment(services.settings)
            .environment(services.toasts)
            .environment(services.conversations)
            .environment(services.goals)
            .environment(services.account)
            .environment(services.speech)
            .environment(services.recognizer)
            .environment(services.chat)
            .environment(services.purchases)
            .environment(services.calendar)
            .environment(services.ai)
            .environment(services.imageStore)
            .environment(services.images)
            .environment(\.haptics, services.haptics)
            .localized(with: services.localization)
    }
}
