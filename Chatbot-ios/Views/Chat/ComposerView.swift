//
//  ComposerView.swift
//  Lumi
//
//  The "Ask anything" box, in two rows: the growing text field on top, and
//  the tools underneath ("+", the dictation mic, and one round button that
//  opens voice mode while the box is empty and turns into "send" as soon as
//  there is text).
//
//  Image mode (the wand, the "+" sheet or a suggestion): the wand becomes an
//  "Image" chip, a style / shape bar slides in, the box glows, and sending
//  creates a picture in the chat (Premium).
//

import Localize_Swift
import SwiftUI
import UIKit

struct ComposerView: View {

    var focus: FocusState<Bool>.Binding

    @Environment(ChatController.self) private var chat
    @Environment(SpeechRecognizer.self) private var recognizer
    @Environment(AppRouter.self) private var router
    @Environment(AccountStore.self) private var account
    @Environment(\.haptics) private var haptics
    @Namespace private var imageSpace

    /// The text that was in the field when dictation started.
    @State private var dictationBase = ""
    @State private var dictationError: String?
    /// Which example is shown in the empty box of a new chat.
    @State private var hintIndex = 0

    private let hints = ["composer.ask", "composer.hint.event", "composer.hint.reminder", "composer.hint.agenda", "composer.hint.idea"]

    /// On a new chat, the empty box cycles through things to try.
    private var rotatesHints: Bool { chat.activeConversation == nil && !recognizer.isRecording && !isImageMode }

    private var isImageMode: Bool { chat.imageDraft != nil }

    private var hasText: Bool {
        !chat.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Something to send: text, or attachments that were read.
    private var canSend: Bool { hasText || !chat.readyAttachments.isEmpty }

    private let corner = Responsive.size(28)

    var body: some View {
        @Bindable var chat = chat

        VStack(spacing: AppSpacing.xs) {
            if let dictationError {
                Text(dictationError)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.danger)
                    .multilineTextAlignment(.center)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // Image mode's style and shape sit above the box, so the box keeps
            // its full room for writing.
            if isImageMode {
                ImageOptionsBar(draft: Binding(
                    get: { chat.imageDraft ?? ImageDraft() },
                    set: { chat.imageDraft = $0 }
                ))
                .transition(.asymmetric(insertion: AnyTransition(.blurReplace(.downUp)).combined(with: .move(edge: .bottom)),
                                        removal: .opacity.combined(with: .move(edge: .bottom))))
            }

            VStack(alignment: .leading, spacing: Responsive.size(6)) {
                if !chat.pendingAttachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: AppSpacing.xs) {
                            ForEach(chat.pendingAttachments) { item in
                                AttachmentChip(item: item) { chat.removeAttachment(item.id) }
                                    .transition(.scale(scale: 0.5, anchor: .leading).combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, Responsive.size(10))
                        .padding(.top, Responsive.size(10))
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                TextField("", text: $chat.draft, axis: .vertical)
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(isImageMode ? 2...8 : 1...8)
                    .focused(focus)
                    .overlay(alignment: .topLeading) {
                        if chat.draft.isEmpty {
                            Text(placeholder)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textTertiary)
                                .lineLimit(1)
                                .id(placeholder)
                                .transition(.push(from: .bottom))
                                .allowsHitTesting(false)
                        }
                    }
                    .clipped()
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.top, Responsive.size(isImageMode ? 16 : 14))

                HStack(spacing: AppSpacing.xxs) {
                    plusButton
                    imageToggle
                    Spacer(minLength: 0)
                    micButton
                    primaryButton
                }
                .padding(.horizontal, Responsive.size(8))
                .padding(.bottom, Responsive.size(8))
            }
            .background(AppColor.composer, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: recognizer.isRecording || focus.wrappedValue ? 1.5 : 1)
            }
            .auroraEdge(RoundedRectangle(cornerRadius: corner, style: .continuous), lineWidth: 1.5, isActive: isImageMode)
            .shadow(color: isImageMode ? AppColor.premium.opacity(0.22) : AppColor.shadow.opacity(focus.wrappedValue ? 0.12 : 0.06),
                    radius: focus.wrappedValue || isImageMode ? 20 : 12, y: focus.wrappedValue ? 4 : 2)
            .scaleEffect(focus.wrappedValue ? 1.0 : 0.995)
            .animation(AppAnimation.bouncy, value: focus.wrappedValue)
        }
        .padding(.horizontal, AppSpacing.sm)
        .padding(.top, AppSpacing.xxs)
        .padding(.bottom, AppSpacing.xs)
        .responsiveContentWidth(.reading)
        .animation(AppAnimation.snappy, value: hasText)
        .animation(AppAnimation.bouncy, value: chat.pendingAttachments)
        .animation(AppAnimation.snappy, value: recognizer.isRecording)
        .animation(AppAnimation.bouncy, value: chat.imageDraft)
        .animation(AppAnimation.standard, value: dictationError)
        .onChange(of: recognizer.transcript) { _, transcript in
            guard recognizer.isRecording else { return }
            chat.draft = dictationBase + transcript
        }
        .onDisappear {
            if recognizer.isRecording { recognizer.stop() }
        }
        .task(id: rotatesHints) {
            guard rotatesHints else {
                hintIndex = 0
                return
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3.2))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { hintIndex = (hintIndex + 1) % hints.count }
            }
        }
    }

    private var borderColor: Color {
        if recognizer.isRecording { return AppColor.danger.opacity(0.5) }
        return focus.wrappedValue ? AppColor.textPrimary.opacity(0.25) : AppColor.separator
    }

    private var placeholder: String {
        if recognizer.isRecording { return "composer.listening".localized() }
        if isImageMode { return "composer.image.placeholder".localized() }
        return (rotatesHints ? hints[hintIndex] : "composer.ask").localized()
    }

    // MARK: - Buttons

    private var plusButton: some View {
        Button {
            focus.wrappedValue = false
            router.present(.composerActions)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: Responsive.size(18), weight: .regular))
                .foregroundStyle(AppColor.textPrimary)
                .frame(width: Responsive.size(36), height: Responsive.size(36))
                .overlay(Circle().strokeBorder(AppColor.separator, lineWidth: 1))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.86))
        .accessibilityLabel("composer.more".localized())
    }

    /// The wand; in image mode it grows into an "Image ✕" chip.
    @ViewBuilder
    private var imageToggle: some View {
        if isImageMode {
            Button { chat.endImageMode() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: Responsive.size(13), weight: .semibold))
                    Text("composer.image.chip".localized())
                        .font(AppFont.footnoteMedium)
                    if !account.isPremium {
                        Image(systemName: "crown.fill")
                            .font(.system(size: Responsive.size(9), weight: .bold))
                    }
                    Image(systemName: "xmark")
                        .font(.system(size: Responsive.size(9), weight: .bold))
                        .opacity(0.7)
                }
                .foregroundStyle(AppColor.premium)
                .padding(.horizontal, Responsive.size(11))
                .frame(height: Responsive.size(36))
                .background {
                    Capsule()
                        .fill(AppColor.premiumSoft)
                        .matchedGeometryEffect(id: "imageToggle", in: imageSpace)
                }
            }
            .buttonStyle(PressableStyle(pressedScale: 0.9))
            .transition(.opacity)
            .accessibilityLabel("composer.image.end".localized())
        } else {
            Button { chat.startImageMode() } label: {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: Responsive.size(16), weight: .regular))
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(width: Responsive.size(36), height: Responsive.size(36))
                    .background {
                        Circle()
                            .strokeBorder(AppColor.separator, lineWidth: 1)
                            .matchedGeometryEffect(id: "imageToggle", in: imageSpace)
                    }
            }
            .buttonStyle(PressableStyle(pressedScale: 0.86))
            .transition(.opacity)
            .accessibilityLabel("composer.image.toggle".localized())
        }
    }

    private var micButton: some View {
        Button(action: toggleDictation) {
            ZStack {
                if recognizer.isRecording {
                    Circle()
                        .fill(AppColor.danger.opacity(0.16))
                        .scaleEffect(0.85 + recognizer.level * 0.6)
                        .animation(.easeOut(duration: 0.12), value: recognizer.level)
                }
                Image(systemName: recognizer.isRecording ? "mic.fill" : "mic")
                    .font(.system(size: Responsive.size(18), weight: .regular))
                    .foregroundStyle(recognizer.isRecording ? AppColor.danger : AppColor.textPrimary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: Responsive.size(38), height: Responsive.size(38))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.82))
        .accessibilityLabel((recognizer.isRecording ? "composer.stop_dictation" : "composer.dictate").localized())
    }

    /// Voice mode while empty, send while there is text, stop while dictating.
    private var primaryButton: some View {
        Button(action: primaryAction) {
            Image(systemName: primarySymbol)
                .font(.system(size: Responsive.size(15), weight: .bold))
                .foregroundStyle(sendsImage ? AppColor.textOnPremium : AppColor.textOnBrand)
                .frame(width: Responsive.size(36), height: Responsive.size(36))
                .background(sendsImage ? AnyShapeStyle(AppColor.premiumGradient) : AnyShapeStyle(AppColor.brand), in: Circle())
                .opacity((chat.isThinking && canSend) || chat.isReadingAttachments ? 0.3 : 1)
                .contentTransition(.symbolEffect(.replace.downUp))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.82, pressHaptic: nil))
        .disabled((chat.isThinking && canSend) || chat.isReadingAttachments)
        .accessibilityLabel((sendsImage ? "composer.image.send" : canSend ? "composer.send" : "space.voice").localized())
    }

    /// Sending will create a picture.
    private var sendsImage: Bool { isImageMode && hasText && chat.pendingAttachments.isEmpty && !recognizer.isRecording }

    private var primarySymbol: String {
        if recognizer.isRecording { return "stop.fill" }
        if sendsImage { return "wand.and.stars" }
        return canSend || chat.isReadingAttachments ? "arrow.up" : "waveform"
    }

    // MARK: - Actions

    private func primaryAction() {
        if recognizer.isRecording {
            recognizer.stop()
            haptics.play(.toggleOff)
            return
        }
        if canSend {
            chat.sendDraft()
        } else {
            focus.wrappedValue = false
            router.present(.voiceMode)
        }
    }

    private func toggleDictation() {
        if recognizer.isRecording {
            recognizer.stop()
            haptics.play(.toggleOff)
            return
        }
        let current = chat.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        dictationBase = current.isEmpty ? "" : current + " "
        Task {
            do {
                try await recognizer.start()
                dictationError = nil
                haptics.play(.toggleOn)
            } catch SpeechRecognizer.Failure.notAuthorized {
                showDictationError("speech.error.permission")
            } catch {
                showDictationError("speech.error.unavailable")
            }
        }
    }

    private func showDictationError(_ key: String) {
        haptics.play(.error)
        dictationError = key.localized()
        Task {
            try? await Task.sleep(for: .seconds(4))
            dictationError = nil
        }
    }
}

/// An attachment in the composer: preview or icon, name and state, with a
/// remove button. Shimmers while its text is being read.
struct AttachmentChip: View {

    let item: PendingAttachment
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            preview
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                Text(status)
                    .font(AppFont.caption)
                    .foregroundStyle(item.failure == nil ? AppColor.textSecondary : AppColor.danger)
                    .lineLimit(1)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: Responsive.size(140), alignment: .leading)
        }
        .padding(.leading, 6)
        .padding(.trailing, AppSpacing.md)
        .padding(.vertical, 6)
        .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
        .shimmer(isActive: item.isReading)
        .overlay(alignment: .topTrailing) {
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: Responsive.size(9), weight: .bold))
                    .foregroundStyle(AppColor.textOnBrand)
                    .frame(width: Responsive.size(20), height: Responsive.size(20))
                    .background(AppColor.brand, in: Circle())
            }
            .buttonStyle(PressableStyle(pressedScale: 0.8))
            .offset(x: 6, y: -6)
            .accessibilityLabel("common.delete".localized())
        }
        .padding(.top, 6)
        .padding(.trailing, 6)
    }

    @ViewBuilder
    private var preview: some View {
        if let data = item.thumbnail, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: Responsive.size(38), height: Responsive.size(38))
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
        } else {
            Image(systemName: item.kind == .pdf ? "doc.richtext.fill" : "doc.text.fill")
                .font(.system(size: Responsive.size(17)))
                .foregroundStyle(AppColor.textOnBrand)
                .frame(width: Responsive.size(38), height: Responsive.size(38))
                .background(item.kind == .pdf ? AppColor.danger : AppColor.chipBlue, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
        }
    }

    private var status: String {
        switch item.state {
        case .reading: "attachments.reading".localized()
        case let .ready(attachment, _): String(format: "attachments.ready".localized(), attachment.characterCount.formatted())
        case let .failed(message): message
        }
    }
}

/// Image mode's options, above the text: the shape (tap to switch) and the styles.
private struct ImageOptionsBar: View {

    @Binding var draft: ImageDraft

    @Environment(\.haptics) private var haptics
    @Namespace private var styleSpace

    var body: some View {
        // The shape stays pinned on the left; only the styles scroll.
        HStack(spacing: 6) {
            Button(action: nextShape) {
                HStack(spacing: 5) {
                    Image(systemName: draft.aspect.symbol)
                        .contentTransition(.symbolEffect(.replace))
                    Text(draft.aspect.titleKey.localized())
                        .contentTransition(.interpolate)
                        .fixedSize()
                }
                .font(AppFont.footnoteMedium)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppColor.composer, in: Capsule())
                .overlay(Capsule().strokeBorder(AppColor.separator, lineWidth: 1))
            }
            .buttonStyle(PressableStyle(pressedScale: 0.9, pressHaptic: nil))
            .accessibilityLabel("images.section.shape".localized())

            Rectangle()
                .fill(AppColor.separator)
                .frame(width: Responsive.size(1), height: Responsive.size(18))

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ImageStyle.allCases) { style in
                            let isSelected = style == draft.style
                            Button {
                                haptics.play(.selection)
                                withAnimation(AppAnimation.snappy) { draft.style = style }
                            } label: {
                                Text("\(style.emoji) " + style.titleKey.localized())
                                    .font(AppFont.footnoteMedium)
                                    .foregroundStyle(isSelected ? AppColor.textOnPremium : AppColor.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background {
                                        ZStack {
                                            Capsule().fill(AppColor.surfaceRaised)
                                            if isSelected {
                                                Capsule()
                                                    .fill(AppColor.premiumGradient)
                                                    .matchedGeometryEffect(id: "style", in: styleSpace)
                                            }
                                        }
                                    }
                            }
                            .buttonStyle(PressableStyle(pressedScale: 0.9, pressHaptic: nil))
                            .id(style)
                        }
                    }
                    .padding(.vertical, 2)
                    .padding(.trailing, Responsive.size(4))
                }
                .mask {
                    // Styles fade out softly at both ends instead of being cut.
                    LinearGradient(stops: [.init(color: Color.clear, location: 0), .init(color: AppColor.textPrimary, location: 0.04),
                                           .init(color: AppColor.textPrimary, location: 0.92), .init(color: Color.clear, location: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                }
                // The chosen style is always in view (e.g. "Use again" with Watercolor).
                .onAppear { proxy.scrollTo(draft.style, anchor: .center) }
                .onChange(of: draft.style) { _, style in
                    withAnimation(AppAnimation.snappy) { proxy.scrollTo(style, anchor: .center) }
                }
            }
        }
        .padding(.leading, Responsive.size(4))
    }

    private func nextShape() {
        haptics.play(.selection)
        let all = ImageAspect.allCases
        let next = all[((all.firstIndex(of: draft.aspect) ?? 0) + 1) % all.count]
        withAnimation(AppAnimation.snappy) { draft.aspect = next }
    }
}
