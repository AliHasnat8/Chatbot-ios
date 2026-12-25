//
//  AIService.swift
//  Lumi
//
//  Chooses who answers:
//  • Premium users: always the Chatbot API (Gemini on the owner's server),
//    never Apple Intelligence (the owner's choice, 2026-12-24).
//  • Free users: Apple Intelligence on the device where it can, the Chatbot
//    API everywhere else.
//
//  • Apple Intelligence (Foundation Models framework) needs iOS 26+, a device
//    that supports it, Apple Intelligence turned on and its model downloaded,
//    and the user's "Use Apple Intelligence" setting on. Answers are made on
//    the iPhone: private, offline-capable, and they do not use the server.
//  • If any of that is missing, or the on-device model fails (too long,
//    language not supported, refused by its safety rules…), the message goes
//    to the Chatbot API as before, with its plan and free-message rules.
//
//  Free users answered on the device get `DailyQuota.dailyLimit` messages a
//  day; Premium (from the server's plan) is unlimited and goes to the API.
//
//  The app never tells the user which engine answered. Only the Xcode console
//  shows it ("[Nexa AI] …"), and the system log (category "Chat").
//

import Foundation
import FoundationModels
import Localize_Swift
import Observation
import OSLog

@Observable
final class AIService {

    enum Engine: String, Sendable {
        case appleIntelligence = "Apple Intelligence (on-device)"
        case chatbotAPI = "Chatbot API (server)"
    }

    /// Whether Apple Intelligence can answer on this device right now.
    enum OnDeviceStatus: Equatable {
        case available
        /// iOS older than 26.
        case needsNewerIOS
        case deviceNotEligible
        case notEnabled
        case modelNotReady
        case unknown
    }

    /// A free user answered on the device has used today's messages.
    struct DailyLimitReached: Error {}

    /// One answer and where it came from.
    struct Answer {
        let text: String
        let engine: Engine
        /// The plan, only from the API (on-device answers do not touch the server).
        let plan: ChatbotPlan?
    }

    private(set) var status: OnDeviceStatus = .unknown
    /// The engine used for the latest answer.
    private(set) var lastEngine: Engine?

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let account: AccountStore
    /// Today's on-device messages (free users only).
    let quota: DailyQuota

    #if DEBUG
    /// Debug testing only: never fall back to the API (so a test can't use a free message).
    @ObservationIgnored var blocksAPIForTesting = false
    #endif

    init(account: AccountStore, quota: DailyQuota = DailyQuota(), settings: AppSettings = .shared) {
        self.account = account
        self.quota = quota
        self.settings = settings
        refreshStatus()
    }

    /// True when the next answer will come from Apple Intelligence: free users
    /// only. Premium always goes straight to the Chatbot API.
    var usesOnDevice: Bool { !account.isPremium && settings.useAppleIntelligence && status == .available }

    // MARK: - What the user sees (never names the engine)

    /// The daily allowance applies: a free user answered on the device.
    var hasDailyAllowance: Bool { usesOnDevice }

    /// "7 free messages left today", "Premium", "2 free messages left"…
    var allowanceText: String {
        guard hasDailyAllowance else { return account.statusText }
        switch quota.remaining {
        case 0: return "plan.daily_none".localized()
        case 1: return "plan.daily_one".localized()
        default: return String(format: "plan.daily_many".localized(), quota.remaining)
        }
    }

    /// No free messages left (today, or ever on the server's plan).
    var isOutOfMessages: Bool {
        hasDailyAllowance ? quota.isExhausted : account.isOutOfFreeMessages
    }

    /// Share of free messages left, 0…1, or nil for Premium / unknown.
    var allowanceProgress: Double? {
        if hasDailyAllowance { return Double(quota.remaining) / Double(DailyQuota.dailyLimit) }
        guard let plan = account.plan, !account.isPremium, plan.freeLimit > 0 else { return nil }
        return Double(plan.freeRemaining) / Double(plan.freeLimit)
    }

    // MARK: - Status

    func refreshStatus() {
        guard #available(iOS 26.0, *) else {
            status = .needsNewerIOS
            return
        }
        status = OnDeviceModel.status()
    }

    /// Prints which engine will answer, at launch and when the setting changes.
    func reportEngine() {
        refreshStatus()
        if account.isPremium {
            report("Premium → answers come from the Chatbot API (Apple Intelligence is for free users only).")
        } else if usesOnDevice {
            report("Apple Intelligence is available → answers are made on this iPhone (free: \(quota.remaining)/\(DailyQuota.dailyLimit) left today).")
        } else if !settings.useAppleIntelligence {
            report("Apple Intelligence is turned off in Nexa's settings → using the Chatbot API.")
        } else {
            report("Apple Intelligence is not available (\(status)) → using the Chatbot API.")
        }
    }

    // MARK: - Answering

    func answer(_ message: String, history: [ChatbotTurn]) async throws -> Answer {
        refreshStatus()

        if usesOnDevice, #available(iOS 26.0, *) {
            if hasDailyAllowance, quota.isExhausted {
                report("Daily on-device limit reached (\(DailyQuota.dailyLimit)/\(DailyQuota.dailyLimit)) → paywall.")
                throw DailyLimitReached()
            }
            do {
                let text = try await OnDeviceModel.respond(
                    to: message,
                    history: history,
                    assistantName: settings.assistantName
                )
                lastEngine = .appleIntelligence
                quota.recordUse()
                report("🍎 Answered with \(Engine.appleIntelligence.rawValue). Free today: \(DailyQuota.dailyLimit - quota.remaining)/\(DailyQuota.dailyLimit) used.")
                return Answer(text: text, engine: .appleIntelligence, plan: nil)
            } catch {
                report("Apple Intelligence could not answer (\(OnDeviceModel.describe(error))) → falling back to the Chatbot API.")
            }
        } else if account.isPremium {
            report("Premium → sending to the Chatbot API.")
        } else {
            let reason = settings.useAppleIntelligence ? "\(status)" : "turned off in settings"
            report("Apple Intelligence not used (\(reason)) → sending to the Chatbot API.")
        }

        #if DEBUG
        if blocksAPIForTesting {
            report("API blocked for this debug test; no request sent.")
            throw ChatbotError.invalidResponse
        }
        #endif
        // App Review 5.1.2(i): nothing goes to the Gemini API before the user's OK.
        guard await AIConsent.shared.ensure() else {
            report("Sending to the Gemini API is not allowed by the user → nothing sent.")
            throw AIConsent.Declined()
        }
        let reply = try await askAPI(message, history: history)
        lastEngine = .chatbotAPI
        report("☁️ Answered with \(Engine.chatbotAPI.rawValue).")
        return Answer(text: reply.reply, engine: .chatbotAPI, plan: reply.plan)
    }

    /// The Chatbot API, retrying once with half the history if the owner lowered the limit.
    private func askAPI(_ message: String, history: [ChatbotTurn]) async throws -> ChatbotReply {
        do {
            return try await ChatbotAPIClient.shared.chat(message, history: history)
        } catch ChatbotError.server(_, "history_too_long", _, _) where !history.isEmpty {
            let shorter = Array(history.suffix(max(history.count / 2, 2)))
            return try await ChatbotAPIClient.shared.chat(message, history: shorter)
        }
    }

    // MARK: - Console

    /// Writes "[Nexa AI] …" to the Xcode console and the system log. Never the message text.
    func report(_ line: String) {
        print("[Nexa AI] \(line)")
        AppLog.chat.info("\(line, privacy: .public)")
    }
}

// MARK: - Apple Intelligence

@available(iOS 26.0, *)
private enum OnDeviceModel {

    static func status() -> AIService.OnDeviceStatus {
        switch SystemLanguageModel.default.availability {
        case .available:
            return .available
        case let .unavailable(reason):
            switch reason {
            case .deviceNotEligible: return .deviceNotEligible
            case .appleIntelligenceNotEnabled: return .notEnabled
            case .modelNotReady: return .modelNotReady
            @unknown default: return .unknown
            }
        @unknown default:
            return .unknown
        }
    }

    /// The on-device model has a small context window: send only the most
    /// recent turns that fit.
    private static let maxTurns = 8
    private static let maxHistoryCharacters = 6_000

    static func respond(to message: String, history: [ChatbotTurn], assistantName: String) async throws -> String {
        let instructions = """
        You are \(assistantName), a friendly personal assistant in an iPhone app. \
        Answer clearly and concisely, in the language the user writes in. \
        Use Markdown for lists, steps and emphasis when it helps.
        """
        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(to: prompt(message, history: history, assistantName: assistantName))
        let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw CocoaError(.featureUnsupported) }
        return text
    }

    /// The conversation so far, then the new message.
    private static func prompt(_ message: String, history: [ChatbotTurn], assistantName: String) -> String {
        var kept: [ChatbotTurn] = []
        var characters = 0
        for turn in history.reversed() {
            guard kept.count < maxTurns, characters + turn.text.count <= maxHistoryCharacters else { break }
            kept.insert(turn, at: 0)
            characters += turn.text.count
        }
        guard !kept.isEmpty else { return message }
        let transcript = kept
            .map { "\($0.role == "user" ? "User" : assistantName): \($0.text)" }
            .joined(separator: "\n\n")
        return "Earlier in this conversation:\n\n\(transcript)\n\nThe user now says:\n\n\(message)"
    }

    /// A short, non-sensitive description of why the model failed.
    static func describe(_ error: any Error) -> String {
        if let generation = error as? LanguageModelSession.GenerationError {
            switch generation {
            case .exceededContextWindowSize: return "conversation too long for the on-device model"
            case .unsupportedLanguageOrLocale: return "language not supported on device"
            case .assetsUnavailable: return "model assets unavailable"
            case .rateLimited: return "rate limited"
            case .concurrentRequests: return "busy with another request"
            default: return "generation error"
            }
        }
        return String(describing: type(of: error))
    }
}
