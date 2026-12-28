//
//  ChatController.swift
//  Lumi
//
//  Talks to Lumi. Owns the active conversation, the draft, what is waiting for
//  an answer, and Lumi's mood. All networking goes through the ready-made
//  `ChatbotAPIClient`; this type only builds the history, stores the turns
//  and turns errors into something a person can act on.
//

import Foundation
import Localize_Swift
import Observation
import SwiftUI
import UIKit
import OSLog

/// The composer's image mode ("Image" chip): the next message becomes a picture.
struct ImageDraft: Equatable {
    var style: ImageStyle = .auto
    var aspect: ImageAspect = .square
}

@Observable
final class ChatController {

    // MARK: - State

    /// The conversation on screen; nil is a fresh, empty chat.
    private(set) var activeConversationID: UUID?

    /// Text in the composer.
    var draft = ""

    /// Conversations waiting for Lumi's answer.
    private(set) var pendingConversationIDs: Set<UUID> = []

    /// Image cards whose picture is being created right now.
    private(set) var creatingImageMessageIDs: Set<UUID> = []

    /// Image mode in the composer; nil when off.
    var imageDraft: ImageDraft?

    /// The answer that just arrived: revealed word by word, once.
    private(set) var freshReplyID: UUID?

    /// How Lumi looks right now in chat.
    private(set) var mood: LumiMood = .idle

    /// Bumped when the composer should take focus (an idea was picked, "Edit").
    private(set) var focusRequest = 0

    /// Bumped while content grows, so the list stays pinned to the bottom.
    private(set) var scrollRequest = 0

    /// Voice mode speaks answers itself; chat's auto-read stays quiet meanwhile.
    var isVoiceModeActive = false

    /// Files and photos waiting in the composer.
    private(set) var pendingAttachments: [PendingAttachment] = []

    var isReadingAttachments: Bool { pendingAttachments.contains { $0.isReading } }
    var readyAttachments: [(MessageAttachment, String)] { pendingAttachments.compactMap(\.ready) }

    // MARK: - Dependencies

    @ObservationIgnored private let store: ConversationStore
    @ObservationIgnored private let account: AccountStore
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let speech: SpeechSynthesizer
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let haptics: HapticManager
    @ObservationIgnored private let calendar: CalendarService
    @ObservationIgnored private let goals: GoalStore
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let ai: AIService
    @ObservationIgnored private let images: ImageService
    @ObservationIgnored private var moodTask: Task<Void, Never>?

    init(
        store: ConversationStore,
        account: AccountStore,
        router: AppRouter,
        speech: SpeechSynthesizer,
        calendar: CalendarService,
        goals: GoalStore,
        ai: AIService,
        images: ImageService,
        settings: AppSettings = .shared,
        haptics: HapticManager = .shared,
        toasts: ToastCenter = .shared
    ) {
        self.store = store
        self.account = account
        self.router = router
        self.speech = speech
        self.calendar = calendar
        self.goals = goals
        self.ai = ai
        self.images = images
        self.settings = settings
        self.haptics = haptics
        self.toasts = toasts
    }

    // MARK: - Derived

    var activeConversation: Conversation? { store.conversation(id: activeConversationID) }

    var isThinking: Bool {
        guard let activeConversationID else { return false }
        return pendingConversationIDs.contains(activeConversationID)
    }

    func isPending(_ conversationID: UUID) -> Bool { pendingConversationIDs.contains(conversationID) }

    // MARK: - Navigation

    /// A suggestion chip's text and the action it stands for. The on-device
    /// `IntentParser` reads English only, so in other languages the chip's
    /// translated text carries its action with it while it is sent unchanged.
    @ObservationIgnored private var prefilledIntent: (text: String, intent: ActionIntent)?

    /// Opens an empty chat, optionally with text ready in the composer.
    func startNewChat(prefill: String = "", intent: ActionIntent? = nil) {
        speech.stop()
        prefilledIntent = intent.map { (prefill, $0) }
        withAnimation(AppAnimation.transition) {
            activeConversationID = nil
            draft = prefill
        }
        router.open(.chat)
        if !prefill.isEmpty { focusRequest += 1 }
    }

    func open(_ conversationID: UUID) {
        speech.stop()
        withAnimation(AppAnimation.transition) {
            activeConversationID = conversationID
            draft = ""
        }
        router.open(.chat)
    }

    /// Puts a message's text back in the composer.
    func edit(_ text: String) {
        draft = text
        focusRequest += 1
    }

    /// Turns the composer into "describe an image" (optionally with a prompt to reuse).
    func startImageMode(prompt: String = "", style: ImageStyle = .auto, aspect: ImageAspect = .square) {
        withAnimation(AppAnimation.bouncy) { imageDraft = ImageDraft(style: style, aspect: aspect) }
        if !prompt.isEmpty { draft = prompt }
        focusRequest += 1
        haptics.play(.selection)
    }

    func endImageMode() {
        withAnimation(AppAnimation.bouncy) { imageDraft = nil }
        haptics.play(.toggleOff)
    }

    func deleteConversation(_ conversationID: UUID) {
        if conversationID == activeConversationID {
            withAnimation(AppAnimation.transition) { activeConversationID = nil }
        }
        store.delete(conversationID)
    }

    func deleteAllConversations() {
        withAnimation(AppAnimation.transition) { activeConversationID = nil }
        store.deleteAll()
    }

    func deleteMessage(_ messageID: UUID, in conversationID: UUID) {
        store.update(conversationID, touch: false) { conversation in
            conversation.messages.removeAll { $0.id == messageID }
        }
        if store.conversation(id: conversationID)?.messages.isEmpty == true {
            deleteConversation(conversationID)
        }
    }

    // MARK: - Sending

    /// Sends what is in the composer, with any attachments that were read.
    func sendDraft() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let attachments = readyAttachments
        guard !text.isEmpty || !attachments.isEmpty, !isThinking, !isReadingAttachments else {
            haptics.play(.rejected)
            return
        }
        draft = ""
        let chipIntent = prefilledIntent.flatMap { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) == text ? $0.intent : nil }
        prefilledIntent = nil
        withAnimation(AppAnimation.snappy) { pendingAttachments.removeAll() }
        // Image mode: the text is the picture's description (Premium; never the chat AI).
        if let options = imageDraft, attachments.isEmpty {
            ai.report("🖼️ Image request from the composer. No chat AI used.")
            let prompt = text.prefix(1).uppercased() + text.dropFirst()
            Task { await handle(.createImage(prompt: prompt), saying: text, imageOptions: options) }
            return
        }
        // Requests Lumi can carry out on the phone (calendar, reminders, goals)
        // are handled here: no API call, no free message used.
        if attachments.isEmpty, let intent = IntentParser.parse(text) ?? chipIntent {
            ai.report("📅 Handled on the phone (calendar / reminders / goals / images). No chat AI used.")
            Task { await handle(intent, saying: text) }
            return
        }
        Task { await send(text, attachments: attachments) }
    }

    /// Sends a message in the active conversation (starting one if needed) and
    /// returns Lumi's answer, or nil if it failed (the failure is shown in chat).
    @discardableResult
    func send(_ text: String, attachments: [(MessageAttachment, String)] = []) async -> String? {
        if let verdict = ContentSafety.check(text, for: .chat) {
            return blockRequest(text, attachments: attachments, verdict: verdict)
        }
        var conversation = activeConversation ?? Conversation()
        let message = ChatMessage(
            role: .user,
            text: text,
            attachments: attachments.map(\.0),
            promptText: Self.prompt(text: text, attachments: attachments)
        )
        conversation.messages.append(message)
        if !conversation.hasCustomTitle, conversation.title.isEmpty {
            conversation.title = Conversation.title(from: text.isEmpty ? (attachments.first?.0.name ?? "") : text)
        }
        store.upsert(conversation)
        withAnimation(AppAnimation.transition) { activeConversationID = conversation.id }
        haptics.play(.messageSent)
        speech.stop()
        return await requestReply(to: message.id, in: conversation.id)
    }

    /// A request the app's content filter stopped (App Review 1.2): shown with Nexa's answer
    /// that it can't help, nothing sent, and left out of the history.
    private func blockRequest(_ text: String, attachments: [(MessageAttachment, String)], verdict: ContentSafety.Verdict) -> String {
        ai.report("🛡️ Message blocked on the device (\(verdict.category.rawValue)). Nothing sent.")
        SafetyStrikes.record()
        var conversation = activeConversation ?? Conversation()
        var message = ChatMessage(role: .user, text: text, attachments: attachments.map(\.0))
        message.isSafetyBlocked = true
        let replyText = "safety.blocked.chat".localized()
        var reply = ChatMessage(role: .assistant, text: replyText)
        reply.isSafetyBlocked = true
        conversation.messages.append(contentsOf: [message, reply])
        if !conversation.hasCustomTitle, conversation.title.isEmpty {
            conversation.title = "chat.untitled".localized()
        }
        store.upsert(conversation)
        withAnimation(AppAnimation.transition) { activeConversationID = conversation.id }
        haptics.play(.warning)
        setMood(.idle)
        return replyText
    }

    /// Hides an answer the user reported (it stays out of the history too).
    func markReported(_ messageID: UUID, in conversationID: UUID) {
        store.update(conversationID, touch: false) { conversation in
            guard let index = conversation.messages.firstIndex(where: { $0.id == messageID }) else { return }
            conversation.messages[index].isReported = true
        }
    }

    /// Sends a failed message again. It moves to the end of the chat first, so
    /// the answer lands right under it.
    func retry(_ messageID: UUID, in conversationID: UUID) {
        guard !isPending(conversationID),
              var conversation = store.conversation(id: conversationID),
              let index = conversation.messages.firstIndex(where: { $0.id == messageID }) else { return }
        var message = conversation.messages.remove(at: index)
        message.status = .sent
        message.errorText = nil
        message.needsPremium = false
        message.createdAt = .now
        conversation.messages.append(message)
        store.upsert(conversation)
        haptics.play(.messageSent)
        Task { await requestReply(to: message.id, in: conversationID) }
    }

    /// Asks again for the last answer of a conversation.
    func regenerate(in conversationID: UUID) {
        guard !isPending(conversationID),
              var conversation = store.conversation(id: conversationID),
              conversation.messages.last?.role == .assistant,
              conversation.messages.last?.isSafetyBlocked != true else { return }
        conversation.messages.removeLast()
        guard let userMessage = conversation.messages.last, userMessage.role == .user else { return }
        store.upsert(conversation)
        speech.stop()
        haptics.play(.buttonRelease)
        Task { await requestReply(to: userMessage.id, in: conversationID) }
    }

    // MARK: - Actions on the phone

    /// Answers a recognised request with a card the user approves (or a live agenda).
    private func handle(_ intent: ActionIntent, saying text: String, in existing: UUID? = nil, imageOptions: ImageDraft? = nil) async {
        var conversation = store.conversation(id: existing) ?? activeConversation ?? Conversation()
        if existing == nil {
            conversation.messages.append(ChatMessage(role: .user, text: text))
            if !conversation.hasCustomTitle, conversation.title.isEmpty {
                conversation.title = Conversation.title(from: text)
            }
            store.upsert(conversation)
            withAnimation(AppAnimation.transition) { activeConversationID = conversation.id }
            haptics.play(.messageSent)
        }

        // A short "thinking" beat, so the answer feels considered.
        withAnimation(AppAnimation.standard) { _ = pendingConversationIDs.insert(conversation.id) }
        setMood(.thinking)
        try? await Task.sleep(for: .seconds(0.7))
        let planned = await plan(intent, sourceText: text)
        let reply = planned.0
        var action = planned.1
        if action.kind == .createImage, let imageOptions {
            action.imageStyle = imageOptions.style.rawValue
            action.imageAspect = imageOptions.aspect.rawValue
        }
        withAnimation(AppAnimation.standard) { _ = pendingConversationIDs.remove(conversation.id) }

        let answer = ChatMessage(role: .assistant, text: reply, action: action)
        store.update(conversation.id) { $0.messages.append(answer) }
        if conversation.id == activeConversationID { freshReplyID = answer.id }
        haptics.play(.replyArrived)
        setMood(.happy, thenIdleAfter: 2)

        // Premium images start right away; the card shows the progress.
        // Free users too when the prompt breaks the content rules: the filter answers, not the paywall.
        if action.kind == .createImage, action.state == .pending,
           account.isPremium || ContentSafety.check(action.title, for: .image) != nil || SafetyStrikes.pausedUntil() != nil {
            createImage(for: answer.id, in: conversation.id, action: action)
        }
    }

    /// An image card's style and shape.
    static func imageOptions(of action: AssistantAction) -> ImageDraft {
        ImageDraft(style: action.imageStyle.flatMap(ImageStyle.init(rawValue:)) ?? .auto,
                   aspect: action.imageAspect.flatMap(ImageAspect.init(rawValue:)) ?? .square)
    }

    /// Creates the image of a card and puts it in the chat.
    private func createImage(for messageID: UUID, in conversationID: UUID, action: AssistantAction) {
        let options = Self.imageOptions(of: action)
        let prompt = action.title
        guard !creatingImageMessageIDs.contains(messageID) else { return }
        withAnimation(AppAnimation.standard) { _ = creatingImageMessageIDs.insert(messageID) }
        Task {
            defer { withAnimation(AppAnimation.standard) { _ = creatingImageMessageIDs.remove(messageID) } }
            setMood(.thinking)
            do {
                let image = try await images.generate(prompt: prompt, style: options.style, aspect: options.aspect)
                store.update(conversationID, touch: false) { conversation in
                    guard let index = conversation.messages.firstIndex(where: { $0.id == messageID }) else { return }
                    conversation.messages[index].imageID = image.id
                    conversation.messages[index].action?.state = .done
                    conversation.messages[index].text = "action.create_image.done_reply".localized()
                }
                setMood(.happy, thenIdleAfter: 2)
            } catch {
                let message = (error as? ImageService.Failure)?.message ?? "error.generic".localized()
                setAction(of: messageID, in: conversationID) {
                    $0.state = .failed
                    $0.failure = message
                }
                if ContentSafety.check(prompt, for: .image) != nil || SafetyStrikes.pausedUntil() != nil {
                    store.update(conversationID, touch: false) { conversation in
                        guard let index = conversation.messages.firstIndex(where: { $0.id == messageID }) else { return }
                        conversation.messages[index].text = "action.create_image.blocked_reply".localized()
                    }
                }
                setMood(.idle)
            }
        }
    }

    /// "Try again" / "Create" on an image card.
    func retryImage(_ messageID: UUID, in conversationID: UUID) {
        guard let action = action(of: messageID, in: conversationID),
              ContentSafety.check(action.title, for: .image) == nil else { return }
        guard account.isPremium else {
            router.present(.paywall)
            return
        }
        setAction(of: messageID, in: conversationID) {
            $0.state = .pending
            $0.failure = nil
        }
        createImage(for: messageID, in: conversationID, action: action)
    }

    /// The words and the card for a request.
    private func plan(_ intent: ActionIntent, sourceText: String) async -> (String, AssistantAction) {
        switch intent {
        case let .addEvent(title, start, end, isAllDay):
            return ("action.add_event.reply".localized(),
                    AssistantAction(kind: .addEvent, title: title, start: start, end: end, isAllDay: isAllDay))

        case let .addReminder(title, due):
            return ("action.add_reminder.reply".localized(),
                    AssistantAction(kind: .addReminder, title: title, start: due))

        case let .addGoal(title):
            return ("action.add_goal.reply".localized(), AssistantAction(kind: .addGoal, title: title))

        case let .createImage(prompt):
            let reply = (account.isPremium ? "action.create_image.reply" : "action.create_image.premium").localized()
            return (reply, AssistantAction(kind: .createImage, title: prompt))

        case let .showAgenda(day):
            guard calendar.eventsAccess == .granted else {
                return ("action.needs_access.reply".localized(),
                        AssistantAction(kind: .needsCalendarAccess, title: "", sourceText: sourceText))
            }
            await calendar.reload()
            let count = calendar.events(on: day).count
            let dayName = Self.dayName(day)
            let reply: String = switch count {
            case 0: String(format: "action.agenda.none".localized(), dayName)
            case 1: String(format: "action.agenda.one".localized(), dayName)
            default: String(format: "action.agenda.many".localized(), count, dayName)
            }
            return (reply, AssistantAction(kind: .agenda, state: .done, title: "", start: day))

        case let .cancelEvent(near, keywords), let .moveEvent(near, _, keywords):
            guard calendar.eventsAccess == .granted else {
                return ("action.needs_access.reply".localized(),
                        AssistantAction(kind: .needsCalendarAccess, title: "", sourceText: sourceText))
            }
            await calendar.reload()
            guard let event = calendar.findEvent(near: near, keywords: keywords) else {
                return ("action.not_found.reply".localized(),
                        AssistantAction(kind: .agenda, state: .done, title: "", start: near ?? .now))
            }
            if case let .moveEvent(_, to, _) = intent {
                // "to 5pm" keeps the event's day unless another day was named.
                let newStart = Self.combine(day: Calendar.current.isDate(to, inSameDayAs: .now) && !Calendar.current.isDate(event.start, inSameDayAs: .now) ? event.start : to, time: to)
                return ("action.move_event.reply".localized(),
                        AssistantAction(kind: .moveEvent, title: event.title, start: event.start, end: event.end,
                                        isAllDay: event.isAllDay, eventID: event.eventIdentifier, newStart: newStart))
            }
            return ("action.cancel_event.reply".localized(),
                    AssistantAction(kind: .cancelEvent, title: event.title, start: event.start, end: event.end,
                                    isAllDay: event.isAllDay, eventID: event.eventIdentifier))
        }
    }

    /// The user tapped Allow.
    func perform(_ messageID: UUID, in conversationID: UUID) {
        guard let action = action(of: messageID, in: conversationID), action.state == .pending else { return }
        Task {
            let result: AssistantAction.State
            var failure: String?
            switch action.kind {
            case .addEvent, .moveEvent, .cancelEvent:
                guard await calendar.ensureEventsAccess() else {
                    result = .failed
                    failure = "action.error.calendar_access".localized()
                    break
                }
                do {
                    switch action.kind {
                    case .addEvent:
                        let start = action.start ?? .now
                        try calendar.addEvent(title: action.title, start: start, end: action.end ?? start.addingTimeInterval(3600), isAllDay: action.isAllDay)
                    case .moveEvent:
                        try calendar.moveEvent(action.eventID ?? "", to: action.newStart ?? .now)
                    default:
                        try calendar.deleteEvent(action.eventID ?? "")
                    }
                    result = .done
                    await calendar.reload()
                } catch {
                    result = .failed
                    failure = "action.error.generic".localized()
                }
            case .addReminder:
                let saved = await calendar.addReminder(title: action.title, due: action.start)
                result = saved ? .done : .failed
                failure = saved ? nil : "reminders.error".localized()
            case .addGoal:
                goals.save(Goal(title: action.title, category: .learning))
                result = .done
            case .agenda, .needsCalendarAccess, .createImage:
                return
            }
            setAction(of: messageID, in: conversationID) {
                $0.state = result
                $0.failure = failure
            }
            if result == .done {
                haptics.play(.celebrate)
                setMood(.happy, thenIdleAfter: 1.8)
                toasts.show(Self.doneToast(for: action.kind), symbol: "checkmark.circle.fill")
            } else {
                haptics.play(.error)
            }
        }
    }

    /// The user tapped Deny.
    func decline(_ messageID: UUID, in conversationID: UUID) {
        haptics.play(.toggleOff)
        setAction(of: messageID, in: conversationID) { $0.state = .declined }
    }

    /// The user tapped Edit: open the full editor instead.
    func editAction(_ messageID: UUID, in conversationID: UUID) {
        guard let action = action(of: messageID, in: conversationID) else { return }
        switch action.kind {
        case .addEvent:
            setAction(of: messageID, in: conversationID) { $0.state = .declined }
            router.present(.addEvent(EventDraft(title: action.title, start: action.start, notes: nil)))
        case .addReminder:
            setAction(of: messageID, in: conversationID) { $0.state = .declined }
            router.present(.addReminder(ReminderDraft(title: action.title, due: action.start)))
        default:
            break
        }
    }

    /// "Connect calendar" on a card: asks for access, then answers the request again.
    func connectCalendar(for messageID: UUID, in conversationID: UUID) {
        guard let action = action(of: messageID, in: conversationID) else { return }
        Task {
            guard await calendar.requestEvents() else {
                setAction(of: messageID, in: conversationID) {
                    $0.state = .failed
                    $0.failure = "action.error.calendar_access".localized()
                }
                return
            }
            setAction(of: messageID, in: conversationID) { $0.state = .done }
            if let text = action.sourceText, let intent = IntentParser.parse(text) {
                await handle(intent, saying: text, in: conversationID)
            }
        }
    }

    private func action(of messageID: UUID, in conversationID: UUID) -> AssistantAction? {
        store.conversation(id: conversationID)?.messages.first { $0.id == messageID }?.action
    }

    private func setAction(of messageID: UUID, in conversationID: UUID, _ change: @escaping (inout AssistantAction) -> Void) {
        withAnimation(AppAnimation.bouncy) {
            store.update(conversationID, touch: false) { conversation in
                guard let index = conversation.messages.firstIndex(where: { $0.id == messageID }),
                      var action = conversation.messages[index].action else { return }
                change(&action)
                conversation.messages[index].action = action
            }
        }
    }

    private static func doneToast(for kind: AssistantAction.Kind) -> String {
        switch kind {
        case .addEvent: "toast.event_added"
        case .addReminder: "toast.reminder_added"
        case .addGoal: "toast.goal_created"
        case .moveEvent: "toast.event_moved"
        case .cancelEvent: "toast.event_cancelled"
        case .agenda, .needsCalendarAccess: "toast.copied"
        case .createImage: "toast.image_created"
        }
    }

    /// "today", "tomorrow" or "Friday, 26 December".
    static func dayName(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "action.today".localized() }
        if Calendar.current.isDateInTomorrow(day) { return "action.tomorrow".localized() }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    /// The day of `day` at the time of `time`.
    private static func combine(day: Date, time: Date) -> Date {
        let calendar = Calendar.current
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(bySettingHour: parts.hour ?? 9, minute: parts.minute ?? 0, second: 0, of: day) ?? time
    }

    // MARK: - Attachments

    /// Reads a file the user picked and adds it to the composer.
    func attachFile(at url: URL) {
        let pending = PendingAttachment(name: url.lastPathComponent, kind: url.pathExtension.lowercased() == "pdf" ? .pdf : .text)
        add(pending) { try await AttachmentReader.read(fileAt: url) }
    }

    /// Reads the text in a photo and adds it to the composer.
    func attachImage(_ data: Data, name: String) {
        var pending = PendingAttachment(name: name, kind: .image)
        pending.thumbnail = data.count < 20_000_000 ? UIImage(data: data)?.preparingThumbnail(of: CGSize(width: 160, height: 160))?.jpegData(compressionQuality: 0.7) : nil
        add(pending) { try await AttachmentReader.read(imageData: data, name: name) }
    }

    func removeAttachment(_ id: UUID) {
        withAnimation(AppAnimation.snappy) { pendingAttachments.removeAll { $0.id == id } }
    }

    private func add(_ pending: PendingAttachment, read: @escaping () async throws -> AttachmentReader.Result) {
        haptics.play(.light)
        withAnimation(AppAnimation.bouncy) { pendingAttachments.append(pending) }
        focusRequest += 1
        Task {
            let state: PendingAttachment.State
            do {
                let result = try await read()
                state = .ready(result.attachment, result.text)
                haptics.play(.success)
            } catch AttachmentReader.Failure.noText {
                state = .failed((pending.kind == .image ? "attachments.error.no_text_image" : "attachments.error.no_text").localized())
                haptics.play(.error)
            } catch AttachmentReader.Failure.unsupported {
                state = .failed("attachments.error.unsupported".localized())
                haptics.play(.error)
            } catch {
                state = .failed("attachments.error.unreadable".localized())
                haptics.play(.error)
            }
            guard let index = pendingAttachments.firstIndex(where: { $0.id == pending.id }) else { return }
            withAnimation(AppAnimation.bouncy) { pendingAttachments[index].state = state }
        }
    }

    /// The API's documented default size of one message (4,000 characters).
    /// Attachment text is trimmed to fit; if the owner lowers the limit, the
    /// server answers `message_too_long` and the user sees it.
    static let messageBudget = 4_000

    /// The typed text followed by each attachment's text, trimmed to fit.
    static func prompt(text: String, attachments: [(MessageAttachment, String)]) -> String? {
        guard !attachments.isEmpty else { return nil }
        var prompt = text.isEmpty ? "attachments.default_prompt".localized() : text
        let headers = attachments.reduce(0) { $0 + $1.0.name.count + 12 }
        let room = max(messageBudget - prompt.count - headers, 400)
        let share = room / attachments.count
        for (attachment, content) in attachments {
            var body = content
            if body.count > share {
                body = String(body.prefix(share)) + "\n" + "attachments.trimmed".localized()
            }
            prompt += "\n\n--- \(attachment.name) ---\n" + body
        }
        return prompt
    }

    // MARK: - The request

    private func requestReply(to userMessageID: UUID, in conversationID: UUID) async -> String? {
        guard let conversation = store.conversation(id: conversationID),
              let index = conversation.messages.firstIndex(where: { $0.id == userMessageID }) else { return nil }

        let text = conversation.messages[index].apiText
        let earlier = Array(conversation.messages[..<index])

        withAnimation(AppAnimation.standard) { _ = pendingConversationIDs.insert(conversationID) }
        setMood(.thinking)
        defer {
            withAnimation(AppAnimation.standard) { _ = pendingConversationIDs.remove(conversationID) }
        }

        // Apple Intelligence on the device where it can, the Chatbot API otherwise.
        do {
            let answer = try await ai.answer(text, history: HistoryBuilder.turns(from: earlier))
            deliver(answer, to: conversationID)
            return answer.text
        } catch {
            fail(userMessageID, in: conversationID, with: error)
            return nil
        }
    }

    private func deliver(_ reply: AIService.Answer, to conversationID: UUID) {
        let answer = ChatMessage(role: .assistant, text: reply.text)
        store.update(conversationID) { $0.messages.append(answer) }
        if let plan = reply.plan { account.apply(plan) }
        if conversationID == activeConversationID { freshReplyID = answer.id }
        haptics.play(.replyArrived)
        setMood(.happy, thenIdleAfter: 2.2)
        if settings.autoReadReplies, !isVoiceModeActive {
            speech.speak(reply.text, id: answer.id)
        }
    }

    private func fail(_ userMessageID: UUID, in conversationID: UUID, with error: any Error) {
        let failure = ChatFailure(error)
        if let plan = failure.plan { account.apply(plan) }
        store.update(conversationID, touch: false) { conversation in
            guard let index = conversation.messages.firstIndex(where: { $0.id == userMessageID }) else { return }
            conversation.messages[index].status = .failed
            conversation.messages[index].errorText = failure.text
            conversation.messages[index].needsPremium = failure.needsPremium
        }
        haptics.play(.error)
        setMood(.idle)
        AppLog.chat.notice("Chat failed: \(failure.code, privacy: .public)")
        // Voice mode is a cover of its own: it shows the limit with an Upgrade button instead.
        if failure.needsPremium, !isVoiceModeActive { router.present(.paywall) }
    }

    // MARK: - Reveal

    /// Called by the row when it starts revealing the fresh answer.
    func didStartRevealing(_ messageID: UUID) {
        if freshReplyID == messageID { freshReplyID = nil }
    }

    /// Called while a reply reveals, to keep it in view.
    func revealProgressed() { scrollRequest += 1 }

    // MARK: - Mood

    func setMood(_ mood: LumiMood, thenIdleAfter seconds: Double? = nil) {
        moodTask?.cancel()
        self.mood = mood
        guard let seconds else { return }
        moodTask = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self.mood = self.isThinking ? .thinking : .idle
        }
    }

    /// Lumi was tapped.
    func poke() {
        haptics.play(.poke)
        guard !isThinking else { return }
        setMood(.happy, thenIdleAfter: 1.6)
    }
}

// MARK: - History

/// Picks the earlier turns to send with a message.
///
/// Only complete exchanges (a delivered user message followed by Lumi's answer)
/// are sent, newest first until the budget is used, then returned oldest
/// first. The budget is the API's documented default (20 turns, 24,000
/// characters); if the owner lowers it the server answers `history_too_long`
/// and the controller retries with half.
enum HistoryBuilder {

    static func turns(
        from messages: [ChatMessage],
        maxTurns: Int = 20,
        maxCharacters: Int = 24_000
    ) -> [ChatbotTurn] {
        var pairs: [(ChatMessage, ChatMessage)] = []
        var index = 0
        while index < messages.count - 1 {
            let first = messages[index]
            let second = messages[index + 1]
            if first.role == .user, first.status == .sent, second.role == .assistant, second.action == nil,
               first.isSafetyBlocked != true, second.isSafetyBlocked != true, second.isReported != true {
                pairs.append((first, second))
                index += 2
            } else {
                index += 1
            }
        }

        var picked: [(ChatMessage, ChatMessage)] = []
        var characters = 0
        for pair in pairs.reversed() {
            let size = pair.0.apiText.count + pair.1.apiText.count
            guard (picked.count + 1) * 2 <= maxTurns, characters + size <= maxCharacters else { break }
            picked.append(pair)
            characters += size
        }

        return picked.reversed().flatMap { pair in
            [ChatbotTurn(role: "user", text: pair.0.apiText), ChatbotTurn(role: "model", text: pair.1.apiText)]
        }
    }
}

// MARK: - Errors

/// An API or network error, turned into words and a next step.
struct ChatFailure {
    let code: String
    let text: String
    let needsPremium: Bool
    let plan: ChatbotPlan?

    init(_ error: any Error) {
        switch error {
        case is AIConsent.Declined:
            code = "consent_declined"
            text = "consent.error".localized()
            needsPremium = false
            plan = nil
        case is AIService.DailyLimitReached:
            code = "daily_limit_on_device"
            text = "error.daily_free_limit".localized()
            needsPremium = true
            plan = nil
        case let ChatbotError.server(_, code, _, plan):
            self.code = code
            self.plan = plan
            self.needsPremium = code == "free_limit_reached" || code == "purchase_expired" || code == "purchase_refunded"
            self.text = Self.text(forCode: code)
        case ChatbotError.badResponseSignature:
            code = "bad_response_signature"
            text = "error.security".localized()
            needsPremium = false
            plan = nil
        case let urlError as URLError:
            code = "url_\(urlError.code.rawValue)"
            text = urlError.code == .cancelled ? "error.secure_connection".localized() : "error.network".localized()
            needsPremium = false
            plan = nil
        default:
            code = "unknown"
            text = "error.generic".localized()
            needsPremium = false
            plan = nil
        }
    }

    private static func text(forCode code: String) -> String {
        let key: String = switch code {
        case "free_limit_reached": "error.free_limit"
        case "purchase_expired", "purchase_refunded": "error.premium_ended"
        case "premium_daily_limit_reached": "error.daily_limit"
        case "ai_unavailable": "error.ai_unavailable"
        case "rate_limited": "error.rate_limited"
        case "message_too_long": "error.message_too_long"
        case "history_too_long", "body_too_large": "error.history_too_long"
        case "empty_message": "error.empty_message"
        case "app_disabled": "error.app_disabled"
        case "device_revoked": "error.device_revoked"
        case "forbidden": "error.forbidden"
        case "app_key_retired", "app_key_spare", "unknown_app_key": "error.update_app"
        default: "error.generic"
        }
        return key.localized()
    }
}

// MARK: - Pending attachment

/// A file or photo in the composer, while it is read and once it is ready.
struct PendingAttachment: Identifiable, Equatable {

    enum State: Equatable {
        case reading
        case ready(MessageAttachment, String)
        case failed(String)
    }

    let id = UUID()
    let name: String
    let kind: MessageAttachment.Kind
    var thumbnail: Data?
    var state: State = .reading

    var isReading: Bool { state == .reading }

    var ready: (MessageAttachment, String)? {
        if case let .ready(attachment, text) = state { return (attachment, text) }
        return nil
    }

    var failure: String? {
        if case let .failed(message) = state { return message }
        return nil
    }
}
