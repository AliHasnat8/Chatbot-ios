//
//  ChatEmptyState.swift
//  Lumi
//
//  A new chat: "What can I help with?" in the middle, and two-line suggestion
//  cards scrolling sideways just above the "Ask anything" box.
//

import Localize_Swift
import SwiftUI

struct ChatEmptyState: View {

    @Environment(ChatController.self) private var chat

    private let suggestions: [Idea] = ["plan_day", "explain", "workout", "trip", "follow_up", "rewrite", "budget", "dinner"]
        .compactMap { id in IdeasCatalog.all.first { $0.id == id } }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            LumiStage(mood: chat.draft.isEmpty ? chat.mood : .listening, onPoke: chat.poke)
                .frame(width: Responsive.size(Responsive.isPad ? 220 : 150), height: Responsive.size(Responsive.isPad ? 220 : 150))
                .entrance(.pop(from: 0.4))

            WordReveal(text: "chat.empty.headline".localized(), font: Responsive.isPad ? AppFont.largeTitle : AppFont.title)
                .padding(.horizontal, AppSpacing.xl)

            Spacer()

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppSpacing.xs) {
                    ForEach(Array(ActionSuggestion.all.enumerated()), id: \.element.id) { index, item in
                        SuggestionCardLabel(symbol: item.symbol, tint: item.tint, title: item.titleKey.localized(), subtitle: item.subtitleKey.localized()) {
                            if item.id == "image" {
                                chat.startNewChat()
                                chat.startImageMode()
                            } else {
                                chat.startNewChat(prefill: item.promptKey.localized(), intent: item.intent())
                            }
                        }
                        .entrance(.slideTrailing(distance: 40), delay: 0.15 + Double(index) * 0.05)
                    }
                    ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, idea in
                        SuggestionCard(idea: idea) {
                            chat.startNewChat(prefill: idea.promptKey.localized())
                        }
                        .entrance(.slideTrailing(distance: 40), delay: 0.3 + Double(index) * 0.05)
                    }
                }
                .padding(.horizontal, AppSpacing.sm)
            }
            .scrollClipDisabled()
            .padding(.bottom, AppSpacing.xs)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Things Lumi can do on the phone, offered first on a new chat.
struct ActionSuggestion: Identifiable {
    let id: String
    let symbol: String
    let tint: Color
    var titleKey: String { "suggest.\(id).title" }
    var subtitleKey: String { "suggest.\(id).subtitle" }
    var promptKey: String { "suggest.\(id).prompt" }

    /// The action the chip's text describes, so it works in every language.
    func intent(now: Date = .now) -> ActionIntent? {
        let calendar = Calendar.current
        switch id {
        case "agenda":
            return .showAgenda(day: now)
        case "event":
            // "Lunch with Sam on Friday at 1pm", for one hour.
            guard let start = calendar.nextDate(after: now, matching: DateComponents(hour: 13, minute: 0, weekday: 6),
                                                matchingPolicy: .nextTime) else { return nil }
            return .addEvent(title: "suggest.event.item".localized(), start: start,
                             end: start.addingTimeInterval(3600), isAllDay: false)
        case "reminder":
            // "Call mom at 6pm": today, or tomorrow once 6pm has passed.
            let due = calendar.nextDate(after: now, matching: DateComponents(hour: 18, minute: 0), matchingPolicy: .nextTime)
            return .addReminder(title: "suggest.reminder.item".localized(), due: due)
        default:
            return nil
        }
    }

    static var all: [ActionSuggestion] {
        [
            ActionSuggestion(id: "agenda", symbol: "calendar", tint: AppColor.danger),
            ActionSuggestion(id: "event", symbol: "calendar.badge.plus", tint: AppColor.chipBlue),
            ActionSuggestion(id: "reminder", symbol: "checklist", tint: AppColor.chipOrange),
            ActionSuggestion(id: "image", symbol: "wand.and.stars", tint: AppColor.premium)
        ]
    }
}

/// A suggestion: bold title, a grey line of detail and a coloured category icon.
struct SuggestionCard: View {

    let idea: Idea
    let action: () -> Void

    var body: some View {
        SuggestionCardLabel(symbol: idea.category.symbol, tint: idea.category.tint,
                            title: idea.titleKey.localized(), subtitle: idea.subtitleKey.localized(), action: action)
    }
}

/// The look of a suggestion card.
struct SuggestionCardLabel: View {

    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: symbol)
                        .font(.system(size: Responsive.size(13), weight: .semibold))
                        .foregroundStyle(tint)
                    Text(title)
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                }
                Text(subtitle)
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(width: Responsive.size(220), alignment: .leading)
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .background(AppColor.surfaceRaised, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.95, pressHaptic: .selection))
    }
}
