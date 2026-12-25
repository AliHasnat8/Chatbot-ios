//
//  GoalsView.swift
//  Lumi
//
//  "Goals": what the user is working on, what is done, and categories to
//  create a new goal from. Lumi can turn any goal into a plan in chat.
//

import Localize_Swift
import SwiftUI

struct GoalsView: View {

    @Environment(GoalStore.self) private var goals
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics

    @State private var showsAllActive = false
    @State private var showsAllDone = false
    @State private var confetti = 0
    @State private var cheering = false

    private let collapsedCount = 3

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                VStack(alignment: .leading, spacing: 0) {
                    Text("space.goals".localized())
                        .font(AppFont.title2)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(statusText)
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .contentTransition(.numericText())
                }
            } trailing: {
                BarIconButton(systemName: "plus", accessibilityKey: "goals.new") {
                    router.present(.goalEditor(goalID: nil, category: nil))
                }
                Menu {
                    Button { router.present(.goalEditor(goalID: nil, category: nil)) } label: {
                        Label("goals.new".localized(), systemImage: "plus")
                    }
                    if !goals.completed.isEmpty {
                        Button(role: .destructive) {
                            router.present(.confirmDestructive(title: "goals.clear_done.title", message: "goals.clear_done.message") {
                                goals.deleteCompleted()
                                toasts.show("toast.goals_cleared", symbol: "trash.fill", style: .info)
                            })
                        } label: {
                            Label("goals.clear_done".localized(), systemImage: "trash")
                        }
                    }
                } label: {
                    BarIconLabel(systemName: "ellipsis")
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: AppSpacing.sm) {
                        Text("goals.headline".localized())
                            .font(AppFont.largeTitle)
                            .foregroundStyle(AppColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        LumiCharacterView(mood: cheering ? .happy : .idle, onPoke: { haptics.play(.poke) })
                            .frame(width: Responsive.size(78), height: Responsive.size(78))
                    }
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.top, AppSpacing.sm)
                    .padding(.bottom, AppSpacing.sm)
                    .entrance(.slideUp())

                    if goals.goals.isEmpty {
                        intro
                    }

                    if !goals.active.isEmpty {
                        section(
                            titleKey: "goals.section.active",
                            tint: AppColor.brand,
                            items: goals.active,
                            expanded: $showsAllActive
                        )
                    }

                    if !goals.completed.isEmpty {
                        section(
                            titleKey: "goals.section.done",
                            tint: AppColor.success,
                            items: goals.completed,
                            expanded: $showsAllDone
                        )
                    }

                    createSection
                }
                .padding(.bottom, AppSpacing.xxl)
                .responsiveContentWidth()
                .animation(AppAnimation.bouncy, value: goals.goals)
            }
            .scrollIndicators(.hidden)
        }
        .overlay { ConfettiView(trigger: confetti).ignoresSafeArea() }
    }

    private func cheer() {
        confetti += 1
        cheering = true
        haptics.play(.celebrate)
        toasts.show("toast.goal_done", symbol: "party.popper.fill")
        Task {
            try? await Task.sleep(for: .seconds(2))
            cheering = false
        }
    }

    private var statusText: String {
        let count = goals.active.count
        switch count {
        case 0: return "goals.status.none".localized()
        case 1: return "goals.status.one".localized()
        default: return String(format: "goals.status.many".localized(), count)
        }
    }

    // MARK: - Sections

    private var intro: some View {
        HStack(spacing: AppSpacing.md) {
            EmojiBadge(emoji: "🎯", size: Responsive.size(56), floats: true)
            VStack(alignment: .leading, spacing: 4) {
                Text("goals.intro.title".localized())
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Text("goals.intro.subtitle".localized())
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(radius: AppRadius.lg, shadow: .card)
        .padding(.horizontal, AppSpacing.md)
        .padding(.bottom, AppSpacing.md)
        .entrance(.pop(from: 0.9), delay: 0.08)
    }

    private func section(titleKey: String, tint: Color, items: [Goal], expanded: Binding<Bool>) -> some View {
        let visible = expanded.wrappedValue ? items : Array(items.prefix(collapsedCount))
        let hidden = items.count - visible.count

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: AppSpacing.xs) {
                Circle()
                    .fill(tint)
                    .frame(width: Responsive.size(8), height: Responsive.size(8))
                    .padding(5)
                    .background(tint.opacity(0.18), in: Circle())
                Text(titleKey.localized())
                    .font(AppFont.headline)
                    .foregroundStyle(tint)
                Text("\(items.count)")
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textTertiary)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, AppSpacing.sm)

            LazyVGrid(columns: Responsive.gridColumns(pad: 2, spacing: AppSpacing.md), spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, goal in
                    GoalRow(goal: goal) { completed in
                        if completed { cheer() }
                    }
                    .entrance(.slideUp(distance: 14), index: index, step: 0.04)
                    .scrollFade()
                    .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity.combined(with: .scale(scale: 0.9))))
                }
            }

            if hidden > 0 || (expanded.wrappedValue && items.count > collapsedCount) {
                Button {
                    withAnimation(AppAnimation.bouncy) { expanded.wrappedValue.toggle() }
                } label: {
                    HStack(spacing: AppSpacing.sm) {
                        Image(systemName: expanded.wrappedValue ? "chevron.up" : "ellipsis")
                            .frame(width: Responsive.size(24))
                        Text(expanded.wrappedValue ? "goals.show_less".localized() : String(format: "goals.show_more".localized(), hidden))
                    }
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textTertiary)
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, AppSpacing.sm)
                }
                .buttonStyle(PressableStyle(pressedScale: 0.98))
            }

            Rectangle().fill(AppColor.separator).frame(height: 0.5).padding(.top, AppSpacing.xs)
        }
    }

    private var createSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("goals.create".localized())
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.lg)
                .padding(.bottom, AppSpacing.xs)

            LazyVGrid(columns: Responsive.gridColumns(pad: 2, spacing: AppSpacing.md), spacing: 0) {
            ForEach(Array(GoalCategory.allCases.enumerated()), id: \.element) { index, category in
                Button {
                    router.present(.goalEditor(goalID: nil, category: category))
                } label: {
                    HStack(spacing: AppSpacing.md) {
                        Image(systemName: category.symbol)
                            .font(.system(size: Responsive.size(19)))
                            .foregroundStyle(AppColor.textSecondary)
                            .frame(width: Responsive.size(28))
                        Text(category.titleKey.localized())
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textPrimary)
                        Spacer()
                        Image(systemName: "plus")
                            .font(AppFont.bodyMedium)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, AppSpacing.sm + 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.98))
                .entrance(.slideUp(distance: 12), index: index, step: 0.03)
            }
            }
        }
    }
}

/// A goal with a tick box, its detail or next step, a progress bar and a chevron.
struct GoalRow: View {

    let goal: Goal
    var onToggle: (Bool) -> Void = { _ in }

    @Environment(GoalStore.self) private var goals
    @Environment(AppRouter.self) private var router
    @Environment(\.haptics) private var haptics

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            CheckBox(isOn: goal.isCompleted) {
                haptics.play(.check)
                let willComplete = !goal.isCompleted
                withAnimation(AppAnimation.bouncy) { goals.toggleCompleted(goal.id) }
                onToggle(willComplete)
            }

            Button { router.push(.goalDetail(id: goal.id)) } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(goal.title)
                            .font(AppFont.headline)
                            .foregroundStyle(goal.isCompleted ? AppColor.textTertiary : AppColor.textPrimary)
                            .strikethrough(goal.isCompleted, color: AppColor.textTertiary)
                        if let subtitle {
                            Text(subtitle)
                                .font(AppFont.subheadline)
                                .foregroundStyle(AppColor.textSecondary)
                                .lineLimit(2)
                        }
                        if !goal.steps.isEmpty && !goal.isCompleted {
                            ProgressBar(value: goal.progress)
                                .frame(height: 5)
                                .padding(.top, 4)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward")
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.textTertiary)
                        .padding(.top, 3)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(pressedScale: 0.98))
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.sm)
    }

    private var subtitle: String? {
        if !goal.isCompleted, let next = goal.steps.first(where: { !$0.isDone }) {
            return String(format: "goals.next_step".localized(), next.title)
        }
        let details = goal.details.trimmingCharacters(in: .whitespacesAndNewlines)
        return details.isEmpty ? nil : details
    }
}

/// A rounded tick box that fills and bounces when ticked.
struct CheckBox: View {

    let isOn: Bool
    var tint: Color = AppColor.brand
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(isOn ? tint : AppColor.textTertiary, lineWidth: 1.8)
                    .background(isOn ? tint : Color.clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: Responsive.size(13), weight: .heavy))
                        .foregroundStyle(AppColor.textOnBrand)
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                }
            }
            .frame(width: Responsive.size(24), height: Responsive.size(24))
            .frame(width: AppControlSize.minimumTapTarget, height: 30, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.8, pressHaptic: nil))
        .animation(AppAnimation.playful, value: isOn)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

/// A thin rounded progress bar in the brand gradient.
struct ProgressBar: View {

    let value: Double
    var fill: AnyShapeStyle = AnyShapeStyle(AppColor.brandGradient)

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(AppColor.surfaceMuted)
                Capsule()
                    .fill(fill)
                    .frame(width: max(proxy.size.height, proxy.size.width * value))
            }
        }
        .animation(AppAnimation.bouncy, value: value)
    }
}
