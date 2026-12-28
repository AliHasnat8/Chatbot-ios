//
//  RootView.swift
//  Lumi
//
//  The single place the app is wired together: injects the services and
//  renders whatever the router says is on screen (flow, stack, sheets,
//  covers, alerts, toasts).
//

import Localize_Swift
import SwiftUI

struct RootView: View {

    let services: AppServices

    @Environment(\.scenePhase) private var scenePhase

    private var router: AppRouter { services.router }

    var body: some View {
        @Bindable var router = services.router

        ZStack {
            flowContent
                .transition(.appFlow)
                .remountOnLanguageChange(services.localization)
        }
        .localized(with: services.localization)
        .injecting(services)
        .sheet(item: $router.sheet) { sheet in
            SheetDestinationView(sheet: sheet)
                .remountOnLanguageChange(services.localization)
                .localized(with: services.localization)
                .injecting(services)
                .presentationDetents(sheet.detents)
                .presentationDragIndicator(sheet.showsDragIndicator ? .visible : .hidden)
                .presentationCornerRadius(AppRadius.sheet)
                .presentationBackground(AppColor.backgroundGrouped)
                .tint(AppColor.brand)
        }
        .fullScreenCover(item: $router.fullScreenCover) { cover in
            SheetDestinationView(sheet: cover)
                .remountOnLanguageChange(services.localization)
                .localized(with: services.localization)
                .injecting(services)
                .tint(AppColor.brand)
        }
        .alert(
            Text((router.alert?.title ?? "common.error").localized()),
            isPresented: isAlertPresented,
            presenting: router.alert,
            actions: alertActions,
            message: alertMessage
        )
        .overlay(alignment: .top) {
            if let toast = services.toasts.current {
                ToastView(toast: toast)
                    .padding(.top, AppSpacing.xs)
                    .transition(.asymmetric(insertion: AnyTransition(.blurReplace(.downUp)).combined(with: .move(edge: .top)),
                                            removal: .move(edge: .top).combined(with: .opacity)))
                    .onTapGesture { services.toasts.dismiss() }
                    .zIndex(10)
            }
        }
        .onOpenURL { url in router.handle(url) }
        .onChange(of: router.flow) { _, flow in
            guard flow == .main else { return }
            router.consumePendingDeepLink()
        }
        .onChange(of: scenePhase) { _, phase in handleScenePhase(phase) }
        .onAppear {
            services.settings.appearance.apply(animated: false)
            services.purchases.startListening()
            #if DEBUG
            // LUMI_DEMO_TOUR=1: plays the App Review 1.2 demo by itself (record the simulator).
            if ProcessInfo.processInfo.environment["LUMI_DEMO_TOUR"] != nil {
                DemoTour.run(services: services, router: router)
            }
            // LUMI_DEMO_REPORT=answer|image: opens the report sheet for the latest answer or image
            // (add LUMI_DEMO_REPORT_SEND=1 to pick a reason and send it).
            if let kind = ProcessInfo.processInfo.environment["LUMI_DEMO_REPORT"] {
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    if kind == "image", let image = services.imageStore.images.first {
                        router.present(.report(.image(id: image.id)))
                    } else if let conversation = services.conversations.conversations.first,
                              let answer = conversation.messages.last(where: { $0.role == .assistant }) {
                        services.chat.open(conversation.id)
                        router.present(.report(.answer(messageID: answer.id, conversationID: conversation.id)))
                    }
                }
            }
            // LUMI_AI_CONSENT=1 / 0: answer the Gemini consent without the sheet (store screenshots, tests).
            if let consent = ProcessInfo.processInfo.environment["LUMI_AI_CONSENT"] {
                AIConsent.shared.setForTesting(consent == "1")
            }
            // LUMI_PREVIEW_PREMIUM=1: the Premium UI with a made-up plan (never saved, nothing
            // sent: image requests make a sample picture on the device). Debug builds only.
            if let showcase = ProcessInfo.processInfo.environment["LUMI_SHOWCASE"] {
                // Store screenshots: waits for the splash to load the stores first.
                Task {
                    try? await Task.sleep(for: .seconds(2.6))
                    DebugSamples.showcase(showcase, services: services, router: router)
                }
            }
            if ProcessInfo.processInfo.environment["LUMI_EXPORT_ICON"] != nil {
                // Redraws the app icon from the 3D mascot (see AppIconExporter).
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    AppIconExporter.exportAll()
                }
            }
            if ProcessInfo.processInfo.environment["LUMI_PREVIEW_FREE"] != nil {
                services.account.previewFreeForTesting()
            }
            if ProcessInfo.processInfo.environment["LUMI_DEMO_PLANS"] != nil {
                services.purchases.showSamplePlansForTesting()
            }
            if ProcessInfo.processInfo.environment["LUMI_PREVIEW_PREMIUM"] != nil {
                services.account.previewPremiumForTesting()
            }
            // Debug builds can open a screen at launch, for previews and screenshots:
            // SIMCTL_CHILD_LUMI_OPEN=lumi://ideas xcrun simctl launch booted sg.chatbot.ios
            if let link = ProcessInfo.processInfo.environment["LUMI_OPEN"], let url = URL(string: link) {
                router.handle(url)
            }
            if ProcessInfo.processInfo.environment["LUMI_DEMO_CHAT"] != nil {
                DebugSamples.insertSampleChat(into: services)
            }
            if ProcessInfo.processInfo.environment["LUMI_DEMO_ATTACH"] != nil {
                DebugSamples.attachSampleFile(into: services)
            }
            if ProcessInfo.processInfo.environment["LUMI_DEMO_EVENTS"] != nil {
                let value = ProcessInfo.processInfo.environment["LUMI_DEMO_EVENTS"] ?? ""
                let ahead = Int(value).map { $0 > 1 ? $0 : 0 } ?? (value == "tomorrow" ? 1 : 0)
                Task { await DebugSamples.insertSampleEvents(into: services.calendar, daysAhead: ahead) }
            }
            if ProcessInfo.processInfo.environment["LUMI_PRINT_DEVICE"] != nil {
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    DebugSamples.printDeviceID()
                }
            }
            if let spec = ProcessInfo.processInfo.environment["LUMI_DEMO_IMAGE"] {
                // Waits for the launch plan sync, so the server's Premium is known.
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    router.open(.images)
                    await DebugSamples.createSampleImage(spec, services: services)
                }
            }
            if let spec = ProcessInfo.processInfo.environment["LUMI_IMAGE_MODE"] {
                // 'prompt|style|aspect': opens the composer's image mode with that text;
                // LUMI_IMAGE_MODE_SEND=1 also sends it.
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    let parts = spec.split(separator: "|").map(String.init)
                    services.chat.startNewChat()
                    services.chat.startImageMode(
                        prompt: parts.first ?? "",
                        style: parts.count > 1 ? ImageStyle(rawValue: parts[1]) ?? .auto : .auto,
                        aspect: parts.count > 2 ? ImageAspect(rawValue: parts[2]) ?? .square : .square
                    )
                    guard ProcessInfo.processInfo.environment["LUMI_IMAGE_MODE_SEND"] != nil else { return }
                    try? await Task.sleep(for: .seconds(1.5))
                    services.chat.sendDraft()
                }
            }
            if ProcessInfo.processInfo.environment["LUMI_OPEN_LATEST"] != nil {
                // Opens the most recent conversation once the splash has loaded them.
                Task {
                    try? await Task.sleep(for: .seconds(2.5))
                    if let latest = services.conversations.conversations.first { services.chat.open(latest.id) }
                }
            }
            if let used = ProcessInfo.processInfo.environment["LUMI_QUOTA_USED"].flatMap(Int.init) {
                services.ai.quota.setUsedForTesting(used)
            }
            if let question = ProcessInfo.processInfo.environment["LUMI_DEMO_ASK"] {
                // Asks Apple Intelligence a question in a new chat. The API is blocked in
                // this mode, so it never uses a free message.
                services.ai.blocksAPIForTesting = true
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    services.chat.startNewChat()
                    services.chat.draft = question
                    services.chat.sendDraft()
                }
            }
            if let commands = ProcessInfo.processInfo.environment["LUMI_DEMO_SAY"] {
                // Types on-device commands ("|"-separated) into a new chat. Only commands Lumi
                // handles on the phone are accepted, so this never calls the API.
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    services.chat.startNewChat()
                    for command in commands.components(separatedBy: "|") where IntentParser.parse(command) != nil {
                        services.chat.draft = command
                        services.chat.sendDraft()
                        try? await Task.sleep(for: .seconds(2.2))
                        // LUMI_DEMO_ALLOW=1 also taps Allow on the card.
                        if ProcessInfo.processInfo.environment["LUMI_DEMO_ALLOW"] != nil,
                           let conversation = services.chat.activeConversation,
                           let card = conversation.messages.last(where: { $0.action?.state == .pending }) {
                            services.chat.perform(card.id, in: conversation.id)
                            try? await Task.sleep(for: .seconds(1.5))
                        }
                    }
                }
            }
            #endif
            services.ai.reportEngine()
        }
    }

    // MARK: - Flows

    @ViewBuilder
    private var flowContent: some View {
        @Bindable var router = services.router

        switch router.flow {
        case .splash:
            FlowRootView(flow: .splash)
        case .onboarding:
            FlowRootView(flow: .onboarding)
        case .main:
            NavigationStack(path: $router.path) {
                FlowRootView(flow: .main)
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: AppRoute.self) { route in
                        RouteDestinationView(route: route)
                    }
            }
            .tint(AppColor.brand)
        }
    }

    // MARK: - Alert

    private var isAlertPresented: Binding<Bool> {
        Binding(
            get: { services.router.alert != nil },
            set: { isPresented in if !isPresented { services.router.dismissAlert() } }
        )
    }

    @ViewBuilder
    private func alertActions(for alert: AppAlert) -> some View {
        Button(role: alert.primary.role) {
            alert.primary.handler()
            services.router.dismissAlert()
        } label: {
            Text(alert.primary.title.localized())
        }
        if let secondary = alert.secondary {
            Button(role: secondary.role) {
                secondary.handler()
                services.router.dismissAlert()
            } label: {
                Text(secondary.title.localized())
            }
        }
    }

    @ViewBuilder
    private func alertMessage(for alert: AppAlert) -> some View {
        if let message = alert.message {
            Text(message.localized())
        }
    }

    // MARK: - Lifecycle

    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            services.haptics.prepare()
            services.ai.refreshStatus()
            guard router.flow == .main else { return }
            Task { await services.account.refresh() }
        case .background:
            services.speech.stop()
            if services.recognizer.isRecording { services.recognizer.cancel() }
        default:
            break
        }
    }
}
