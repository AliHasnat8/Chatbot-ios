//
//  DebugSamples.swift
//  Lumi
//
//  Debug builds only: a sample conversation for checking the chat screen
//  without calling the API. LUMI_DEMO_CHAT=1 inserts it and opens it.
//

#if DEBUG
import EventKit
import Foundation
import Localize_Swift
import Security

enum DebugSamples {

    static func insertSampleChat(into services: AppServices) {
        let conversation = Conversation(
            title: "Weekend in Lisbon",
            messages: [
                ChatMessage(role: .user, text: "Plan a relaxing 2-day weekend in Lisbon for me"),
                ChatMessage(role: .assistant, text: """
                Here's a calm, easy-going plan for **Lisbon** 🌿

                ### Saturday
                - **Morning:** coffee and *pastéis de nata* in Belém
                - **Afternoon:** stroll along the river to the LX Factory
                - **Evening:** sunset at Miradouro da Graça

                ### Sunday
                1. Slow breakfast in Príncipe Real
                2. Tram 28 through Alfama
                3. Early dinner with fresh grilled fish

                > Tip: wear comfy shoes, the hills are real!
                """),
                ChatMessage(
                    role: .user,
                    text: "Here's my flight confirmation. When should I leave for the airport?",
                    attachments: [MessageAttachment(kind: .pdf, name: "Flight-TP1351.pdf", characterCount: 1_284)]
                ),
                ChatMessage(role: .assistant, text: "Your flight leaves **Saturday at 10:40 am** from Terminal 1. Leave home by **8:15 am** to be at the airport two hours early."),
                ChatMessage(role: .user, text: "Can you make a packing list?"),
                ChatMessage(role: .assistant, text: """
                Of course! Pack light:

                | Item | Why |
                |---|---|
                | Comfy sneakers | Cobblestones |
                | Light jacket | Breezy evenings |
                | Sunglasses | Lots of sun |

                Want me to add anything else?
                """)
            ]
        )
        services.conversations.upsert(conversation)
        services.chat.open(conversation.id)
    }

    /// LUMI_DEMO_ATTACH=1: a text file waiting in the composer.
    static func attachSampleFile(into services: AppServices) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Meeting notes.txt")
        let notes = "Team sync, Monday\n- Launch moved to the 14th\n- Sara owns the press kit\n- Budget review on Friday"
        try? notes.write(to: url, atomically: true, encoding: .utf8)
        services.chat.attachFile(at: url)
    }

    /// LUMI_DEMO_EVENTS=1: three events today in the simulator's calendar, once.
    /// LUMI_DEMO_EVENTS=1 adds three events today; `=tomorrow` (or a number of days ≥ 2) adds them later (store screenshots).
    static func insertSampleEvents(into calendar: CalendarService, daysAhead: Int = 0) async {
        let day = Calendar.current.date(byAdding: .day, value: daysAhead, to: Calendar.current.startOfDay(for: .now)) ?? .now
        guard calendar.eventsAccess == .granted, calendar.events(on: day).isEmpty,
              let target = calendar.store.defaultCalendarForNewEvents else { return }
        let today = day
        for (hour, length, title) in [(9, 1.0, "Team stand-up"), (13, 1.5, "Lunch with Sam"), (17, 1.0, "Gym")] {
            let event = EKEvent(eventStore: calendar.store)
            event.title = title
            event.calendar = target
            event.startDate = Calendar.current.date(byAdding: .hour, value: hour, to: today)
            event.endDate = event.startDate.addingTimeInterval(length * 3600)
            try? calendar.store.save(event, span: .thisEvent, commit: true)
        }
        await calendar.reload()
    }

    /// LUMI_PRINT_DEVICE=1: prints this install's anonymous device id (for
    /// `chatbot-api premium dev_… --days 1`). The id is not a secret; no keys or tokens are read.
    static func printDeviceID() {
        let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "chatbot-api",
                                      kSecAttrAccount: "device-id", kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let id = String(data: data, encoding: .utf8) else {
            print("[Nexa AI] Device id (debug): not registered yet")
            return
        }
        print("[Nexa AI] Device id (debug): \(id)")
    }

    /// LUMI_DEMO_IMAGE='prompt|style|aspect': creates one image from the Images
    /// screen's service (a real request when the server says Premium).
    static func createSampleImage(_ spec: String, services: AppServices) async {
        let parts = spec.split(separator: "|").map(String.init)
        guard let prompt = parts.first else { return }
        let style = parts.count > 1 ? ImageStyle(rawValue: parts[1]) ?? .auto : .auto
        let aspect = parts.count > 2 ? ImageAspect(rawValue: parts[2]) ?? .square : .square
        do {
            let image = try await services.images.generate(prompt: prompt, style: style, aspect: aspect)
            print("[Nexa AI] Debug image saved: \(image.style.rawValue), \(image.aspect.rawValue).")
        } catch {
            print("[Nexa AI] Debug image failed: \((error as? ImageService.Failure)?.message ?? "\(type(of: error))")")
        }
    }

    // MARK: - App Store screenshots (LUMI_SHOWCASE)

    /// LUMI_SHOWCASE=chat | image | goals | goal: clean demo content for the
    /// store screenshots. Debug builds only; nothing is sent anywhere.
    static func showcase(_ name: String, services: AppServices, router: AppRouter) {
        switch name {
        case "chat":
            let conversation = Conversation(title: "Weekend in Lisbon", messages: [
                ChatMessage(role: .user, text: "Plan a relaxing 2-day weekend in Lisbon"),
                ChatMessage(role: .assistant, text: """
                Here's a calm, easy-going plan for **Lisbon** 🌿

                ### Saturday
                - **Morning:** coffee and *pastéis de nata* in Belém
                - **Afternoon:** stroll along the river to the LX Factory
                - **Evening:** sunset at Miradouro da Graça

                ### Sunday
                1. Slow breakfast in Príncipe Real
                2. Tram 28 through Alfama
                3. Early dinner with fresh grilled fish

                > Tip: wear comfy shoes, the hills are real!
                """)
            ])
            services.conversations.upsert(conversation)
            services.chat.open(conversation.id)
        case "image":
            guard let image = services.imageStore.images.first(where: { $0.aspect == .portrait }) ?? services.imageStore.images.first else { return }
            var action = AssistantAction(kind: .createImage, state: .done, title: image.prompt)
            action.imageStyle = image.style.rawValue
            action.imageAspect = image.aspect.rawValue
            var answer = ChatMessage(role: .assistant, text: "action.create_image.done_reply".localized(), action: action)
            answer.imageID = image.id
            let conversation = Conversation(title: image.prompt, messages: [
                ChatMessage(role: .user, text: "Create a watercolor of a little café in Paris on a rainy evening"),
                answer
            ])
            services.conversations.upsert(conversation)
            services.chat.open(conversation.id)
        case "goals", "goal":
            let run = Goal(title: "Run my first 5K", details: "Feel stronger and finish a race by spring.", category: .fitness,
                           targetDate: Calendar.current.date(byAdding: .day, value: 45, to: .now),
                           steps: [GoalStep(title: "Buy comfy running shoes", isDone: true),
                                   GoalStep(title: "Run 1 km without stopping", isDone: true),
                                   GoalStep(title: "Run three times a week", isDone: true),
                                   GoalStep(title: "Run 3 km in under 25 minutes"),
                                   GoalStep(title: "Sign up for a 5K race")])
            let spanish = Goal(title: "Learn Spanish basics", category: .learning,
                               steps: [GoalStep(title: "Learn 100 common words", isDone: true),
                                       GoalStep(title: "Practise 10 minutes a day", isDone: true),
                                       GoalStep(title: "Order food in Spanish"),
                                       GoalStep(title: "Have a 5-minute chat")])
            let savings = Goal(title: "Save $1,000 for a trip", category: .money,
                               steps: [GoalStep(title: "Open a savings pot", isDone: true),
                                       GoalStep(title: "Save $50 every week"),
                                       GoalStep(title: "Cut one subscription")])
            for goal in [savings, spanish, run] { services.goals.save(goal) }
            router.open(.goals)
            if name == "goal" { router.push(.goalDetail(id: run.id)) }
        default:
            break
        }
    }
}
#endif
