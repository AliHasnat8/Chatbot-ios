//
//  SidebarView.swift
//  Lumi
//
//  The sidebar: search and new chat, the spaces, chats grouped by date, and
//  the plan / settings row at the bottom.
//

import Localize_Swift
import SwiftUI

struct SidebarView: View {

    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(AccountStore.self) private var account
    @Environment(ConversationStore.self) private var store
    @Environment(ChatController.self) private var chat
    @Environment(AIService.self) private var ai

    @State private var query = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(spacing: AppSpacing.xs) {
                SearchField(text: $query, promptKey: "sidebar.search", isFocused: $searchFocused)
                BarIconButton(systemName: "square.and.pencil", accessibilityKey: "sidebar.new_chat") {
                    chat.startNewChat()
                }
            }
            .padding(.top, AppSpacing.xs)
            .entrance(.slideLeading(distance: 18), delay: 0.02)

            if query.isEmpty {
                spaces
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            history

            footer
        }
        .padding(.horizontal, AppSpacing.sm)
        .padding(.bottom, AppSpacing.xxs)
        .background(AppColor.sidebar.ignoresSafeArea())
        .animation(AppAnimation.snappy, value: query.isEmpty)
        .onChange(of: router.isSidebarOpen) { _, isOpen in
            if !isOpen {
                searchFocused = false
                query = ""
            }
        }
    }

    // MARK: - Spaces

    private var spaces: some View {
        VStack(spacing: 2) {
            row(index: 0, isSelected: router.space == .chat, action: { router.open(.chat) }) {
                LumiAvatar(size: Responsive.size(30))
            } label: {
                Text(settings.assistantName)
            }
            row(index: 1, isSelected: router.space == .images, action: { router.open(.images) }) {
                spaceIcon("photo.on.rectangle.angled")
            } label: {
                HStack(spacing: 6) {
                    Text("space.images".localized())
                    if !account.isPremium { PremiumBadge(compact: true) }
                }
            }
            row(index: 1, isSelected: router.space == .ideas, action: { router.open(.ideas) }) {
                spaceIcon("square.grid.2x2")
            } label: {
                Text("space.ideas".localized())
            }
            row(index: 2, isSelected: router.space == .goals, action: { router.open(.goals) }) {
                spaceIcon("target")
            } label: {
                Text("space.goals".localized())
            }
            row(index: 3, isSelected: router.space == .calendar, action: { router.open(.calendar) }) {
                spaceIcon("calendar")
            } label: {
                Text("space.calendar".localized())
            }
            row(index: 4, isSelected: false, action: {
                router.setSidebarOpen(false)
                router.present(.voiceMode)
            }) {
                spaceIcon("waveform")
            } label: {
                Text("space.voice".localized())
            }
        }
    }

    private func spaceIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: Responsive.size(17), weight: .medium))
            .foregroundStyle(AppColor.textPrimary)
            .frame(width: Responsive.size(28), height: Responsive.size(28))
    }

    private func row<Icon: View, Label: View>(
        index: Int,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.sm) {
                icon()
                label()
                    .font(AppFont.bodyMedium)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer()
            }
            .padding(.horizontal, AppSpacing.xs)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous)
                        .fill(AppColor.brandSoft)
                        .transition(.opacity)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98, pressHaptic: .selection))
        .entrance(.slideLeading(distance: 18), delay: 0.05 + Double(index) * 0.035)
    }

    // MARK: - History

    private var history: some View {
        let results = store.search(query)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                if results.isEmpty {
                    VStack(spacing: AppSpacing.xs) {
                        Image(systemName: query.isEmpty ? "bubble.left.and.bubble.right" : "magnifyingglass")
                            .font(AppFont.title2)
                            .foregroundStyle(AppColor.textTertiary)
                            .symbolEffect(.bounce, value: query)
                        Text((query.isEmpty ? "sidebar.no_chats" : "sidebar.no_results").localized())
                            .font(AppFont.subheadline)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, AppSpacing.xxl)
                    .transition(.opacity)
                }
                ForEach(Array(HistorySection.group(results).enumerated()), id: \.element.id) { sectionIndex, section in
                    Text(section.titleKey.localized())
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.textTertiary)
                        .padding(.top, AppSpacing.md)
                        .padding(.bottom, 4)
                        .padding(.horizontal, AppSpacing.xs)
                    ForEach(Array(section.conversations.enumerated()), id: \.element.id) { index, conversation in
                        ConversationRow(
                            conversation: conversation,
                            isActive: router.space == .chat && chat.activeConversationID == conversation.id,
                            isPending: chat.isPending(conversation.id)
                        )
                        .entrance(.slideLeading(distance: 14), delay: min(0.12 + Double(sectionIndex * 3 + index) * 0.025, 0.4))
                        .scrollFade(scale: 0.96)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity.combined(with: .scale(scale: 0.9))))
                    }
                }
            }
            .animation(AppAnimation.standard, value: results.map(\.id))
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: AppSpacing.sm) {
            Button { router.push(.settings) } label: {
                HStack(spacing: AppSpacing.sm) {
                    ZStack {
                        Circle().fill(account.isPremium ? AnyShapeStyle(AppColor.premiumGradient) : AnyShapeStyle(AppColor.brand))
                        Image(systemName: account.isPremium ? "crown.fill" : "person.fill")
                            .font(.system(size: Responsive.size(14), weight: .semibold))
                            .foregroundStyle(AppColor.textOnBrand)
                    }
                    .frame(width: Responsive.size(34), height: Responsive.size(34))

                    VStack(alignment: .leading, spacing: 1) {
                        Text((account.isPremium ? "sidebar.plan.premium" : "sidebar.plan.free").localized())
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textPrimary)
                        Text(account.premiumDetailText ?? ai.allowanceText)
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textSecondary)
                            .contentTransition(.numericText())
                    }
                    Spacer(minLength: 0)
                    if account.isPremium {
                        Image(systemName: "gearshape")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(pressedScale: 0.98))

            if !account.isPremium {
                Button { router.present(.paywall) } label: {
                    Text("settings.plan.upgrade".localized())
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.premium)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 6)
                        .background(AppColor.premiumSoft, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.92))
            }
        }
        .padding(AppSpacing.xs)
        .overlay(alignment: .top) {
            Rectangle().fill(AppColor.separator).frame(height: 0.5)
        }
        .entrance(.slideUp(distance: 16), delay: 0.2)
    }
}

// MARK: - Conversation row

private struct ConversationRow: View {

    let conversation: Conversation
    let isActive: Bool
    let isPending: Bool

    @Environment(AppRouter.self) private var router
    @Environment(ChatController.self) private var chat
    @Environment(ConversationStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        Button { chat.open(conversation.id) } label: {
            HStack(spacing: AppSpacing.xs) {
                if conversation.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: Responsive.size(10), weight: .bold))
                        .foregroundStyle(AppColor.textTertiary)
                        .rotationEffect(.degrees(40))
                }
                Text(conversation.title.isEmpty ? "chat.untitled".localized() : conversation.title)
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isPending { ThinkingDots() }
            }
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, AppSpacing.xs + 2)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous).fill(AppColor.brandSoft)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98, pressHaptic: .selection))
        .contextMenu {
            Button { router.present(.renameConversation(id: conversation.id)) } label: {
                Label("chat.rename".localized(), systemImage: "pencil")
            }
            Button { store.togglePin(conversation.id) } label: {
                Label((conversation.isPinned ? "chat.unpin" : "chat.pin").localized(), systemImage: conversation.isPinned ? "pin.slash" : "pin")
            }
            ShareLink(item: conversation.transcript(userLabel: "chat.you".localized(), assistantLabel: settings.assistantName)) {
                Label("common.share".localized(), systemImage: "square.and.arrow.up")
            }
            Divider()
            Button(role: .destructive) {
                router.present(.confirmDestructive(title: "chat.delete.title", message: "chat.delete.message") {
                    chat.deleteConversation(conversation.id)
                    toasts.show("toast.chat_deleted", symbol: "trash.fill", style: .info)
                })
            } label: {
                Label("common.delete".localized(), systemImage: "trash")
            }
        }
    }
}

// MARK: - Grouping

struct HistorySection: Identifiable {
    let id: String
    let titleKey: String
    let conversations: [Conversation]

    static func group(_ conversations: [Conversation]) -> [HistorySection] {
        let calendar = Calendar.current
        let now = Date.now
        var pinned: [Conversation] = []
        var buckets: [String: [Conversation]] = [:]
        for conversation in conversations {
            if conversation.isPinned {
                pinned.append(conversation)
                continue
            }
            let date = conversation.updatedAt
            let days = calendar.dateComponents([.day], from: date, to: now).day ?? 0
            let key: String
            if calendar.isDateInToday(date) {
                key = "history.today"
            } else if calendar.isDateInYesterday(date) {
                key = "history.yesterday"
            } else if days < 7 {
                key = "history.week"
            } else if days < 30 {
                key = "history.month"
            } else {
                key = "history.older"
            }
            buckets[key, default: []].append(conversation)
        }
        var sections: [HistorySection] = []
        if !pinned.isEmpty { sections.append(HistorySection(id: "pinned", titleKey: "history.pinned", conversations: pinned)) }
        for key in ["history.today", "history.yesterday", "history.week", "history.month", "history.older"] {
            if let items = buckets[key], !items.isEmpty {
                sections.append(HistorySection(id: key, titleKey: key, conversations: items))
            }
        }
        return sections
    }
}
