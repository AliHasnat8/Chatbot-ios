//
//  MainView.swift
//  Lumi
//
//  Root of the main flow: the current space (Chat, Ideas, Goals) on top of the
//  sidebar. Opening the sidebar pushes the whole screen aside, dims it and
//  rounds its corner, revealing the sidebar underneath. Swipe from the edge to
//  open; swipe back or tap the dimmed screen to close.
//

import SwiftUI

struct MainView: View {

    @Environment(AppRouter.self) private var router
    @Environment(\.layoutDirection) private var layoutDirection

    /// Live finger travel while dragging.
    @State private var dragTranslation: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let width = sidebarWidth(for: proxy.size.width)
            let progress = openProgress(width: width)
            let direction: CGFloat = layoutDirection == .rightToLeft ? -1 : 1

            ZStack(alignment: .leading) {
                AppColor.sidebar.ignoresSafeArea()

                if progress > 0.001 {
                    SidebarView()
                        .frame(width: width)
                        .offset(x: -width * 0.22 * (1 - progress))
                        .opacity(0.4 + 0.6 * progress)
                        .transition(.identity)
                }

                spaceContent
                    .overlay {
                        AppColor.scrim
                            .opacity(progress * 0.8)
                            .ignoresSafeArea()
                            .allowsHitTesting(progress > 0.01)
                            .onTapGesture { router.setSidebarOpen(false) }
                            .gesture(closeDrag(width: width))
                    }
                    .scaleEffect(1 - 0.045 * progress, anchor: direction > 0 ? .leading : .trailing)
                    .shadow(color: AppColor.shadow.opacity(0.18 * progress), radius: 24, x: -6)
                    .offset(x: width * progress * direction)
            }
            .overlay(alignment: .leading) {
                if !router.isSidebarOpen {
                    Color.clear
                        .frame(width: Responsive.size(24))
                        .contentShape(Rectangle())
                        .gesture(openDrag(width: width))
                }
            }
        }
    }

    // MARK: - Spaces

    @ViewBuilder
    private var spaceContent: some View {
        ZStack {
            switch router.space {
            case .chat: ChatView().transition(.blurReplace)
            case .ideas: IdeasView().transition(.blurReplace)
            case .goals: GoalsView().transition(.blurReplace)
            case .calendar: CalendarView().transition(.blurReplace)
            case .images: ImagesView().transition(.blurReplace)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.background.ignoresSafeArea())
    }

    // MARK: - Geometry

    private func sidebarWidth(for screenWidth: CGFloat) -> CGFloat {
        min(screenWidth * 0.84, Responsive.value(330, pad: 380))
    }

    /// 0 closed … 1 open, following the finger while dragging.
    private func openProgress(width: CGFloat) -> CGFloat {
        let base: CGFloat = router.isSidebarOpen ? width : 0
        let direction: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
        return min(max((base + dragTranslation * direction) / width, 0), 1)
    }

    // MARK: - Gestures

    private func openDrag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in dragTranslation = max(0, value.translation.width) }
            .onEnded { value in
                let shouldOpen = value.predictedEndTranslation.width > width * 0.35
                withAnimation(AppAnimation.transition) { dragTranslation = 0 }
                router.setSidebarOpen(shouldOpen)
            }
    }

    private func closeDrag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in dragTranslation = min(0, value.translation.width) }
            .onEnded { value in
                let shouldClose = value.predictedEndTranslation.width < -width * 0.3
                withAnimation(AppAnimation.transition) { dragTranslation = 0 }
                if shouldClose { router.setSidebarOpen(false) }
            }
    }
}

/// Three tiny dots for "Thinking…" in lists.
struct ThinkingDots: View {
    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(AppColor.textSecondary)
                        .frame(width: Responsive.size(4), height: Responsive.size(4))
                        .opacity(0.3 + 0.7 * (sin(time * 6 - Double(index) * 0.9) + 1) / 2)
                }
            }
        }
    }
}
