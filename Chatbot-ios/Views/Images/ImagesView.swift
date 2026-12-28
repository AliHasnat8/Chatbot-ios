//
//  ImagesView.swift
//  Lumi
//
//  "Images": describe a picture (or let "Surprise me" type one in), pick a
//  style card and a shape, and Lumi creates it (Premium). New images arrive
//  in a gallery under a glowing "creating" tile; tap one to view, long-press
//  to share, save, reuse or delete. Free users see everything, with a
//  Premium lock on the Create button.
//

import Localize_Swift
import SwiftUI
import UIKit

struct ImagesView: View {

    @Environment(ImageService.self) private var service
    @Environment(ImageStore.self) private var store
    @Environment(AccountStore.self) private var account
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var prompt = ""
    @State private var style: ImageStyle = .auto
    @State private var aspect: ImageAspect = .square
    @State private var problem: String?
    @State private var typing: Task<Void, Never>?
    @State private var surpriseTurns = 0.0
    @FocusState private var focused: Bool
    @Namespace private var aspectSpace

    private let ideas = (1...8).map { "images.idea.\($0)" }

    private var hasPrompt: Bool { !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                HStack(spacing: AppSpacing.xs) {
                    Text("space.images".localized())
                        .font(AppFont.title2)
                        .foregroundStyle(AppColor.textPrimary)
                    if !account.isPremium {
                        PremiumBadge(compact: true)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            } trailing: {
                EmptyView()
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.lg) {
                        if !account.isPremium {
                            premiumBanner
                                .entrance(.slideUp(distance: 12))
                        }

                        promptBox
                            .id("top")
                            .entrance(.slideUp(distance: 14), delay: 0.05)

                        stylePicker
                            .entrance(.slideUp(distance: 14), delay: 0.1)

                        shapePicker
                            .entrance(.slideUp(distance: 14), delay: 0.15)

                        createButton
                            .entrance(.slideUp(distance: 14), delay: 0.2)

                        if let problem {
                            Label(problem, systemImage: "exclamationmark.circle.fill")
                                .font(AppFont.footnote)
                                .foregroundStyle(AppColor.danger)
                                .padding(.horizontal, AppSpacing.md)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        gallery(proxy)
                            .id("gallery")
                    }
                    .padding(.bottom, AppSpacing.xxl)
                    .responsiveContentWidth()
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                #if DEBUG
                .onReceive(NotificationCenter.default.publisher(for: .lumiDemoStep)) { note in
                    switch note.object as? String {
                    case "images.gallery": withAnimation(.easeInOut(duration: 1.2)) { proxy.scrollTo("gallery", anchor: .top) }
                    case "images.top": withAnimation(.easeInOut(duration: 1)) { proxy.scrollTo("top", anchor: .top) }
                    case "images.surprise": surprise()
                    default: break
                    }
                }
                #endif
            }
        }
        .animation(AppAnimation.bouncy, value: problem)
        .animation(AppAnimation.bouncy, value: service.inProgress.map(\.id))
        .animation(AppAnimation.bouncy, value: store.images.map(\.id))
        .onReceive(NotificationCenter.default.publisher(for: .lumiImagePromptPrefill)) { note in
            if let text = note.object as? String {
                typeIn(text)
                focused = true
            }
        }
        .onDisappear { typing?.cancel() }
    }

    // MARK: - Premium

    private var premiumBanner: some View {
        Button { router.present(.paywall) } label: {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "wand.and.stars")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textOnPremium)
                    .frame(width: Responsive.size(38), height: Responsive.size(38))
                    .background(AppColor.premiumGradient, in: Circle())
                    .symbolEffect(.pulse, options: .repeating)
                VStack(alignment: .leading, spacing: 2) {
                    Text("images.premium.title".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("images.premium.subtitle".localized())
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(AppSpacing.sm)
            .background(AppColor.premiumSoft, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            .shimmer()
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
        .padding(.horizontal, AppSpacing.md)
    }

    // MARK: - Prompt

    private var promptBox: some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
        return VStack(alignment: .leading, spacing: AppSpacing.sm) {
            TextField("", text: $prompt, prompt: Text("images.placeholder".localized()).foregroundStyle(AppColor.textTertiary), axis: .vertical)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(3...6)
                .focused($focused)
                .onChange(of: prompt) { _, value in
                    if value.count > ImageService.maxPromptLength { prompt = String(value.prefix(ImageService.maxPromptLength)) }
                }

            HStack(spacing: AppSpacing.xs) {
                if hasPrompt {
                    Text("\(prompt.count)/\(ImageService.maxPromptLength)")
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textTertiary)
                        .contentTransition(.numericText())
                        .transition(.opacity)
                    Button {
                        typing?.cancel()
                        withAnimation(AppAnimation.snappy) { prompt = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(AppFont.subheadline)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.8))
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("common.clear".localized())
                }
                Spacer(minLength: 0)
                Button(action: surprise) {
                    HStack(spacing: 5) {
                        Image(systemName: "die.face.5")
                            .rotationEffect(.degrees(surpriseTurns))
                        Text("images.surprise".localized())
                    }
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.premium)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, 6)
                    .background(AppColor.premiumSoft, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.92))
            }
        }
        .padding(AppSpacing.md)
        .background(AppColor.composer, in: shape)
        .overlay(shape.strokeBorder(AppColor.separator, lineWidth: 1))
        .auroraEdge(shape, lineWidth: 1.5, isActive: focused || hasPrompt)
        .shadow(color: AppColor.premium.opacity(focused ? 0.18 : 0), radius: 18, y: 4)
        .animation(AppAnimation.standard, value: focused)
        .animation(AppAnimation.snappy, value: hasPrompt)
        .padding(.horizontal, AppSpacing.md)
    }

    // MARK: - Style

    private var stylePicker: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            sectionTitle("images.section.style")
            if Responsive.isPad {
                // iPad: every style in view, spread evenly across the width.
                HStack(spacing: AppSpacing.xs) {
                    ForEach(ImageStyle.allCases) { item in
                        StyleCard(style: item, isSelected: item == style) {
                            haptics.play(.selection)
                            withAnimation(AppAnimation.bouncy) { style = item }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, 6)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.xs) {
                        ForEach(ImageStyle.allCases) { item in
                            StyleCard(style: item, isSelected: item == style) {
                                haptics.play(.selection)
                                withAnimation(AppAnimation.bouncy) { style = item }
                            }
                        }
                    }
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.vertical, 6)
                }
            }
        }
    }

    // MARK: - Shape

    private var shapePicker: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            sectionTitle("images.section.shape")
            HStack(spacing: 4) {
                ForEach(ImageAspect.allCases) { item in
                    let isSelected = item == aspect
                    Button {
                        haptics.play(.selection)
                        withAnimation(AppAnimation.bouncy) { aspect = item }
                    } label: {
                        HStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(lineWidth: 1.6)
                                .frame(width: item.ratio >= 1 ? 17 : 17 * item.ratio,
                                       height: item.ratio >= 1 ? 17 / item.ratio : 17)
                            Text(item.titleKey.localized())
                                .font(AppFont.footnoteMedium)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .foregroundStyle(isSelected ? AppColor.textPrimary : AppColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(AppColor.surface)
                                    .shadow(color: AppColor.shadow.opacity(0.12), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "aspect", in: aspectSpace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.94, pressHaptic: nil))
                }
            }
            .padding(4)
            .background(AppColor.surfaceRaised, in: Capsule())
            .padding(.horizontal, AppSpacing.md)
        }
    }

    // MARK: - Create

    private var createButton: some View {
        VStack(spacing: AppSpacing.xs) {
            Button(action: create) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: account.isPremium ? "wand.and.stars" : "lock.fill")
                        .symbolEffect(.bounce, value: service.isGenerating)
                    Text((account.isPremium ? "images.create" : "images.create_premium").localized())
                }
                .font(AppFont.button)
                .foregroundStyle(AppColor.textOnPremium)
                .frame(maxWidth: .infinity)
                .frame(height: AppControlSize.primaryButtonHeight)
                .background(AppColor.premiumGradient, in: Capsule())
                .shimmer(isActive: hasPrompt)
                .opacity(service.isGenerating ? 0.6 : 1)
            }
            .buttonStyle(PressableStyle(pressedScale: 0.97))
            .auroraEdge(Capsule(), isActive: account.isPremium && hasPrompt && !service.isGenerating)
            .background {
                Capsule()
                    .fill(AppColor.premium.opacity(hasPrompt ? 0.3 : 0))
                    .blur(radius: 16)
                    .phaseAnimator(reduceMotion ? [1.0] : [0.9, 1.06]) { content, scale in
                        content.scaleEffect(scale)
                    } animation: { _ in .easeInOut(duration: 1.3) }
            }
            .disabled(service.isGenerating)
            .animation(AppAnimation.standard, value: hasPrompt)

            if account.isPremium, let left = service.imagesLeftToday {
                Text(String(format: "images.left_today".localized(), left))
                    .font(AppFont.caption)
                    .foregroundStyle(left == 0 ? AppColor.danger : AppColor.textSecondary)
                    .contentTransition(.numericText())
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, AppSpacing.md)
    }

    // MARK: - Gallery

    @ViewBuilder
    private func gallery(_ proxy: ScrollViewProxy) -> some View {
        let columns = Responsive.gridColumns(phone: 2, pad: 4, spacing: AppSpacing.xs)
        if store.images.isEmpty && service.inProgress.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                sectionTitle("images.inspiration")
                LazyVGrid(columns: columns, spacing: AppSpacing.xs) {
                    ForEach(Array(ideas.enumerated()), id: \.offset) { index, key in
                        IdeaCard(text: key.localized(), index: index) {
                            haptics.play(.selection)
                            typeIn(key.localized())
                            withAnimation(AppAnimation.standard) { proxy.scrollTo("top", anchor: .top) }
                        }
                        .entrance(.pop(from: 0.85), index: index + 3, step: 0.04)
                    }
                }
                .padding(.horizontal, AppSpacing.md)
            }
            .transition(.blurReplace)
        } else {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                HStack(spacing: AppSpacing.xs) {
                    Text("images.gallery".localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("\(store.images.count)")
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(AppColor.surfaceRaised, in: Capsule())
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, AppSpacing.md)

                LazyVGrid(columns: columns, spacing: AppSpacing.xs) {
                    ForEach(service.inProgress) { item in
                        CreatingTile(aspect: item.aspect)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                    ForEach(Array(store.images.enumerated()), id: \.element.id) { index, item in
                        Button { router.present(.imageViewer(id: item.id)) } label: {
                            GalleryTile(image: item)
                        }
                        .buttonStyle(PressableStyle(pressedScale: 0.96))
                        .contextMenu { tileMenu(item, proxy: proxy) }
                        .entrance(.pop(from: 0.85), index: index, step: 0.04)
                        .scrollFade()
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, AppSpacing.md)
            }
            .transition(.blurReplace)
        }
    }

    @ViewBuilder
    private func tileMenu(_ item: GeneratedImage, proxy: ScrollViewProxy) -> some View {
        if let picture = store.picture(for: item.id) {
            ShareLink(item: Image(uiImage: picture), preview: SharePreview(item.prompt, image: Image(uiImage: picture))) {
                Label("common.share".localized(), systemImage: "square.and.arrow.up")
            }
            Button { save(picture) } label: {
                Label("images.save".localized(), systemImage: "square.and.arrow.down")
            }
        }
        Button {
            withAnimation(AppAnimation.bouncy) {
                style = item.style
                aspect = item.aspect
            }
            typeIn(item.prompt)
            withAnimation(AppAnimation.standard) { proxy.scrollTo("top", anchor: .top) }
        } label: {
            Label("images.again".localized(), systemImage: "arrow.triangle.2.circlepath")
        }
        Button { router.present(.report(.image(id: item.id))) } label: {
            Label("report.action".localized(), systemImage: "flag")
        }
        Button(role: .destructive) {
            withAnimation(AppAnimation.bouncy) { store.delete(item.id) }
            toasts.show("toast.image_deleted", symbol: "trash.fill", style: .info)
        } label: {
            Label("common.delete".localized(), systemImage: "trash")
        }
    }

    private func sectionTitle(_ key: String) -> some View {
        Text(key.localized())
            .font(AppFont.headline)
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, AppSpacing.md)
    }

    // MARK: - Actions

    /// Types a description into the box, letter by letter.
    private func typeIn(_ text: String) {
        typing?.cancel()
        guard !reduceMotion else {
            prompt = text
            return
        }
        typing = Task {
            prompt = ""
            for character in text {
                guard !Task.isCancelled else { return }
                prompt.append(character)
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func surprise() {
        haptics.play(.selection)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { surpriseTurns += 360 }
        let current = prompt
        let choices = ideas.map { $0.localized() }.filter { $0 != current }
        guard let pick = choices.randomElement() else { return }
        if let random = ImageStyle.allCases.randomElement() {
            withAnimation(AppAnimation.bouncy) { style = random }
        }
        typeIn(pick)
    }

    private func save(_ picture: UIImage) {
        UIImageWriteToSavedPhotosAlbum(picture, nil, nil, nil)
        haptics.play(.success)
        toasts.show("toast.image_saved", symbol: "photo.badge.checkmark")
    }

    private func create() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        // The content filter runs for everyone (inside `generate`), before the Premium check.
        guard account.isPremium || !text.isEmpty else {
            router.present(.paywall)
            return
        }
        guard !text.isEmpty else {
            haptics.play(.rejected)
            focused = true
            return
        }
        typing?.cancel()
        focused = false
        problem = nil
        Task {
            do {
                try await service.generate(prompt: text, style: style, aspect: aspect)
                prompt = ""
                toasts.show("toast.image_created", symbol: "photo.fill")
            } catch let failure as ImageService.Failure {
                if failure == .premiumRequired { router.present(.paywall) }
                problem = failure.message
            } catch {
                problem = "error.generic".localized()
            }
        }
    }
}

// MARK: - Style card

extension ImageStyle {
    /// The colour behind a style's emoji.
    var tint: Color {
        switch self {
        case .auto: AppColor.premium
        case .photo: AppColor.chipBlue
        case .illustration: AppColor.chipOrange
        case .threeD: AppColor.orbMid
        case .anime: AppColor.accentPink
        case .watercolor: AppColor.accentMint
        case .sketch: AppColor.chipGreen
        }
    }
}

/// A style to pick: a big emoji on its colour, the name underneath. The chosen
/// one glows, grows a little and its emoji hops.
private struct StyleCard: View {

    let style: ImageStyle
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
        Button(action: action) {
            VStack(spacing: 6) {
                Text(style.emoji)
                    .font(.system(size: Responsive.size(28)))
                    .keyframeAnimator(initialValue: 0.0, trigger: isSelected) { content, hop in
                        content.offset(y: hop).scaleEffect(1 - hop / 60)
                    } keyframes: { _ in
                        SpringKeyframe(isSelected ? -9 : 0, duration: 0.18)
                        SpringKeyframe(0, duration: 0.3)
                    }
                    .frame(width: Responsive.size(62), height: Responsive.size(54))
                    .background(style.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                Text(style.titleKey.localized())
                    .font(AppFont.caption)
                    .foregroundStyle(isSelected ? AppColor.textPrimary : AppColor.textSecondary)
                    .lineLimit(1)
            }
            .padding(6)
            .background(isSelected ? AppColor.premiumSoft : Color.clear, in: shape)
            .auroraEdge(shape, lineWidth: 1.5, isActive: isSelected)
            .scaleEffect(isSelected ? 1.04 : 1)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.92, pressHaptic: nil))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// An example description; tapping types it into the box.
private struct IdeaCard: View {

    let text: String
    let index: Int
    let action: () -> Void

    private var tint: Color { ImageStyle.allCases[index % ImageStyle.allCases.count].tint }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Image(systemName: "sparkles")
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textOnPremium)
                    .frame(width: Responsive.size(28), height: Responsive.size(28))
                    .background(tint, in: Circle())
                Text(text)
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
            }
            .padding(AppSpacing.sm)
            .frame(height: Responsive.size(118))
            .background {
                RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(0.14), tint.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous).strokeBorder(tint.opacity(0.18), lineWidth: 1))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.96))
    }
}

// MARK: - Tiles

/// A created image in the gallery: a square cell the picture fills, which
/// sharpens into view.
private struct GalleryTile: View {

    let image: GeneratedImage

    @Environment(ImageStore.self) private var store
    @State private var sharp = false

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let picture = store.picture(for: image.id) {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFill()
                } else {
                    AppColor.surfaceRaised
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            .blur(radius: sharp ? 0 : 14)
            .saturation(sharp ? 1 : 0.3)
            .onAppear { withAnimation(.easeOut(duration: 0.8)) { sharp = true } }
            .overlay(alignment: .bottomLeading) {
                Text(image.style.emoji)
                    .font(.system(size: Responsive.size(14)))
                    .padding(6)
                    .background(.ultraThinMaterial, in: Circle())
                    .padding(AppSpacing.xs)
            }
    }
}

/// The placeholder while an image is being created: flowing aurora colours,
/// drifting sparkles, a wand in frosted glass, changing words with a seconds
/// counter, and a light running along the bottom. The edge glows.
struct CreatingTile: View {

    var aspect: ImageAspect = .square
    /// Gallery cells are square; in chat the tile takes the picture's shape.
    var keepsSquare = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var startedAt = Date.now

    private let steps = ["images.creating.1", "images.creating.2", "images.creating.3"]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
        Color.clear
            .aspectRatio(keepsSquare ? 1 : aspect.ratio, contentMode: .fit)
            .overlay {
                ZStack {
                    AuroraBackground(colors: [AppColor.orbMid, AppColor.premium, AppColor.accentPink], intensity: 0.8, fillsScreen: false)
                    SparkleField(fillsScreen: false)

                    VStack(spacing: AppSpacing.sm) {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: Responsive.size(24), weight: .semibold))
                            .foregroundStyle(AppColor.premium)
                            .symbolEffect(.pulse, options: .repeating)
                            .phaseAnimator(reduceMotion ? [0.0] : [-10.0, 10.0]) { content, angle in
                                content.rotationEffect(.degrees(angle))
                            } animation: { _ in .easeInOut(duration: 0.7) }
                            .frame(width: Responsive.size(54), height: Responsive.size(54))
                            .background(.ultraThinMaterial, in: Circle())

                        TimelineView(.periodic(from: startedAt, by: 1)) { context in
                            HStack(spacing: 6) {
                                Text(steps[step].localized())
                                    .contentTransition(.opacity)
                                Text("\(max(0, Int(context.date.timeIntervalSince(startedAt))))s")
                                    .monospacedDigit()
                                    .foregroundStyle(AppColor.textSecondary)
                                    .contentTransition(.numericText())
                            }
                        }
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                }
            }
            .overlay(alignment: .bottom) { runningLight }
            .clipShape(shape)
            .auroraEdge(shape, lineWidth: 1.5)
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1.8))
                    withAnimation(AppAnimation.standard) { step = (step + 1) % steps.count }
                }
            }
            .accessibilityElement(children: .combine)
    }

    /// A short bright bar sliding along the bottom edge, again and again.
    private var runningLight: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: reduceMotion)) { context in
                let progress = (context.date.timeIntervalSinceReferenceDate * 0.6).truncatingRemainder(dividingBy: 1)
                Capsule()
                    .fill(AppColor.shine)
                    .frame(width: proxy.size.width * 0.3, height: 3)
                    .offset(x: -proxy.size.width * 0.3 + progress * proxy.size.width * 1.3)
                    .opacity(0.85)
            }
        }
        .frame(height: 3)
        .background(AppColor.shine.opacity(0.25))
        .allowsHitTesting(false)
    }
}

extension Notification.Name {
    /// Puts a description in the Images screen's box (from chat).
    static let lumiImagePromptPrefill = Notification.Name("lumi.images.prefill")
}
