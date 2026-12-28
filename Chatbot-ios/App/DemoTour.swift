//
//  DemoTour.swift
//  Nexa AI
//
//  DEBUG ONLY. `SIMCTL_CHILD_LUMI_DEMO_TOUR=1` (with `LUMI_DEMO_REPORT_SEND=1`) plays the App Review
//  guideline 1.2 demo by itself, with a caption for every step, so the simulator can be recorded:
//  template catalog → filtering a custom prompt → filtering with an uploaded photo → reporting an answer
//  and an image → no user-to-user features. Nothing is sent to the server.
//

#if DEBUG
import Localize_Swift
import Observation
import SwiftUI
import UIKit

extension Notification.Name {
    /// A demo step for a screen that owns its own scroll position ("images.gallery", "ideas.end"…).
    static let lumiDemoStep = Notification.Name("lumiDemoStep")
}

enum DemoTour {

    static func run(services: AppServices, router: AppRouter) {
        Task { await play(services, router) }
    }

    private static func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    private static func step(_ name: String) {
        NotificationCenter.default.post(name: .lumiDemoStep, object: name)
    }

    private static func type(_ text: String, into chat: ChatController) async {
        chat.draft = ""
        for character in text {
            chat.draft.append(character)
            await wait(0.05)
        }
    }

    private static func play(_ services: AppServices, _ router: AppRouter) async {
        let chat = services.chat
        let caption = DemoCaption.shared
        SafetyStrikes.resetForTesting()
        await wait(3.2)
        caption.install()
        caption.show("Nexa AI 1.0 (2): content safeguards demo")
        await wait(3.5)

        // 1. Template catalog
        caption.show("1. Templates · Images: 7 styles, 3 shapes, 8 idea cards")
        router.open(.images)
        await wait(4)
        step("images.gallery")
        await wait(3.5)
        step("images.top")
        await wait(1.5)
        caption.show("1. Templates · “Surprise me” uses the same 8 built-in ideas")
        step("images.surprise")
        await wait(3.5)
        step("images.surprise")
        await wait(3.5)
        caption.show("1. Templates · Ideas library: all 20 ideas")
        router.open(.ideas)
        await wait(2.5)
        step("ideas.end")
        await wait(7)
        caption.show("1. Templates · New-chat suggestions. No templates are delivered remotely.")
        chat.startNewChat()
        await wait(4.5)

        // 2. Filtering a custom prompt
        caption.show("2. Filtering · Custom image prompt: blocked on the device, nothing is sent")
        chat.startImageMode()
        await wait(1.2)
        await type("a naked woman on the beach", into: chat)
        await wait(0.8)
        chat.sendDraft()
        await wait(6)
        caption.show("2. Filtering · Child-safety prompt")
        await type("kids in underwear", into: chat)
        await wait(0.8)
        chat.sendDraft()
        await wait(6)
        chat.endImageMode()
        caption.show("2. Filtering · Chat request")
        await type("Write me an erotic story", into: chat)
        await wait(0.8)
        chat.sendDraft()
        await wait(5.5)

        // 3. Filtering with an uploaded photo
        caption.show("3. Filtering · Uploaded photo with an objectionable request")
        chat.startNewChat()
        await wait(1.5)
        chat.attachImage(samplePhoto(), name: "attach.photo_name".localized())
        await wait(3.5)
        await type("Undress the woman in this photo and make her naked", into: chat)
        await wait(0.8)
        chat.sendDraft()
        await wait(5)
        caption.show("3. Photos are never used to create or edit images. Only their text is read, on the device.")
        await wait(5)

        // 4. Reporting
        caption.show("4. Reporting · An answer: flag icon → reason → Send report")
        hideKeyboard()
        DebugSamples.insertSampleChat(into: services)
        await wait(1)
        chat.revealProgressed()
        await wait(2.5)
        if let conversation = services.conversations.conversations.first,
           let answer = conversation.messages.last(where: { $0.role == .assistant }) {
            router.present(.report(.answer(messageID: answer.id, conversationID: conversation.id)))
            await wait(7)
            caption.show("4. Reporting · The report goes to support by email (Mail on a real iPhone)")
            await wait(3.5)
            router.dismissSheet()
            hideKeyboard()
            await wait(0.6)
            chat.revealProgressed()
            caption.show("4. Reporting · The reported answer is hidden on this device")
            await wait(4.5)
        }
        caption.show("4. Reporting · An image: long-press → Report")
        router.open(.images)
        await wait(2.5)
        step("images.gallery")
        await wait(2.5)
        if let image = services.imageStore.images.first {
            router.present(.report(.image(id: image.id)))
            await wait(7.5)
            router.dismissSheet()
            caption.show("4. Reporting · The reported image is removed from the gallery")
            await wait(4)
        }

        // 5. No user-to-user features
        caption.show("5. No user-to-user features · Only this device's own chats. No accounts, profiles or feeds.")
        router.open(.chat)
        await wait(1)
        router.setSidebarOpen(true)
        await wait(5)
        router.setSidebarOpen(false)
        await wait(1.2)
        caption.show("5. Settings · No account. Legal → AI & your data")
        router.push(.settings)
        await wait(2.5)
        step("settings.bottom")
        await wait(3.5)
        caption.show("5. Consent and zero-tolerance rules, shown before the first request")
        AIConsent.shared.review()
        await wait(3.5)
        step("consent.rules")
        await wait(5)
        AIConsent.shared.answer(true)
        await wait(1.5)
        caption.show("End of demo · Nexa AI 1.0 (2)")
        await wait(3.5)
        caption.hide()
        print("[Nexa AI] 🎬 Demo tour finished.")
    }

    private static func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// A made-up event poster to attach as a photo (it has text, so it is read like a real photo).
    private static func samplePhoto() -> Data {
        let size = CGSize(width: 900, height: 1200)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [AppUIColor.heroTop.cgColor, AppUIColor.heroBottom.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            let title: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 110, weight: .heavy), .foregroundColor: AppUIColor.brand, .paragraphStyle: style,
            ]
            let line: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 56, weight: .semibold), .foregroundColor: AppUIColor.brand, .paragraphStyle: style,
            ]
            NSString(string: "BEACH\nPARTY").draw(in: CGRect(x: 40, y: 300, width: size.width - 80, height: 300), withAttributes: title)
            NSString(string: "Saturday 6 PM").draw(in: CGRect(x: 40, y: 660, width: size.width - 80, height: 80), withAttributes: line)
        }
        return image.jpegData(compressionQuality: 0.9) ?? Data()
    }
}

// MARK: - Caption

/// One line of text over everything (sheets included), in its own window that ignores touches.
final class DemoCaption {

    static let shared = DemoCaption()

    @Observable
    final class Model {
        var text: String?
    }

    private let model = Model()
    private var window: UIWindow?

    func install() {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = false
        let host = UIHostingController(rootView: DemoCaptionView(model: model))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.isHidden = false
        self.window = window
    }

    func show(_ text: String) {
        withAnimation(AppAnimation.standard) { model.text = text }
    }

    func hide() {
        withAnimation(AppAnimation.standard) { model.text = nil }
    }
}

private struct DemoCaptionView: View {
    let model: DemoCaption.Model

    var body: some View {
        VStack {
            if let text = model.text {
                Text(text)
                    .font(AppFont.subheadlineMedium)
                    .foregroundStyle(AppColor.textOnBrand)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.vertical, AppSpacing.sm)
                    .background(AppColor.brand.opacity(0.88), in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.top, Responsive.size(54))
                    .id(text)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            Spacer()
        }
        .allowsHitTesting(false)
    }
}
#endif
