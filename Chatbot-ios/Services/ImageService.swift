//
//  ImageService.swift
//  Lumi
//
//  Creates images from a description, through the Chatbot API. Premium only:
//  free users are sent to the paywall (the server must check this too).
//
//  ── Server ────────────────────────────────────────────────────────────────
//  `POST /v1/images` (`ChatbotAPIClient.generateImage`, docs/API.md section 6)
//  is live since 2026-12-23. `imageEndpointLive` is the off switch: set it to
//  false to stop all image requests (e.g. if the endpoint is ever removed,
//  since calls to a missing endpoint add strike points to the IP).
//

import Foundation
import Localize_Swift
import Observation
import OSLog
import SwiftUI

@Observable
final class ImageService {

    enum Failure: Error, Equatable {
        /// Free plan: show the paywall.
        case premiumRequired
        /// The server cannot create images yet.
        case notAvailableYet
        /// The server refused or failed; already localized.
        case failed(String)

        var message: String {
            switch self {
            case .premiumRequired: "images.error.premium".localized()
            case .notAvailableYet: "images.error.not_ready".localized()
            case let .failed(text): text
            }
        }
    }

    /// `/v1/images` is deployed on the live server (see the note above).
    static let imageEndpointLive = true

    /// The server refuses longer prompts (and counts it against the IP), so the app trims first.
    static let maxPromptLength = 1_000

    /// Images being created right now (for the placeholders).
    private(set) var inProgress: [GeneratedImage] = []

    /// Pictures the server still allows today (Premium daily cap), once known.
    private(set) var imagesLeftToday: Int?

    @ObservationIgnored private let account: AccountStore
    @ObservationIgnored private let store: ImageStore
    @ObservationIgnored private let haptics: HapticManager

    init(account: AccountStore, store: ImageStore, haptics: HapticManager = .shared) {
        self.account = account
        self.store = store
        self.haptics = haptics
    }

    var isGenerating: Bool { !inProgress.isEmpty }

    /// Creates an image and keeps it in the gallery.
    @discardableResult
    func generate(prompt: String, style: ImageStyle = .auto, aspect: ImageAspect = .square) async throws -> GeneratedImage {
        let cleaned = String(prompt.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxPromptLength))
        guard !cleaned.isEmpty else { throw Failure.failed("images.error.empty".localized()) }
        // App Review 1.2: the app's own filter runs before anything is sent (Gemini checks again).
        if let until = SafetyStrikes.pausedUntil() {
            print("[Nexa AI] 🛡️ Image creation paused after repeated blocked prompts.")
            haptics.play(.error)
            throw Failure.failed(String(format: "safety.paused".localized(), until.formatted(date: .abbreviated, time: .shortened)))
        }
        if let verdict = ContentSafety.check(cleaned, for: .image) {
            let pause = SafetyStrikes.record()
            print("[Nexa AI] 🛡️ Image prompt blocked on the device (\(verdict.category.rawValue)). Nothing sent.")
            haptics.play(.error)
            if let pause {
                throw Failure.failed(String(format: "safety.paused".localized(), pause.formatted(date: .abbreviated, time: .shortened)))
            }
            throw Failure.failed("safety.blocked.image".localized())
        }
        guard account.isPremium else {
            print("[Nexa AI] 🖼️ Image request needs Premium → paywall.")
            throw Failure.premiumRequired
        }
        guard await AIConsent.shared.ensure() else {
            print("[Nexa AI] 🖼️ Sending to the Gemini API is not allowed by the user → no image request.")
            throw Failure.failed("consent.error.image".localized())
        }
        let meta = GeneratedImage(prompt: cleaned, style: style, aspect: aspect)
        withAnimation(AppAnimation.bouncy) { inProgress.insert(meta, at: 0) }
        defer { withAnimation(AppAnimation.standard) { inProgress.removeAll { $0.id == meta.id } } }

        do {
            let data = try await requestImage(cleaned, style: style, aspect: aspect)
            store.add(meta, data: data)
            haptics.play(.celebrate)
            return meta
        } catch let failure as Failure {
            haptics.play(.error)
            throw failure
        } catch let ChatbotError.server(_, code, _, plan) {
            haptics.play(.error)
            if let plan { account.apply(plan) }
            print("[Nexa AI] 🖼️ Image refused by the Chatbot API: \(code).")
            switch code {
            case "premium_required":
                throw Failure.premiumRequired
            case "image_daily_limit_reached":
                imagesLeftToday = 0
                throw Failure.failed("images.error.daily_limit".localized())
            case "image_refused":
                throw Failure.failed("images.error.refused".localized())
            case "image_unavailable":
                throw Failure.failed("images.error.unavailable".localized())
            case "empty_prompt":
                throw Failure.failed("images.error.empty".localized())
            default:
                throw Failure.failed(ChatFailure(ChatbotError.server(status: 0, code: code, message: "", plan: plan)).text)
            }
        } catch {
            haptics.play(.error)
            throw Failure.failed(ChatFailure(error).text)
        }
    }

    /// The one call to the server. See the note at the top of this file.
    private func requestImage(_ prompt: String, style: ImageStyle, aspect: ImageAspect) async throws -> Data {
        #if DEBUG
        if account.isPreviewingPremium {
            // The server would refuse this made-up Premium, so nothing is sent.
            print("[Nexa AI] 🖼️ Premium preview (debug): sample picture made on the device, no request sent.")
            let data = try await Self.samplePicture(for: prompt, aspect: aspect)
            imagesLeftToday = 29
            return data
        }
        #endif
        guard Self.imageEndpointLive else {
            print("[Nexa AI] 🖼️ /v1/images is not deployed on the live server yet; no request sent.")
            try await Task.sleep(for: .seconds(1.2))
            throw Failure.notAvailableYet
        }
        // `style` and `aspect` raw values are exactly the ones the server accepts.
        let image = try await ChatbotAPIClient.shared.generateImage(prompt: prompt, style: style.rawValue, aspect: aspect.rawValue)
        account.apply(image.plan)
        imagesLeftToday = image.imagesLeftToday
        print("[Nexa AI] 🖼️ Image created with the Chatbot API (\(image.imagesLeftToday) left today).")
        return image.data
    }
}

#if DEBUG
extension ImageService {
    /// Debug builds only: a colourful stand-in picture for the Premium preview.
    static func samplePicture(for prompt: String, aspect: ImageAspect) async throws -> Data {
        try await Task.sleep(for: .seconds(4.5))
        let width: CGFloat = 768
        let content = ZStack {
            LinearGradient(colors: [AppColor.orbMid, AppColor.premium, AppColor.accentPink],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 24) {
                Image(systemName: "wand.and.stars").font(.system(size: 160, weight: .bold))
                Text(prompt).font(.system(size: 40, weight: .semibold)).multilineTextAlignment(.center).padding(.horizontal, 60)
            }
            .foregroundStyle(AppColor.textOnBrand)
        }
        .frame(width: width, height: width / aspect.ratio)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        guard let data = renderer.uiImage?.jpegData(compressionQuality: 0.85) else { throw Failure.failed("error.generic".localized()) }
        return data
    }
}
#endif
