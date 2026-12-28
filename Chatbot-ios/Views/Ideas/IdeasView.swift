//
//  IdeasView.swift
//  Lumi
//
//  "Ideas": things Lumi can help with, laid out like a store page: a search
//  field, category tabs with a sliding underline, and a ranked list. Tapping
//  one starts a chat with the prompt ready to finish and send.
//

import Localize_Swift
import SwiftUI

extension IdeaCategory {

    /// The SF Symbol shown on chips and rows.
    var symbol: String {
        switch self {
        case .all: "sparkles"
        case .productivity: "calendar"
        case .writing: "pencil.line"
        case .learning: "lightbulb"
        case .health: "figure.run"
        case .money: "chart.line.uptrend.xyaxis"
        case .travel: "airplane"
        case .fun: "gift"
        }
    }

    /// The category's colour (from the asset catalog).
    var tint: Color {
        switch self {
        case .all: AppColor.premium
        case .productivity: AppColor.chipYellow
        case .writing: AppColor.chipPurple
        case .learning: AppColor.chipYellow
        case .health: AppColor.chipGreen
        case .money: AppColor.chipGreen
        case .travel: AppColor.chipBlue
        case .fun: AppColor.chipOrange
        }
    }
}

struct IdeasView: View {

    @Environment(ChatController.self) private var chat

    @State private var category: IdeaCategory = .all
    @State private var query = ""
    @Namespace private var tabSpace

    private var ideas: [Idea] {
        let inCategory = IdeasCatalog.ideas(in: category)
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return inCategory }
        return IdeasCatalog.all.filter {
            $0.titleKey.localized().localizedCaseInsensitiveContains(trimmed)
                || $0.subtitleKey.localized().localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                Text("space.ideas".localized())
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.textPrimary)
            } trailing: {
                BarIconButton(systemName: "square.and.pencil", accessibilityKey: "sidebar.new_chat") {
                    chat.startNewChat()
                }
            }

            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    header
                    SearchField(text: $query, promptKey: "ideas.search")
                        .padding(.horizontal, AppSpacing.md)
                        .entrance(.slideUp(distance: 12), delay: 0.1)

                    if query.isEmpty {
                        tabs
                            .entrance(.slideUp(distance: 12), delay: 0.14)
                    }

                    LazyVGrid(columns: Responsive.gridColumns(pad: 2, spacing: AppSpacing.md), spacing: 0) {
                        ForEach(Array(ideas.enumerated()), id: \.element.id) { index, idea in
                            IdeaRow(rank: index + 1, idea: idea) {
                                chat.startNewChat(prefill: idea.promptKey.localized())
                            }
                            .entrance(.slideUp(distance: 16), index: index, step: 0.035)
                            .scrollFade()
                        }
                        if ideas.isEmpty {
                            Text("sidebar.no_results".localized())
                                .font(AppFont.subheadline)
                                .foregroundStyle(AppColor.textTertiary)
                                .padding(.top, AppSpacing.xl)
                        }
                    }
                    .id("\(category.rawValue)-\(query)")
                    .transition(.blurReplace)
                }
                .padding(.bottom, AppSpacing.xxl)
                .responsiveContentWidth()
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            #if DEBUG
            .onReceive(NotificationCenter.default.publisher(for: .lumiDemoStep)) { note in
                guard note.object as? String == "ideas.end", let last = ideas.last else { return }
                withAnimation(.easeInOut(duration: 5)) { proxy.scrollTo(last.id, anchor: .bottom) }
            }
            #endif
            }
        }
        .animation(AppAnimation.snappy, value: query.isEmpty)
    }

    private var header: some View {
        VStack(spacing: AppSpacing.xs) {
            ZStack {
                ForEach(0..<3, id: \.self) { index in
                    Image(systemName: ["lightbulb.max.fill", "sparkles", "wand.and.stars"][index])
                        .font(.system(size: Responsive.size(18), weight: .semibold))
                        .foregroundStyle([AppColor.chipYellow, AppColor.premium, AppColor.chipBlue][index])
                        .offset(x: CGFloat(index - 1) * Responsive.size(34), y: index == 1 ? -10 : 0)
                        .floating(amplitude: 3, duration: 1.6 + Double(index) * 0.3)
                }
            }
            .frame(height: Responsive.size(34))
            .entrance(.pop(from: 0.5))

            Text("ideas.title".localized())
                .font(AppFont.largeTitle)
                .foregroundStyle(AppColor.textPrimary)
                .entrance(.slideUp(), delay: 0.04)
            Text("ideas.subtitle".localized())
                .font(AppFont.subheadline)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .entrance(.slideUp(), delay: 0.08)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppSpacing.xl)
        .padding(.top, AppSpacing.sm)
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.lg) {
                ForEach(IdeaCategory.allCases) { item in
                    Button {
                        withAnimation(AppAnimation.snappy) { category = item }
                    } label: {
                        VStack(spacing: 6) {
                            Text(item.titleKey.localized())
                                .font(AppFont.subheadlineMedium)
                                .foregroundStyle(item == category ? AppColor.textPrimary : AppColor.textTertiary)
                            ZStack {
                                Capsule().fill(Color.clear).frame(height: 2.5)
                                if item == category {
                                    Capsule()
                                        .fill(AppColor.textPrimary)
                                        .frame(height: 2.5)
                                        .matchedGeometryEffect(id: "tab", in: tabSpace)
                                }
                            }
                        }
                        .fixedSize()
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.94, pressHaptic: .selection))
                }
            }
            .padding(.horizontal, AppSpacing.md)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(AppColor.separator).frame(height: 0.5)
        }
    }
}

/// One idea, ranked: number, colourful emoji tile, title and description.
private struct IdeaRow: View {

    let rank: Int
    let idea: Idea
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: AppSpacing.md) {
                Text("\(rank)")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textTertiary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minWidth: Responsive.size(26), alignment: .center)

                Text(idea.emoji)
                    .font(.system(size: Responsive.size(26)))
                    .frame(width: Responsive.size(52), height: Responsive.size(52))
                    .background(idea.category.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(idea.titleKey.localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(idea.subtitleKey.localized())
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(idea.category.titleKey.localized(), systemImage: idea.category.symbol)
                        .font(AppFont.caption)
                        .foregroundStyle(idea.category.tint)
                        .labelStyle(.titleAndIcon)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
    }
}
