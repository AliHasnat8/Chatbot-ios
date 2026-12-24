<!-- Copy of "Chatbot API/docs/API.md" (the master copy). Re-copy it when the API changes. -->

# Chatbot API: complete reference

Everything an app developer needs to use the Chatbot API. For running the server (deploying, admin commands,
settings), see `README.md` in the API project.

- **API project (server source, master copy of this file):** `~/Desktop/Projects/My Projects/Chatbot API`
- **App that uses it:** the iPhone app `sg.chatbot.ios` in `~/Desktop/Projects/My Projects/Chatbot-ios`
- **Last updated:** 2026-12-23 (Premium image creation: `POST /v1/images`, `generateImage` in the Swift client)

---

## Contents

1. [At a glance](#1-at-a-glance)
2. [How the security works](#2-how-the-security-works)
3. [Using the ready-made Swift client (recommended)](#3-using-the-ready-made-swift-client-recommended)
4. [Plans: free and premium](#4-plans-free-and-premium)
5. [Chat](#5-chat)
6. [Images (Premium)](#6-images-premium)
7. [Apple purchases](#7-apple-purchases)
8. [Endpoints](#8-endpoints)
9. [Request signing in detail](#9-request-signing-in-detail)
10. [Response signatures](#10-response-signatures)
11. [Errors](#11-errors)
12. [Limits, rate limits and IP blocking](#12-limits-rate-limits-and-ip-blocking)
13. [Certificate pinning](#13-certificate-pinning)
14. [Keys and the generated secrets file](#14-keys-and-the-generated-secrets-file)
15. [Testing during development](#15-testing-during-development)
16. [Rules for the app (security checklist)](#16-rules-for-the-app-security-checklist)
17. [Troubleshooting](#17-troubleshooting)

---

## 1. At a glance

| | |
|---|---|
| Base URL | `https://chatbot-api.92-6-239-236.sslip.io` |
| Server | Oracle VM 92.6.239.236 (Frankfurt), Caddy (HTTPS, Let's Encrypt) → Flask/gunicorn on `127.0.0.1:8200` |
| Format | JSON (UTF-8) in and out. `POST` bodies must have `Content-Type: application/json`. No query strings. |
| Login | Anonymous: no name, email or password. One device key pair per install. |
| AI | Google Gemini, tried in order: `gemini-3.5-flash-lite` → `gemini-3.1-flash-lite` → `gemini-flash-lite-latest` (the owner can change this in the dashboard) |
| Free plan | **3 messages in total, ever**, per install |
| Premium | Unlimited messages **and image creation** (30 pictures a day per device), unlocked by an Apple purchase checked by the server |
| Images | Premium only, `POST /v1/images`. Google's image models through the same key: `gemini-3.1-flash-image` (Nano Banana 2) → `gemini-3.1-flash-lite-image` (the owner can change both and the daily limit in the dashboard) |
| Apps | **Several apps can use the API** (iPhone/iPad, Mac, Android). Each has its own keys and store details, set in Dashboard → Apps. A purchase in one app never unlocks another. |
| This app (iPhone) | Bundle `sg.chatbot.ios`, Apple ID `6849458606`; premium products `sg.chatbot.ios.weekly`, `.monthly`, `.yearly` (auto-renewing), `.lifetime` (one-time, forever) |
| Google Play | Not set up for any app yet: Google purchases answer `store_not_configured` |
| Chat history | **Not stored on the server.** The app keeps conversations and sends recent turns with each message. |
| Streaming | No. The whole reply comes back at once (usually 1–5 s). |

---

## 2. How the security works

```
 App ──(HTTPS, certificate pinned)──▶ Caddy :443 ──▶ API (127.0.0.1:8200) ──(Gemini key)──▶ Google Gemini
  │                                                      │
  ├ device private key (Secure Enclave, never leaves)    ├ server private key (signs tokens + every response)
  ├ app private key (built in, obfuscated)               ├ app public key (checks registrations)
  └ server public key (built in, obfuscated)             └ the Gemini key (never sent anywhere)
```

1. **First launch: register.** The app creates a P-256 key pair in the Secure Enclave (a software key on the
   Simulator) and sends the public key to `POST /v1/auth/register`. The request is signed by the new device key
   *and* by the built-in app key. The server answers with an anonymous `device_id` (derived from the public key)
   and a **JWT access token** valid for **15 minutes**.
2. **Every request after that** carries the token and a fresh device-key signature over the method, path,
   timestamp, a one-time nonce, the device id and the SHA-256 of the body.
3. **The server refuses** a request whose timestamp is more than **15 seconds** off, whose nonce was used
   before, whose signature does not match, or whose token is expired, forged, cancelled or for another device.
4. **Every response is signed** by the server key; the app checks it with the built-in server public key, so a
   fake server or a proxy cannot forge answers. The response signature includes the request's nonce, so an old
   answer cannot be replayed either.
5. **Every 15 minutes** the app gets a new token from `POST /v1/auth/token`, signed by the device key alone.
6. **HTTPS is pinned** to Let's Encrypt's root keys: interception proxies and rogue certificates are refused.
7. **Fake requests get the IP banned** automatically (section 12).

The Gemini key exists only on the server. The app never has it.

---

## 3. Using the ready-made Swift client (recommended)

The client does all of section 2 by itself. Files to add to the app target:

| File | Where it comes from |
|---|---|
| `ChatbotAPIClient.swift` | `Chatbot API/client/swift/ChatbotAPIClient.swift` |
| `ChatbotSecrets.swift` | The app's own key file. For **`sg.chatbot.ios`** it is already in the Chatbot-ios project: `Chatbot-ios/Chatbot/ChatbotSecrets.swift` (key set 2: 1 active + 2 spare, made on the Mac). For other apps: the dashboard (Apps → **Add an app** / **Make a new key set**; shown once) or `tools/keys.py new-key-set` on the Mac. **Contains the obfuscated keys: never commit it.** |

Requirements: iOS 15+ (the app targets iOS 17.0), Xcode 16.3+ / Swift 6.1+. It compiles without warnings in
projects with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (all its types are `nonisolated`; the client is an
`actor`). Frameworks: Foundation, CryptoKit, Security, StoreKit. No packages needed.

### Public API

```swift
public actor ChatbotAPIClient {
    public static let shared: ChatbotAPIClient

    /// Sends a message. `history` = earlier turns of this conversation, oldest first.
    public func chat(_ message: String, history: [ChatbotTurn] = []) async throws -> ChatbotReply

    /// Premium only: creates one picture (section 6). style: auto, photo, illustration, threeD, anime,
    /// watercolor, sketch. aspect: square (1:1), portrait (3:4), landscape (4:3).
    public func generateImage(prompt: String, style: String = "auto", aspect: String = "square") async throws -> ChatbotImage

    /// The current plan (free messages left, premium).
    public func plan() async throws -> ChatbotPlan

    /// Send a StoreKit 2 transaction after a purchase: `VerificationResult<Transaction>.jwsRepresentation`.
    public func verifyApplePurchase(signedTransaction: String) async throws -> ChatbotPlan

    /// Sends every current entitlement (Transaction.currentEntitlements). Call at launch and on "Restore".
    @discardableResult public func syncAppleEntitlements() async -> ChatbotPlan?
}

public struct ChatbotPlan: Decodable, Sendable {
    public let premium: Bool
    public let premiumUntil: Int?    // Unix seconds; nil with premium == true means lifetime
    public let freeLimit: Int        // 3
    public let freeUsed: Int
    public let freeRemaining: Int
}

public struct ChatbotReply: Decodable, Sendable { public let reply: String; public let model: String; public let plan: ChatbotPlan }

public struct ChatbotImage: Sendable {
    public let data: Data            // JPEG or PNG, at most about 1.5 MB: UIImage(data:) reads both
    public let mimeType: String      // "image/jpeg" or "image/png"
    public let model: String         // which image model made it (for debugging)
    public let imagesLeftToday: Int  // pictures this device may still create today (UTC)
    public let plan: ChatbotPlan
}

public struct ChatbotTurn: Codable, Sendable {
    public let role: String          // "user" or "model"
    public let text: String
    public init(role: String, text: String)
}

public enum ChatbotError: Error, Sendable {
    case server(status: Int, code: String, message: String, plan: ChatbotPlan?)   // codes: section 11
    case badResponseSignature        // the answer was not signed by our server: do not trust it
    case invalidResponse
}
```

Network errors (no internet, timeout after 90 s, pinning refused) come through as `URLError`.

### Example

```swift
// Sending a message
do {
    let reply = try await ChatbotAPIClient.shared.chat(text, history: recentTurns)
    messages.append(.init(role: "model", text: reply.reply))
    plan = reply.plan                                 // update "2 free messages left"
} catch ChatbotError.server(_, let code, let message, let newPlan) {
    if let newPlan { plan = newPlan }
    switch code {
    case "free_limit_reached": showPaywall()
    case "ai_unavailable", "rate_limited": showRetry(message)
    default: showError(message)                       // message is a readable English sentence
    }
} catch {
    showError("No connection. Check your internet and try again.")
}

// Creating a picture (Premium only)
do {
    let image = try await ChatbotAPIClient.shared.generateImage(prompt: text, style: "watercolor", aspect: "portrait")
    plan = image.plan
    gallery.add(image.data)                           // keep it in the app: the server does not store pictures
} catch ChatbotError.server(_, let code, let message, let newPlan) {
    if let newPlan { plan = newPlan }
    switch code {
    case "premium_required": showPaywall()
    case "image_daily_limit_reached", "image_refused": showInfo(message)   // "Try again tomorrow" / "describe it differently"
    case "image_unavailable", "rate_limited": showRetry(message)
    default: showError(message)
    }
}

// At launch
Task {
    await ChatbotAPIClient.shared.syncAppleEntitlements()
    plan = try? await ChatbotAPIClient.shared.plan()
}
```

### What it stores on the device (Keychain, service `chatbot-api`, this device only, never iCloud)

| Item | Content |
|---|---|
| `device-key-se` | The Secure Enclave key handle (only this phone's chip can use it). `device-key-sw` on the Simulator. |
| `device-id` | The anonymous device id |
| `install-id` | A random id; its SHA-256 is sent as `install_hint` so a reinstall keeps the same free-message count |

Keychain items survive app deletion on iOS, so a reinstall normally keeps the same device and plan. One more value
is kept in `UserDefaults`: `chatbot-api.app-key-index`, the position of the app key that worked last (not secret).

### What it does by itself

- Registers with the key that worked last time (the first key on a new install); if the server says
  `app_key_retired` or `app_key_spare` (switched off in the dashboard), it tries every other key of
  `ChatbotSecrets.appKeyIds` once, wrapping around, and remembers the one that works (section 14).
- Refreshes the token 30 s before it expires, or when the server says
  `token_expired` / `token_revoked`; registers again if the server says `unknown_device`.
- On `timestamp_out_of_window` (the phone's clock is wrong) it saves the clock difference from `server_time` and
  retries once.
- Checks every response signature; checks HTTPS pins.

---

## 4. Plans: free and premium

```json
{ "premium": false, "premium_until": null, "free_limit": 3, "free_used": 1, "free_remaining": 2 }
```

| Field | Meaning |
|---|---|
| `premium` | `true` = unlimited chat and image creation (with a daily image limit, section 6) |
| `premium_until` | Unix seconds when premium ends. `null` together with `premium: true` = lifetime. `null` with `premium: false` = no premium. |
| `free_limit` / `free_used` / `free_remaining` | The free allowance (3 messages, ever) |

- **Never hard-code the numbers in the app.** The owner can change the free allowance, limits, models and prompt
  in the dashboard at any time (applied within 5 seconds). Read `free_limit` / `free_remaining` from `plan`, and
  react to error codes (`message_too_long`, `history_too_long`, `free_limit_reached`…) instead of fixed values.
- Every chat answer, every session answer and most errors include the current `plan`: show it in the UI
  ("2 free messages left", "Premium").
- A free message is only used when Gemini actually answers. If the AI fails (`ai_unavailable`) it is given back.
- The free count follows the `install_hint`, so deleting and reinstalling the app does not give 3 new messages.
- Premium users have no daily cap at the moment (server setting `PREMIUM_DAILY_LIMIT=0`). If one is set later,
  the error is `premium_daily_limit_reached` (429).
- The admin can also grant premium by hand (`sudo chatbot-api premium dev_xxx --days 30`).

---

## 5. Chat

These are the current defaults; the owner can change them in the dashboard (Settings → Message size).

- `message`: 1 to **4,000** characters.
- `history`: earlier turns of the same conversation, oldest first, **at most 20 turns** and **24,000 characters
  in total**. Roles are `"user"` and `"model"`. Send only text (no images or files).
- The server does not keep conversations: the app stores them (for example in Core Data) and sends the most
  recent turns that fit the limits. A good rule: walk back from the newest turn, adding turns while the total
  stays under 24,000 characters and 20 turns.
- The system prompt (the assistant's personality) is set on the server: *"You are a helpful, friendly
  assistant. Answer clearly and concisely."* The app cannot change it per request. Different modes or personas
  would need a small server change.
- Replies are plain text, often with Markdown (`**bold**`, lists, code blocks). Render Markdown in the UI.
- The longest reply is about 2,048 tokens (roughly 1,500 words). Longer answers are cut off at that point.
- `model` in the answer tells which Gemini model replied (useful for debugging; do not show GPT-style model names).
- If Gemini refuses a request for safety reasons, the reply is a short polite refusal and it counts as a message.

---

## 6. Images (Premium)

`POST /v1/images` creates one picture from a description. **Premium only.** These are the current defaults; the
owner can change the limit and the models in the dashboard (Settings → Images (Premium)).

```json
{ "prompt": "A cozy cabin in snowy mountains at sunset", "style": "watercolor", "aspect": "portrait" }
```

| Field | Values |
|---|---|
| `prompt` | 1 to **1,000** characters: what to draw. Not blank. |
| `style` | `auto` (default), `photo`, `illustration`, `threeD`, `anime`, `watercolor`, `sketch`. The server turns the style into words for the model; `auto` adds nothing. |
| `aspect` | `square` 1:1 (default), `portrait` 3:4, `landscape` 4:3 |

Answer `200`:

```json
{
  "image": "/9j/4AAQSkZJRgABAQAAAQABAAD…",      // base64 (standard alphabet, with padding)
  "mime_type": "image/jpeg",                    // "image/jpeg" or "image/png"
  "model": "gemini-3.1-flash-image",
  "images_left_today": 29,
  "plan": { "premium": true, "premium_until": 1768722000, "free_limit": 3, "free_used": 0, "free_remaining": 3 }
}
```

- **Size:** at most about **1.5 MB** of image (about 2 MB of JSON). Google's pictures are usually a JPEG of about
  1 MB and about 1 megapixel (1024 × 1024 for `square`); a larger one is re-compressed on the server.
- **Time:** usually **3 to 15 seconds**, at most about 60 (the Swift client waits up to 90 s). Show a placeholder.
- **Free plan → `402 premium_required`** (with `plan`): show the paywall. Trying does not use a free message.
- **Daily limit per device:** **30 pictures a day** (the day starts at 00:00 UTC). Every answer has
  `images_left_today`; over the limit: `429 image_daily_limit_reached` (with `plan` and `images_left_today: 0`).
  The limit is per device, not per purchase.
- **Refused** by Google's safety rules (for example real people, violence, explicit content), or the model answered
  in words instead of a picture → `422 image_refused` with a readable `message`. The picture is not counted and it
  is not a strike. The server never asks a second model to get round a refusal.
- **Busy, timed out or failing** → `503 image_unavailable`: not counted; offer "Try again". The same code is used
  if the owner switched images off (daily limit set to 0).
- **Models:** Google's image models through the same Gemini key, tried in order: `gemini-3.1-flash-image`
  (Nano Banana 2) → `gemini-3.1-flash-lite-image` (Nano Banana 2 Lite). A model that is retired, rate-limited or
  failing passes the request to the next one. `model` tells which one made the picture.
- Pictures **do not count as messages** and never change `free_used`.
- The server **keeps neither the prompt nor the picture**. Save both in the app (the gallery). Google's models add
  an invisible SynthID watermark to every picture.
- Rate limit: 10 image requests per IP per minute. The usual signing, strike and ban rules apply (section 12).

---

## 7. Apple purchases

The server checks the **StoreKit 2 signed transaction** (a JWS signed by Apple): Apple's certificate chain up to
Apple Root CA - G3, the signature, the bundle id `sg.chatbot.ios`, the Apple ID `6849458606`, the product id
and the expiry/refund date. A forged receipt is refused (tested live).

| Product | Type | Premium |
|---|---|---|
| `sg.chatbot.ios.weekly` | auto-renewing subscription | until the period ends; renewals extend it |
| `sg.chatbot.ios.monthly` | auto-renewing subscription | same |
| `sg.chatbot.ios.yearly` | auto-renewing subscription | same |
| `sg.chatbot.ios.lifetime` | non-consumable | forever |

These ids must exist in App Store Connect with exactly these names. Other products are refused with
`product_not_premium`.

### The flow in the app

```swift
// 1. Buy
let result = try await product.purchase()
if case .success(let verification) = result {
    let plan = try await ChatbotAPIClient.shared.verifyApplePurchase(signedTransaction: verification.jwsRepresentation)
    if case .verified(let transaction) = verification { await transaction.finish() }
}

// 2. At every launch, and from a "Restore purchases" button
await ChatbotAPIClient.shared.syncAppleEntitlements()

// 3. Renewals that happen while the app is closed
for await update in Transaction.updates {
    _ = try? await ChatbotAPIClient.shared.verifyApplePurchase(signedTransaction: update.jwsRepresentation)
    if case .verified(let t) = update { await t.finish() }
}
```

**Important:** the server has no App Store Server API key yet, so it cannot ask Apple about renewals by itself.
The app must send renewals (steps 2 and 3); otherwise premium stops at the end of the period the server knows
about. Refunds: Apple marks a refunded transaction, and the server refuses it; a refunded subscription keeps
premium until the end of the period it already knew about.

- **Sandbox receipts are accepted** (`APPLE_ALLOW_SANDBOX=true`) because Apple's App Review and TestFlight buy
  in the sandbox. Normal App Store users cannot make sandbox purchases.
- One purchase can unlock **up to 5 devices** (iPhone + iPad on the same Apple ID, reinstalls). A 6th device
  takes it over from the device that linked it longest ago.
- Purchase errors: `invalid_receipt` (400, fake or for another app), `product_not_premium` (400),
  `purchase_expired` (402), `purchase_refunded` (402), `purchase_pending` (409, Ask to Buy waiting),
  `store_unavailable` (503, try again). All include the current `plan`.

---

## 8. Endpoints

All paths start with `/v1`. "Signed" = the headers of section 9.

| Method | Path | Auth | Rate limit (per IP per minute) |
|---|---|---|---|
| GET | `/v1/health` | none | global only |
| GET | `/v1/time` | none | global only |
| POST | `/v1/auth/register` | signed: app key + device key | 30 |
| POST | `/v1/auth/token` | signed: device key + `X-Device-Id` | 60 |
| GET | `/v1/me` | signed: token + device key | 60 (shared with `/auth/token`) |
| POST | `/v1/chat` | signed: token + device key | 30 |
| POST | `/v1/images` | signed: token + device key, **Premium only** | 10 |
| POST | `/v1/purchases/verify` | signed: token + device key | 20 |

### GET /v1/health
`200 {"status":"ok"}`

### GET /v1/time
`200 {"server_time": 1766130000}`. Every response also has an `X-Server-Time` header.

### POST /v1/auth/register

Headers: `X-Timestamp`, `X-Nonce`, `X-Signature` (device key, device id `-`), `X-App-Key-Id`, `X-App-Signature`
(app key, domain `CHATBOT-APP-V1`).

```json
{
  "public_key": "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE…",   // base64 of the P-256 SubjectPublicKeyInfo DER
  "platform": "ios",                                     // ios | ipados | macos | android
  "app_version": "1.0",                                  // optional, max 32 chars
  "install_hint": "3f2a…(64 lowercase hex)"              // optional, SHA-256 hex of a per-install id
}
```

Answer `201` (new device) or `200` (this key was already registered):

```json
{
  "device_id": "dev_Qsx_L03rCyiVxbJ6VyqVlGo_5MDh1_va",
  "access_token": "eyJhbGciOiJFUzI1NiIs…",
  "token_type": "Bearer",
  "expires_in": 900,
  "expires_at": 1766130900,
  "plan": { "premium": false, "premium_until": null, "free_limit": 3, "free_used": 0, "free_remaining": 3 }
}
```

### POST /v1/auth/token
Headers: signed (device key, device id = `X-Device-Id`), `X-Device-Id: dev_…`. Body: `{}`. Answer: same as register.

### GET /v1/me
Headers: signed + `Authorization: Bearer <token>`. No body (signed body hash = SHA-256 of nothing).
Answer: `{"device_id":"dev_…","plan":{…}}`

### POST /v1/chat
```json
{ "message": "What is a black hole?",
  "history": [ { "role": "user", "text": "Hi" }, { "role": "model", "text": "Hello! How can I help?" } ] }
```
Answer: `{"reply":"A black hole is…","model":"gemini-3.5-flash-lite","plan":{…}}`

### POST /v1/images
```json
{ "prompt": "A cozy cabin in snowy mountains at sunset", "style": "auto", "aspect": "square" }
```
Answer: `{"image":"<base64 JPEG/PNG>","mime_type":"image/jpeg","model":"gemini-3.1-flash-image","images_left_today":29,"plan":{…}}`.
Rules, limits and errors: section 6.

### POST /v1/purchases/verify
Apple: `{"store":"apple","signed_transaction":"eyJhbGciOiJFUzI1NiIsIng1YyI6…"}`
Google (not set up): `{"store":"google","product_id":"…","purchase_token":"…","type":"subscription"|"product"}`
Answer: `{"plan":{…}}`

Unknown fields, wrong types or extra keys in any body are refused with `invalid_request`.

---

## 9. Request signing in detail

| Header | Format |
|---|---|
| `X-Timestamp` | Unix time in **seconds** (9–11 digits), within ±15 s of the server |
| `X-Nonce` | 22–64 characters `[A-Za-z0-9_-]`, random, **new for every request** (the client uses 18 random bytes, base64url) |
| `X-Signature` | base64url, no padding, of the **DER** ECDSA P-256 SHA-256 signature by the device key |
| `Authorization` | `Bearer <access_token>` (for `/me`, `/chat`, `/purchases/verify`) |
| `X-Device-Id` | `dev_` + 32 characters (for `/auth/token`; optional elsewhere, must match the token if sent) |
| `X-App-Key-Id` | the id of the app key used (from `ChatbotSecrets.appKeyIds`, e.g. `kp5x8hjd2tpx`; register only) |
| `X-App-Signature` | like `X-Signature` but by the app key over the `CHATBOT-APP-V1` string (register only) |

The signed message is these 7 lines joined with `\n` (no newline at the end), encoded as UTF-8:

```
CHATBOT-DEVICE-V1                      ← domain: CHATBOT-APP-V1 for X-App-Signature
POST                                   ← method, upper case
/v1/chat                               ← path exactly as requested, no query string
1766130000                             ← X-Timestamp
q3JdW8xLr0aPZbX1s9uYcTt2                ← X-Nonce
dev_Qsx_L03rCyiVxbJ6VyqVlGo_5MDh1_va    ← device id ("-" for register)
5b1d…e2a9                              ← lowercase hex SHA-256 of the exact body bytes sent
```

The body hash must be computed over the **exact bytes sent**: build the JSON once, sign those bytes, send those
bytes. For `GET` the body is empty: `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

CryptoKit: `privateKey.signature(for: data).derRepresentation` (CryptoKit hashes with SHA-256 itself).
Public key for register: `publicKey.derRepresentation` (SubjectPublicKeyInfo), base64.

A complete reference implementation of the protocol is `Chatbot API/client/python/chatbot_client.py`.

---

## 10. Response signatures

Every response (including errors) has:

| Header | |
|---|---|
| `X-Server-Time` | server Unix time in seconds |
| `X-Response-Signature` | base64url DER ECDSA P-256 signature by the server key |
| `X-Response-Key-Id` | id of the server key |

Signed message (lines joined with `\n`):

```
CHATBOT-RESPONSE-V1
200                                    ← HTTP status
q3JdW8xLr0aPZbX1s9uYcTt2                ← the X-Nonce of the request ("-" if none)
1766130001                             ← X-Server-Time
9a0f…                                  ← lowercase hex SHA-256 of the response body bytes
```

If the check fails, treat the response as an attack and do not use it (`ChatbotError.badResponseSignature`).

---

## 11. Errors

Errors are JSON: `{"error": "<code>", "message": "<readable English sentence>"}`, sometimes with `plan` or
`server_time`. Use `error` in code; `message` can be shown to the user.

| HTTP | `error` | Meaning | What the app does |
|---|---|---|---|
| 400 | `invalid_request` | Wrong JSON shape, unknown field, query string | Bug in the app |
| 400 | `empty_message` / `message_too_long` / `history_too_long` | Section 5 limits | Trim and retry; tell the user if their message is too long |
| 400 | `empty_prompt` | The image description is blank | Ask for a description |
| 400 | `invalid_public_key` | Not a P-256 key | Bug |
| 400 | `invalid_receipt` | Fake receipt or another app's | Show "purchase could not be verified" |
| 400 | `product_not_premium` / `product_mismatch` | Product does not unlock premium | Check product ids |
| 401 | `missing_signature` / `bad_signature` / `bad_app_signature` | Signing problem | Bug (and it costs strike points!) |
| 401 | `timestamp_out_of_window` | Clock more than 15 s off; has `server_time` | Client fixes the offset and retries (automatic) |
| 401 | `replayed_request` | Same nonce twice | Bug: a new nonce for every attempt |
| 401 | `missing_token` / `invalid_token` | No token, or a forged/unknown one (5 strike points) | Should never happen with the client; if it does after a server reset, the next token refresh re-registers |
| 401 | `token_expired` / `token_revoked` | Get a new token | Automatic |
| 401 | `unknown_device` | Device not known (e.g. server reset) | Register again (automatic) |
| 401 | `unknown_app_key` | The built-in app key is not known (3 strike points) | Wrong or old `ChatbotSecrets` file |
| 401 | `app_key_retired` / `app_key_spare` | This key is switched off / not switched on yet (no strike) | The client tries the app's other keys by itself; if none is active: "Please update the app" |
| 403 | `app_disabled` | The owner switched this app off in the dashboard | Show a message |
| 402 | `free_limit_reached` | The 3 free messages are used; has `plan` | **Show the paywall** |
| 402 | `premium_required` | Images are Premium only; has `plan` | **Show the paywall** |
| 402 | `purchase_expired` / `purchase_refunded` | The receipt no longer gives premium | Show the paywall |
| 403 | `forbidden` | This IP is banned | "Access denied. Try again later." |
| 403 | `device_revoked` | The admin blocked this device | Show a support message |
| 403 | `test_purchase_not_allowed` | Google test purchase while not allowed | Testing only |
| 404 / 405 | `not_found` / `method_not_allowed` | Wrong path or method | Bug (and strike points) |
| 409 | `purchase_pending` | Ask to Buy / pending payment | "Waiting for approval" |
| 413 | `body_too_large` | Over 256 KB | Trim history |
| 415 | `unsupported_media_type` | Not JSON | Bug |
| 422 | `image_refused` | Google's safety rules refused the picture; has `plan`, `images_left_today` (not counted) | Show `message` ("Try describing it differently") |
| 429 | `rate_limited` | Too many requests from this IP; `Retry-After` header | Wait and retry |
| 429 | `premium_daily_limit_reached` | Only if a premium cap is set | "Come back tomorrow" |
| 429 | `image_daily_limit_reached` | Today's pictures are used (30 a day per device); has `plan`, `images_left_today: 0` | "Try again tomorrow" |
| 500 | `internal_error` | Server bug | Retry later |
| 503 | `ai_unavailable` | All Gemini models failed; the free message was given back | "Busy, try again" |
| 503 | `image_unavailable` | No image model made a picture (busy, timed out, or images switched off); not counted | "Busy, try again" |
| 503 | `store_unavailable` / `store_not_configured` | Store not reachable / not set up | Retry later |

---

## 12. Limits, rate limits and IP blocking

**Per IP, per minute:** 240 requests overall; register 30, token + `/me` together 60, chat 30, images 10,
purchases 20. There is
no request limit per device (only the daily picture limit) and no cap on how many devices can register. Over the limit: `429 rate_limited` with
`Retry-After` (seconds).

**Strike points.** Requests that a real app never sends add points to the IP. **10 points within 10 minutes =
ban**: 1 hour the first time, then 1 day, 7 days, 30 days.

| Points | Cause |
|---|---|
| 10 | Scanner paths: `/.env`, `/.git`, `/wp-login.php`, `*.php`, `/admin`, … (instant ban) |
| 5 | Bad device signature, bad app signature, replayed request, forged token, token used by another device |
| 3 | Unknown or retired app key |
| 2 | Fake receipt, unsigned request, missing token, unknown device |
| 1 | Invalid body, unknown path, wrong method, body too large, going over a rate limit (once per minute) |
| 0 | Wrong clock, expired token, `/`, `/favicon.ico`, `/robots.txt` |

During development, a bug that sends bad signatures can ban your own IP after 2 attempts. To lift it, use the
dashboard (`https://chatbot-admin.92-6-239-236.sslip.io` → Blocked IPs → Unblock) or:
`ssh -i ~/.ssh/oracle_shorts ubuntu@92.6.239.236 sudo chatbot-api unban <your IP>` (find your IP with
`curl https://api.ipify.org`).

**Sizes:** body ≤ 256 KB, message ≤ 4,000 characters, history ≤ 20 turns and 24,000 characters, image prompt
≤ 1,000 characters. Image answers are the only large responses (about 2 MB at most).

**Per device:** no limit on messages for premium; **30 pictures a day** (premium only).

---

## 13. Certificate pinning

The client accepts the server certificate only if its chain contains one of these keys (SHA-256 of the
SubjectPublicKeyInfo, base64):

| Root | Pin |
|---|---|
| ISRG Root X1 (RSA) | `C5+lpZ7tcVwmwQIMcRtPbsQtWLABXhQzejna0wHFr8M=` |
| ISRG Root X2 (ECDSA) | `diGVwiVYbubAI3RW4hB9xU8e/CH2GnkuvVFZE8zmgzI=` |
| ISRG Root YE (ECDSA, new 2026 root) | `sCkq5UWXjg+7mKu9lMhhYF5bGLsy7VI/UNW3tccdR7w=` |
| ISRG Root YR (RSA, new 2026 root) | `fk6IOKit1ild5647BH06ujSIq5XbCgqlbYl6ANhhi88=` |

These are all of Let's Encrypt's roots, so certificate renewals (every ~60 days) never break the app. Charles,
Proxyman, mitmproxy, company firewalls and rogue certificate authorities are refused, even when the phone trusts
them. Consequence: **you cannot inspect the app's traffic with a proxy**; use the server log
(`sudo journalctl -u chatbot-api -f`) instead.

---

## 14. Keys and the generated secrets file

| Key | Private half | Public half |
|---|---|---|
| Device key (per install) | Secure Enclave of the phone | sent at registration |
| App keys (per app, in key sets) | Only in the app's `ChatbotSecrets` file, obfuscated (shown once by the dashboard); for key sets made on the Mac also in `Chatbot API/secrets/key_sets/` (e.g. `sg.chatbot.ios` set 2) | on the server |
| Server key | `/etc/chatbot-api/server_signing_key.pem` (server only) | obfuscated in every `ChatbotSecrets` file |

**How app keys work (spare keys).**

Every app has its keys listed in the dashboard (Apps → the app → Keys). You can set **each key as you want**, any
time, like in the old dashboard:

| Status | What it means |
|---|---|
| **Active** | New installs of the app can sign in with it. |
| **Spare** | Built into the app, but refused until you make it Active. Kept in reserve. |
| **Retired** | Switched off (use it for a leaked key). You can make it Active again if it was a mistake. |

- **Adding an app** makes key set 1: three keys, key 1 Active and keys 2 and 3 Spare. All three go into the app's
  `ChatbotSecrets` file, in that order.
- **The app finds the active key by itself.** When a phone signs in for the first time, it tries the key that worked
  last time, then every other key of its file once, until the server accepts one. So you can make key 2 Active
  today and key 1 again next month: **no app update is needed**, and a refused key is never counted as an attack.
- **Only new sign-ins use these keys** (a new install or a reinstall). Phones that are already signed in keep working
  whatever you do with the app keys. To stop one phone, block the device; to stop the whole app, turn the app off.
- **Switch to the next spare** is the one-click way for a leaked key: it retires the active key(s) of the set and
  activates its first spare.
- **If no key of a set is Active**, new installs of app versions built with that set cannot sign in: the app's page
  shows a red warning.
- **Make a new key set** (set 2, again 1 active + 2 spare) when a set has no spare left, or for a new app version.
  Build the update with the new files; versions built with set 1 keep working until you retire set 1's keys.
- The private halves are shown only once (in the files); the server keeps only the public halves. Lost the files?
  Make a new key set.
- **Or make a key set on the Mac**, so the private keys never touch the server (how `sg.chatbot.ios` set 2 was made):
  `.venv/bin/python tools/keys.py new-key-set --app-name APP --set N` (keys stay in `secrets/key_sets/`), then upload
  only the public halves: `ssh -i ~/.ssh/oracle_shorts ubuntu@92.6.239.236 'sudo chatbot-api add-key-set APP' < secrets/key_sets/APP/setN/public.json`.
  `tools/keys.py key-set-files --app-name APP --set N` makes its app files again at any time.

The file contains `baseURL`, `host`, `pins`, `appKeyIds`, `appPrivateKeyRaw(index)` and `serverPublicKeyDER()`
(Kotlin: `BASE_URL`, `HOST`, `PINS`, `APP_KEY_IDS`, `appPrivateKeyPkcs8(index)`, `serverPublicKeyDer()`). The keys are
split and XOR-masked so `strings` and greps find nothing. Files of a key set made on the Mac can be made again at any time:
`.venv/bin/python tools/keys.py key-set-files --app-name sg.chatbot.ios --set 2`.

---

## 15. Testing during development

- **Simulator:** works; there is no Secure Enclave, so the client uses a software key stored in the Keychain.
- **Real device:** uses the Secure Enclave.
- **Purchases:** Xcode's local StoreKit testing (`.storekit` file) signs transactions with Xcode's own
  certificate, **not Apple's**, so the server refuses them with `invalid_receipt`. Use a **Sandbox Apple Account**
  (App Store Connect → Users and Access → Sandbox) on a real device, or **TestFlight**. Both are accepted.
- **Dashboard:** `https://chatbot-admin.92-6-239-236.sslip.io` shows devices, plans, purchases, blocked IPs and
  messages per day, and can give premium, give back free messages, block devices and unblock IPs.
- **Free messages:** each install has 3. To test again, reset the device in the dashboard (Devices → the device →
  "Give back the free messages"), or on the server:
  `sudo chatbot-api reset-free dev_xxx`, or give premium: `sudo chatbot-api premium dev_xxx --days 1`.
  Find the device id with `sudo chatbot-api stats` / the server log, or print it in a debug build.
- **Live server check from the Mac:** `cd "Chatbot API" && .venv/bin/python tools/smoke_test.py` acts as a fresh
  install of `sg.chatbot.ios` with key set 2 (uses one free message of a new test device; `--no-chat` to skip).
- **Do not test attacks from your own IP** without expecting a ban (section 12).

---

## 16. Rules for the app (security checklist)

1. Never put the Gemini key, or any server secret, in the app.
2. Never commit `ChatbotSecrets.swift` (keep it in `.gitignore`); never print its contents.
3. Never log or display the access token, signatures or the device key.
4. Never turn off certificate pinning or response-signature checks, not even in debug builds that are shared.
5. Always create a new nonce for every attempt, including retries (the client does this).
6. Send purchases to the server only from StoreKit 2 results; never decide premium in the app alone. The UI may
   show premium from the last `plan` the server sent.
7. Keep conversations on the device only; the server does not store them.
8. Never decide in the app alone that a user may create pictures: the server checks Premium and the daily limit.
   The app may hide the button for free users, but must still handle `premium_required`.

---

## 17. Troubleshooting

| Symptom | Likely cause |
|---|---|
| Every request fails with a `URLError` cancelled (-999) | Certificate pinning refused the connection: a proxy/VPN that intercepts HTTPS, or the server's certificate is not from Let's Encrypt |
| `403 forbidden` on everything | Your IP is banned: `sudo chatbot-api unban <ip>` |
| `bad_signature` | The body bytes sent differ from the bytes signed, or a path/method mismatch |
| `invalid_receipt` for a test purchase | Xcode StoreKit testing file (use a Sandbox account or TestFlight), or the bundle id is not `sg.chatbot.ios` |
| `product_not_premium` | The product id is not one of the four premium ids |
| `ai_unavailable` | Gemini is down or the key/billing has a problem: `sudo chatbot-api test-gemini` |
| `image_unavailable` every time | Images switched off (daily limit 0), or the image models are retired or the key/billing has a problem: Dashboard → Settings → Images → **Test these image models**, or `sudo chatbot-api test-image` |
| `premium_required` for a premium user | The server has no valid purchase for this device: call `syncAppleEntitlements()` (Restore) and use the `plan` it returns |
| `app_key_retired` / `app_key_spare` on a new install | No key of the app's key set is Active: Dashboard → Apps → the app → activate one (or re-copy the current `ChatbotSecrets.swift`) |
| Premium stops after a renewal | The app did not send the renewed transaction: call `syncAppleEntitlements()` at launch and listen to `Transaction.updates` |
