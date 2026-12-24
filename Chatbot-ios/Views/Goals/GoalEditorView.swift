//
//  GoalEditorView.swift
//  Lumi
//
//  Create or edit a goal: title, details, category, optional target date and
//  steps.
//

import Localize_Swift
import SwiftUI

struct GoalEditorView: View {

    let goalID: UUID?
    let initialCategory: GoalCategory?

    @Environment(GoalStore.self) private var goals
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics

    @State private var title = ""
    @State private var details = ""
    @State private var category: GoalCategory = .health
    @State private var hasTargetDate = false
    @State private var targetDate = Calendar.current.date(byAdding: .month, value: 1, to: .now) ?? .now
    @State private var steps: [GoalStep] = []
    @State private var newStep = ""
    @State private var didLoad = false
    @FocusState private var titleFocused: Bool

    private var isEditing: Bool { goalID != nil }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    field("goals.editor.title", text: $title, prompt: "goals.editor.title.placeholder")
                        .focused($titleFocused)
                    field("goals.editor.details", text: $details, prompt: "goals.editor.details.placeholder", multiline: true)
                    categoryPicker
                    dateCard
                    stepsCard
                }
                .padding(AppSpacing.md)
                .responsiveContentWidth(.reading)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        .onAppear(perform: load)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Button("common.cancel".localized()) { router.dismissSheet() }
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
            Spacer()
            Text((isEditing ? "goals.editor.edit" : "goals.editor.new").localized())
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
            Button("common.save".localized(), action: save)
                .font(AppFont.headline)
                .foregroundStyle(canSave ? AppColor.brand : AppColor.textTertiary)
                .disabled(!canSave)
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.md)
    }

    // MARK: - Fields

    private func field(_ labelKey: String, text: Binding<String>, prompt: String, multiline: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            SectionLabel(key: labelKey)
            TextField("", text: text, prompt: Text(prompt.localized()).foregroundStyle(AppColor.textTertiary), axis: multiline ? .vertical : .horizontal)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(multiline ? 3...6 : 1...1)
                .padding(AppSpacing.md)
                .cardStyle(radius: AppRadius.md, shadow: nil)
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            SectionLabel(key: "goals.editor.category")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppSpacing.xs), count: 4), spacing: AppSpacing.xs) {
                ForEach(GoalCategory.allCases) { item in
                    Button {
                        haptics.play(.selection)
                        withAnimation(AppAnimation.snappy) { category = item }
                    } label: {
                        VStack(spacing: 4) {
                            Text(item.emoji).font(.system(size: Responsive.size(24)))
                                .scaleEffect(category == item ? 1.15 : 1)
                            Text(item.titleKey.localized())
                                .font(AppFont.caption)
                                .foregroundStyle(category == item ? AppColor.brand : AppColor.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.sm)
                        .background(category == item ? AppColor.brandSoft : AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                                .strokeBorder(category == item ? AppColor.brand : Color.clear, lineWidth: 1.5)
                        }
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.92, pressHaptic: nil))
                }
            }
        }
    }

    private var dateCard: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $hasTargetDate.animation(AppAnimation.snappy)) {
                Label("goals.editor.target".localized(), systemImage: "calendar")
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .tint(AppColor.brand)
            .padding(AppSpacing.md)

            if hasTargetDate {
                DatePicker("", selection: $targetDate, in: Date.now..., displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(AppColor.brand)
                    .padding(.horizontal, AppSpacing.sm)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardStyle(radius: AppRadius.md, shadow: nil)
    }

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            SectionLabel(key: "goals.steps")
            VStack(spacing: 0) {
                ForEach(steps) { step in
                    HStack {
                        Image(systemName: "circle")
                            .foregroundStyle(AppColor.textTertiary)
                        Text(step.title)
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textPrimary)
                        Spacer()
                        Button {
                            withAnimation(AppAnimation.standard) { steps.removeAll { $0.id == step.id } }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(AppColor.danger)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("common.delete".localized())
                    }
                    .padding(AppSpacing.md)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    Rectangle().fill(AppColor.separator).frame(height: 0.5).padding(.leading, AppSpacing.md)
                }
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(AppColor.brand)
                    TextField("", text: $newStep, prompt: Text("goals.add_step".localized()).foregroundStyle(AppColor.textTertiary))
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textPrimary)
                        .submitLabel(.done)
                        .onSubmit(addStep)
                }
                .padding(AppSpacing.md)
            }
            .cardStyle(radius: AppRadius.md, shadow: nil)
        }
    }

    // MARK: - Actions

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let goalID, let goal = goals.goal(id: goalID) {
            title = goal.title
            details = goal.details
            category = goal.category
            hasTargetDate = goal.targetDate != nil
            targetDate = goal.targetDate ?? targetDate
            steps = goal.steps
        } else {
            category = initialCategory ?? .health
            titleFocused = true
        }
    }

    private func addStep() {
        let text = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        haptics.play(.light)
        withAnimation(AppAnimation.bouncy) { steps.append(GoalStep(title: text)) }
        newStep = ""
    }

    private func save() {
        addStep()
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
        if let goalID, var goal = goals.goal(id: goalID) {
            goal.title = cleanTitle
            goal.details = cleanDetails
            goal.category = category
            goal.targetDate = hasTargetDate ? targetDate : nil
            goal.steps = steps
            goals.save(goal)
            toasts.show("toast.goal_saved")
        } else {
            goals.save(Goal(title: cleanTitle, details: cleanDetails, category: category, targetDate: hasTargetDate ? targetDate : nil, steps: steps))
            toasts.show("toast.goal_created", symbol: "target")
        }
        haptics.play(.success)
        router.dismissSheet()
    }
}
