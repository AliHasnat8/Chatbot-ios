// Chatbot API client for iPhone, iPad and Mac (iOS 15+, macOS 12+; Xcode 16.3+ / Swift 6.1+).
// Works in new Xcode projects that run everything on the main actor by default (types are marked nonisolated).
//
// Add this file and client/generated/ChatbotSecrets.swift (made by tools/keys.py) to the app target.
//
//     let reply = try await ChatbotAPIClient.shared.chat("Hello")
//     print(reply.reply, reply.plan.freeRemaining)
//
//     let image = try await ChatbotAPIClient.shared.generateImage(prompt: "A cabin at sunset", style: "watercolor",
//                                                                 aspect: "portrait")   // Premium only
//     let picture = UIImage(data: image.data)
//
// It does everything by itself: anonymous login, a device key inside the Secure Enclave, signing every request,
// refreshing the token, fixing a wrong phone clock, certificate pinning, and checking that every answer was
// signed by your server.

import CryptoKit
import Foundation
import Security
#if canImport(StoreKit)
import StoreKit
#endif

// MARK: - Public types

nonisolated public struct ChatbotPlan: Decodable, Sendable {
    public let premium: Bool
    public let premiumUntil: Int?      // nil while premium = lifetime
    public let freeLimit: Int
    public let freeUsed: Int
    public let freeRemaining: Int
}

nonisolated public struct ChatbotReply: Decodable, Sendable {
    public let reply: String
    public let model: String
    public let plan: ChatbotPlan
}

/// A picture from `generateImage` (Premium only). `data` is a JPEG or PNG (`mimeType`), at most about 1.5 MB.
nonisolated public struct ChatbotImage: Sendable {
    public let data: Data
    public let mimeType: String
    public let model: String
    /// How many more pictures this device may create today (UTC).
    public let imagesLeftToday: Int
    public let plan: ChatbotPlan
}

nonisolated public struct ChatbotTurn: Codable, Sendable {
    public let role: String            // "user" or "model"
    public let text: String
    public init(role: String, text: String) { self.role = role; self.text = text }
}

nonisolated public enum ChatbotError: Error, Sendable {
    /// The server refused. `code` is stable: free_limit_reached, ai_unavailable, rate_limited, premium_required,
    /// image_daily_limit_reached, image_refused, image_unavailable, ... `message` is readable English.
    case server(status: Int, code: String, message: String, plan: ChatbotPlan?)
    /// The answer was not signed by your server (someone in the middle). Do not trust it.
    case badResponseSignature
    case invalidResponse
}

// MARK: - Client

@available(iOS 15.0, macOS 12.0, *)
public actor ChatbotAPIClient {
    public static let shared = ChatbotAPIClient()

    private enum Kind { case register, device, session }

    private let session: URLSession
    private let serverKey: P256.Signing.PublicKey
    private var deviceKey: DeviceKey?
    private var deviceId: String?
    private var accessToken: String?
    private var tokenExpiresAt = 0
    private var clockOffset = 0
    /// Which of the app's keys (ChatbotSecrets.appKeyIds) registers. Moves on when the server retires a key.
    private var appKeyIndex = UserDefaults.standard.integer(forKey: "chatbot-api.app-key-index")
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    public init() {
        let configuration = URLSessionConfiguration.ephemeral   // no cookies, no cache on disk
        configuration.timeoutIntervalForRequest = 90
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.tlsMinimumSupportedProtocolVersion = .TLSv12
        session = URLSession(configuration: configuration,
                             delegate: PinningDelegate(host: ChatbotSecrets.host, pins: ChatbotSecrets.pins),
                             delegateQueue: nil)
        // swiftlint:disable:next force_try
        serverKey = try! P256.Signing.PublicKey(derRepresentation: ChatbotSecrets.serverPublicKeyDER())
        deviceId = Keychain.string("device-id")
    }

    // MARK: API

    public func chat(_ message: String, history: [ChatbotTurn] = []) async throws -> ChatbotReply {
        let body = try JSONSerialization.data(withJSONObject: [
            "message": message,
            "history": history.map { ["role": $0.role, "text": $0.text] },
        ])
        return try decoder.decode(ChatbotReply.self, from: try await sessionCall("POST", "/v1/chat", body))
    }

    /// Premium only. `style`: auto, photo, illustration, threeD, anime, watercolor, sketch.
    /// `aspect`: square (1:1), portrait (3:4), landscape (4:3). Takes about 5 to 30 seconds.
    /// Errors: `.server` with premium_required (402), image_daily_limit_reached (429), image_refused (422),
    /// image_unavailable (503), or the usual ones.
    public func generateImage(prompt: String, style: String = "auto", aspect: String = "square") async throws -> ChatbotImage {
        nonisolated struct Answer: Decodable {
            let image: String
            let mimeType: String
            let model: String
            let imagesLeftToday: Int
            let plan: ChatbotPlan
        }
        let body = try JSONSerialization.data(withJSONObject: ["prompt": prompt, "style": style, "aspect": aspect])
        let answer = try decoder.decode(Answer.self, from: try await sessionCall("POST", "/v1/images", body))
        guard let data = Data(base64Encoded: answer.image), !data.isEmpty else { throw ChatbotError.invalidResponse }
        return ChatbotImage(data: data, mimeType: answer.mimeType, model: answer.model,
                            imagesLeftToday: answer.imagesLeftToday, plan: answer.plan)
    }

    public func plan() async throws -> ChatbotPlan {
        nonisolated struct Me: Decodable { let plan: ChatbotPlan }
        return try decoder.decode(Me.self, from: try await sessionCall("GET", "/v1/me", nil)).plan
    }

    /// Send a StoreKit 2 transaction (`VerificationResult<Transaction>.jwsRepresentation`) after a purchase.
    public func verifyApplePurchase(signedTransaction: String) async throws -> ChatbotPlan {
        nonisolated struct Result: Decodable { let plan: ChatbotPlan }
        let body = try JSONSerialization.data(withJSONObject: ["store": "apple", "signed_transaction": signedTransaction])
        return try decoder.decode(Result.self, from: try await sessionCall("POST", "/v1/purchases/verify", body)).plan
    }

    #if canImport(StoreKit)
    /// Call at launch and from a "Restore purchases" button: sends every current entitlement to the server.
    @discardableResult
    public func syncAppleEntitlements() async -> ChatbotPlan? {
        var latest: ChatbotPlan?
        for await result in Transaction.currentEntitlements {
            if let plan = try? await verifyApplePurchase(signedTransaction: result.jwsRepresentation) {
                latest = plan
            }
        }
        return latest
    }
    #endif

    // MARK: Session

    private func sessionCall(_ method: String, _ path: String, _ body: Data?) async throws -> Data {
        if deviceId == nil || accessToken == nil {
            if deviceId == nil { try await register() } else { try await refreshOrRegister() }
        } else if now() >= tokenExpiresAt - 30 {
            try await refreshOrRegister()
        }
        do {
            return try await send(method, path, body, kind: .session)
        } catch ChatbotError.server(_, let code, _, _) where code == "token_expired" || code == "token_revoked" {
            try await refreshOrRegister()
            return try await send(method, path, body, kind: .session)
        }
    }

    private func register() async throws {
        let key = try loadDeviceKey()
        var fields: [String: String] = [
            "public_key": key.publicKeyDER.base64EncodedString(),
            "platform": Self.platform,
            "install_hint": Self.installHint(),
        ]
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String { fields["app_version"] = version }
        let body = try JSONSerialization.data(withJSONObject: fields)
        // Start with the key that worked last time, then try every other key of the file once (wrapping around), so
        // whichever key you make active in the dashboard is found.
        let count = ChatbotSecrets.appKeyIds.count
        if appKeyIndex < 0 || appKeyIndex >= count { appKeyIndex = 0 }
        var tried = 1
        while true {
            do {
                try store(session: try await send("POST", "/v1/auth/register", body, kind: .register))
                UserDefaults.standard.set(appKeyIndex, forKey: "chatbot-api.app-key-index")
                return
            } catch ChatbotError.server(_, let code, _, _)
                where (code == "app_key_retired" || code == "app_key_spare") && tried < count {
                appKeyIndex = (appKeyIndex + 1) % count    // switched off in the dashboard: try the next key
                tried += 1
            }
        }
    }

    private func refreshOrRegister() async throws {
        do {
            try store(session: try await send("POST", "/v1/auth/token", Data("{}".utf8), kind: .device))
        } catch ChatbotError.server(_, let code, _, _) where code == "unknown_device" {
            deviceId = nil
            try await register()
        }
    }

    private func store(session data: Data) throws {
        nonisolated struct SessionResponse: Decodable { let deviceId: String; let accessToken: String; let expiresAt: Int }
        let s = try decoder.decode(SessionResponse.self, from: data)
        deviceId = s.deviceId
        accessToken = s.accessToken
        tokenExpiresAt = s.expiresAt
        Keychain.set(s.deviceId, for: "device-id")
    }

    // MARK: Signing and sending

    private func now() -> Int { Int(Date().timeIntervalSince1970) + clockOffset }

    private func loadDeviceKey() throws -> DeviceKey {
        if let key = deviceKey { return key }
        let key = try DeviceKey.loadOrCreate()
        deviceKey = key
        return key
    }

    private func send(_ method: String, _ path: String, _ body: Data?, kind: Kind, retryClock: Bool = true) async throws -> Data {
        let key = try loadDeviceKey()
        let payload = body ?? Data()
        let timestamp = String(now())
        let nonce = Self.randomNonce()
        let signedDeviceId = kind == .register ? nil : deviceId
        let canonical: (String) -> Data = { domain in
            Data([domain, method, path, timestamp, nonce, signedDeviceId ?? "-", Self.sha256Hex(payload)]
                .joined(separator: "\n").utf8)
        }

        var request = URLRequest(url: ChatbotSecrets.baseURL.appendingPathComponent(String(path.dropFirst())))
        request.httpMethod = method
        request.setValue(timestamp, forHTTPHeaderField: "X-Timestamp")
        request.setValue(nonce, forHTTPHeaderField: "X-Nonce")
        request.setValue(Self.base64url(try key.sign(canonical("CHATBOT-DEVICE-V1"))), forHTTPHeaderField: "X-Signature")
        switch kind {
        case .register:
            let appKey = try P256.Signing.PrivateKey(rawRepresentation: ChatbotSecrets.appPrivateKeyRaw(appKeyIndex))
            let appSignature = try appKey.signature(for: canonical("CHATBOT-APP-V1")).derRepresentation
            request.setValue(ChatbotSecrets.appKeyIds[appKeyIndex], forHTTPHeaderField: "X-App-Key-Id")
            request.setValue(Self.base64url(appSignature), forHTTPHeaderField: "X-App-Signature")
        case .device:
            request.setValue(deviceId ?? "", forHTTPHeaderField: "X-Device-Id")
        case .session:
            request.setValue("Bearer \(accessToken ?? "")", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ChatbotError.invalidResponse }
        try verifyResponse(http, data: data, nonce: nonce)

        if http.statusCode >= 400 {
            nonisolated struct Failure: Decodable { let error: String; let message: String?; let plan: ChatbotPlan?; let serverTime: Int? }
            let failure = try? decoder.decode(Failure.self, from: data)
            if failure?.error == "timestamp_out_of_window", retryClock, let serverTime = failure?.serverTime {
                clockOffset = serverTime - Int(Date().timeIntervalSince1970)
                return try await send(method, path, body, kind: kind, retryClock: false)
            }
            throw ChatbotError.server(status: http.statusCode, code: failure?.error ?? "error",
                                      message: failure?.message ?? "", plan: failure?.plan)
        }
        return data
    }

    private func verifyResponse(_ http: HTTPURLResponse, data: Data, nonce: String) throws {
        guard let signature = http.value(forHTTPHeaderField: "X-Response-Signature"),
              let serverTime = http.value(forHTTPHeaderField: "X-Server-Time"),
              let der = Self.base64urlDecode(signature),
              let ecdsa = try? P256.Signing.ECDSASignature(derRepresentation: der) else {
            throw ChatbotError.badResponseSignature
        }
        let message = Data(["CHATBOT-RESPONSE-V1", String(http.statusCode), nonce, serverTime, Self.sha256Hex(data)]
            .joined(separator: "\n").utf8)
        guard serverKey.isValidSignature(ecdsa, for: message) else { throw ChatbotError.badResponseSignature }
    }

    // MARK: Helpers

    private static var platform: String {
        #if os(macOS)
        return "macos"
        #else
        return "ios"
        #endif
    }

    /// A random id kept in the Keychain (it survives reinstalls), hashed before it leaves the device.
    private static func installHint() -> String {
        if let existing = Keychain.string("install-id") { return sha256Hex(Data(existing.utf8)) }
        let fresh = UUID().uuidString + UUID().uuidString
        Keychain.set(fresh, for: "install-id")
        return sha256Hex(Data(fresh.utf8))
    }

    private static func randomNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 18)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64url(Data(bytes))
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func base64url(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    static func base64urlDecode(_ text: String) -> Data? {
        var s = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while s.count % 4 != 0 { s += "=" }
        return Data(base64Encoded: s)
    }
}

// MARK: - Device key (Secure Enclave)

@available(iOS 15.0, macOS 12.0, *)
nonisolated private final class DeviceKey: @unchecked Sendable {
    private enum Backing {
        case enclave(SecureEnclave.P256.Signing.PrivateKey)
        case software(P256.Signing.PrivateKey)   // only where there is no Secure Enclave (the Simulator)
    }

    private let backing: Backing

    private init(_ backing: Backing) { self.backing = backing }

    static func loadOrCreate() throws -> DeviceKey {
        if let blob = Keychain.data("device-key-se"),
           let key = try? SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: blob) {
            return DeviceKey(.enclave(key))
        }
        if let raw = Keychain.data("device-key-sw"), let key = try? P256.Signing.PrivateKey(rawRepresentation: raw) {
            return DeviceKey(.software(key))
        }
        if SecureEnclave.isAvailable {
            // The private key is made inside the chip and can never be read out; `dataRepresentation` is an
            // encrypted handle that only this device's Secure Enclave can use.
            let key = try SecureEnclave.P256.Signing.PrivateKey()
            Keychain.set(key.dataRepresentation, for: "device-key-se")
            return DeviceKey(.enclave(key))
        }
        let key = P256.Signing.PrivateKey()
        Keychain.set(key.rawRepresentation, for: "device-key-sw")
        return DeviceKey(.software(key))
    }

    var publicKeyDER: Data {
        switch backing {
        case .enclave(let key): return key.publicKey.derRepresentation
        case .software(let key): return key.publicKey.derRepresentation
        }
    }

    func sign(_ data: Data) throws -> Data {
        switch backing {
        case .enclave(let key): return try key.signature(for: data).derRepresentation
        case .software(let key): return try key.signature(for: data).derRepresentation
        }
    }
}

// MARK: - Certificate pinning

@available(iOS 15.0, macOS 12.0, *)
nonisolated private final class PinningDelegate: NSObject, URLSessionDelegate {
    private let host: String
    private let pins: Set<String>

    init(host: String, pins: Set<String>) {
        self.host = host
        self.pins = pins
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              challenge.protectionSpace.host == host,
              let trust = challenge.protectionSpace.serverTrust,
              SecTrustEvaluateWithError(trust, nil) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        let chain = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? []
        for certificate in chain {
            if let key = SecCertificateCopyKey(certificate), let pin = Self.spkiPin(key), pins.contains(pin) {
                completionHandler(.useCredential, URLCredential(trust: trust))
                return
            }
        }
        // A certificate from any other authority (a proxy like Charles or mitmproxy, a company firewall, a
        // rogue CA) is refused even if the phone trusts it.
        completionHandler(.cancelAuthenticationChallenge, nil)
    }

    private static let spkiHeaders: [String: [UInt8]] = [
        "RSA-2048": [0x30, 0x82, 0x01, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01,
                     0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0f, 0x00],
        "RSA-4096": [0x30, 0x82, 0x02, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01,
                     0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0f, 0x00],
        "EC-256": [0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a,
                   0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00],
        "EC-384": [0x30, 0x76, 0x30, 0x10, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x05, 0x2b,
                   0x81, 0x04, 0x00, 0x22, 0x03, 0x62, 0x00],
    ]

    /// SHA-256 of the certificate's SubjectPublicKeyInfo, base64 (the same value tools/keys.py prints).
    static func spkiPin(_ key: SecKey) -> String? {
        guard let attributes = SecKeyCopyAttributes(key) as? [CFString: Any],
              let type = attributes[kSecAttrKeyType] as? String,
              let bits = attributes[kSecAttrKeySizeInBits] as? Int,
              let raw = SecKeyCopyExternalRepresentation(key, nil) as Data? else { return nil }
        let family = type == (kSecAttrKeyTypeRSA as String) ? "RSA" : "EC"
        guard let header = spkiHeaders["\(family)-\(bits)"] else { return nil }
        var spki = Data(header)
        spki.append(raw)
        return Data(SHA256.hash(data: spki)).base64EncodedString()
    }
}

// MARK: - Keychain (this device only, never synced to iCloud)

nonisolated private enum Keychain {
    private static let service = "chatbot-api"

    static func data(_ account: String) -> Data? {
        let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service,
                                      kSecAttrAccount: account, kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]
        var result: AnyObject?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess ? result as? Data : nil
    }

    static func string(_ account: String) -> String? { data(account).flatMap { String(data: $0, encoding: .utf8) } }

    static func set(_ value: String, for account: String) { set(Data(value.utf8), for: account) }

    static func set(_ value: Data, for account: String) {
        let base: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
        SecItemDelete(base as CFDictionary)
        var item = base
        item[kSecValueData] = value
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}
