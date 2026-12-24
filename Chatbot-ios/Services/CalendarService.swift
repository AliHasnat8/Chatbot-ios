//
//  CalendarService.swift
//  Lumi
//
//  The user's calendar and reminders, through EventKit, on the device. Events
//  and reminders are only read here, to show them; nothing is sent anywhere
//  unless the user taps "Plan my day with Lumi", which puts a short summary in
//  the composer for them to send.
//
//  Adding an event uses the system's own editor (no calendar permission is
//  needed for that); reading events and anything with reminders needs the
//  user's permission, asked for the first time it is needed.
//

import EventKit
import Foundation
import Localize_Swift
import Observation
import OSLog
import SwiftUI

/// An event, ready to show.
struct AgendaEvent: Identifiable {
    let id: String
    /// EventKit's identifier, to change or delete the event.
    let eventIdentifier: String?
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let calendarName: String
    /// The user's own colour for that calendar.
    let calendarColor: CGColor?

    init(_ event: EKEvent) {
        id = (event.eventIdentifier ?? UUID().uuidString) + "\(event.startDate.timeIntervalSince1970)"
        eventIdentifier = event.eventIdentifier
        title = event.title?.isEmpty == false ? event.title : "calendar.untitled".localized()
        start = event.startDate
        end = event.endDate
        isAllDay = event.isAllDay
        calendarName = event.calendar?.title ?? ""
        calendarColor = event.calendar?.cgColor
    }
}

/// A reminder, ready to show.
nonisolated struct AgendaReminder: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let due: Date?

    init(_ reminder: EKReminder) {
        id = reminder.calendarItemIdentifier
        title = reminder.title ?? ""
        due = reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
    }
}

@Observable
final class CalendarService {

    enum Access: Equatable {
        case notDetermined
        case granted
        case denied
    }

    let store = EKEventStore()

    private(set) var eventsAccess: Access = .notDetermined
    private(set) var remindersAccess: Access = .notDetermined
    /// Events from today to two weeks ahead.
    private(set) var events: [AgendaEvent] = []
    /// Reminders not done yet.
    private(set) var reminders: [AgendaReminder] = []

    @ObservationIgnored private var observer: NSObjectProtocol?

    init() {
        refreshAccess()
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.reload() }
        }
    }

    // MARK: - Permission

    func refreshAccess() {
        eventsAccess = Self.access(EKEventStore.authorizationStatus(for: .event))
        remindersAccess = Self.access(EKEventStore.authorizationStatus(for: .reminder))
    }

    private static func access(_ status: EKAuthorizationStatus) -> Access {
        switch status {
        case .fullAccess: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    @discardableResult
    func requestEvents() async -> Bool {
        let granted = (try? await store.requestFullAccessToEvents()) ?? false
        refreshAccess()
        if granted { await reload() }
        return granted
    }

    @discardableResult
    func requestReminders() async -> Bool {
        let granted = (try? await store.requestFullAccessToReminders()) ?? false
        refreshAccess()
        if granted { await reload() }
        return granted
    }

    // MARK: - Loading

    func reload() async {
        refreshAccess()
        if eventsAccess == .granted {
            let start = Calendar.current.startOfDay(for: .now)
            let end = Calendar.current.date(byAdding: .day, value: 14, to: start) ?? start
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
            let loaded = store.events(matching: predicate).map(AgendaEvent.init).sorted { $0.start < $1.start }
            withAnimation(AppAnimation.standard) { events = loaded }
        }
        if remindersAccess == .granted {
            let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
            let loaded = await Self.fetch(predicate, from: store)
            withAnimation(AppAnimation.standard) {
                reminders = loaded.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
            }
        }
    }

    /// Built outside the main actor: EventKit calls back on its own queue.
    nonisolated private static func fetch(_ predicate: NSPredicate, from store: EKEventStore) async -> [AgendaReminder] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: (reminders ?? []).map(AgendaReminder.init))
            }
        }
    }

    // MARK: - Queries

    func events(on day: Date) -> [AgendaEvent] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return events.filter { $0.start < end && $0.end > start }
    }

    func hasEvents(on day: Date) -> Bool { !events(on: day).isEmpty }

    // MARK: - Changes

    /// Ticks a reminder done in the user's Reminders.
    func complete(_ reminder: AgendaReminder) {
        guard let item = store.calendarItem(withIdentifier: reminder.id) as? EKReminder else { return }
        item.isCompleted = true
        do {
            try store.save(item, commit: true)
            withAnimation(AppAnimation.bouncy) { reminders.removeAll { $0.id == reminder.id } }
        } catch {
            AppLog.storage.error("Reminder save failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Adds a reminder (asking for permission first if needed).
    func addReminder(title: String, due: Date?) async -> Bool {
        if remindersAccess != .granted {
            guard await requestReminders() else { return false }
        }
        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.calendar = store.defaultCalendarForNewReminders()
        if let due {
            reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
            reminder.addAlarm(EKAlarm(absoluteDate: due))
        }
        do {
            try store.save(reminder, commit: true)
            await reload()
            return true
        } catch {
            AppLog.storage.error("Reminder add failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - Changes asked for in chat

    /// Asks for calendar access if it was never asked; true when Lumi can read and write events.
    func ensureEventsAccess() async -> Bool {
        if eventsAccess == .granted { return true }
        if eventsAccess == .notDetermined { return await requestEvents() }
        return false
    }

    /// Adds an event to the default calendar.
    func addEvent(title: String, start: Date, end: Date, isAllDay: Bool) throws {
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = end
        event.isAllDay = isAllDay
        event.calendar = store.defaultCalendarForNewEvents
        try store.save(event, span: .thisEvent, commit: true)
    }

    /// Moves an event to a new start, keeping its length.
    func moveEvent(_ identifier: String, to newStart: Date) throws {
        guard let event = store.event(withIdentifier: identifier) else { throw CocoaError(.fileNoSuchFile) }
        let length = event.endDate.timeIntervalSince(event.startDate)
        event.startDate = newStart
        event.endDate = newStart.addingTimeInterval(length)
        try store.save(event, span: .thisEvent, commit: true)
    }

    func deleteEvent(_ identifier: String) throws {
        guard let event = store.event(withIdentifier: identifier) else { throw CocoaError(.fileNoSuchFile) }
        try store.remove(event, span: .thisEvent, commit: true)
    }

    /// The event the user most likely means: on the day of `date` (or in the
    /// next two weeks), sharing words with `keywords`, closest to `date`'s time.
    func findEvent(near date: Date?, keywords: [String]) -> AgendaEvent? {
        let pool = date.map { events(on: $0) }.flatMap { $0.isEmpty ? nil : $0 } ?? events
        let scored = pool.filter { !$0.isAllDay || keywords.isEmpty == false }.map { event -> (AgendaEvent, Double) in
            let title = event.title.lowercased()
            let words = Double(keywords.filter { title.contains($0) }.count) * 10
            let time = date.map { -abs(event.start.timeIntervalSince($0)) / 3600 } ?? 0
            return (event, words + time)
        }
        guard let best = scored.max(by: { $0.1 < $1.1 }) else { return nil }
        // With words but no match and no time to go by, it is a guess: say so instead.
        if !keywords.isEmpty, best.1 <= 0, date == nil { return nil }
        return best.0
    }

    // MARK: - For Lumi

    /// A short summary of a day, for "Plan my day with Lumi". Put in the
    /// composer; sent only if the user taps send.
    func planPrompt(for day: Date) -> String {
        let dayText = day.formatted(.dateTime.weekday(.wide).day().month(.wide))
        var lines = [String(format: "calendar.prompt.intro".localized(), dayText)]
        let dayEvents = events(on: day)
        if dayEvents.isEmpty {
            lines.append("calendar.prompt.no_events".localized())
        } else {
            for event in dayEvents {
                let time = event.isAllDay
                    ? "calendar.all_day".localized()
                    : "\(event.start.formatted(date: .omitted, time: .shortened))–\(event.end.formatted(date: .omitted, time: .shortened))"
                lines.append("- \(time): \(event.title)")
            }
        }
        let open = reminders.prefix(8)
        if !open.isEmpty {
            lines.append("calendar.prompt.reminders".localized())
            open.forEach { lines.append("- \($0.title)") }
        }
        lines.append("calendar.prompt.ask".localized())
        return lines.joined(separator: "\n")
    }
}
