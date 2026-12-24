//
//  DailyQuota.swift
//  Lumi
//
//  Free users whose answers are made on the device get a number of messages
//  per day (Premium is unlimited). The count lives in the Keychain, this
//  device only, so deleting and reinstalling the app does not reset it.
//
//  Change the daily number here: `dailyLimit`.
//

import Foundation
import Observation
import Security

@Observable
final class DailyQuota {

    /// Free messages per day answered on the device.
    static let dailyLimit = 10

    private(set) var day: String
    private(set) var used: Int

    private nonisolated struct Stored: Codable {
        var day: String
        var used: Int
    }

    init() {
        let today = Self.todayKey()
        if let data = LumiKeychain.read(account: Self.account),
           let stored = try? JSONDecoder().decode(Stored.self, from: data),
           stored.day == today {
            day = stored.day
            used = stored.used
        } else {
            day = today
            used = 0
        }
    }

    /// Messages left today. Pure (no state change), so it is safe to read while views draw.
    var remaining: Int {
        day == Self.todayKey() ? max(Self.dailyLimit - used, 0) : Self.dailyLimit
    }

    var isExhausted: Bool { remaining == 0 }

    /// Counts one answered message.
    func recordUse() {
        rollOverIfNeeded()
        used += 1
        save()
    }

    #if DEBUG
    /// Debug builds: pretend `count` messages were used today (LUMI_QUOTA_USED).
    func setUsedForTesting(_ count: Int) {
        day = Self.todayKey()
        used = max(0, count)
        save()
    }
    #endif

    // MARK: - Private

    private static let account = "daily-quota"

    private func rollOverIfNeeded() {
        let today = Self.todayKey()
        guard today != day else { return }
        day = today
        used = 0
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(Stored(day: day, used: used)) else { return }
        LumiKeychain.write(data, account: Self.account)
    }

    /// The local calendar day, e.g. "2026-12-23".
    private static func todayKey() -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// A tiny Keychain wrapper (this device only, never synced to iCloud).
nonisolated enum LumiKeychain {

    private static let service = "sg.chatbot.ios.lumi"

    static func read(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func write(_ data: Data, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        if SecItemUpdate(query as CFDictionary, attributes as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil)
        }
    }
}
