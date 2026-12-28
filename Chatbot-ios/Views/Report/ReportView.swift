//
//  ReportView.swift
//  Nexa AI
//
//  Report an answer or an image (App Review guideline 1.2). The user picks a reason, can add
//  details, and the report goes by email to Nexa support with the reported content (the image
//  attached). Once it is sent the content is hidden on this device: an answer is folded away, an
//  image is removed from the gallery. The owner reviews reports within 24 hours.
//
//  No server change: Mail when it is set up, else the default email app (mailto), else the
//  report is copied for the user to paste.
//

import Localize_Swift
import MessageUI
import SwiftUI
import UIKit

nonisolated enum ReportTarget: Hashable, Sendable {
    case answer(messageID: UUID, conversationID: UUID)
    case image(id: UUID)
}

enum ReportReason: String, CaseIterable, Identifiable {
    case sexual, violence, hate, selfHarm = "self_harm", child, copyright, misleading, other

    var id: String { rawValue }
    var titleKey: String { "report.reason.\(rawValue)" }

    var symbol: String {
        switch self {
        case .sexual: "eye.slash"
        case .violence: "bolt.trianglebadge.exclamationmark"
        case .hate: "hand.raised.slash"
        case .selfHarm: "heart.slash"
        case .child: "figure.and.child.holdinghands"
        case .copyright: "c.circle"
        case .misleading: "exclamationmark.bubble"
        case .other: "ellipsis.circle"
        }
    }
}

/// What goes into the email.
struct ReportMail: Identifiable {
    let id = UUID()
    let subject: String
    let body: String
    let attachment: Data?
}

struct ReportView: View {

    let target: ReportTarget

    @Environment(AppRouter.self) private var router
    @Environment(ConversationStore.self) private var conversations
    @Environment(ImageStore.self) private var imageStore
    @Environment(ChatController.self) private var chat
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.openURL) private var openURL

    enum Finish: Equatable { case sent, mailApp, copied }

    @State private var reason: ReportReason?
    @State private var details = ""
    @State private var composing: ReportMail?
    @State private var finished: Finish?
    @FocusState private var detailsFocused: Bool

    private var isImage: Bool {
        if case .image = target { return true }
        return false
    }

    var body: some View {
        Group {
            if let finished {
                confirmation(finished)
                    .transition(.blurReplace)
            } else {
                form
                    .transition(.blurReplace)
            }
        }
        .animation(AppAnimation.standard, value: finished)
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        #if DEBUG
        .task {
            guard ProcessInfo.processInfo.environment["LUMI_DEMO_REPORT_SEND"] == "1" else { return }
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(AppAnimation.snappy) { reason = .sexual }
            try? await Task.sleep(for: .seconds(1))
            send()
        }
        #endif
        .sheet(item: $composing) { mail in
            MailComposer(mail: mail) { result in mailFinished(result) }
                .ignoresSafeArea()
        }
    }

    // MARK: - Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Image(systemName: "flag.fill")
                        .font(.system(size: Responsive.size(20), weight: .semibold))
                        .foregroundStyle(AppColor.danger)
                        .frame(width: Responsive.size(48), height: Responsive.size(48))
                        .background(AppColor.dangerSoft, in: Circle())
                        .entrance(.pop(from: 0.6))
                    Text((isImage ? "report.title.image" : "report.title.answer").localized())
                        .font(AppFont.title)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("report.subtitle".localized())
                        .font(AppFont.callout)
                        .foregroundStyle(AppColor.textSecondary)
                }

                preview
                    .entrance(.slideUp(distance: 12), delay: 0.05)

                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text("report.reason.title".localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    VStack(spacing: 0) {
                        ForEach(Array(ReportReason.allCases.enumerated()), id: \.element.id) { index, item in
                            reasonRow(item)
                            if index < ReportReason.allCases.count - 1 {
                                Rectangle().fill(AppColor.separator).frame(height: 0.5)
                                    .padding(.leading, Responsive.size(52))
                            }
                        }
                    }
                    .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
                }
                .entrance(.slideUp(distance: 12), delay: 0.1)

                TextField("report.details".localized(), text: $details, axis: .vertical)
                    .lineLimit(2...5)
                    .font(AppFont.body)
                    .focused($detailsFocused)
                    .padding(AppSpacing.md)
                    .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
                    .entrance(.slideUp(distance: 12), delay: 0.15)
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.top, AppSpacing.xl)
            .padding(.bottom, AppSpacing.md)
            .responsiveContentWidth(.reading)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.xs) {
                PrimaryButton(title: "report.send".localized(), systemImage: "paperplane.fill") { send() }
                    .disabled(reason == nil)
                Text("report.footer".localized())
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xs)
            .responsiveContentWidth(.reading)
            .background(AppColor.backgroundGrouped)
        }
    }

    @ViewBuilder
    private var preview: some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
        switch target {
        case let .image(id):
            HStack(spacing: AppSpacing.sm) {
                if let picture = imageStore.picture(for: id) {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFill()
                        .frame(width: Responsive.size(56), height: Responsive.size(56))
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                }
                Text(imageStore.image(id: id)?.prompt ?? "")
                    .font(AppFont.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(3)
                Spacer(minLength: 0)
            }
            .padding(AppSpacing.sm)
            .background(AppColor.surface, in: shape)
        case .answer:
            Text(reportedAnswer?.text ?? "")
                .font(AppFont.subheadline)
                .foregroundStyle(AppColor.textSecondary)
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.md)
                .background(AppColor.surface, in: shape)
        }
    }

    private func reasonRow(_ item: ReportReason) -> some View {
        let isSelected = reason == item
        return Button {
            withAnimation(AppAnimation.snappy) { reason = item }
            detailsFocused = false
        } label: {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: item.symbol)
                    .font(.system(size: Responsive.size(16), weight: .regular))
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(width: Responsive.size(24))
                Text(item.titleKey.localized())
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: Responsive.size(20)))
                    .foregroundStyle(isSelected ? AppColor.brand : AppColor.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Done

    private func confirmation(_ finish: Finish) -> some View {
        VStack(spacing: AppSpacing.md) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: Responsive.size(64)))
                .foregroundStyle(AppColor.success)
                .symbolEffect(.bounce, value: finished)
                .entrance(.pop(from: 0.5))
            Text("report.done.title".localized())
                .font(AppFont.title)
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.center)
            Text(doneText(finish))
                .font(AppFont.callout)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.lg)
            Spacer()
            PrimaryButton(title: "report.done.action".localized()) { router.dismissSheet() }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.bottom, AppSpacing.md)
        }
        .responsiveContentWidth(.reading)
    }

    private func doneText(_ finish: Finish) -> String {
        switch finish {
        case .sent: "report.done.body".localized()
        case .mailApp: "report.done.mail_app".localized()
        case .copied: String(format: "report.done.copied".localized(), AppLinks.supportEmail)
        }
    }

    // MARK: - Sending

    private var reportedAnswer: ChatMessage? {
        guard case let .answer(messageID, conversationID) = target else { return nil }
        return conversations.conversation(id: conversationID)?.messages.first { $0.id == messageID }
    }

    /// The user's message the answer replied to.
    private var reportedPrompt: String? {
        guard case let .answer(messageID, conversationID) = target,
              let messages = conversations.conversation(id: conversationID)?.messages,
              let index = messages.firstIndex(where: { $0.id == messageID }) else { return nil }
        return messages[..<index].last { $0.role == .user }?.text
    }

    private func makeMail(maxContent: Int) -> ReportMail {
        let reasonTitle = (reason ?? .other).titleKey.localized()
        var lines = ["report.mail.intro".localized(), ""]
        lines.append(String(format: "report.mail.reason".localized(), reasonTitle))
        let note = details.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { lines.append(String(format: "report.mail.details".localized(), note)) }
        lines.append("")
        var attachment: Data?
        switch target {
        case let .image(id):
            lines.append(String(format: "report.mail.image".localized(), String((imageStore.image(id: id)?.prompt ?? "").prefix(maxContent))))
            attachment = imageStore.picture(for: id)?.jpegData(compressionQuality: 0.8)
        case .answer:
            if let prompt = reportedPrompt {
                lines.append(String(format: "report.mail.prompt".localized(), String(prompt.prefix(maxContent / 3))))
            }
            lines.append(String(format: "report.mail.answer".localized(), String((reportedAnswer?.text ?? "").prefix(maxContent))))
        }
        lines.append("")
        lines.append(String(format: "support.mail.footer".localized(), AppLinks.appVersion, AppLinks.systemVersion))
        return ReportMail(
            subject: String(format: "report.mail.subject".localized(), reasonTitle),
            body: lines.joined(separator: "\n"),
            attachment: attachment
        )
    }

    private func send() {
        guard reason != nil else { return }
        detailsFocused = false
        if MFMailComposeViewController.canSendMail() {
            composing = makeMail(maxContent: 4000)
            return
        }
        // No Mail account: the default email app, else copy the report.
        let mail = makeMail(maxContent: 1200)
        if let url = AppLinks.supportMail(subject: mail.subject, body: mail.body) {
            openURL(url) { accepted in
                if accepted {
                    finish(.mailApp)
                } else {
                    copy(mail)
                }
            }
        } else {
            copy(mail)
        }
    }

    private func copy(_ mail: ReportMail) {
        UIPasteboard.general.string = "\(AppLinks.supportEmail)\n\(mail.subject)\n\n\(mail.body)"
        finish(.copied)
    }

    private func mailFinished(_ result: MFMailComposeResult) {
        composing = nil
        switch result {
        case .sent:
            finish(.sent)
        case .failed:
            toasts.show("report.error", symbol: "exclamationmark.triangle.fill", style: .info)
        default:
            break   // Cancelled or saved as a draft: back to the form.
        }
    }

    /// The content is hidden on this device as soon as the report goes out.
    private func finish(_ finish: Finish) {
        switch target {
        case let .answer(messageID, conversationID):
            chat.markReported(messageID, in: conversationID)
        case let .image(id):
            imageStore.delete(id)
        }
        HapticManager.shared.play(.celebrate)
        print("[Nexa AI] 🚩 Content reported (\(reason?.rawValue ?? "other")) and hidden on this device.")
        withAnimation(AppAnimation.standard) { finished = finish }
    }
}

// MARK: - Mail

/// The system mail composer, filled in with the report.
struct MailComposer: UIViewControllerRepresentable {

    let mail: ReportMail
    let onFinish: (MFMailComposeResult) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = context.coordinator
        composer.setToRecipients([AppLinks.supportEmail])
        composer.setSubject(mail.subject)
        composer.setMessageBody(mail.body, isHTML: false)
        if let data = mail.attachment {
            composer.addAttachmentData(data, mimeType: "image/jpeg", fileName: "reported-image.jpg")
        }
        return composer
    }

    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onFinish: (MFMailComposeResult) -> Void

        init(onFinish: @escaping (MFMailComposeResult) -> Void) {
            self.onFinish = onFinish
        }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: (any Error)?) {
            onFinish(result)
        }
    }
}
