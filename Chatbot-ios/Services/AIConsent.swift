//
//  AIConsent.swift
//  Nexa AI
//
//  The user's OK to send messages to Google Gemini. App Review guideline 5.1.2(i)
//  (November 2025): say what is sent and to whom, and ask before personal data goes
//  to a third-party AI. Asked once, right before something would first leave the
//  device (an answer from the Chatbot API, or an image); answers made on the device
//  by Apple Intelligence never ask. Changed any time in Settings → Legal → "AI & your
//  data". Nothing is sent while the answer is "Not now".
//
//  The sheet is presented with UIKit on top of whatever is showing (voice mode, the
//  Images space, another sheet), so the question can never be hidden or blocked.
//

import Observation
import SwiftUI
import UIKit

@Observable
final class AIConsent {

    static let shared = AIConsent()

    /// Thrown instead of sending when the user chose "Not now".
    struct Declined: Error {}

    /// Whether messages may be sent to the Gemini API.
    private(set) var isGranted: Bool

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var waiting: [CheckedContinuation<Bool, Never>] = []
    @ObservationIgnored private weak var sheet: UIViewController?
    private static let key = "privacy.gemini_consent.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isGranted = defaults.bool(forKey: Self.key)
    }

    // MARK: - Asking

    /// True at once when already allowed; otherwise shows the consent sheet and waits.
    func ensure() async -> Bool {
        if isGranted { return true }
        return await withCheckedContinuation { continuation in
            waiting.append(continuation)
            present(reviewing: false)
        }
    }

    /// Settings: the same sheet, to read again or change the answer.
    func review() {
        present(reviewing: true)
    }

    /// The user's answer, from the sheet's buttons.
    func answer(_ allowed: Bool) {
        if allowed != isGranted {
            isGranted = allowed
            defaults.set(allowed, forKey: Self.key)
            print("[Nexa AI] 🔒 Sending to the Gemini API \(allowed ? "allowed" : "not allowed") by the user.")
        }
        resumeWaiting(with: allowed)
        sheet?.dismiss(animated: true)
    }

    /// The sheet went away without an answer (for example its screen was closed under it).
    func sheetDidClose() {
        resumeWaiting(with: isGranted)
    }

    #if DEBUG
    /// LUMI_AI_CONSENT=1 / 0 in debug builds: set the answer without the sheet.
    func setForTesting(_ allowed: Bool) {
        isGranted = allowed
        defaults.set(allowed, forKey: Self.key)
    }
    #endif

    // MARK: - Presenting

    private func resumeWaiting(with allowed: Bool) {
        let resumed = waiting
        waiting.removeAll()
        resumed.forEach { $0.resume(returning: allowed) }
    }

    private func present(reviewing: Bool) {
        // Already on screen: whoever is waiting gets the same answer.
        guard sheet == nil else { return }
        guard let top = Self.topViewController() else {
            resumeWaiting(with: false)
            return
        }
        let view = AIConsentView(reviewing: reviewing, isGranted: isGranted) { [weak self] allowed in
            self?.answer(allowed)
        } onClose: { [weak self] in
            self?.sheetDidClose()
        }
        .localized(with: .shared)
        .tint(AppColor.brand)

        let host = UIHostingController(rootView: view)
        host.isModalInPresentation = true
        host.view.backgroundColor = UIColor(resource: .backgroundGrouped)
        if Responsive.isPad {
            host.modalPresentationStyle = .formSheet
            host.preferredContentSize = CGSize(width: Responsive.size(520), height: Responsive.size(700))
        } else if let sheetController = host.sheetPresentationController {
            sheetController.detents = [.large()]
            sheetController.preferredCornerRadius = AppRadius.sheet
        }
        sheet = host
        HapticManager.shared.play(.modalPresent)
        top.present(host, animated: true)
        #if DEBUG
        // LUMI_AI_CONSENT_ANSWER=agree / decline: presses the button after 2 s (tests without taps).
        if let auto = ProcessInfo.processInfo.environment["LUMI_AI_CONSENT_ANSWER"] {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                self?.answer(auto == "agree")
            }
        }
        #endif
    }

    private static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        var top = window?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed {
            top = next
        }
        return top
    }
}
