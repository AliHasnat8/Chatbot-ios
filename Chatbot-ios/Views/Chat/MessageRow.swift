//
//  MessageRow.swift
//  Lumi
//
//  One message. The user's sit on the right in a grey bubble; Lumi's are
//  plain full-width text (Markdown) with copy / read aloud / share / try again
//  underneath. A fresh answer types itself out with a pulsing dot at its end.
//

import Localize_Swift
import SwiftUI
import UIKit

struct MessageRow: View {

    let message: ChatMessage
    let conversationID: UUID
    let isLastReply: Bool
    let isFresh: Bool

    @Environment(ChatController.self) private var chat
    @Environment(AccountStore.self) private var account
    @Environment(SpeechSynthesizer.self) private var speech
    @Environment(ToastCenter.self) private var toasts
    @Environment(AppRouter.self) private var router
    @Environment(\.haptics) private var haptics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Characters shown while revealing; nil shows everything.
    @State private var revealed: Int?
    @State private var copied = false
    /// A date mentioned in Lumi's answer, offered as "Add to calendar".
    @State private var mentionedDate: Date?

    var body: some View {
        Group {
            if message.role == .user {
                userMessage
            } else {
                assistantMessage
            }
        }
        .onAppear {
            startRevealIfNeeded()
            if message.role == .assistant, message.action == nil { mentionedDate = DateFinder.firstDate(in: message.text) }
        }
    }

    // MARK: - User

    private var userMessage: some View {
        HStack {
            Spacer(minLength: Responsive.size(60))
            VStack(alignment: .trailing, spacing: 6) {
                ForEach(message.attachments) { attachment in
                    SentAttachmentView(attachment: attachment)
                }
                if !message.text.isEmpty {
                    Text(message.text)
                        .font(AppFont.chat)
                        .foregroundStyle(AppColor.textPrimary)
                        .textSelection(.enabled)
                        .padding(.horizontal, AppSpacing.md)
                        .padding(.vertical, AppSpacing.sm - 1)
                        .background(AppColor.bubbleUser, in: RoundedRectangle(cornerRadius: AppRadius.bubble, style: .continuous))
                        .opacity(message.status == .failed ? 0.6 : 1)
                        .contextMenu { userMenu }
                        .frame(maxWidth: Responsive.isPad ? 640 : .infinity, alignment: .trailing)
                }

                if message.status == .failed {
                    failureNote
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private var failureNote: some View {
        VStack(alignment: .trailing, spacing: 6) {
            Label(message.errorText ?? "error.generic".localized(), systemImage: "exclamationmark.circle.fill")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.danger)
                .multilineTextAlignment(.trailing)
            HStack(spacing: AppSpacing.xs) {
                let showsUpgrade = message.needsPremium && !account.isPremium
                if showsUpgrade {
                    pill("chat.limit.action", systemImage: "sparkles", style: .premium) { router.present(.paywall) }
                }
                pill("chat.retry", systemImage: "arrow.clockwise", style: showsUpgrade ? .quiet : .strong) {
                    chat.retry(message.id, in: conversationID)
                }
            }
        }
    }

    @ViewBuilder
    private var userMenu: some View {
        Button { copy(message.text) } label: { Label("common.copy".localized(), systemImage: "doc.on.doc") }
        Button { chat.edit(message.text) } label: { Label("chat.edit".localized(), systemImage: "pencil") }
        ShareLink(item: message.text) { Label("common.share".localized(), systemImage: "square.and.arrow.up") }
        Divider()
        Button(role: .destructive) { chat.deleteMessage(message.id, in: conversationID) } label: {
            Label("common.delete".localized(), systemImage: "trash")
        }
    }

    // MARK: - Lumi

    @ViewBuilder
    private var assistantMessage: some View {
        if message.isReported == true {
            Label("report.hidden.answer".localized(), systemImage: "flag.fill")
                .font(AppFont.subheadline)
                .foregroundStyle(AppColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.blurReplace)
        } else {
            answer
        }
    }

    private var answer: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            MarkdownText(markdown: displayedText)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fadingTail(isActive: revealed != nil)
                .contextMenu { assistantMenu }

            if let imageID = message.imageID {
                ChatImageView(imageID: imageID)
                    .transition(.scale(scale: 0.85, anchor: .topLeading).combined(with: .opacity))
            } else if let action = message.action {
                if revealed == nil {
                    ActionCardView(action: action, messageID: message.id, conversationID: conversationID)
                        .frame(maxWidth: Responsive.size(400), alignment: .leading)
                        .transition(.asymmetric(insertion: .scale(scale: 0.85, anchor: .topLeading).combined(with: .opacity), removal: .opacity))
                }
            } else if revealed == nil, message.isSafetyBlocked != true {
                actions
            }
        }
    }

    private func report() {
        router.present(.report(.answer(messageID: message.id, conversationID: conversationID)))
    }

    private var actions: some View {
        HStack(spacing: AppSpacing.xxs) {
            actionButton(copied ? "checkmark" : "doc.on.doc", key: "common.copy", index: 0) {
                copy(message.text)
                withAnimation(AppAnimation.snappy) { copied = true }
                Task {
                    try? await Task.sleep(for: .seconds(1.6))
                    withAnimation(AppAnimation.snappy) { copied = false }
                }
            }
            actionButton(speech.speakingID == message.id ? "stop.circle" : "speaker.wave.2", key: "chat.read_aloud", index: 1) {
                speech.speak(message.text, id: message.id)
            }
            .symbolEffect(.variableColor.iterative, options: .repeating, isActive: speech.speakingID == message.id)

            ShareLink(item: message.text) { actionIcon("square.and.arrow.up") }
                .accessibilityLabel("common.share".localized())
                .entrance(.fade, delay: 0.12)

            if isLastReply {
                actionButton("arrow.clockwise", key: "chat.regenerate", index: 3) {
                    chat.regenerate(in: conversationID)
                }
                .disabled(chat.isPending(conversationID))
            }

            actionButton("flag", key: "report.action", index: 4) { report() }

            if mentionedDate != nil {
                Button { addToCalendar() } label: {
                    Label("chat.add_to_calendar".localized(), systemImage: "calendar.badge.plus")
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 6)
                        .background(AppColor.surfaceRaised, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.92))
                .padding(.leading, AppSpacing.xxs)
                .entrance(.pop(from: 0.6), delay: 0.2)
            }
        }
        .padding(.leading, -AppSpacing.xs)
        .transition(.opacity)
    }

    @ViewBuilder
    private var assistantMenu: some View {
        Button { copy(message.text) } label: { Label("common.copy".localized(), systemImage: "doc.on.doc") }
        Button { speech.speak(message.text, id: message.id) } label: {
            Label("chat.read_aloud".localized(), systemImage: "speaker.wave.2")
        }
        ShareLink(item: message.text) { Label("common.share".localized(), systemImage: "square.and.arrow.up") }
        if isLastReply {
            Button { chat.regenerate(in: conversationID) } label: {
                Label("chat.regenerate".localized(), systemImage: "arrow.clockwise")
            }
        }
        Button { addToCalendar() } label: {
            Label("chat.add_to_calendar".localized(), systemImage: "calendar.badge.plus")
        }
        Button {
            router.present(.addReminder(ReminderDraft(title: suggestedTitle, due: mentionedDate)))
        } label: {
            Label("chat.remind_me".localized(), systemImage: "checklist")
        }
        if message.isSafetyBlocked != true {
            Button { report() } label: { Label("report.action".localized(), systemImage: "flag") }
        }
        Divider()
        Button(role: .destructive) { chat.deleteMessage(message.id, in: conversationID) } label: {
            Label("common.delete".localized(), systemImage: "trash")
        }
    }

    // MARK: - Pieces

    private func actionButton(_ symbol: String, key: String, index: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) { actionIcon(symbol) }
            .buttonStyle(PressableStyle(pressedScale: 0.8, pressHaptic: .light))
            .accessibilityLabel(key.localized())
            .entrance(.fade, delay: Double(index) * 0.04)
    }

    private func actionIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: Responsive.size(15), weight: .regular))
            .foregroundStyle(AppColor.textSecondary)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: Responsive.size(34), height: Responsive.size(32))
            .contentShape(Rectangle())
    }

    private enum PillStyle { case strong, quiet, premium }

    private func pill(_ key: String, systemImage: String, style: PillStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(key.localized(), systemImage: systemImage)
                .font(AppFont.footnoteMedium)
                .foregroundStyle(style == .quiet ? AppColor.textPrimary : (style == .premium ? AppColor.textOnPremium : AppColor.textOnBrand))
                .padding(.horizontal, AppSpacing.sm)
                .padding(.vertical, 6)
                .background {
                    switch style {
                    case .strong: Capsule().fill(AppColor.brand)
                    case .quiet: Capsule().fill(AppColor.surfaceRaised)
                    case .premium: Capsule().fill(AppColor.premiumGradient)
                    }
                }
        }
        .buttonStyle(PressableStyle())
    }

    /// A short title for an event or reminder made from this answer.
    private var suggestedTitle: String {
        if let title = chat.activeConversation?.title, !title.isEmpty { return title }
        let firstLine = SpeechSynthesizer.plainText(fromMarkdown: message.text)
            .components(separatedBy: "\n").first ?? ""
        return Conversation.title(from: firstLine)
    }

    private func addToCalendar() {
        let notes = SpeechSynthesizer.plainText(fromMarkdown: message.text)
        router.present(.addEvent(EventDraft(title: suggestedTitle, start: mentionedDate, notes: String(notes.prefix(1_500)))))
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
        haptics.play(.success)
        toasts.show("toast.copied", symbol: "doc.on.doc.fill")
    }

    // MARK: - Reveal

    private var displayedText: String {
        guard let revealed else { return message.text }
        // The pulsing "cursor" dot at the end while the answer types out.
        return String(message.text.prefix(revealed)) + " ●"
    }

    private func startRevealIfNeeded() {
        guard isFresh, message.role == .assistant, !reduceMotion else { return }
        chat.didStartRevealing(message.id)
        let total = message.text.count
        guard total > 0 else { return }
        revealed = 0
        Task {
            let tick = 0.025
            let ticks = max(12, min(70, total / 5))
            let step = max(1, Int((Double(total) / Double(ticks)).rounded(.up)))
            var shown = 0
            while shown < total {
                try? await Task.sleep(for: .seconds(tick))
                shown = min(total, shown + step)
                revealed = shown
                if shown % (step * 4) == 0 { chat.revealProgressed() }
            }
            withAnimation(AppAnimation.standard) { revealed = nil }
            chat.revealProgressed()
        }
    }
}

/// A chat bubble with one tighter corner on the speaker's side.
struct BubbleShape: Shape {

    let isUser: Bool

    func path(in rect: CGRect) -> Path {
        let big = min(AppRadius.bubble, rect.height / 2)
        let small: CGFloat = 8
        let corners = isUser
            ? RectangleCornerRadii(topLeading: big, bottomLeading: big, bottomTrailing: small, topTrailing: big)
            : RectangleCornerRadii(topLeading: big, bottomLeading: small, bottomTrailing: big, topTrailing: big)
        return UnevenRoundedRectangle(cornerRadii: corners, style: .continuous).path(in: rect)
    }
}

/// An attachment in a sent message: preview or icon, name and how much text was read.
struct SentAttachmentView: View {

    let attachment: MessageAttachment

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            if let data = attachment.thumbnail, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: Responsive.size(44), height: Responsive.size(44))
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
            } else {
                Image(systemName: attachment.symbol)
                    .font(.system(size: Responsive.size(18)))
                    .foregroundStyle(AppColor.textOnBrand)
                    .frame(width: Responsive.size(44), height: Responsive.size(44))
                    .background(attachment.kind == .pdf ? AppColor.danger : AppColor.chipBlue, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(attachment.name)
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                Text(String(format: "attachments.ready".localized(), attachment.characterCount.formatted()))
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .frame(maxWidth: Responsive.size(180), alignment: .leading)
        }
        .padding(AppSpacing.xs)
        .padding(.trailing, AppSpacing.xs)
        .background(AppColor.background, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous).strokeBorder(AppColor.separator, lineWidth: 1))
    }
}

/// A created image inside the chat: it develops from a blur with a light
/// sweep, keeps its own shape, and has Save / Share / Use again / Open
/// underneath. Tap for full screen; long-press for the same actions.
struct ChatImageView: View {

    let imageID: UUID

    @Environment(ImageStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(ChatController.self) private var chat
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var swept = false

    var body: some View {
        let picture = store.picture(for: imageID)
        let meta = store.image(id: imageID)
        // Shown in its own shape (square, portrait or landscape), within sensible bounds.
        let ratio = picture.map { min(max($0.size.width / max($0.size.height, 1), 0.6), 1.6) } ?? 1
        let width = Responsive.size(ratio < 1 ? 230 : 270)
        let shape = RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous)

        if meta == nil {
            Label("images.removed".localized(), systemImage: "photo.badge.exclamationmark")
                .font(AppFont.subheadline)
                .foregroundStyle(AppColor.textTertiary)
        } else {
            card(picture: picture, meta: meta, width: width, ratio: ratio, shape: shape)
        }
    }

    @ViewBuilder
    private func card(picture: UIImage?, meta: GeneratedImage?, width: CGFloat, ratio: CGFloat,
                      shape: RoundedRectangle) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Button { router.present(.imageViewer(id: imageID)) } label: {
                ZStack {
                    if let picture {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFill()
                    } else {
                        AppColor.surfaceRaised
                    }
                }
                .frame(width: width, height: width / ratio)
                .overlay {
                    // One soft light sweep as the picture arrives.
                    LinearGradient(colors: [Color.clear, AppColor.shine.opacity(0.55), Color.clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: width * 0.45)
                        .rotationEffect(.degrees(18))
                        .offset(x: swept ? width * 1.1 : -width * 1.1)
                        .opacity(reduceMotion ? 0 : 1)
                        .allowsHitTesting(false)
                }
                .clipShape(shape)
                .appShadow(.card)
                .scaleEffect(shown ? 1 : 0.9)
                .opacity(shown ? 1 : 0)
                .blur(radius: shown ? 0 : 12)
            }
            .buttonStyle(PressableStyle(pressedScale: 0.97))
            .contextMenu { menu(picture: picture, meta: meta) }

            if let picture, let meta {
                HStack(spacing: AppSpacing.md) {
                    iconButton("square.and.arrow.down", key: "images.save") { save(picture) }
                    ShareLink(item: Image(uiImage: picture), preview: SharePreview(meta.prompt, image: Image(uiImage: picture))) {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: Responsive.size(30), height: Responsive.size(30))
                    }
                    .accessibilityLabel("common.share".localized())
                    iconButton("arrow.triangle.2.circlepath", key: "images.again") {
                        chat.startImageMode(prompt: meta.prompt, style: meta.style, aspect: meta.aspect)
                    }
                    iconButton("arrow.up.left.and.arrow.down.right", key: "images.open") {
                        router.present(.imageViewer(id: imageID))
                    }
                    iconButton("flag", key: "report.action") {
                        router.present(.report(.image(id: imageID)))
                    }
                }
                .font(.system(size: Responsive.size(15), weight: .regular))
                .foregroundStyle(AppColor.textSecondary)
                .padding(.leading, 2)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 6)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) { shown = true }
            guard !reduceMotion, !swept else { return }
            withAnimation(.easeInOut(duration: 1.1).delay(0.3)) { swept = true }
        }
    }

    @ViewBuilder
    private func menu(picture: UIImage?, meta: GeneratedImage?) -> some View {
        if let picture {
            Button { save(picture) } label: { Label("images.save".localized(), systemImage: "square.and.arrow.down") }
            if let meta {
                ShareLink(item: Image(uiImage: picture), preview: SharePreview(meta.prompt, image: Image(uiImage: picture))) {
                    Label("common.share".localized(), systemImage: "square.and.arrow.up")
                }
                Button { chat.startImageMode(prompt: meta.prompt, style: meta.style, aspect: meta.aspect) } label: {
                    Label("images.again".localized(), systemImage: "arrow.triangle.2.circlepath")
                }
            }
            Button { router.present(.report(.image(id: imageID))) } label: {
                Label("report.action".localized(), systemImage: "flag")
            }
        }
    }

    private func iconButton(_ symbol: String, key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: Responsive.size(30), height: Responsive.size(30))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.8))
        .accessibilityLabel(key.localized())
    }

    private func save(_ picture: UIImage) {
        UIImageWriteToSavedPhotosAlbum(picture, nil, nil, nil)
        haptics.play(.success)
        toasts.show("toast.image_saved", symbol: "photo.badge.checkmark")
    }
}
