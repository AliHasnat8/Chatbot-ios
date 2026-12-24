//
//  SplashView.swift
//  Lumi
//
//  The launch screen, kept as plain as a chat app's: a white (or black)
//  screen with Lumi in the middle. Lumi pops in and waves, its name fades in
//  underneath, and the app loads chats and goals behind it.
//

import Localize_Swift
import SwiftUI

struct SplashView: View {

    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(ConversationStore.self) private var conversations
    @Environment(GoalStore.self) private var goals
    @Environment(ImageStore.self) private var images
    @Environment(PurchaseManager.self) private var purchases
    @Environment(\.haptics) private var haptics

    @State private var mood: LumiMood = .idle
    @State private var showsLumi = false
    @State private var showsName = false

    private let minimumDuration = 2.2

    var body: some View {
        ZStack {
            AppColor.splash.ignoresSafeArea()

            VStack(spacing: AppSpacing.xs) {
                LumiStage(mood: mood, onPoke: { haptics.play(.poke) })
                    .frame(width: Responsive.size(190), height: Responsive.size(190))
                    .scaleEffect(showsLumi ? 1 : 0.4)
                    .opacity(showsLumi ? 1 : 0)

                Text(settings.assistantName)
                    .font(AppFont.title)
                    .foregroundStyle(AppColor.textPrimary)
                    .opacity(showsName ? 1 : 0)
                    .offset(y: showsName ? 0 : 8)
                    .blur(radius: showsName ? 0 : 6)
            }
            .offset(y: -Responsive.size(20))
        }
        .task { await bootstrap() }
    }

    private func bootstrap() async {
        let started = Date.now
        haptics.prepare()

        withAnimation(.spring(response: 0.6, dampingFraction: 0.68)) { showsLumi = true }
        try? await Task.sleep(for: .seconds(0.35))
        mood = .wave
        withAnimation(AppAnimation.gentle) { showsName = true }

        await conversations.load()
        await goals.load()
        await images.load()
        // The plan and purchases sync in the background; launch never waits for the network.
        Task { await purchases.syncAtLaunch() }

        let remaining = minimumDuration - Date.now.timeIntervalSince(started)
        if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }

        haptics.play(.appReady)
        router.switchFlow(to: settings.hasCompletedOnboarding ? .main : .onboarding)
    }
}
