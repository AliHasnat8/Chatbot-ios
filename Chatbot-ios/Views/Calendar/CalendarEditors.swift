//
//  CalendarEditors.swift
//  Lumi
//
//  Adding to the user's calendar and reminders: the system's own event editor
//  (filled in by Lumi, saved only if the user taps Add) and a small reminder
//  sheet.
//

import EventKit
import EventKitUI
import Localize_Swift
import SwiftUI
import UIKit

// MARK: - Event

/// The system's new-event editor, pre-filled from a draft.
struct EventEditorSheet: View {

    let draft: EventDraft

    @Environment(AppRouter.self) private var router
    @Environment(CalendarService.self) private var calendar
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics

    var body: some View {
        EventEditorController(draft: draft, store: calendar.store) { saved in
            router.dismissSheet()
            if saved {
                haptics.play(.success)
                toasts.show("toast.event_added", symbol: "calendar.badge.checkmark")
                Task { await calendar.reload() }
            }
        }
        .ignoresSafeArea()
    }
}

private struct EventEditorController: UIViewControllerRepresentable {

    let draft: EventDraft
    let store: EKEventStore
    let onFinish: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let controller = EKEventEditViewController()
        controller.eventStore = store
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        let start = draft.start ?? Self.nextHour()
        event.startDate = start
        event.endDate = start.addingTimeInterval(3600)
        event.notes = draft.notes
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    private static func nextHour() -> Date {
        let calendar = Calendar.current
        let now = Date.now
        let hour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        return calendar.date(byAdding: .hour, value: 1, to: hour) ?? now
    }

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let onFinish: (Bool) -> Void

        init(onFinish: @escaping (Bool) -> Void) {
            self.onFinish = onFinish
        }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            onFinish(action == .saved)
        }
    }
}

// MARK: - Reminder

/// A new reminder: what, and optionally when.
struct ReminderEditorView: View {

    let draft: ReminderDraft

    @Environment(AppRouter.self) private var router
    @Environment(CalendarService.self) private var calendar
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics

    @State private var title = ""
    @State private var hasDue = false
    @State private var due = Date.now.addingTimeInterval(3600)
    @State private var isSaving = false
    @State private var problem: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "checklist")
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.chipOrange)
                    .symbolEffect(.bounce, value: isSaving)
                Text("reminders.new".localized())
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .padding(.top, AppSpacing.xl)

            TextField("", text: $title, prompt: Text("reminders.placeholder".localized()).foregroundStyle(AppColor.textTertiary), axis: .vertical)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1...3)
                .focused($focused)
                .padding(AppSpacing.md)
                .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))

            VStack(spacing: 0) {
                Toggle(isOn: $hasDue.animation(AppAnimation.snappy)) {
                    Label("reminders.remind_me".localized(), systemImage: "bell")
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textPrimary)
                }
                .tint(AppColor.success)
                .padding(AppSpacing.md)
                if hasDue {
                    DatePicker("", selection: $due, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.horizontal, .bottom], AppSpacing.md)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))

            if let problem {
                Text(problem)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.danger)
                    .transition(.opacity)
            }

            PrimaryButton(title: "reminders.add".localized(), systemImage: "plus", isLoading: isSaving, action: save)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppSpacing.lg)
        .animation(AppAnimation.standard, value: problem)
        .onAppear {
            title = draft.title
            if let date = draft.due, date > .now {
                due = date
                hasDue = true
            }
            focused = draft.title.isEmpty
        }
    }

    private func save() {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSaving = true
        problem = nil
        Task {
            let saved = await calendar.addReminder(title: text, due: hasDue ? due : nil)
            isSaving = false
            if saved {
                haptics.play(.success)
                router.dismissSheet()
                toasts.show("toast.reminder_added", symbol: "checklist")
            } else {
                haptics.play(.error)
                problem = "reminders.error".localized()
            }
        }
    }
}
