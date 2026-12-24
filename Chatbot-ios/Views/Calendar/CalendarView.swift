//
//  CalendarView.swift
//  Lumi
//
//  "Calendar": the user's agenda and reminders, with Lumi to help plan. A
//  two-week day strip, a "Plan my day with Lumi" card, the day's timeline with
//  a live "now" line, and open reminders to tick off.
//

import Localize_Swift
import SwiftUI
import UIKit

struct CalendarView: View {

    @Environment(CalendarService.self) private var calendar
    @Environment(ChatController.self) private var chat
    @Environment(AppRouter.self) private var router
    @Environment(\.openURL) private var openURL

    @State private var day = CalendarView.firstDay

    /// Today; debug builds can open on tomorrow (LUMI_CALENDAR_DAY=1, for store screenshots).
    private static var firstDay: Date {
        let today = Calendar.current.startOfDay(for: .now)
        #if DEBUG
        if let ahead = ProcessInfo.processInfo.environment["LUMI_CALENDAR_DAY"].flatMap(Int.init) {
            return Calendar.current.date(byAdding: .day, value: ahead, to: today) ?? today
        }
        #endif
        return today
    }
    @Namespace private var daySpace

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                VStack(alignment: .leading, spacing: 0) {
                    Text("space.calendar".localized())
                        .font(AppFont.title2)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
            } trailing: {
                Menu {
                    Button { router.present(.addEvent(EventDraft(title: "", start: suggestedStart, notes: nil))) } label: {
                        Label("calendar.new_event".localized(), systemImage: "calendar.badge.plus")
                    }
                    Button { router.present(.addReminder(ReminderDraft(title: "", due: nil))) } label: {
                        Label("reminders.new".localized(), systemImage: "checklist")
                    }
                } label: {
                    BarIconLabel(systemName: "plus")
                }
            }

            if calendar.eventsAccess == .granted {
                agenda
                    .transition(.opacity)
            } else {
                ConnectCalendarCard(isDenied: calendar.eventsAccess == .denied) {
                    if calendar.eventsAccess == .denied {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } else {
                        Task { await calendar.requestEvents() }
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(AppAnimation.transition, value: calendar.eventsAccess)
        .task { await calendar.reload() }
    }

    /// The selected day at the next whole hour (today) or 9 am (another day).
    private var suggestedStart: Date {
        let cal = Calendar.current
        if isToday {
            let hour = cal.dateInterval(of: .hour, for: .now)?.start ?? .now
            return cal.date(byAdding: .hour, value: 1, to: hour) ?? .now
        }
        return cal.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }

    // MARK: - Agenda

    private var agenda: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                DayStrip(selection: $day, namespace: daySpace)
                    .entrance(.slideUp(distance: 14))

                PlanWithLumiCard(isToday: isToday) {
                    chat.startNewChat(prefill: calendar.planPrompt(for: day))
                }
                .padding(.horizontal, AppSpacing.md)
                .entrance(.slideUp(distance: 14), delay: 0.06)

                timeline
                    .id(day)
                    .transition(.blurReplace)

                remindersSection
            }
            .padding(.bottom, AppSpacing.xxl)
            .responsiveContentWidth()
        }
        .scrollIndicators(.hidden)
        .refreshable { await calendar.reload() }
        .animation(AppAnimation.bouncy, value: day)
    }

    private var timeline: some View {
        let items = calendar.events(on: day)
        let allDay = items.filter(\.isAllDay)
        let timed = items.filter { !$0.isAllDay }
        let nowIndex = isToday ? (timed.firstIndex { $0.end > .now } ?? timed.count) : nil

        return VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, AppSpacing.md)

            if items.isEmpty {
                HStack(spacing: AppSpacing.md) {
                    LumiCharacterView(mood: .happy)
                        .frame(width: Responsive.size(64), height: Responsive.size(64))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("calendar.empty.title".localized())
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textPrimary)
                        Text("calendar.empty.subtitle".localized())
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
                .padding(.horizontal, AppSpacing.md)
                .entrance(.pop(from: 0.85), delay: 0.1)
            }

            ForEach(Array(allDay.enumerated()), id: \.element.id) { index, event in
                HStack(spacing: AppSpacing.xs) {
                    Circle().fill(color(of: event)).frame(width: Responsive.size(8), height: Responsive.size(8))
                    Text(event.title)
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Text("calendar.all_day".localized())
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
                .padding(.horizontal, AppSpacing.sm)
                .padding(.vertical, AppSpacing.xs + 2)
                .background(color(of: event).opacity(0.12), in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                .padding(.horizontal, AppSpacing.md)
                .entrance(.slideUp(distance: 12), index: index, step: 0.04)
            }

            ForEach(Array(timed.enumerated()), id: \.element.id) { index, event in
                if index == nowIndex { NowLine().padding(.horizontal, AppSpacing.md) }
                EventRow(event: event, color: color(of: event), isPast: isToday && event.end < .now)
                    .padding(.horizontal, AppSpacing.md)
                    .entrance(.slideUp(distance: 14), index: index + allDay.count, step: 0.045)
                    .scrollFade()
            }
            if nowIndex == timed.count, !timed.isEmpty {
                NowLine().padding(.horizontal, AppSpacing.md)
            }
        }
    }

    private func color(of event: AgendaEvent) -> Color {
        event.calendarColor.map { Color(cgColor: $0) } ?? AppColor.chipBlue
    }

    // MARK: - Reminders

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack {
                Text("reminders.title".localized())
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                if !calendar.reminders.isEmpty {
                    Text("\(calendar.reminders.count)")
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.textTertiary)
                        .contentTransition(.numericText())
                }
                Spacer()
                Button { router.present(.addReminder(ReminderDraft(title: "", due: nil))) } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(AppFont.title2)
                        .foregroundStyle(AppColor.chipOrange)
                }
                .buttonStyle(PressableStyle(pressedScale: 0.85))
                .accessibilityLabel("reminders.new".localized())
            }
            .padding(.horizontal, AppSpacing.md)

            switch calendar.remindersAccess {
            case .granted:
                if calendar.reminders.isEmpty {
                    Text("reminders.empty".localized())
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textTertiary)
                        .padding(.horizontal, AppSpacing.md)
                } else {
                    ForEach(Array(calendar.reminders.prefix(12).enumerated()), id: \.element.id) { index, reminder in
                        ReminderRow(reminder: reminder) { calendar.complete(reminder) }
                            .padding(.horizontal, AppSpacing.md)
                            .entrance(.slideUp(distance: 12), index: index, step: 0.04)
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
                    }
                }
            case .notDetermined:
                SecondaryButton(title: "reminders.connect".localized(), systemImage: "checklist") {
                    Task { await calendar.requestReminders() }
                }
                .padding(.horizontal, AppSpacing.md)
            case .denied:
                Text("reminders.denied".localized())
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textTertiary)
                    .padding(.horizontal, AppSpacing.md)
            }
        }
        .animation(AppAnimation.bouncy, value: calendar.reminders)
    }
}

// MARK: - Day strip

/// Two weeks of days; the chosen one sits in a sliding black capsule.
private struct DayStrip: View {

    @Binding var selection: Date
    let namespace: Namespace.ID

    @Environment(CalendarService.self) private var calendar
    @Environment(\.haptics) private var haptics

    private var days: [Date] {
        let start = Calendar.current.startOfDay(for: .now)
        return (0..<14).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.xs) {
                ForEach(days, id: \.self) { day in
                    let isSelected = Calendar.current.isDate(day, inSameDayAs: selection)
                    Button {
                        haptics.play(.selection)
                        withAnimation(AppAnimation.snappy) { selection = day }
                    } label: {
                        VStack(spacing: 4) {
                            Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                                .font(AppFont.caption)
                                .foregroundStyle(isSelected ? AppColor.textOnBrand.opacity(0.75) : AppColor.textTertiary)
                            Text(day.formatted(.dateTime.day()))
                                .font(AppFont.headline)
                                .foregroundStyle(isSelected ? AppColor.textOnBrand : AppColor.textPrimary)
                            Circle()
                                .fill(isSelected ? AppColor.textOnBrand : AppColor.chipBlue)
                                .frame(width: Responsive.size(5), height: Responsive.size(5))
                                .opacity(calendar.hasEvents(on: day) ? 1 : 0)
                        }
                        .frame(width: Responsive.size(46), height: Responsive.size(70))
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                                    .fill(AppColor.brand)
                                    .matchedGeometryEffect(id: "day", in: namespace)
                            } else if Calendar.current.isDateInToday(day) {
                                RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                                    .strokeBorder(AppColor.separator, lineWidth: 1)
                            }
                        }
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.9, pressHaptic: nil))
                }
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.top, AppSpacing.xs)
        }
    }
}

// MARK: - Rows

private struct EventRow: View {

    let event: AgendaEvent
    let color: Color
    let isPast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(event.start.formatted(date: .omitted, time: .shortened))
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textPrimary)
                Text(event.end.formatted(date: .omitted, time: .shortened))
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textTertiary)
            }
            .frame(width: Responsive.size(66), alignment: .trailing)

            Capsule().fill(color).frame(width: Responsive.size(4))

            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(2)
                if !event.calendarName.isEmpty {
                    Text(event.calendarName)
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(AppSpacing.sm)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
        .opacity(isPast ? 0.5 : 1)
    }
}

/// "Now": a pulsing dot and a line at the current time.
private struct NowLine: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            Text(Date.now.formatted(date: .omitted, time: .shortened))
                .font(AppFont.caption)
                .foregroundStyle(AppColor.danger)
                .frame(width: Responsive.size(66), alignment: .trailing)
            Circle()
                .fill(AppColor.danger)
                .frame(width: Responsive.size(9), height: Responsive.size(9))
                .phaseAnimator(reduceMotion ? [1.0] : [0.8, 1.3]) { content, scale in
                    content.scaleEffect(scale)
                } animation: { _ in .easeInOut(duration: 0.8) }
            Rectangle().fill(AppColor.danger).frame(height: 1.5)
        }
        .padding(.vertical, 2)
        .transition(.opacity)
    }
}

private struct ReminderRow: View {

    let reminder: AgendaReminder
    let onComplete: () -> Void

    @Environment(\.haptics) private var haptics
    @State private var isDone = false

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            CheckBox(isOn: isDone, tint: AppColor.chipOrange) {
                guard !isDone else { return }
                haptics.play(.check)
                withAnimation(AppAnimation.playful) { isDone = true }
                Task {
                    try? await Task.sleep(for: .seconds(0.6))
                    onComplete()
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .font(AppFont.body)
                    .foregroundStyle(isDone ? AppColor.textTertiary : AppColor.textPrimary)
                    .strikethrough(isDone, color: AppColor.textTertiary)
                if let due = reminder.due {
                    Label(due.formatted(.relative(presentation: .named)), systemImage: "bell")
                        .font(AppFont.caption)
                        .foregroundStyle(due < .now ? AppColor.danger : AppColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Cards

/// "Plan my day with Lumi": puts the day's summary in the composer.
private struct PlanWithLumiCard: View {

    let isToday: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.md) {
                LumiCharacterView(mood: .wave)
                    .frame(width: Responsive.size(58), height: Responsive.size(58))
                VStack(alignment: .leading, spacing: 2) {
                    Text((isToday ? "calendar.plan.today" : "calendar.plan.day").localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("calendar.plan.subtitle".localized())
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "sparkles")
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.premium)
                    .symbolEffect(.pulse, options: .repeating)
            }
            .padding(AppSpacing.md)
            .background(AppColor.premiumSoft, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            .shimmer()
        }
        .buttonStyle(PressableStyle(pressedScale: 0.97))
    }
}

/// Shown until the user lets Lumi see their calendar.
private struct ConnectCalendarCard: View {

    let isDenied: Bool
    let action: () -> Void

    private let points: [(symbol: String, key: String)] = [
        ("calendar", "calendar.connect.point1"),
        ("sparkles", "calendar.connect.point2"),
        ("lock.fill", "calendar.connect.point3")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.lg) {
                LumiStage(mood: .wave)
                    .frame(width: Responsive.size(170), height: Responsive.size(170))
                    .padding(.top, AppSpacing.xl)
                    .entrance(.pop(from: 0.4))

                VStack(spacing: AppSpacing.xs) {
                    Text("calendar.connect.title".localized())
                        .font(AppFont.title)
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.center)
                    Text("calendar.connect.subtitle".localized())
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .entrance(.slideUp(), delay: 0.1)

                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                        HStack(spacing: AppSpacing.md) {
                            Image(systemName: point.symbol)
                                .font(AppFont.headline)
                                .foregroundStyle(AppColor.textPrimary)
                                .frame(width: Responsive.size(28))
                            Text(point.key.localized())
                                .font(AppFont.subheadline)
                                .foregroundStyle(AppColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .entrance(.slideLeading(), delay: 0.2 + Double(index) * 0.07)
                    }
                }
                .padding(AppSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))

                PrimaryButton(
                    title: (isDenied ? "calendar.connect.settings" : "calendar.connect.action").localized(),
                    systemImage: isDenied ? "gear" : "calendar.badge.checkmark",
                    shimmers: !isDenied,
                    action: action
                )
                .entrance(.slideUp(), delay: 0.4)
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.bottom, AppSpacing.xl)
            .responsiveContentWidth()
        }
        .scrollIndicators(.hidden)
    }
}
