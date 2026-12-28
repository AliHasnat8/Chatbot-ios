// Test stand-in for the app's Keychain helper (the strike counter keeps its record in memory here).
import Foundation

nonisolated enum LumiKeychain {
    nonisolated(unsafe) static var memory: [String: Data] = [:]
    static func read(account: String) -> Data? { memory[account] }
    static func write(_ data: Data, account: String) { memory[account] = data }
}
