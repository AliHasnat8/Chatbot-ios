//
//  IntentParser.swift
//  Lumi
//
//  Recognises, on the device, requests Lumi can carry out itself:
//  "Add lunch with Sam on Friday at 1pm", "Remind me to call mom at 6pm",
//  "What's on my calendar tomorrow?", "Move my 3pm meeting to 5pm",
//  "Cancel my dentist appointment", "Add a goal to run a 5K".
//
//  The Chatbot API only returns text and cannot act on the phone, so these are
//  handled here instead: Lumi shows a card and nothing changes until the user
//  taps Allow. Anything not recognised goes to the AI as usual.
//  The phrases are English for now (like the app's only language); add others
//  here when the app gets more languages.
//

import Foundation
import Localize_Swift

nonisolated enum ActionIntent: Equatable, Sendable {
    case addEvent(title: String, start: Date, end: Date, isAllDay: Bool)
    case addReminder(title: String, due: Date?)
    case addGoal(title: String)
    case showAgenda(day: Date)
    case cancelEvent(near: Date?, keywords: [String])
    case moveEvent(from: Date?, to: Date, keywords: [String])
    case createImage(prompt: String)
}

nonisolated enum IntentParser {

    static func parse(_ raw: String, now: Date = .now) -> ActionIntent? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 220 else { return nil }
        let lower = text.lowercased()

        // "Create an image of …", "Draw …" (Premium).
        let imageStarts = ["create an image of ", "create an image ", "create a picture of ", "make an image of ", "make a picture of ",
                           "generate an image of ", "generate a picture of ", "generate an image ", "draw me ", "draw a ", "draw an ",
                           "draw ", "paint me ", "paint a ", "imagine ", "make an illustration of ", "create an illustration of "]
        if let start = imageStarts.first(where: { lower.hasPrefix($0) }) {
            let description = tidy(String(text.dropFirst(start.count)))
            return description.count < 3 ? nil : .createImage(prompt: capitalizedFirst(description))
        }

        // Questions about how to do something go to the AI.
        let explanations = ["how do", "how to", "how can", "why ", "explain", "what is a ", "what's a ", "teach me"]
        guard !explanations.contains(where: { lower.contains($0) }) else { return nil }

        let dates = DateFinder.matches(in: text)

        // "What's on my calendar tomorrow?"
        let agendaPhrases = ["on my calendar", "on my schedule", "my schedule", "my agenda", "what do i have", "am i free",
                             "am i busy", "my day look", "my week look", "my plans for", "my meetings", "my events"]
        let askStarts = ["what", "show", "am i", "do i", "tell me", "how's", "how is", "list", "any "]
        if agendaPhrases.contains(where: { lower.contains($0) }),
           askStarts.contains(where: { lower.hasPrefix($0) }) || lower.hasSuffix("?") {
            return .showAgenda(day: dates.first?.date ?? now)
        }

        // "Remind me to …"
        if let range = lower.range(of: "remind me") {
            let after = String(text[range.upperBound...])
            var title = remove(dates, from: after, original: text, offset: text.distance(from: text.startIndex, to: range.upperBound))
            title = stripLeading(title, words: ["to", "that", "about", "of", "i", "need", "should", "have"])
            title = tidy(title)
            guard !title.isEmpty else { return nil }
            return .addReminder(title: capitalizedFirst(title), due: dates.first.map { $0.hasTime ? $0.date : at9(on: $0.date) })
        }

        // "Add a goal to …"
        for prefix in ["add a goal to ", "add a goal of ", "add a goal ", "new goal: ", "new goal ", "set a goal to ", "set a goal ",
                       "create a goal to ", "create a goal ", "my goal is to ", "my goal is "] where lower.hasPrefix(prefix) {
            let title = tidy(String(text.dropFirst(prefix.count)))
            return title.isEmpty ? nil : .addGoal(title: capitalizedFirst(title))
        }

        // "Cancel my 3pm meeting"
        let eventNouns = ["meeting", "event", "appointment", "call", "lunch", "dinner", "breakfast", "class", "session",
                          "calendar", "interview", "party", "gym", "workout", "flight", "booking", "reservation"]
        if ["cancel ", "delete ", "remove ", "clear "].contains(where: { lower.hasPrefix($0) }),
           eventNouns.contains(where: { lower.contains($0) }) || !dates.isEmpty {
            return .cancelEvent(near: dates.first?.date, keywords: keywords(in: text, excluding: dates))
        }

        // "Move my 3pm meeting to 5pm"
        if ["move ", "reschedule ", "push ", "shift ", "change my ", "change the "].contains(where: { lower.hasPrefix($0) }),
           let target = dates.last, eventNouns.contains(where: { lower.contains($0) }) || dates.count > 1 {
            return .moveEvent(from: dates.count > 1 ? dates.first?.date : nil, to: target.date, keywords: keywords(in: text, excluding: dates))
        }

        // "Add lunch with Sam on Friday at 1pm"
        let addVerbs = ["add ", "schedule ", "book ", "put ", "create ", "set up ", "plan ", "block ", "make an appointment"]
        if addVerbs.contains(where: { lower.hasPrefix($0) }), !lower.hasPrefix("plan my"), !lower.hasPrefix("plan a trip"),
           let when = dates.first {
            var title = remove(dates, from: text, original: text, offset: 0)
            let (cleaned, duration) = extractDuration(from: title)
            title = cleaned
            for phrase in ["to my calendar", "on my calendar", "in my calendar", "to the calendar", "to calendar",
                           "on the calendar", "in the calendar", "an event for", "an event", "a reminder"] {
                title = title.replacingOccurrences(of: phrase, with: "", options: .caseInsensitive)
            }
            title = stripLeading(title, words: ["add", "schedule", "book", "put", "create", "set", "up", "plan", "block",
                                                "make", "an", "appointment", "a", "the", "my", "in"])
            title = tidy(title)
            if title.isEmpty { title = "event.default_title".localized() }
            let start = when.hasTime ? when.date : Calendar.current.startOfDay(for: when.date)
            let length = duration ?? (when.duration > 0 ? when.duration : 3600)
            return .addEvent(title: capitalizedFirst(title), start: start, end: start.addingTimeInterval(when.hasTime ? length : 86_400), isAllDay: !when.hasTime)
        }

        return nil
    }

    // MARK: - Helpers

    /// Removes the date phrases found in `original` from `text` (a suffix of it starting at `offset`).
    private static func remove(_ dates: [DateMatch], from text: String, original: String, offset: Int) -> String {
        var result = text
        for match in dates.sorted(by: { $0.range.location > $1.range.location }) {
            let start = match.range.location - offset
            guard start >= 0, start + match.range.length <= result.count else { continue }
            let lower = result.index(result.startIndex, offsetBy: start)
            let upper = result.index(lower, offsetBy: match.range.length)
            result.replaceSubrange(lower..<upper, with: " ")
        }
        return result
    }

    /// "for 2 hours" / "for 30 minutes": removed from the text, returned in seconds.
    private static func extractDuration(from text: String) -> (String, TimeInterval?) {
        let pattern = #"\bfor\s+(\d+(?:\.\d+)?)\s*(hours?|hrs?|minutes?|mins?)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let numberRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text),
              let whole = Range(match.range, in: text),
              let value = Double(text[numberRange]) else { return (text, nil) }
        let seconds = text[unitRange].lowercased().hasPrefix("h") ? value * 3600 : value * 60
        var cleaned = text
        cleaned.replaceSubrange(whole, with: " ")
        return (cleaned, seconds)
    }

    private static func stripLeading(_ text: String, words: [String]) -> String {
        var parts = text.split(separator: " ").map(String.init)
        while let first = parts.first, words.contains(first.lowercased()) { parts.removeFirst() }
        return parts.joined(separator: " ")
    }

    /// Collapses spaces and drops dangling little words at either end.
    private static func tidy(_ text: String) -> String {
        let dangling = ["at", "on", "for", "from", "by", "this", "next", "in", "to", "the", "a", "and", ",", "-", "please"]
        var parts = text
            .replacingOccurrences(of: "?", with: "")
            .replacingOccurrences(of: "!", with: "")
            .split(separator: " ").map(String.init)
        while let last = parts.last, dangling.contains(last.lowercased().trimmingCharacters(in: .punctuationCharacters)) { parts.removeLast() }
        while let first = parts.first, dangling.contains(first.lowercased()) { parts.removeFirst() }
        return parts.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .,;:"))
    }

    private static func keywords(in text: String, excluding dates: [DateMatch]) -> [String] {
        let stop: Set<String> = ["cancel", "delete", "remove", "clear", "move", "reschedule", "push", "shift", "change",
                                 "my", "the", "a", "an", "to", "at", "on", "for", "from", "in", "please", "it", "event",
                                 "calendar", "appointment", "meeting", "with", "and", "this", "next", "today", "tomorrow"]
        let stripped = remove(dates, from: text, original: text, offset: 0)
        return stripped.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 && !stop.contains($0) }
    }

    private static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    private static func at9(on date: Date) -> Date {
        Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
    }
}

// MARK: - Dates in text

/// A date mentioned in text, and where.
nonisolated struct DateMatch: Sendable {
    let date: Date
    let range: NSRange
    let duration: TimeInterval
    /// The phrase names a time of day ("3pm", "at 10:30", "tonight"), not just a day.
    let hasTime: Bool
}

/// Finds dates mentioned in text ("Saturday at 3 pm", "May 4"), on the device.
nonisolated enum DateFinder {

    static func matches(in text: String) -> [DateMatch] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, options: [], range: range).compactMap { result in
            guard let date = result.date, let phraseRange = Range(result.range, in: text) else { return nil }
            let phrase = text[phraseRange].lowercased()
            let timeWords = ["am", "pm", ":", "noon", "midnight", "morning", "afternoon", "evening", "tonight", "o'clock"]
            let hasTime = timeWords.contains { phrase.contains($0) } || phrase.range(of: #"\bat \d"#, options: .regularExpression) != nil
            return DateMatch(date: date, range: result.range, duration: result.duration, hasTime: hasTime)
        }
    }

    static func firstDate(in text: String) -> Date? {
        matches(in: text).first?.date
    }
}
