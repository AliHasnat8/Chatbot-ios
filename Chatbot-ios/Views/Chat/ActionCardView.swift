//
//  ActionCardView.swift
//  Lumi
//
//  The cards Lumi shows when it can do something on the phone: "Lumi wants to
//  add an event" with Deny / Edit / Allow (nothing changes until Allow), a
//  live agenda for a day, or a "Connect your calendar" card. After Allow the
//  buttons turn into a green "Done".
//

import Localize_Swift
import SwiftUI
import UIKit

struct ActionCardView: View {

    let action: AssistantAction
    let messageID: UUID
    let conversationID: UUID

    @Environment(ChatController.self) private var chat
    @Environment(CalendarService.self) private var calendar
    @Environment(AppRouter.self) private var router
    @Environment(AccountStore.self) private var account

    var body: some View {
        Group {
            switch action.kind {
            case .agenda:
                agendaCard
            case .needsCalendarAccess:
                connectCard
            case .createImage:
                imageCard
            default:
                approvalCard
            }
        }
        .padding(AppSpacing.md)
        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous).strokeBorder(AppColor.separator, lineWidth: 1))
        .appShadow(.card)
        .animation(AppAnimation.bouncy, value: action.state)
    }

    // MARK: - Approval

    private var approvalCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            header

            VStack(alignment: .leading, spacing: 6) {
                Text(action.title)
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                    .strikethrough(action.kind == .cancelEvent && action.state == .done, color: AppColor.textTertiary)
                timeLines
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.sm)
            .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))

            footer
        }
    }

    private var header: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: symbol)
                .font(.system(size: Responsive.size(15), weight: .semibold))
                .foregroundStyle(AppColor.textOnBrand)
                .frame(width: Responsive.size(32), height: Responsive.size(32))
                .background(tint, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                .symbolEffect(.bounce, value: action.state)
            VStack(alignment: .leading, spacing: 0) {
                Text(appName)
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
                Text(headline)
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textPrimary)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var timeLines: some View {
        switch action.kind {
        case .moveEvent:
            if let start = action.start {
                Label(Self.when(start, allDay: action.isAllDay), systemImage: "clock")
                    .strikethrough(true, color: AppColor.textTertiary)
                    .foregroundStyle(AppColor.textTertiary)
            }
            if let newStart = action.newStart {
                Label(Self.when(newStart, allDay: false), systemImage: "arrow.turn.down.right")
                    .foregroundStyle(AppColor.textPrimary)
            }
        case .addGoal:
            Label("action.goal.detail".localized(), systemImage: "target")
                .foregroundStyle(AppColor.textSecondary)
        default:
            if let start = action.start {
                Label(Self.when(start, end: action.end, allDay: action.isAllDay), systemImage: action.kind == .addReminder ? "bell" : "clock")
                    .foregroundStyle(AppColor.textSecondary)
            } else if action.kind == .addReminder {
                Label("action.reminder.no_date".localized(), systemImage: "bell.slash")
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        switch action.state {
        case .pending:
            HStack(spacing: AppSpacing.xs) {
                if action.kind == .addEvent || action.kind == .addReminder {
                    Button { chat.editAction(messageID, in: conversationID) } label: {
                        Image(systemName: "pencil")
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textPrimary)
                            .frame(width: Responsive.size(44), height: Responsive.size(42))
                            .background(AppColor.surfaceRaised, in: Capsule())
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.9))
                    .accessibilityLabel("common.edit".localized())
                }
                Button { chat.decline(messageID, in: conversationID) } label: {
                    Text("action.deny".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: Responsive.size(42))
                        .background(AppColor.surfaceRaised, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.95))
                Button { chat.perform(messageID, in: conversationID) } label: {
                    Text(allowTitle)
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(action.kind == .cancelEvent ? AppColor.textOnBrand : AppColor.textOnBrand)
                        .frame(maxWidth: .infinity)
                        .frame(height: Responsive.size(42))
                        .background(action.kind == .cancelEvent ? AppColor.danger : AppColor.brand, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.95))
            }
            .transition(.opacity.combined(with: .scale(scale: 0.9)))

        case .done:
            Label(doneText, systemImage: "checkmark.circle.fill")
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.success)
                .symbolEffect(.bounce, value: action.state)
                .transition(.scale(scale: 0.6).combined(with: .opacity))

        case .declined:
            Label("action.declined".localized(), systemImage: "xmark.circle")
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.textTertiary)
                .transition(.opacity)

        case .failed:
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Label(action.failure ?? "action.error.generic".localized(), systemImage: "exclamationmark.circle.fill")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.danger)
                if calendar.eventsAccess == .denied {
                    Button("calendar.connect.settings".localized()) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .font(AppFont.footnoteMedium)
                    .foregroundStyle(AppColor.textPrimary)
                }
            }
            .transition(.opacity)
        }
    }

    // MARK: - Image

    private var imageCard: some View {
        let options = ChatController.imageOptions(of: action)
        return VStack(alignment: .leading, spacing: AppSpacing.sm) {
            header
            VStack(alignment: .leading, spacing: 6) {
                Text(action.title)
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(3)
                HStack(spacing: 6) {
                    Text("\(options.style.emoji) " + options.style.titleKey.localized())
                    Text("·")
                    Label(options.aspect.titleKey.localized(), systemImage: options.aspect.symbol)
                }
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.sm)
            .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))

            switch action.state {
            case .pending:
                if account.isPremium, chat.creatingImageMessageIDs.contains(messageID) {
                    CreatingTile(aspect: options.aspect, keepsSquare: false)
                        .frame(maxWidth: Responsive.size(options.aspect.ratio < 1 ? 200 : 250))
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                } else if account.isPremium {
                    // Asked before going Premium, or the app closed while creating.
                    Button { chat.retryImage(messageID, in: conversationID) } label: {
                        Label("images.create".localized(), systemImage: "wand.and.stars")
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textOnPremium)
                            .frame(maxWidth: .infinity)
                            .frame(height: Responsive.size(42))
                            .background(AppColor.premiumGradient, in: Capsule())
                            .shimmer()
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.95))
                    .transition(.opacity)
                } else {
                    Button { router.present(.paywall) } label: {
                        Label("images.unlock".localized(), systemImage: "lock.open.fill")
                            .font(AppFont.subheadlineMedium)
                            .foregroundStyle(AppColor.textOnPremium)
                            .frame(maxWidth: .infinity)
                            .frame(height: Responsive.size(42))
                            .background(AppColor.premiumGradient, in: Capsule())
                            .shimmer()
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.95))
                }
            case .done:
                Label("toast.image_created".localized(), systemImage: "checkmark.circle.fill")
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.success)
            case .failed, .declined:
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Label(action.failure ?? "action.error.generic".localized(),
                          systemImage: isBlockedImage ? "hand.raised.fill" : "exclamationmark.circle.fill")
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.danger)
                    // A prompt the content filter stops would only be stopped again.
                    if !isBlockedImage {
                    Button { chat.retryImage(messageID, in: conversationID) } label: {
                        Label("chat.retry".localized(), systemImage: "arrow.clockwise")
                            .font(AppFont.footnoteMedium)
                            .foregroundStyle(AppColor.textPrimary)
                            .padding(.horizontal, AppSpacing.sm)
                            .padding(.vertical, 7)
                            .background(AppColor.surfaceRaised, in: Capsule())
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.94))
                    }
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Agenda

    private var agendaCard: some View {
        let day = action.start ?? .now
        let events = calendar.events(on: day)
        return VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "calendar")
                    .font(.system(size: Responsive.size(15), weight: .semibold))
                    .foregroundStyle(AppColor.textOnBrand)
                    .frame(width: Responsive.size(32), height: Responsive.size(32))
                    .background(AppColor.danger, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                VStack(alignment: .leading, spacing: 0) {
                    Text("connect.calendar".localized())
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                    Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                }
                Spacer(minLength: 0)
            }

            if events.isEmpty {
                Text("calendar.empty.title".localized())
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.vertical, AppSpacing.xxs)
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(events.prefix(8).enumerated()), id: \.element.id) { index, event in
                        HStack(spacing: AppSpacing.sm) {
                            Capsule()
                                .fill(event.calendarColor.map { Color(cgColor: $0) } ?? AppColor.chipBlue)
                                .frame(width: 4, height: Responsive.size(32))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.title)
                                    .font(AppFont.subheadlineMedium)
                                    .foregroundStyle(AppColor.textPrimary)
                                    .lineLimit(1)
                                Text(event.isAllDay ? "calendar.all_day".localized()
                                     : "\(event.start.formatted(date: .omitted, time: .shortened)) – \(event.end.formatted(date: .omitted, time: .shortened))")
                                    .font(AppFont.caption)
                                    .foregroundStyle(AppColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .entrance(.slideLeading(distance: 16), delay: 0.1 + Double(index) * 0.05)
                    }
                }
            }

            HStack(spacing: AppSpacing.xs) {
                Button { router.open(.calendar) } label: {
                    Label("action.open_calendar".localized(), systemImage: "calendar")
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 8)
                        .background(AppColor.surfaceRaised, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.94))
                Button { chat.startNewChat(prefill: calendar.planPrompt(for: day)) } label: {
                    Label("action.plan_with_lumi".localized(), systemImage: "sparkles")
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.premium)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 8)
                        .background(AppColor.premiumSoft, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.94))
            }
        }
    }

    // MARK: - Connect

    private var connectCard: some View {
        HStack(spacing: AppSpacing.md) {
            LumiCharacterView(mood: .wave)
                .frame(width: Responsive.size(56), height: Responsive.size(56))
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("calendar.connect.title".localized())
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textPrimary)
                if action.state == .done {
                    Label("action.connected".localized(), systemImage: "checkmark.circle.fill")
                        .font(AppFont.footnoteMedium)
                        .foregroundStyle(AppColor.success)
                        .transition(.scale.combined(with: .opacity))
                } else if action.state == .failed {
                    Text(action.failure ?? "")
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.danger)
                } else {
                    Button { chat.connectCalendar(for: messageID, in: conversationID) } label: {
                        Text("calendar.connect.action".localized())
                            .font(AppFont.footnoteMedium)
                            .foregroundStyle(AppColor.textOnBrand)
                            .padding(.horizontal, AppSpacing.md)
                            .padding(.vertical, 8)
                            .background(AppColor.brand, in: Capsule())
                            .shimmer()
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.94))
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Words

    private var symbol: String {
        switch action.kind {
        case .addEvent: "calendar.badge.plus"
        case .moveEvent: "calendar.badge.clock"
        case .cancelEvent: "calendar.badge.minus"
        case .addReminder: "checklist"
        case .addGoal: "target"
        case .agenda, .needsCalendarAccess: "calendar"
        case .createImage: "wand.and.stars"
        }
    }

    private var tint: Color {
        switch action.kind {
        case .addReminder: AppColor.chipOrange
        case .addGoal: AppColor.chipGreen
        case .createImage: AppColor.premium
        default: AppColor.danger
        }
    }

    private var appName: String {
        switch action.kind {
        case .addReminder: "connect.reminders".localized()
        case .addGoal: "space.goals".localized()
        case .createImage: "space.images".localized()
        default: "connect.calendar".localized()
        }
    }

    /// An image request the app's content filter stops (or image creation is paused).
    private var isBlockedImage: Bool {
        action.kind == .createImage && action.state == .failed
            && (ContentSafety.check(action.title, for: .image) != nil || SafetyStrikes.pausedUntil() != nil)
    }

    private var headline: String {
        let key: String = switch action.kind {
        case .addEvent: "action.add_event.headline"
        case .moveEvent: "action.move_event.headline"
        case .cancelEvent: "action.cancel_event.headline"
        case .addReminder: "action.add_reminder.headline"
        case .addGoal: "action.add_goal.headline"
        case .agenda, .needsCalendarAccess: "connect.calendar"
        case .createImage:
            if isBlockedImage { "action.create_image.headline_blocked" }
            else if !account.isPremium { "action.create_image.headline_locked" }
            else if action.state == .pending, !chat.creatingImageMessageIDs.contains(messageID) { "action.create_image.headline_ready" }
            else { "action.create_image.headline" }
        }
        return String(format: key.localized(), AppSettings.shared.assistantName)
    }

    private var allowTitle: String {
        (action.kind == .cancelEvent ? "action.allow_delete" : "action.allow").localized()
    }

    private var doneText: String {
        let key: String = switch action.kind {
        case .addEvent: "toast.event_added"
        case .moveEvent: "toast.event_moved"
        case .cancelEvent: "toast.event_cancelled"
        case .addReminder: "toast.reminder_added"
        case .addGoal: "toast.goal_created"
        case .agenda, .needsCalendarAccess: "action.connected"
        case .createImage: "toast.image_created"
        }
        return key.localized()
    }

    static func when(_ start: Date, end: Date? = nil, allDay: Bool) -> String {
        let day = ChatController.dayName(start).capitalized(with: .current)
        if allDay { return "\(day) · \("calendar.all_day".localized())" }
        let from = start.formatted(date: .omitted, time: .shortened)
        guard let end else { return "\(day) · \(from)" }
        return "\(day) · \(from) – \(end.formatted(date: .omitted, time: .shortened))"
    }
}
