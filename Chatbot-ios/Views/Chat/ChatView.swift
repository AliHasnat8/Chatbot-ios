//
//  ChatView.swift
//  Lumi
//
//  The chat, in the familiar assistant layout: a light top bar, the user's
//  messages in grey bubbles on the right, Lumi's answers as full-width text,
//  and the "Ask anything" bar at the bottom.
//

import Localize_Swift
import SwiftUI

struct ChatView: View {

    @Environment(ChatController.self) private var chat
    @Environment(AccountStore.self) private var account
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @Environment(ConversationStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @Environment(AIService.self) private var ai

    @FocusState private var composerFocused: Bool
    @State private var isAtBottom = true

    private var conversation: Conversation? { chat.activeConversation }
    private var messages: [ChatMessage] { conversation?.messages ?? [] }
    private var isEmpty: Bool { messages.isEmpty && !chat.isThinking }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ZStack {
                if isEmpty {
                    ChatEmptyState()
                        .transition(.blurReplace)
                } else {
                    messageList
                        .transition(.opacity)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { composerFocused = false }

            if ai.isOutOfMessages {
                LimitBanner(isDaily: ai.hasDailyAllowance)
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.bottom, AppSpacing.xs)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            ComposerView(focus: $composerFocused)
        }
        .animation(AppAnimation.transition, value: isEmpty)
        .animation(AppAnimation.standard, value: ai.isOutOfMessages)
        .onChange(of: chat.focusRequest) { _, _ in composerFocused = true }
    }

    // MARK: - Top bar

    private var topBar: some View {
        TopBar {
            Menu { titleMenu } label: {
                TopBarTitle(text: settings.assistantName)
            }
            .menuOrder(.fixed)
        } trailing: {
            if !account.isPremium {
                GetPremiumPill { router.present(.paywall) }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            BarIconButton(systemName: "square.and.pencil", accessibilityKey: "sidebar.new_chat") {
                chat.startNewChat()
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppColor.separator)
                .frame(height: 0.5)
                .opacity(isEmpty || isAtBottom ? 0 : 1)
                .animation(AppAnimation.standard, value: isAtBottom)
        }
        .animation(AppAnimation.snappy, value: account.isPremium)
    }

    @ViewBuilder
    private var titleMenu: some View {
        Section(ai.allowanceText) {
            if !account.isPremium {
                Button { router.present(.paywall) } label: {
                    Label("menu.upgrade".localized(), systemImage: "sparkles")
                }
            }
            Button { router.present(.voiceMode) } label: {
                Label("space.voice".localized(), systemImage: "waveform")
            }
            Button { chat.startNewChat() } label: {
                Label("sidebar.new_chat".localized(), systemImage: "square.and.pencil")
            }
        }
        if let conversation {
            Section {
                Button { router.present(.renameConversation(id: conversation.id)) } label: {
                    Label("chat.rename".localized(), systemImage: "pencil")
                }
                Button { store.togglePin(conversation.id) } label: {
                    Label((conversation.isPinned ? "chat.unpin" : "chat.pin").localized(), systemImage: conversation.isPinned ? "pin.slash" : "pin")
                }
                ShareLink(item: conversation.transcript(userLabel: "chat.you".localized(), assistantLabel: settings.assistantName)) {
                    Label("chat.share".localized(), systemImage: "square.and.arrow.up")
                }
                Button(role: .destructive) {
                    router.present(.confirmDestructive(title: "chat.delete.title", message: "chat.delete.message") {
                        chat.deleteConversation(conversation.id)
                        toasts.show("toast.chat_deleted", symbol: "trash.fill", style: .info)
                    })
                } label: {
                    Label("chat.delete".localized(), systemImage: "trash")
                }
            }
        }
    }

    // MARK: - Messages

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppSpacing.xl) {
                    ForEach(messages) { message in
                        MessageRow(
                            message: message,
                            conversationID: conversation?.id ?? UUID(),
                            isLastReply: message.id == messages.last?.id && message.role == .assistant,
                            isFresh: chat.freshReplyID == message.id
                        )
                        .id(message.id)
                        .transition(
                            message.role == .user
                                ? .asymmetric(insertion: .scale(scale: 0.7, anchor: .bottomTrailing).combined(with: .opacity).combined(with: .offset(y: 30)), removal: .opacity)
                                : .asymmetric(insertion: AnyTransition(.blurReplace(.upUp)), removal: .opacity)
                        )
                    }

                    if chat.isThinking {
                        ThinkingRow()
                            .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                    }

                    Color.clear
                        .frame(height: 1)
                        .id(bottomID)
                        .onAppear { isAtBottom = true }
                        .onDisappear { isAtBottom = false }
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.top, AppSpacing.md)
                .padding(.bottom, AppSpacing.lg)
                .responsiveContentWidth(.reading)
                .animation(AppAnimation.bouncy, value: messages.count)
                .animation(AppAnimation.bouncy, value: chat.isThinking)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .overlay(alignment: .bottom) {
                if !isAtBottom {
                    Button {
                        withAnimation(AppAnimation.standard) { proxy.scrollTo(bottomID, anchor: .bottom) }
                    } label: {
                        Image(systemName: "arrow.down")
                            .font(.system(size: Responsive.size(15), weight: .semibold))
                            .foregroundStyle(AppColor.textPrimary)
                            .frame(width: Responsive.size(36), height: Responsive.size(36))
                            .background(AppColor.background, in: Circle())
                            .overlay(Circle().strokeBorder(AppColor.separator, lineWidth: 1))
                            .appShadow(.card)
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.85))
                    .padding(.bottom, AppSpacing.sm)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                    .accessibilityLabel("chat.scroll_bottom".localized())
                }
            }
            .animation(AppAnimation.bouncy, value: isAtBottom)
            .onAppear { proxy.scrollTo(bottomID, anchor: .bottom) }
            .onChange(of: messages.count) { _, _ in
                withAnimation(AppAnimation.standard) { proxy.scrollTo(bottomID, anchor: .bottom) }
            }
            .onChange(of: chat.isThinking) { _, _ in
                withAnimation(AppAnimation.standard) { proxy.scrollTo(bottomID, anchor: .bottom) }
            }
            .onChange(of: chat.scrollRequest) { _, _ in
                guard isAtBottom else { return }
                proxy.scrollTo(bottomID, anchor: .bottom)
            }
            .onChange(of: chat.activeConversationID) { _, _ in
                proxy.scrollTo(bottomID, anchor: .bottom)
            }
        }
    }

    private let bottomID = "chat.bottom"
}

// MARK: - Thinking

/// A small Lumi in its thinking pose and a shimmering "Thinking" while it works on the answer.
struct ThinkingRow: View {

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            LumiCharacterView(mood: .thinking)
                .frame(width: Responsive.size(46), height: Responsive.size(46))
                .padding(.leading, -Responsive.size(6))
            Text("chat.thinking".localized())
                .font(AppFont.bodyMedium)
                .foregroundStyle(AppColor.textTertiary)
                .shimmer()
        }
        .padding(.vertical, AppSpacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Out of free messages

private struct LimitBanner: View {

    /// Today's free messages (resets tomorrow) rather than the lifetime free messages.
    var isDaily = false

    @Environment(AppRouter.self) private var router

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: "sparkles")
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textOnPremium)
                .frame(width: Responsive.size(36), height: Responsive.size(36))
                .background(AppColor.premiumGradient, in: Circle())
                .symbolEffect(.pulse, options: .repeating)
            VStack(alignment: .leading, spacing: 2) {
                Text((isDaily ? "chat.limit.daily_title" : "chat.limit.title").localized())
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textPrimary)
                Text((isDaily ? "chat.limit.daily_subtitle" : "chat.limit.subtitle").localized())
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Spacer(minLength: 0)
            Button("chat.limit.action".localized()) { router.present(.paywall) }
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.textOnPremium)
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.xs)
                .background(AppColor.premiumGradient, in: Capsule())
                .buttonStyle(PressableStyle())
        }
        .padding(AppSpacing.sm)
        .background(AppColor.premiumSoft, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
        .responsiveContentWidth(.reading)
    }
}
