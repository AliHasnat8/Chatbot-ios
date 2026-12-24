//
//  AppRouter.swift
//  Lumi
//
//  The single owner of "where the user is".
//
//  ── The contract ──────────────────────────────────────────────────────────
//  • Feature views never present anything themselves. No `@State var showSheet`,
//    no `NavigationLink(destination:)`. They call `router.push(.settings)` or
//    `router.present(.paywall)` and `RootView` renders the consequence.
//  • The whole navigation state is one observable value, so the app can be
//    driven from anywhere: a deep link, a notification, a debug menu, a test.
//  • Navigation haptics live here rather than at call sites, so every push in
//    the app feels the same without anybody remembering to add it.
//

import Observation
import SwiftUI

@Observable
final class AppRouter {

    // MARK: - State

    /// The active top-level flow. Change it with `switchFlow(to:)`.
    private(set) var flow: AppFlow

    /// The navigation stack of the main flow, bound to `NavigationStack(path:)`.
    var path: [AppRoute] = []

    /// The space shown in the main flow (chosen in the sidebar).
    private(set) var space: AppSpace = .chat

    /// Whether the sidebar is open.
    private(set) var isSidebarOpen = false

    var sheet: AppSheet?
    var fullScreenCover: AppSheet?
    var alert: AppAlert?

    // MARK: - Dependencies

    @ObservationIgnored private let haptics: HapticManager

    init(flow: AppFlow = .splash, haptics: HapticManager = .shared) {
        self.flow = flow
        self.haptics = haptics
    }

    // MARK: - Derived state

    var currentRoute: AppRoute? { path.last }
    var canGoBack: Bool { !path.isEmpty }
    var isPresentingModal: Bool { sheet != nil || fullScreenCover != nil }
    func isOnStack(_ route: AppRoute) -> Bool { path.contains(route) }

    // MARK: - Flow

    /// Replaces the entire navigation tree with a different flow.
    func switchFlow(to flow: AppFlow, animated: Bool = true) {
        guard flow != self.flow else { return }
        let apply = {
            self.sheet = nil
            self.fullScreenCover = nil
            self.alert = nil
            self.path.removeAll()
            self.isSidebarOpen = false
            self.flow = flow
        }
        if animated {
            withAnimation(AppAnimation.transition, apply)
        } else {
            apply()
        }
    }

    // MARK: - Spaces & sidebar

    /// Shows a space and closes the sidebar.
    func open(_ space: AppSpace) {
        if space != self.space { haptics.play(.selection) }
        withAnimation(AppAnimation.transition) {
            self.space = space
            self.path.removeAll()
            self.isSidebarOpen = false
        }
    }

    func setSidebarOpen(_ isOpen: Bool) {
        guard isOpen != isSidebarOpen else { return }
        haptics.play(isOpen ? .modalPresent : .modalDismiss)
        withAnimation(AppAnimation.transition) { isSidebarOpen = isOpen }
    }

    func toggleSidebar() { setSidebarOpen(!isSidebarOpen) }

    // MARK: - Push & pop

    func push(_ route: AppRoute) {
        haptics.play(.navigationPush)
        if isSidebarOpen {
            withAnimation(AppAnimation.transition) { isSidebarOpen = false }
        }
        path.append(route)
    }

    /// Pushes only if the screen is not already on the stack (guards double taps).
    func pushUnique(_ route: AppRoute) {
        guard !isOnStack(route) else { return }
        push(route)
    }

    func pop() {
        guard canGoBack else { return }
        haptics.play(.navigationPop)
        path.removeLast()
    }

    func popToRoot() {
        guard canGoBack else { return }
        haptics.play(.navigationPop)
        withAnimation(AppAnimation.transition) { path.removeAll() }
    }

    // MARK: - Modals

    /// Presents a modal; full-screen destinations become covers.
    func present(_ sheet: AppSheet) {
        haptics.play(.modalPresent)
        if sheet.isFullScreen {
            // A sheet cannot stay up under a cover: close it first.
            self.sheet = nil
            fullScreenCover = sheet
        } else {
            self.sheet = sheet
        }
    }

    func dismissSheet() {
        guard sheet != nil else { return }
        haptics.play(.modalDismiss)
        sheet = nil
    }

    func dismissFullScreen() {
        guard fullScreenCover != nil else { return }
        haptics.play(.modalDismiss)
        fullScreenCover = nil
    }

    func present(_ alert: AppAlert) {
        haptics.play(.warning)
        self.alert = alert
    }

    func dismissAlert() { alert = nil }

    func dismissAllModals() {
        alert = nil
        sheet = nil
        fullScreenCover = nil
    }

    // MARK: - Deep linking

    @discardableResult
    func handle(_ url: URL) -> Bool {
        guard let link = DeepLink.parse(url) else { return false }
        apply(link)
        return true
    }

    /// Applies a deep link atomically. Deferred until the main flow is showing.
    func apply(_ link: DeepLink) {
        guard flow == .main else {
            pendingDeepLink = link
            return
        }
        withAnimation(AppAnimation.transition) {
            dismissAllModals()
            space = link.space
            isSidebarOpen = link.opensSidebar
            path = link.path
        }
        if let sheet = link.sheet { present(sheet) }
    }

    @ObservationIgnored private(set) var pendingDeepLink: DeepLink?

    func consumePendingDeepLink() {
        guard let link = pendingDeepLink else { return }
        pendingDeepLink = nil
        apply(link)
    }
}

// MARK: - Preview support

extension AppRouter {
    static func preview(flow: AppFlow = .main, path: [AppRoute] = []) -> AppRouter {
        let router = AppRouter(flow: flow)
        router.path = path
        return router
    }
}
