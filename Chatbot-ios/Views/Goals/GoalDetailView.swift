//
//  GoalDetailView.swift
//  Lumi
//
//  One goal: progress ring, steps to tick off (and add), the target date, and
//  "Ask Lumi for a plan", which opens a chat about it.
//

import Localize_Swift
import SwiftUI

struct GoalDetailView: View {

    let goalID: UUID

    @Environment(GoalStore.self) private var goals
    @Environment(AppRouter.self) private var router
    @Environment(ChatController.self) private var chat
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics

    @State private var newStep = ""
    @State private var confetti = 0
    @FocusState private var stepFocused: Bool

    private var goal: Goal? { goals.goal(id: goalID) }

    var body: some View {
        VStack(spacing: 0) {
            PushedScreenHeader(titleKey: "goals.detail.title") {
                if let goal {
                    Menu {
                        Button { router.present(.goalEditor(goalID: goal.id, category: nil)) } label: {
                            Label("common.edit".localized(), systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            router.present(.confirmDestructive(title: "goals.delete.title", message: "goals.delete.message") {
                                router.pop()
                                goals.delete(goal.id)
                                toasts.show("toast.goal_deleted", symbol: "trash.fill", style: .info)
                            })
                        } label: {
                            Label("common.delete".localized(), systemImage: "trash")
                        }
                    } label: {
                        CircleIconLabel(systemName: "ellipsis")
                    }
                }
            }

            if let goal {
                ScrollView {
                    VStack(spacing: AppSpacing.lg) {
                        hero(goal)
                        steps(goal)
                        actions(goal)
                    }
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.bottom, AppSpacing.xxl)
                    .responsiveContentWidth(.reading)
                }
                .scrollDismissesKeyboard(.interactively)
            } else {
                Spacer()
            }
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        .overlay { ConfettiView(trigger: confetti).ignoresSafeArea() }
    }

    // MARK: - Hero

    private func hero(_ goal: Goal) -> some View {
        VStack(spacing: AppSpacing.md) {
            ZStack {
                Circle()
                    .stroke(AppColor.surfaceMuted, lineWidth: 12)
                Circle()
                    .trim(from: 0, to: goal.progress)
                    .stroke(AppColor.brandGradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(AppAnimation.bouncy, value: goal.progress)
                VStack(spacing: 0) {
                    Text(goal.category.emoji)
                        .font(.system(size: Responsive.size(30)))
                    Text("\(Int((goal.progress * 100).rounded()))%")
                        .font(AppFont.title2)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.numericText(value: goal.progress))
                        .animation(AppAnimation.snappy, value: goal.progress)
                }
            }
            .frame(width: Responsive.size(140), height: Responsive.size(140))
            .entrance(.pop(from: 0.7))

            VStack(spacing: AppSpacing.xs) {
                Text(goal.category.titleKey.localized())
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.brand)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, 4)
                    .background(AppColor.brandSoft, in: Capsule())
                Text(goal.title)
                    .font(AppFont.title)
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.center)
                if !goal.details.isEmpty {
                    Text(goal.details)
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                if let target = goal.targetDate {
                    Label(target.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar")
                        .font(AppFont.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.top, 2)
                }
            }
            .entrance(.slideUp(), delay: 0.08)
        }
        .padding(.vertical, AppSpacing.lg)
        .frame(maxWidth: .infinity)
        .cardStyle(radius: AppRadius.xl, shadow: .card)
    }

    // MARK: - Steps

    private func steps(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("goals.steps".localized())
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer()
                if !goal.steps.isEmpty {
                    Text("\(goal.steps.filter(\.isDone).count)/\(goal.steps.count)")
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.textSecondary)
                        .contentTransition(.numericText())
                }
            }
            .padding(AppSpacing.md)

            ForEach(goal.steps) { step in
                HStack(spacing: AppSpacing.xs) {
                    CheckBox(isOn: step.isDone, tint: AppColor.success) {
                        haptics.play(.check)
                        withAnimation(AppAnimation.bouncy) { goals.toggleStep(step.id, in: goal.id) }
                        celebrateIfFinished()
                    }
                    Text(step.title)
                        .font(AppFont.body)
                        .foregroundStyle(step.isDone ? AppColor.textTertiary : AppColor.textPrimary)
                        .strikethrough(step.isDone, color: AppColor.textTertiary)
                    Spacer()
                    Button {
                        withAnimation(AppAnimation.standard) {
                            goals.update(goal.id) { $0.steps.removeAll { $0.id == step.id } }
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textTertiary)
                            .frame(width: Responsive.size(32), height: Responsive.size(32))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("common.delete".localized())
                }
                .padding(.horizontal, AppSpacing.sm)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "plus.circle.fill")
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.brand)
                TextField("", text: $newStep, prompt: Text("goals.add_step".localized()).foregroundStyle(AppColor.textTertiary))
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
                    .focused($stepFocused)
                    .submitLabel(.done)
                    .onSubmit { addStep(to: goal) }
            }
            .padding(AppSpacing.md)
        }
        .cardStyle(radius: AppRadius.lg, shadow: .subtle)
        .animation(AppAnimation.bouncy, value: goal.steps)
    }

    // MARK: - Actions

    private func actions(_ goal: Goal) -> some View {
        VStack(spacing: AppSpacing.sm) {
            PrimaryButton(title: "goals.ask_lumi".localized(), systemImage: "sparkles", shimmers: true) {
                let details = goal.details.isEmpty ? "" : " " + goal.details
                chat.startNewChat(prefill: String(format: "goals.ask_prompt".localized(), goal.title, details))
            }
            SecondaryButton(
                title: (goal.isCompleted ? "goals.mark_active" : "goals.mark_done").localized(),
                systemImage: goal.isCompleted ? "arrow.uturn.backward" : "checkmark.circle",
                tint: goal.isCompleted ? AppColor.textPrimary : AppColor.success
            ) {
                let willComplete = !goal.isCompleted
                withAnimation(AppAnimation.bouncy) { goals.toggleCompleted(goal.id) }
                if willComplete {
                    confetti += 1
                    haptics.play(.celebrate)
                }
            }
        }
    }

    private func addStep(to goal: Goal) {
        let title = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        haptics.play(.light)
        withAnimation(AppAnimation.bouncy) {
            goals.update(goal.id) { $0.steps.append(GoalStep(title: title)) }
        }
        newStep = ""
        stepFocused = true
    }

    private func celebrateIfFinished() {
        guard let goal, !goal.steps.isEmpty, goal.steps.allSatisfy(\.isDone), !goal.isCompleted else { return }
        confetti += 1
        haptics.play(.celebrate)
        toasts.show("toast.steps_done", symbol: "party.popper.fill")
    }
}
