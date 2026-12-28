//
//  RouteDestinationView.swift
//  Lumi
//
//  Turns route *data* into route *views*. The only file that knows which
//  concrete screen a route means.
//

import SwiftUI

/// Builds the screen for a pushed route. Every pushed screen draws its own
/// header, so the system navigation bar is hidden (the edge swipe still works,
/// see `SwipeBackGesture`).
struct RouteDestinationView: View {

    let route: AppRoute

    var body: some View {
        content
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var content: some View {
        switch route {
        case .settings: SettingsView()
        case .languageSelection: LanguageSelectionView()
        case .personalize: PersonalizeView()
        case .voiceSettings: VoiceSettingsView()
        case .connectedApps: ConnectedAppsView()
        case let .goalDetail(id): GoalDetailView(goalID: id)
        }
    }
}

/// Builds the content of a modal destination.
struct SheetDestinationView: View {

    let sheet: AppSheet

    var body: some View {
        switch sheet {
        case .paywall: PaywallView()
        case .voiceMode: VoiceModeView()
        case let .goalEditor(goalID, category): GoalEditorView(goalID: goalID, initialCategory: category)
        case let .renameConversation(id): RenameConversationSheet(conversationID: id)
        case .composerActions: ComposerActionsSheet()
        case let .addEvent(draft): EventEditorSheet(draft: draft)
        case let .addReminder(draft): ReminderEditorView(draft: draft)
        case let .report(target): ReportView(target: target)
        case let .imageViewer(id): ImageViewer(imageID: id)
        }
    }
}

/// Builds the root screen of a flow.
struct FlowRootView: View {

    let flow: AppFlow

    var body: some View {
        switch flow {
        case .splash: SplashView()
        case .onboarding: OnboardingView()
        case .main: MainView()
        }
    }
}
